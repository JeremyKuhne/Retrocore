// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Sony's 3.5-inch drive on an <see cref="Iwm"/>: the double-sided one of the Apple IIgs's Apple 3.5 Drive and the
///  Macintosh's 800K drive, or the single-sided one of the Macintosh 128K and 512K; or, on a <see cref="Swim"/>, the
///  SuperDrive (FDHD), which reads and writes MFM disks too.
/// </summary>
/// <remarks>
///  <para>
///   CA0-CA2, which are the IWM's first three phases, and SEL choose one of sixteen lines to read on SENSE, and a
///   rising LSTRB, the fourth phase, sets the one that CA0, CA1 and SEL choose to CA2 [1, 3.1-3.2]. With CA2 alone set
///   the line is the data, from the head SEL chooses. Disabling the drive stops the motor and sets the direction
///   inward [1, 3.2.2]. The line that says that the disk was switched is not in [1], which has the ejection's progress
///   there: it is 1 from when a disk goes in or out until <c>SEL</c> and CA2 set with a strobe, as the firmware of
///   Apple's 3.5 controller has it (<c>Roms/Apple2/Disk35/Disk35Drives.asm</c>), and as [2] has it but for the level.
///  </para>
///  <para>
///   A track's sectors and speed go by its zone of 16 [1, Appendix B]. The head steps in 6 ms, and the drive is ready
///   36 ms after a step starts, or 152 where the speed changes, and 600 ms after the motor starts, which are the
///   longest that 699-0452-A allows. The disk goes out at once, and stops at once with the motor, but for its turn as
///   it goes in.
///  </para>
///  <para>
///   The 800K drive counts the steps it is sent, and takes the next within 72 microseconds [1, 3.4.3.1], while its head
///   is still on the way, so a step sent then adds its 6 ms to the time to the last track. Here the head is at its new
///   track at once, and the drive is ready when a real one's would be. The 1.4 MB drive is taken to do the same.
///  </para>
///  <para>
///   A bit cell is 2 microseconds as it is read. A controller whose clock makes its cells a little shorter or longer
///   has each still take one, so that what it writes is as long as what was there: a track holds one that an Apple
///   IIgs formats, with sectors of 792 bytes [3]. The tracks are laid out from the disk's blocks, and a track written
///   is read back into them when the writing ends, so what is not a sector, or the tags of a
///   <see cref="Disk35Disk"/>'s sectors, is kept only until the disk is taken out.
///  </para>
///  <para>
///   A SuperDrive has three more lines: that it is one, that it is in MFM mode, which another command sets and clears,
///   and that its disk is not a high-density one [4]. In MFM a cell is 1 microsecond, and the disk turns at 300 rpm if
///   it is a high-density one and at 600 if not. No document found gives the 600, but the parameters that Apple's 3.5
///   controller gives its SWIM for both kinds of disk fit no other speed, and MAME's floppy.cpp has it too. In that
///   mode the tachometer's line is the index pulse, and so is the data line as SENSE, which that firmware's format
///   watches while it writes. How long the pulse lasts is a guess, and that changing mode takes as long as changing
///   speed.
///  </para>
///  <para>
///   A track read in the other mode than it was written in gives its transitions at the times they pass the head, which
///   make no sectors. One written in the other mode than the disk's is kept until the disk is taken out, but only the
///   disk's own kind of sectors go in its blocks.
///  </para>
///  <para>
///   A <see cref="RecordedDisk35"/>, from a WOZ or MOOF image, has its own bits or times under the head instead, and
///   what is written goes in them as it is, a whole track of the other mode aside. Its revolution takes as long as its
///   bits do. Where it has no transition for 8 microseconds the drive's amplifier gives noise, as [6] and [7] have it:
///   here a pulse in about three of ten of the 2 microseconds after that, so a track with nothing on it reads as
///   something else each time, and so does a protected disk's gap.
///  </para>
///  <para>
///   The single-sided drive [5] has fewer lines: it says it has one side. The line that says on the others that the
///   disk was switched is the eject command's own here, and always reads 1. [5] has two more reserved. By [4] software
///   tells this drive from the 800K one by the last's reading 0. The other, which is 0 on the others once they are
///   ready, is always 1 here, a guess, so how long this drive takes to be ready isn't modeled. Its motor doesn't start
///   without a disk, and [5] says nothing of a turn as a disk goes in. A step takes it 12 ms. It turns as fast as the
///   computer has it (<see cref="Speed"/>), and at its zone's speed 489,600 bits pass the head in a second, so they
///   come faster or slower as it turns faster or slower. What it writes takes a cell each all the same, as if it
///   turned at its zone's speed. The computer has to hold LSTRB for 750 ms to eject a disk; here the disk goes out as
///   LSTRB rises.
///  </para>
///  <para>
///   References: [1] <em>3.5 Inch Double Sided Disk Drive Specification</em>, 699-0321 and 699-0452-A (Apple, 1985 and
///   1986); [2] Neil Parker, <em>Controlling the 3.5 Drive Hardware on the Apple IIGS</em> (1994); [3] <em>Macintosh
///   versus IIgs Sector Sizes and Two-to-One Interleave</em> (Apple memorandum, 1988); [4] <em>Apple Drive Command and
///   Status Codes</em> (<c>apple-drive-command-and-status-codes</c>); [5] <em>Specification for 3.5 Inch Single Sided Disk Drive</em>,
///   699-0285-A (Apple, December 1984); [6] <em>WOZ Disk Image Reference 2.1</em> and [7] <em>MOOF Disk Image
///   Reference 1.0</em>, John K. Morris (<see href="https://applesaucefdc.com/"/>).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class SonyDrive
{
    private const int GcrCellsPerSecond = 500_000;
    private const int SingleSidedCellsPerSecond = 489_600;
    private const int MfmCellsPerSecond = 1_000_000;

    // The unit of a recorded track's times, 125 nanoseconds.
    private const int TicksPerSecond = 8_000_000;

    // The index pulse, one part in this many of a revolution.
    private const int IndexParts = 100;
    private const int Outward = 0x4;
    private const int DataLines = 0x4;
    private const int Strobe = 0x8;
    private const int Select = 0x8;

    // The longest without a transition before the drive gives noise, and how often it can: 8 and 2 microseconds.
    private const int QuietTicks = 64;
    private const int NoiseTicks = 16;

    // The format bytes of disks with a 2:1 interleave.
    private const byte SingleSidedFormat = 0x02;
    private const byte DoubleSidedFormat = 0x22;

    private readonly ClockRate _clock;
    private long _cellsPerSecond;
    private int _writeCell;
    private readonly SonyTracks _tracks = [];
    [NotState("The disk, which the state keeps itself")]
    private DiskCopyImage? _image;
    private int _sides;
    private byte[]? _bits;
    private int _bitCount;
    private int _bitTrack = -1;
    private int _bitSide;
    private bool _areBitsMfm;
    private int _bitTicks = RecordedDisk35.GcrCellTicks;
    private int _quiet;
    private uint _random = 0x6502D15C;
    private int _position;
    private long _fraction;
    private int _writeClocks;
    private bool _isWritten;
    private int _lines;
    private bool _isStrobed;
    private long _now;
    private long _stepped;
    private long _moved;
    private long _ready;
    private long _insertionTurnEnd;

    /// <summary>
    ///  Creates an empty drive.
    /// </summary>
    /// <param name="clock">The rate of the clock its times are in, the IWM's FCLK.</param>
    /// <param name="kind">Which of Sony's drives it is.</param>
    public SonyDrive(ClockRate clock, SonyDriveKind kind = SonyDriveKind.DoubleSided)
    {
        _clock = clock;
        Kind = kind;
        SetCells();
    }

    /// <summary>
    ///  Gets which of Sony's drives it is.
    /// </summary>
    public SonyDriveKind Kind { get; }

    /// <summary>
    ///  Gets whether this is a SuperDrive, which also reads and writes MFM.
    /// </summary>
    public bool IsSuperDrive => Kind == SonyDriveKind.SuperDrive;

    /// <summary>
    ///  Gets whether a SuperDrive is in MFM mode.
    /// </summary>
    public bool IsMfm { get; private set; }

    /// <summary>
    ///  Gets whether it is the single-sided 400K drive.
    /// </summary>
    public bool IsSingleSided => Kind == SonyDriveKind.SingleSided;

    /// <summary>
    ///  Gets or sets the speed the computer has the 400K drive turn at, in revolutions a minute. The 800K drive sets its
    ///  own.
    /// </summary>
    public double Speed
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfNegativeOrZero(value);
            if (value == field) { return; }
            field = value;
            SetCells();
        }
    } = ZoneSpeeds[0];

    /// <summary>
    ///  Gets the disk in the drive, if any: a <see cref="Disk35Disk"/>, a <see cref="DiskCopyImage"/> or a
    ///  <see cref="RecordedDisk35"/>. Before reading it, turn the drive to the present with <see cref="Iwm.Run"/> and
    ///  call <see cref="Store"/>.
    /// </summary>
    [NotState("The disk, which the state keeps itself")]
    public IMedium? Medium { get; private set; }

    /// <summary>
    ///  Gets the disk in the drive if it is a <see cref="Disk35Disk"/>.
    /// </summary>
    public Disk35Disk? Disk => Medium as Disk35Disk;

    private RecordedDisk35? Recorded => Medium as RecordedDisk35;

    private bool IsHighDensity => Medium is Disk35Disk { IsHighDensity: true } or RecordedDisk35 { IsMfm: true };

    /// <summary>
    ///  Gets the head's track, 0-79.
    /// </summary>
    public int Track { get; private set; }

    /// <summary>
    ///  Gets whether the motor is on.
    /// </summary>
    public bool IsMotorOn { get; private set; }

    /// <summary>
    ///  Gets whether the controller selects the drive.
    /// </summary>
    public bool IsEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the controller is writing.
    /// </summary>
    public bool IsWriting { get; private set; }

    /// <summary>
    ///  Gets whether the track has been written since <see cref="Store"/> last put its sectors in the disk.
    /// </summary>
    public bool IsTrackWritten => _isWritten;

    /// <summary>
    ///  Gets whether a step moves the head outward, to track 0.
    /// </summary>
    public bool StepsOutward { get; private set; }

    /// <summary>
    ///  Gets whether the disk was put in or taken out since the controller last cleared this.
    /// </summary>
    public bool IsSwitched { get; private set; }

    /// <summary>
    ///  Gets the disk that the controller last ejected, until the next is inserted or <see cref="Eject"/> is called.
    /// </summary>
    [NotState("The host's once it is out")]
    public IMedium? Ejected { get; private set; }

    /// <summary>
    ///  Gets the side the head reads and writes, 0 or 1, which SEL chooses.
    /// </summary>
    public int Side => (_lines & Select) != 0 ? 1 : 0;

    /// <summary>
    ///  Gets the line that CA0-CA2 and SEL choose, 1 while the drive is not enabled.
    /// </summary>
    public bool Sense => !IsEnabled || Line;

    private bool Line => _lines switch
    {
        0x0 => StepsOutward,
        0x1 => _now >= _stepped,
        0x2 => !IsMotorOn,
        0x3 => IsSwitched || IsSingleSided,
        DataLines or (DataLines | Select) => IsIndex,
        0x5 => IsSuperDrive,
        0x6 => !IsSingleSided,
        0x7 => false,
        0x8 => Medium is null,
        0x9 => Medium is { IsWriteProtected: false },
        0xA => Track != 0,
        0xB when IsMfm => IsIndex,
        0xB => IsTurning && (_position * 120L / CellsAround & 1) != 0,
        0xD => IsMfm,
        0xE => !IsReady || IsSingleSided,
        0xF => !IsSingleSided && !(IsSuperDrive && IsHighDensity),
        _ => false
    };

    // The motor turns a disk by itself for up to 2 seconds as it goes in (699-0452-A, 3.6), but not when it goes in
    // while the drive is not enabled (3.8's note, on a disk put back by hand).
    private bool IsTurning => Medium is not null && (IsMotorOn || _now < _insertionTurnEnd);

    private bool IsIndex => IsMfm && IsTurning && _position < CellsAround / IndexParts;

    // The cells in the revolution that the position is in, which a recorded track has its own number of.
    private int CellsAround => Recorded is not null && _bitCount != 0 ? _bitCount : BitsOn(Track);

    private bool IsReady => IsTurning && _now >= _ready;

    /// <summary>
    ///  Puts a disk in, in place of any there.
    /// </summary>
    /// <param name="disk">A 400K or 800K disk, or for a SuperDrive any.</param>
    /// <exception cref="ArgumentException">The disk is an MFM one, and this is not a SuperDrive.</exception>
    public void Insert(Disk35Disk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.IsMfm && !IsSuperDrive)
        {
            throw new ArgumentException("Only a SuperDrive reads MFM disks.", nameof(disk));
        }

        // The disk in the drive, which may be this one, comes out first, with what was written on it in its blocks.
        Eject();
        byte format = disk.Sides == 1 ? SingleSidedFormat : DoubleSidedFormat;
        Insert(disk, disk.IsMfm ? null : DiskCopyImage.Create("", disk.ToImage(), [], format), disk.Sides);
    }

    /// <summary>
    ///  Puts a disk with its sectors' tags in, in place of any there.
    /// </summary>
    /// <param name="disk">The disk.</param>
    public void Insert(DiskCopyImage disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        Insert(disk, disk, disk.Sides);
    }

    /// <summary>
    ///  Puts a disk of recorded tracks in, in place of any there.
    /// </summary>
    /// <param name="disk">A 400K or 800K disk, or for a SuperDrive a 1440K one too.</param>
    /// <exception cref="ArgumentException">The disk is an MFM one, and this is not a SuperDrive.</exception>
    public void Insert(RecordedDisk35 disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.IsMfm && !IsSuperDrive)
        {
            throw new ArgumentException("Only a SuperDrive reads MFM disks.", nameof(disk));
        }

        Insert(disk, image: null, disk.Sides);
    }

    private void Insert(IMedium medium, DiskCopyImage? image, int sides)
    {
        Eject();
        Medium = medium;
        _image = image;
        _sides = IsSingleSided ? 1 : sides;
        IsSwitched = true;
        if (IsEnabled && !IsSingleSided) { _insertionTurnEnd = _now + Clocks(milliseconds: 2000); }
        SetReadyIn(milliseconds: 600);
    }

    /// <summary>
    ///  Takes the disk out, with its changes in it unsaved. The motor stops. That is inferred: a controller turns
    ///  it off before it ejects a disk (699-0452-A, 3.4.7), and Apple's 3.5 controller sets the drive's mode for a new
    ///  disk only when it turns the motor on.
    /// </summary>
    /// <returns>The disk, or null for an empty drive.</returns>
    public IMedium? Eject()
    {
        Ejected = null;
        return Release();
    }

    private IMedium? Release()
    {
        EndWrite();
        IMedium? disk = Medium;
        if (disk is null) { return null; }
        Medium = null;
        _image = null;
        _bits = null;
        _bitTrack = -1;
        _tracks.Clear();
        IsMotorOn = false;
        IsSwitched = true;
        return disk;
    }

    /// <summary>
    ///  Sets the drive's inputs.
    /// </summary>
    /// <param name="phases">CA0-CA2 and LSTRB, the IWM's phases.</param>
    /// <param name="select">SEL.</param>
    /// <param name="enabled">Whether the drive is enabled.</param>
    public void SetLines(int phases, bool select, bool enabled)
    {
        bool strobed = enabled && (phases & Strobe) != 0 && !_isStrobed;
        _isStrobed = (phases & Strobe) != 0;
        if (enabled != IsEnabled || Side != (select ? 1 : 0)) { EndWrite(); }
        _lines = (phases & 7) | (select ? Select : 0);
        IsEnabled = enabled;
        if (!enabled)
        {
            IsMotorOn = false;
            StepsOutward = false;
        }

        if (strobed) { Command(); }
    }

    private void Command()
    {
        switch (_lines)
        {
            case 0x0:
            case Outward: StepsOutward = _lines == Outward;
                break;
            case 0x1: Step();
                break;
            case 0x2 when IsSingleSided && Medium is null: break;
            case 0x2:
                if (!IsMotorOn) { SetReadyIn(milliseconds: 600); }
                IsMotorOn = true;
                break;
            case 0x6:
                EndWrite();
                IsMotorOn = false;
                break;
            case 0x7: Ejected = Release() ?? Ejected;
                break;
            case 0x9 when IsSuperDrive: SetMode(isMfm: true);
                break;
            case 0xC: IsSwitched = false;
                break;
            case 0xD when IsSuperDrive: SetMode(isMfm: false);
                break;
        }
    }

    private void SetMode(bool isMfm)
    {
        if (isMfm == IsMfm) { return; }
        EndWrite();
        IsMfm = isMfm;
        SetCells();
        SetReadyIn(milliseconds: 152);
    }

    // The length of a cell written, and how many pass the head in a second.
    private void SetCells()
    {
        int cells = IsMfm ? MfmCellsPerSecond : GcrCells;
        _writeCell = (int)Math.Round(_clock.Hertz / cells);
        _cellsPerSecond = IsSingleSided ? (long)Math.Round(cells * Speed / ZoneSpeeds[Zone(Track)]) : cells;
    }

    private void Step()
    {
        EndWrite();
        int track = Math.Clamp(Track + (StepsOutward ? -1 : 1), 0, DiskCopyImage.Tracks - 1);
        bool isSpeedChanged = !IsMfm && Zone(track) != Zone(Track);
        Track = track;
        if (isSpeedChanged) { SetCells(); }
        if (IsSingleSided)
        {
            _stepped = _now + Clocks(milliseconds: 12);
            SetReadyIn(isSpeedChanged ? 152 : 36);
            return;
        }

        // The drive has counted the step in 72 microseconds, and its head follows, 6 ms a track and 30 to settle.
        _stepped = _now + (Clocks(milliseconds: 72) / 1000);
        _moved = Math.Max(_moved, _now) + Clocks(milliseconds: 6);
        _ready = Math.Max(_ready, _moved + Clocks(isSpeedChanged ? 146 : 30));
    }

    private void SetReadyIn(int milliseconds) => _ready = Math.Max(_ready, _now + Clocks(milliseconds));

    // The track under the head is the one among the tracks again, so what is written goes in both, and the cells' times
    // are worked out again.
    private void StateRead()
    {
        SetCells();
        if (_bits is not null
            && _tracks.TryGetValue((_bitTrack << 1) | _bitSide, out SonyTrack track)
            && track.IsMfm == _areBitsMfm)
        {
            _bits = track.Bits;
        }
    }

    private long Clocks(int milliseconds) => (long)(_clock.Hertz * milliseconds / 1000);

    /// <summary>
    ///  Turns the disk under the head, up to the next flux transition that the drive gives.
    /// </summary>
    /// <param name="clocks">The most clocks to turn for.</param>
    /// <param name="pulse">Whether it stopped at a transition.</param>
    /// <returns>The clocks it turned for.</returns>
    public int Read(int clocks, out bool pulse)
    {
        EndWrite();
        pulse = false;
        if (!IsTurning)
        {
            Wait((ulong)clocks);
            return clocks;
        }

        byte[] bits = LoadTrack();
        bool isData = (_lines & 7) == DataLines && (Side == 0 || !IsSingleSided);
        bool isNoisy = Recorded is not null;
        long step = CellsPerSecond * (long)_clock.Denominator;
        long cell = (long)_clock.Numerator;
        int turned = 0;
        while (turned < clocks && !pulse)
        {
            int wanted = (int)Math.Min((cell - _fraction + step - 1) / step, clocks - turned);
            turned += wanted;
            _fraction += wanted * step;
            if (_fraction < cell) { break; }
            _fraction -= cell;
            pulse = (bits[_position >> 3] & (0x80 >> (_position & 7))) != 0;
            if (isNoisy)
            {
                _quiet = pulse ? 0 : _quiet + _bitTicks;
                pulse |= _quiet >= QuietTicks && IsNoise();
            }

            pulse &= isData;
            Advance();
        }

        _now += turned;
        return turned;
    }

    private bool IsNoise()
    {
        _quiet -= NoiseTicks;
        _random ^= _random << 13;
        _random ^= _random >> 17;
        _random ^= _random << 5;
        return _random % 10 < 3;
    }

    /// <summary>
    ///  Lets time pass with nothing read or written, whether the drive is enabled or not. The head ends its step, and the
    ///  disk turns if the motor is on, or if it has just gone in.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    public void Wait(ulong clocks)
    {
        EndWrite();
        _now += (long)clocks;
        if (!IsTurning) { return; }
        LoadTrack();
        long turned = _fraction + ((long)clocks * CellsPerSecond * (long)_clock.Denominator);
        long cell = (long)_clock.Numerator;
        _fraction = turned % cell;
        _position = (int)((_position + (turned / cell)) % _bitCount);
    }

    /// <summary>
    ///  Turns the disk under the head while the controller writes. A transition goes in the cell nearest to it, counted
    ///  from the last one, and each cell between them is a 0.
    /// </summary>
    /// <param name="clocks">The clocks to turn for.</param>
    /// <param name="transition">Whether the write line changes at their end.</param>
    public void Write(int clocks, bool transition)
    {
        _now += clocks;
        IsWriting = true;
        _hasWritten = true;
        if (!IsTurning) { return; }
        byte[] bits = LoadTrack();
        if (!_isWritten && IsWritable && Recorded is { } disk) { bits = PrepareToWrite(disk, bits); }
        _writeClocks += clocks;
        while (_writeClocks >= _writeCell * 3 / 2)
        {
            Record(bits, flux: false);
            _writeClocks -= _writeCell;
        }

        if (!transition) { return; }
        Record(bits, flux: true);
        _writeClocks = 0;
    }

    private void Record(byte[] bits, bool flux)
    {
        if (IsWritable)
        {
            byte mask = (byte)(0x80 >> (_position & 7));
            bits[_position >> 3] = (byte)(flux ? bits[_position >> 3] | mask : bits[_position >> 3] & ~mask);
            if (!_isWritten) { _tracks[(_bitTrack << 1) | _bitSide] = new(bits, _bitCount, _areBitsMfm, _bitTicks); }
            _isWritten = true;
            if (Recorded is { } disk && disk.IsMfm == _areBitsMfm)
            {
                disk.WriteBit(_bitTrack, _bitSide, _position, flux);
            }
        }

        Advance();
    }

    private bool IsWritable => Medium is { IsWriteProtected: false } && _bitSide < _sides;

    // Has the disk keep the track under the head as bits that it can write over: one that has only been written in the
    // other mode as it reads now, one with nothing on it as a revolution of nothing, and one of times as bits.
    private byte[] PrepareToWrite(RecordedDisk35 disk, byte[] bits)
    {
        if (disk.IsMfm != _areBitsMfm) { return bits; }
        int key = (_bitTrack << 1) | _bitSide;
        if (_tracks[key].IsMfm != _areBitsMfm)
        {
            disk.SetTrack(_bitTrack, _bitSide, bits, _bitCount);
            return bits;
        }

        RecordedTrack35? before = disk.Track(_bitTrack, _bitSide);
        disk.PrepareToWrite(_bitTrack, _bitSide, _bitCount);
        if (ReferenceEquals(before, disk.Track(_bitTrack, _bitSide))) { return bits; }
        _tracks.Remove(key);
        _bits = null;
        return LoadTrack();
    }

    private void Advance() => _position = _position + 1 == _bitCount ? 0 : _position + 1;

    // The bits of the track under the head, at the angle the disk has turned to.
    private byte[] LoadTrack()
    {
        int side = Side;
        if (_bits is { } loaded && _bitTrack == Track && _bitSide == side && _areBitsMfm == IsMfm) { return loaded; }
        int key = (Track << 1) | side;
        if (!_tracks.TryGetValue(key, out SonyTrack track)) { _tracks[key] = track = BuildTrack(side); }
        if (track.IsMfm != IsMfm)
        {
            int cells = BitsOn(Track);
            track = new(Resample(track.Bits, track.Count, cells), cells, IsMfm, NominalTicks(IsMfm));
        }

        _position = _bitCount == 0 ? 0 : (int)((long)_position * track.Count / _bitCount);
        _bitCount = track.Count;
        _bitTicks = track.CellTicks;
        _bitTrack = Track;
        _bitSide = side;
        _areBitsMfm = IsMfm;
        return _bits = track.Bits;
    }

    private static int NominalTicks(bool isMfm) => isMfm ? RecordedDisk35.MfmCellTicks : RecordedDisk35.GcrCellTicks;

    // How many of the loaded track's cells pass the head in a second.
    private long CellsPerSecond
    {
        get
        {
            if (_bitTicks == NominalTicks(_areBitsMfm)) { return _cellsPerSecond; }

            // Cells of a time of their own pass in it at the zone's speed, and faster or slower as the disk turns so.
            return _cellsPerSecond * TicksPerSecond / _bitTicks / (_areBitsMfm ? MfmCellsPerSecond : GcrCells);
        }
    }

    // The transitions of a track recorded at another speed, each in the cell that passes the head as it does.
    private static byte[] Resample(byte[] bits, int count, int newCount)
    {
        byte[] resampled = new byte[(newCount + 7) / 8];
        for (int i = 0; i < count; i++)
        {
            if ((bits[i >> 3] & (0x80 >> (i & 7))) == 0) { continue; }
            int cell = (int)((long)i * newCount / count);
            resampled[cell >> 3] |= (byte)(0x80 >> (cell & 7));
        }

        return resampled;
    }

    // A track of the disk's own kind of sectors, or an empty one on the side a disk lacks.
    private SonyTrack BuildTrack(int side)
    {
        if (Recorded is { } recorded)
        {
            int nominal = BitsOn(Track, recorded.IsMfm);
            return side < recorded.Sides && recorded.Track(Track, side) is { } track
                ? new(track.Cells.Bits.ToArray(), track.Cells.BitCount, recorded.IsMfm, track.IsFlux ? 1 : recorded.CellTicks)
                : new(new byte[(nominal + 7) / 8], nominal, recorded.IsMfm, NominalTicks(recorded.IsMfm));
        }

        if (Disk is { IsMfm: true } disk)
        {
            return new(Mfm35Track.Build(disk, Track, side), BitsOn(Track, isMfm: true), IsMfm: true, NominalTicks(isMfm: true));
        }

        int count = BitsOn(Track, isMfm: false);
        byte[] bits = _image is { } image && side < image.Sides
            ? SonyGcrTrack.Build(image, Track, side, count, spread: true)
            : new byte[(count + 7) / 8];

        return new(bits, count, IsMfm: false, NominalTicks(isMfm: false));
    }

    private void EndWrite()
    {
        _writeClocks = 0;
        IsWriting = false;
        Store();
    }

    /// <summary>
    ///  Puts the sectors of a track being written in the disk's blocks, so far as they are whole. A write goes on from
    ///  there, and does this itself when it ends.
    /// </summary>
    public void Store()
    {
        if (!_isWritten) { return; }
        _isWritten = false;
        if (Medium is not { IsWriteProtected: false } || _bits is not { } bits) { return; }
        if (_areBitsMfm && Disk is { IsMfm: true } mfm)
        {
            Mfm35Track.ReadSectors(bits, _bitCount, mfm, _bitTrack, _bitSide);
        }

        if (_areBitsMfm || _image is not { } image) { return; }
        SonyGcrTrack.ReadSectors(bits, _bitCount, image, _bitTrack, _bitSide);
        if (Disk is not { } disk) { return; }
        uint block = 0;
        while (disk.Locate(block) != (_bitTrack, _bitSide, 0)) { block++; }
        Span<byte> old = stackalloc byte[DiskCopyImage.SectorSize];
        for (int sector = 0; sector < DiskCopyImage.SectorsOnTrack(_bitTrack); sector++, block++)
        {
            ReadOnlySpan<byte> data = image.SectorData(_bitTrack, _bitSide, sector);
            disk.ReadBlock(block, old);
            if (!data.SequenceEqual(old)) { disk.WriteBlock(block, data); }
        }
    }

    private int GcrCells => IsSingleSided ? SingleSidedCellsPerSecond : GcrCellsPerSecond;

    private static int Zone(int track) => track / 16;

    private static ReadOnlySpan<int> ZoneSpeeds => [394, 429, 472, 525, 590];

    private int BitsOn(int track) => BitsOn(track, IsMfm);

    private int BitsOn(int track, bool isMfm) => !isMfm
        ? GcrCells * 60 / ZoneSpeeds[Zone(track)]
        : Mfm35Track.BitsOn(IsHighDensity ? Disk35Format.Mfm1440 : Disk35Format.Mfm720);
}
