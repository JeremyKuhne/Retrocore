// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa 2's Sony 400K drive: one head, 80 tracks, its status and commands reached through registers that the
///  controller selects with CA0-CA2 and SEL and strobes with LSTRB; or, with <see cref="IsDoubleSided"/>, the
///  double-sided 800K drive of Sun Remarketing's upgrade.
/// </summary>
/// <remarks>
///  <para>
///   The registers are MAME's (<c>mac_floppy_device</c> in <c>src/devices/imagedev/floppy.cpp</c>, BSD-3-Clause),
///   numbered SEL, CA2, CA1, CA0 from the high bit. Reading register n puts its bit on the sense line: 0 the step
///   direction, 1 1 once a step is done (steps finish at once here), 2 1 while the motor is off, 3 the change flag (set
///   at power-up and by an eject, cleared by inserting a disk or command <c>$C</c>), 6 0 (one side; 1 on the 800K
///   drive), 7 0 (a drive is there), 8 1 while no disk is in, 9 1 unless the disk is write-protected, <c>$A</c> 1 off
///   track 0, <c>$B</c> the tachometer, 60 pulses a revolution, <c>$E</c> 1 until the motor turns a disk, and the
///   rest 0. A rising LSTRB runs command n: 0 step direction inward (toward track 79), 1 step, 2 motor on, 4
///   direction outward, 6 motor off, 7 eject, <c>$C</c> clear the change flag.
///  </para>
///  <para>
///   The controller sets the drive's speed for each zone of 16 tracks by the speed byte (<see cref="Speed"/>), then
///   times six periods of the tachometer and adjusts the byte until the count falls in a window its ROM holds (the
///   table at <c>$1100</c>, checked at <c>$1E2B</c>); each count is a 36-cycle loop at 2 MHz, a revolution 60 periods
///   of <c>3 * count</c> microseconds. The tachometer turns at the byte's speed
///   (<see cref="MillirevolutionsPerMinute"/>): a line fitted to the bytes the program starts each zone with
///   (<c>$1139</c>, <c>$D5</c> down to <c>$64</c>) and the middles of their windows, which puts each of those bytes in
///   its window; a larger byte turns the disk slower, as the program's adjustments have it. On this 400K drive the
///   bits pass the head at the speed of the middle of each window whatever the byte (a disk turning anywhere in a
///   window is within about 2% of it): 90 times the count in 2-microsecond bit cells, one every 8 state machine
///   clocks. That is 73,710 bits on tracks 0-15 (about 407 rpm), down to 48,960 on tracks 64-79 (about 613 rpm),
///   about 6,115 to 6,153 bits a sector in every zone, and the tracks are laid out by <see cref="SonyGcrTrack"/> to
///   that length.
///  </para>
///  <para>
///   While the controller asserts WRQ/ (its latch set) the drive records a bit each cell, a 1 where the write data line
///   changed during the cell (in the cell the write starts in, during its part after WRQ/), unless the disk is
///   write-protected. A cell the head steps away from, or the motor stops in, isn't recorded. It keeps the track's
///   written bits, which it reads from then on, and when the write ends (or the motor stops, the head moves or the disk
///   is ejected) it reads the track's sectors back into the disk (<see cref="SonyGcrTrack.ReadSectors"/>), so a sector
///   the controller wrote is in the image. Reading <see cref="Medium"/> reads a track still being written back first,
///   so a host saves what the disk holds.
///  </para>
/// </remarks>
public sealed class LisaSonyDrive : IDiskDrive, IEjectingSlot, IBlankMediumSource
{
    private const int ClocksPerBit = 8;

    // A turn in thousandths of a revolution per minute times state machine clocks: 60 seconds at 4 MHz.
    private const long Turn = 60L * 4_000_000 * 1000;

    /// <summary>
    ///  Gets the bits in a revolution on a track.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <returns>The bits.</returns>
    public static int BitCount(int track) => ZoneBits[(12 - DiskCopyImage.SectorsOnTrack(track))];

    // 90 times the middle of each zone's window: (803 + 835) / 2, (738 + 766) / 2, (668 + 695) / 2, (599 + 624) / 2
    // and (533 + 555) / 2.
    private static ReadOnlySpan<int> ZoneBits => [73_710, 67_680, 61_335, 55_035, 48_960];

    // The 800K drive turns each zone at its own speed, in revolutions per minute (Inside Macintosh volume III, chapter
    // 2), whatever the speed byte: a revolution is 30,000,000 / rpm 2-microsecond cells.
    private static ReadOnlySpan<int> DoubleSidedZoneRpm => [394, 429, 472, 525, 590];

    private byte[]? _bits;
    private int _bitCount;
    private long _angle;
    private int _bitTrack = -1;
    private int _bitSide;
    private int _phases;
    private int _clock;
    private bool _select;
    private bool _writing;
    private bool _writeFlux;
    private bool _trackWritten;
    private bool _recording;
    private int _turnSpeed = MillirevolutionsPerMinute(0);
    private string _label = "";
    private string _format = "";
    private readonly Dictionary<int, byte[]> _writtenTracks = [];
    private readonly List<EjectedMedium> _ejected = [];

    /// <inheritdoc/>
    public string Id => "floppy";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info => IsDoubleSided ? s_doubleSidedInfo : s_info;

    private static readonly DeviceInfo s_info = new()
    {
        Name = "Floppy drive",
        Description = "3½-inch Sony 400K floppy drive, one side, 80 tracks",
        FloppySize = FloppySize.Inch35,
        Controller = "6504 floppy disk controller on the I/O board",
        // DiskCopy 4.2 images, named .image in the TOSEC Lisa set.
        Formats = ["image", "dc42", "a2r", "scp", "raw"],
        SaveFormats = ["image", "dc42"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Blanks = [Blank400K],
        Tracks = DiskCopyImage.Tracks,
        Sides = 1
    };

    private static readonly DeviceInfo s_doubleSidedInfo = s_info with
    {
        Description = "3½-inch Sony 800K floppy drive, two sides, 80 tracks (Sun Remarketing's upgrade)",
        Blanks = [Blank400K, Blank800K],
        Sides = 2
    };

    // A DiskCopy image can't hold a disk with nothing on it, so a blank one's every sector is there, zeroed, with the
    // format byte Apple's 400K and 800K disks have, for the Office System, the Workshop or MacWorks to initialize.
    private static BlankMedium Blank400K => new()
    {
        Id = "400K",
        Label = "400K disk",
        Description = "One side, 800 sectors, for the Lisa's software to initialize",
        Formats = ["dc42", "image"]
    };

    private static BlankMedium Blank800K => new()
    {
        Id = "800K",
        Label = "800K disk",
        Description = "Two sides, 1,600 sectors, for the 800K drive, as MacWorks Plus reads",
        Formats = ["dc42", "image"]
    };

    /// <inheritdoc/>
    public IMedium CreateBlank(string kind, int? size)
    {
        if (size is not null) { throw new ArgumentException($"A blank {kind} disk has one size.", nameof(size)); }
        return kind switch
        {
            "400K" => DiskCopyImage.Create("Blank", new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize], [], 0x02),
            "800K" when IsDoubleSided =>
                DiskCopyImage.Create("Blank", new byte[2 * DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize], [], 0x22),
            _ => throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind)),
        };
    }

    /// <summary>
    ///  Gets or sets whether the drive is the double-sided 800K drive of Sun Remarketing's upgrade, in place of the
    ///  Lisa 2's 400K drive: it reads either side of a disk, the head SEL picks, says so in register 6, and turns each
    ///  zone at its own speed whatever the speed byte, as the Macintosh's 800K drive does.
    /// </summary>
    public bool IsDoubleSided
    {
        get;
        set
        {
            if (value == field)
            {
                return;
            }

            if (!value && Disk is { Sides: 2 })
            {
                throw new InvalidOperationException("The 400K drive can't hold the 800K disk that is in the drive.");
            }

            // A track written and not yet read back reaches the disk first, as at an eject.
            ReadBackTrack();
            field = value;
            UpdateTurnSpeed();
            ForgetTracks();
        }
    }

    /// <summary>
    ///  Gets the disk in the drive, if any.
    /// </summary>
    public DiskCopyImage? Disk { get; private set; }

    /// <inheritdoc/>
    public MediaState? Media =>
        Disk is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty || _trackWritten) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Reading it reads a track the controller has written back into the disk first.
    ///  </para>
    /// </remarks>
    public IMedium? Medium
    {
        get
        {
            ReadBackTrack();
            return Disk;
        }
    }

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => !IsMotorOn || Disk is null
        ? DeviceActivity.Idle
        : _recording ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Lisa 2 has the one drive, so it always shows as selected.
    ///  </para>
    /// </remarks>
    public DiskHead Head => new(IsMotorOn, Selected: true, Track, Side, Sector: null);

    /// <summary>
    ///  Gets the side the head reads: SEL's on the 800K drive, else 0.
    /// </summary>
    public int Side => IsDoubleSided && _select ? 1 : 0;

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
    ///  Gets or sets the speed byte the controller last shifted to the drive: the larger, the slower the disk turns
    ///  (on the 400K drive; the 800K drive keeps its own speeds).
    /// </summary>
    public byte Speed
    {
        get;
        set
        {
            if (value == field)
            {
                return;
            }

            field = value;
            UpdateTurnSpeed();
        }
    }

    /// <summary>
    ///  Gets the speed the disk turns at for a speed byte, in thousandths of a revolution per minute: 795,287 for
    ///  <c>$00</c>, less 1,828.4 for each step of the byte.
    /// </summary>
    /// <param name="speed">The speed byte.</param>
    /// <returns>The speed.</returns>
    public static int MillirevolutionsPerMinute(byte speed) => 795_287 - speed * 18_284 / 10;

    /// <summary>
    ///  Gets the bit under the head, counted from the track's start.
    /// </summary>
    public int BitPosition { get; private set; }

    private int Register => (_select ? 8 : 0) | (_phases & 7);

    /// <summary>
    ///  Inserts a disk, in place of any disk in the drive.
    /// </summary>
    /// <param name="disk">The disk, which must have one side unless the drive is double-sided.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>IMAGE</c>.</param>
    /// <exception cref="ArgumentException">The disk has two sides and the drive one.</exception>
    public void Insert(DiskCopyImage disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Sides != 1 && !IsDoubleSided)
        {
            const string Message = "The Lisa 2's Sony drive reads 400K disks; an 800K disk needs the 800K drive.";
            throw new ArgumentException(Message, nameof(disk));
        }

        ReadBackTrack();
        Disk = disk;
        DiskChanged = false;
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
        ForgetTracks();
    }

    /// <summary>
    ///  Ejects the disk, if any, as the host or the controller's eject command does, leaving any unsaved changes to
    ///  the caller.
    /// </summary>
    /// <returns>The disk that was in the drive.</returns>
    public DiskCopyImage? Eject()
    {
        ReadBackTrack();
        DiskCopyImage? disk = Disk;
        if (disk is not null) { MountGeneration = MountGenerations.Next(); }
        Disk = null;
        DiskChanged = true;
        _label = _format = "";
        ForgetTracks();
        return disk;
    }

    /// <summary>
    ///  Covers or uncovers the disk's write-protect hole.
    /// </summary>
    /// <param name="writeProtected">Whether the disk is protected.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) =>
        (Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.")).IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        DiskCopyImage disk = Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as DiskCopyImage
            ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    public bool HasEjected => _ejected.Count != 0;

    /// <inheritdoc/>
    public IReadOnlyList<EjectedMedium> TakeEjected()
    {
        if (_ejected.Count == 0) { return []; }
        EjectedMedium[] ejected = [.. _ejected];
        _ejected.Clear();
        return ejected;
    }

    // The controller's eject command: the disk comes out, and the drive keeps it, with what it was called, until the
    // host takes it, so a changed disk is not lost.
    private void EjectByController()
    {
        string label = _label;
        string format = _format;
        if (Eject() is { } disk) { _ejected.Add(new(disk, label, format)); }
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
        0x6 => IsDoubleSided,
        0x8 => Disk is null,
        0x9 => Disk is not { IsWriteProtected: true },
        0xA => Track != 0,
        0xB => Tachometer,
        0xE => !(IsMotorOn && Disk is not null),
        _ => false
    };

    // 60 periods a revolution, high for the first half of each.
    private bool Tachometer => IsMotorOn && Disk is not null && (_angle * 120 / Turn & 1) == 0;

    private void UpdateTurnSpeed() =>
        _turnSpeed = IsDoubleSided ? DoubleSidedZoneRpm[Zone(Track)] * 1000 : MillirevolutionsPerMinute(Speed);

    private static int Zone(int track) => 12 - DiskCopyImage.SectorsOnTrack(track);

    // The bits in a revolution of a track on this drive.
    private int BitsOn(int track) => IsDoubleSided ? 30_000_000 / DoubleSidedZoneRpm[Zone(track)] : BitCount(track);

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
                if (IsDoubleSided)
                {
                    UpdateTurnSpeed();
                }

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
                EjectByController();
                break;
            case 0xC:
                DiskChanged = false;
                break;
        }
    }

    /// <summary>
    ///  Clears the recording state when the controller and drive are idle.
    /// </summary>
    internal void StopRecording() => _recording = false;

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
        _recording = writing && Disk is { IsWriteProtected: false };
        if (!IsMotorOn || Disk is null)
        {
            return false;
        }

        _angle += _turnSpeed;
        if (_angle >= Turn)
        {
            _angle -= Turn;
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
        int side = Side;
        if (_bitTrack != Track || _bitSide != side || bits is null)
        {
            // The window open when the head moved isn't recorded.
            ReadBackTrack();
            _writing = _writeFlux = false;

            // The disk keeps turning as the head moves: start the new track at the same angle.
            int count = BitsOn(Track);
            BitPosition = _bitCount == 0 ? 0 : (int)((long)BitPosition * count / _bitCount);
            _bitCount = count;
            if (!_writtenTracks.TryGetValue(TrackKey(Track, side), out bits))
            {
                // Side 1 of a single-sided disk holds nothing to read.
                bits = side < Disk.Sides ? SonyGcrTrack.Build(Disk, Track, side, count) : new byte[(count + 7) / 8];
            }

            _bits = bits;
            _bitTrack = Track;
            _bitSide = side;
        }

        int position = BitPosition;
        if (_writing && !Disk.IsWriteProtected && side < Disk.Sides)
        {
            // The cell just ended, the one before this, takes a 1 if the write data line changed during it.
            int previous = position == 0 ? _bitCount - 1 : position - 1;
            int previousMask = 0x80 >> (previous & 7);
            byte cell = bits[previous >> 3];
            bits[previous >> 3] = (byte)(_writeFlux ? cell | previousMask : cell & ~previousMask);
            if (!_trackWritten)
            {
                _writtenTracks[TrackKey(Track, side)] = bits;
                _trackWritten = true;
            }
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

    private static int TrackKey(int track, int side) => (track << 1) | side;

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
        SonyGcrTrack.ReadSectors(_bits, _bitCount, Disk, _bitTrack, _bitSide);
    }
}
