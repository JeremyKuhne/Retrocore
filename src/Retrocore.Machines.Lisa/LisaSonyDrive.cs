// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa 2's Sony 400K drive: one head, 80 tracks, its status and commands reached through registers that the
///  controller selects with CA0-CA2 and SEL and strobes with LSTRB.
/// </summary>
/// <remarks>
///  <para>
///   The registers are MAME's (<c>mac_floppy_device</c> in <c>src/devices/imagedev/floppy.cpp</c>, BSD-3-Clause),
///   numbered SEL, CA2, CA1, CA0 from the high bit. Reading register n puts its bit on the sense line: 0 the step
///   direction, 1 1 once a step is done (steps finish at once here), 2 1 while the motor is off, 3 the change flag (set
///   at power-up and by an eject, cleared by inserting a disk or command <c>$C</c>), 6 0 (one side), 7 0 (a drive is
///   there), 8 1 while no disk is in, 9 1 unless the disk is write-protected, <c>$A</c> 1 off track 0, <c>$B</c> the
///   tachometer, 60 pulses a revolution, <c>$E</c> 1 until the motor turns a disk, and the rest 0. A rising LSTRB runs
///   command n: 0 step direction inward (toward track 79), 1 step, 2 motor on, 4 direction outward, 6 motor off, 7
///   eject, <c>$C</c> clear the change flag.
///  </para>
///  <para>
///   The controller sets the drive's speed for each zone of 16 tracks by the speed byte, then times six periods of the
///   tachometer and adjusts the byte until the count falls in a window its ROM holds (the table at <c>$1100</c>,
///   checked at <c>$1E2B</c>); each count is a 36-cycle loop at 2 MHz. Here the disk turns at the middle of each window
///   whatever the byte: a revolution of 60 periods of <c>3 * count</c> microseconds, 90 times the count in
///   2-microsecond bit cells, one every 8 state machine clocks. That is 73,710 bits on tracks 0-15 (about 407 rpm),
///   down to 48,960 on tracks 64-79 (about 613 rpm), about 6,115 to 6,153 bits a sector in every zone, and the tracks
///   are laid out by <see cref="SonyGcrTrack"/> to that length.
///  </para>
///  <para>
///   While the controller asserts WRQ/ (its latch set) the drive records a bit each cell, a 1 where the write data line
///   changed during the cell (in the cell the write starts in, during its part after WRQ/), unless the disk is
///   write-protected. A cell the head steps away from, or the motor stops in, isn't recorded. It keeps the track's
///   written bits, which it reads from then on, and when the write ends (or the motor stops, the head moves or the disk
///   is ejected) it reads the track's sectors back into the disk (<see cref="SonyGcrTrack.ReadSectors"/>), so a sector
///   the controller wrote is in the image.
///  </para>
/// </remarks>
public sealed class LisaSonyDrive
{
    private const int ClocksPerBit = 8;

    /// <summary>
    ///  Gets the bits in a revolution on a track.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <returns>The bits.</returns>
    public static int BitCount(int track) => ZoneBits[(12 - DiskCopyImage.SectorsOnTrack(track))];

    // 90 times the middle of each zone's window: (803 + 835) / 2, (738 + 766) / 2, (668 + 695) / 2, (599 + 624) / 2
    // and (533 + 555) / 2.
    private static ReadOnlySpan<int> ZoneBits => [73_710, 67_680, 61_335, 55_035, 48_960];

    private byte[]? _bits;
    private int _bitCount;
    private int _bitTrack = -1;
    private int _phases;
    private int _clock;
    private bool _select;
    private bool _writing;
    private bool _writeFlux;
    private bool _trackWritten;
    private readonly Dictionary<int, byte[]> _writtenTracks = [];

    /// <summary>
    ///  Gets the disk in the drive, if any.
    /// </summary>
    public DiskCopyImage? Disk { get; private set; }

    /// <summary>
    ///  Gets or sets whether the disk in the drive is write-protected.
    /// </summary>
    public bool IsWriteProtected { get; set; }

    /// <summary>
    ///  Gets the track the head is on, 0-79.
    /// </summary>
    public int Track { get; private set; }

    /// <summary>
    ///  Gets whether the motor is on.
    /// </summary>
    public bool IsMotorOn { get; private set; }

    /// <summary>
    ///  Gets whether a step moves the head outward, toward track 0.
    /// </summary>
    public bool StepsOutward { get; private set; }

    /// <summary>
    ///  Gets the change flag: set at power-up and by an eject, cleared by inserting a disk or by the controller.
    /// </summary>
    public bool DiskChanged { get; private set; } = true;

    /// <summary>
    ///  Gets the bit under the head, counted from the track's start.
    /// </summary>
    public int BitPosition { get; private set; }

    private int Register => (_select ? 8 : 0) | (_phases & 7);

    /// <summary>
    ///  Inserts a disk.
    /// </summary>
    /// <param name="disk">The disk, which must have one side.</param>
    public void Insert(DiskCopyImage disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Sides != 1)
        {
            throw new ArgumentException("The Lisa's Sony drive reads 400K disks.", nameof(disk));
        }

        ReadBackTrack();
        Disk = disk;
        DiskChanged = false;
        ForgetTracks();
    }

    /// <summary>
    ///  Ejects the disk, if any.
    /// </summary>
    /// <returns>The disk that was in the drive.</returns>
    public DiskCopyImage? Eject()
    {
        ReadBackTrack();
        DiskCopyImage? disk = Disk;
        Disk = null;
        DiskChanged = true;
        ForgetTracks();
        return disk;
    }

    /// <summary>
    ///  Gets the sense line: the selected register's bit.
    /// </summary>
    public bool Sense => Register switch
    {
        0x0 => StepsOutward,
        0x1 => true,
        0x2 => !IsMotorOn,
        0x3 => DiskChanged,
        0x8 => Disk is null,
        0x9 => !IsWriteProtected,
        0xA => Track != 0,
        0xB => Tachometer,
        0xE => !(IsMotorOn && Disk is not null),
        _ => false
    };

    private bool Tachometer =>
        IsMotorOn && Disk is not null && ((long)BitPosition * 120 / BitCount(Track) & 1) == 0;

    /// <summary>
    ///  Sets the lines the controller drives: CA0-CA2 and LSTRB in bits 0-3 of <paramref name="phases"/>, and SEL.
    /// </summary>
    /// <param name="phases">CA0, CA1, CA2 and LSTRB.</param>
    /// <param name="select">SEL.</param>
    public void SetLines(int phases, bool select)
    {
        bool strobe = (phases & 8) != 0 && (_phases & 8) == 0;
        _phases = phases;
        _select = select;
        if (!strobe)
        {
            return;
        }

        switch (Register)
        {
            case 0x0:
                StepsOutward = false;
                break;
            case 0x1:
                Track = Math.Clamp(Track + (StepsOutward ? -1 : 1), 0, DiskCopyImage.Tracks - 1);
                break;
            case 0x2:
                IsMotorOn = true;
                break;
            case 0x4:
                StepsOutward = true;
                break;
            case 0x6:
                IsMotorOn = false;
                _writing = _writeFlux = false;
                ReadBackTrack();
                break;
            case 0x7:
                Eject();
                break;
            case 0xC:
                DiskChanged = false;
                break;
        }
    }

    /// <summary>
    ///  Turns the disk one state machine clock, a quarter microsecond.
    /// </summary>
    /// <param name="writing">Whether the controller asserts WRQ/ during this clock.</param>
    /// <param name="flux">Whether the write data line changes during this clock.</param>
    /// <returns>
    ///  Whether the head reads a flux transition at this clock: at the start of a bit cell holding a 1, while not
    ///  writing.
    /// </returns>
    internal bool Tick(bool writing, bool flux)
    {
        if (!IsMotorOn || Disk is null)
        {
            return false;
        }

        int clock = _clock;
        _clock = clock + 1 == ClocksPerBit ? 0 : clock + 1;
        if (clock != 0)
        {
            _writing |= writing;
            _writeFlux |= writing && flux;
            return false;
        }

        byte[]? bits = _bits;
        if (_bitTrack != Track || bits is null)
        {
            // The window open when the head moved isn't recorded.
            ReadBackTrack();
            _writing = _writeFlux = false;

            // The disk keeps turning as the head moves: start the new track at the same angle.
            int count = BitCount(Track);
            BitPosition = _bitCount == 0 ? 0 : (int)((long)BitPosition * count / _bitCount);
            _bitCount = count;
            if (!_writtenTracks.TryGetValue(Track, out bits))
            {
                bits = SonyGcrTrack.Build(Disk, Track, side: 0, count);
            }

            _bits = bits;
            _bitTrack = Track;
        }

        int position = BitPosition;
        if (_writing && !IsWriteProtected)
        {
            // The cell just ended, the one before this, takes a 1 if the write data line changed during it.
            int previous = position == 0 ? _bitCount - 1 : position - 1;
            int previousMask = 0x80 >> (previous & 7);
            byte cell = bits[previous >> 3];
            bits[previous >> 3] = (byte)(_writeFlux ? cell | previousMask : cell & ~previousMask);
            _writtenTracks[Track] = bits;
            _trackWritten = true;
        }

        // This clock starts the next cell's window.
        _writing = writing;
        _writeFlux = writing && flux;
        BitPosition = position + 1 == _bitCount ? 0 : position + 1;
        if (writing)
        {
            return false;
        }

        if (_trackWritten)
        {
            ReadBackTrack();
        }

        return (bits[position >> 3] & (0x80 >> (position & 7))) != 0;
    }

    private void ForgetTracks()
    {
        _bits = null;
        _bitTrack = -1;
        _writtenTracks.Clear();
        _writing = _writeFlux = _trackWritten = false;
    }

    // Reads the sectors of the track last written back into the disk.
    private void ReadBackTrack()
    {
        if (!_trackWritten || Disk is null || _bits is null)
        {
            _trackWritten = false;
            return;
        }

        _trackWritten = false;
        SonyGcrTrack.ReadSectors(_bits, _bitCount, Disk, _bitTrack, side: 0);
    }
}
