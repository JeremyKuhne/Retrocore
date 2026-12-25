// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The MITS 88-DCDD floppy controller: three ports that select a Pertec FD-400 8-inch drive, step and load its
///  head, and pass the bytes of the hard sector under it as the disk turns.
/// </summary>
/// <remarks>
///  <para>
///   Port $08 selects a drive when written (bit 7 deselects) and reads the drive status, whose bits are low when true:
///   0 ENWD (enter new write data), 1 head movement allowed, 2 head loaded and settled, 5 the 8080's INTE, 6 track 0, 7
///   NRDA (new read data available); bits 3 and 4 read 0 while a drive is selected. Port $09 commands the drive when
///   written (bit 0 step in, 1 step out, 2 load the head, 3 unload it, 4 and 5 enable and disable interrupts, 6 lower
///   the head current, 7 start a write) and reads the sector position: bits 1-5 the sector under the head, bit 0 low
///   for Sector True, bits 6 and 7 set, or $FF until the head is settled and the index verified. Port $0A reads a
///   sector's bytes and takes those to write. With no drive selected the status and position read $FF.
///  </para>
///  <para>
///   The disk turns all the time, a sector every <see cref="AltairDiskTiming.SectorCycles"/>, so the controller works
///   out where the disk is from the cycle count. A sector's 137 bytes come one each
///   <see cref="AltairDiskTiming.ByteCycles"/>, each holding the data port until the next replaces it, which MITS's
///   two-bytes-a-pass read loops rely on; NRDA is asserted as each arrives and cleared by reading the port or by the
///   next sector's start. An image holds a sector's 137 bytes alone; the zeros MITS's software leaves the controller
///   writing after them follow until the sector ends.
///  </para>
///  <para>
///   A write runs from its write enable to the next sector's start. It writes zeros until the 8080 sends a byte, and
///   from then takes the data port's value each byte time, whether or not the 8080 has sent a new one. ENWD asks for a
///   byte each byte time once the write clear time has passed. The drive's trim erase goes on for
///   <see cref="AltairDiskTiming.TrimEraseCycles"/> more, holding off head movement and keeping the head loaded.
///  </para>
///  <para>
///   The sector position shows while the head is loaded and settled, but after a drive is selected only from the first
///   sector 0 to begin so: the board's index verification flip-flop, which deselecting clears, holds it off until the
///   index hole has set the sector counter. With its interrupts enabled the controller requests one at every sector's
///   start, which the 8080's next interrupt acknowledge clears. Its request is taken as jumpered to the bus's INT line;
///   the board's other choice is the vectored interrupt line VI7. The bus's power-on clear alone resets the
///   controller, so RESET and CLR leave it as it is.
///  </para>
///  <para>
///   Selecting another drive without deselecting first only disables the controller. The new address makes the old
///   drive let go of the bus's drive power line, and that clears the board's enable flip-flop, which the select has
///   no time left to set again. MITS's software deselects first.
///  </para>
///  <para>
///   All this is from the schematics of the controller's boards 1 and 2 in MITS's <i>Altair Floppy Disk
///   Documentation</i> and the I/O information there (pp. 133-136). Writes to a write-protected disk are lost, as the
///   drive's write gate would refuse them.
///  </para>
/// </remarks>
public sealed class AltairDiskController
{
    /// <summary>
    ///  The controller's first port: drive select and status.
    /// </summary>
    public const byte Port = 0x08;

    /// <summary>
    ///  The drives the controller can address.
    /// </summary>
    public const int MaximumDrives = 16;

    private const byte EnterNewWriteData = 0x01;
    private const byte MoveHead = 0x02;
    private const byte HeadStatus = 0x04;
    private const byte InterruptsEnabled = 0x20;
    private const byte TrackZero = 0x40;
    private const byte NewReadData = 0x80;

    // Cycles after a step: the end of the window for another, and of the settling after it.
    private const int StepWindowEnd = AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles;
    private const int StepSettled = StepWindowEnd + AltairDiskTiming.SettleStepCycles;

    private readonly AltairDiskDrive[] _drives;
    private readonly Func<bool> _interruptEnable;
    private readonly byte[] _sector = new byte[AltairDisk.SectorBytes];
    private readonly byte[] _written = new byte[AltairDisk.SectorBytes];
    private ulong _cycle;
    private ulong _busyUntil;
    private AltairDiskDrive? _selected;

    // The next cycle with something for Tick to do: a sector's start or the end of a trim erase.
    private ulong _nextSector = AltairDiskTiming.SectorCycles;
    private ulong _nextEvent = AltairDiskTiming.SectorCycles;

    // The sector whose bytes _sector holds, the track it was read from, and how many cycles after the first byte's time
    // its bytes come, as the controller assembles them from its first one bit, or -1 for a sector with none, which never
    // gives a byte.
    private long _readSector = -1;
    private int _readTrack = -1;
    private int _readDelay;

    // When the head last began reading the track it is on: loaded, stepped, or done writing.
    private ulong _readSince;

    // The byte the data register had when last held: at the sector's start, and when the head stops reading or moves.
    // When it was assembled, or long.MinValue for one that can't assert NRDA; and when the last byte the 8080 read was.
    private byte _held;
    private long _heldArrival = long.MinValue;
    private long _taken = long.MinValue;

    // The head load flip-flop, which the status shows once the head has settled, and whether the drive's head is down,
    // as it also is through a write and its trim erase.
    private bool _headLoad;
    private ulong _settledAt;

    // The last step, and until when an earlier step's settling still holds off head movement.
    private bool _stepped;
    private ulong _stepAt;
    private ulong _settlingUntil;

    // Whether sector 0 has begun with the head settled since the drive was selected.
    private bool _indexVerified;

    // A write: when it began, when the write circuit next takes the port's byte and next asks for one, whether the 8080
    // has sent one yet, and whether ENWD is asserted. _written holds its bytes from _writeOrigin, where the first is
    // under the head.
    private ulong _writeAt;
    private ulong _nextLoad;
    private ulong _nextRequest;
    private ulong? _writeOrigin;
    private byte _writeData;
    private bool _writeSent;
    private bool _writeReady;

    // The drive's trim erase after a write, and when it ends.
    private bool _trimErase;
    private ulong _trimEndsAt;

    /// <summary>
    ///  Builds the controller with its drives.
    /// </summary>
    /// <param name="drives">The drives, numbered from 0; at most <see cref="MaximumDrives"/>.</param>
    /// <param name="interruptEnable">Reads the 8080's INTE, which the status register shows.</param>
    internal AltairDiskController(int drives, Func<bool> interruptEnable)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(drives);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives, MaximumDrives);
        _interruptEnable = interruptEnable;
        _drives = new AltairDiskDrive[drives];
        for (int index = 0; index < drives; index++) { _drives[index] = new(this, index); }
    }

    /// <summary>
    ///  Gets the drives.
    /// </summary>
    public IReadOnlyList<AltairDiskDrive> Drives => _drives;

    /// <summary>
    ///  Gets the selected drive, or null.
    /// </summary>
    public AltairDiskDrive? Selected => _selected;

    /// <summary>
    ///  Gets whether the controller's sector interrupts are enabled. Letting go of the selected drive, by any
    ///  select but its own, disables them.
    /// </summary>
    public bool InterruptEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the controller requests an interrupt, for a sector that has started.
    /// </summary>
    public bool Interrupt { get; private set; }

    /// <summary>
    ///  Gets whether the selected drive is writing a sector.
    /// </summary>
    public bool Writing { get; private set; }

    /// <summary>
    ///  Gets whether the selected drive's head is on the disk: loaded, or kept there by a write or its trim erase.
    /// </summary>
    internal bool HeadDown { get; private set; }

    /// <summary>
    ///  Gets whether the selected disk is doing I/O or was accessed during the last revolution.
    /// </summary>
    public bool IsBusy => _selected?.Media is not null && (_cycle < _busyUntil || Writing);

    /// <summary>
    ///  Gets the sector under the heads, 0-31.
    /// </summary>
    public int Sector => (int)(_cycle / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);

    /// <summary>
    ///  Gets whether a port is the controller's.
    /// </summary>
    /// <param name="port">The port's low byte.</param>
    /// <returns>True for ports $08-$0A.</returns>
    public static bool Answers(byte port) => port is >= Port and <= Port + 2;

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port, $08-$0A.</param>
    /// <returns>The value.</returns>
    public byte Read(byte port)
    {
        MarkDiskAccess();
        switch (port - Port)
        {
            case 0:
                return Status();
            case 1:
                return SectorPosition();
            default:
                byte value = Data(out long arrival);
                _taken = Math.Max(_taken, arrival);
                return value;
        }
    }

    /// <summary>
    ///  Reads a port as a read would, without taking a byte: NRDA stays as it was, and the data register too.
    /// </summary>
    /// <param name="port">The port, $08-$0A.</param>
    /// <returns>The value a read would return.</returns>
    public byte Peek(byte port) => (port - Port) switch
    {
        0 => Status(),
        1 => SectorPosition(),
        _ => Data(out _)
    };

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port, $08-$0A.</param>
    /// <param name="value">The value.</param>
    public void Write(byte port, byte value)
    {
        switch (port - Port)
        {
            case 0:
                Select(value);
                break;
            case 1:
                Command(value);
                break;
            default:
                AdvanceWrite();
                _writeData = value;
                _writeSent = Writing;
                _writeReady = false;
                break;
        }

        MarkDiskAccess();
    }

    private void MarkDiskAccess() => _busyUntil = _cycle + (ulong)(AltairDiskTiming.SectorCycles * AltairDisk.SectorsPerTrack);

    /// <summary>
    ///  Advances one CPU cycle: the disk turns.
    /// </summary>
    internal void Tick()
    {
        if (++_cycle >= _nextEvent) { Advance(); }
    }

    /// <summary>
    ///  The 8080 acknowledges an interrupt, whichever board's, which clears the controller's request.
    /// </summary>
    internal void AcknowledgeInterrupt() => Interrupt = false;

    /// <summary>
    ///  Takes a disk out of a drive the controller is using: the drive is no longer ready, so the controller lets go
    ///  of it. A write in progress keeps the bytes it has written over the start of its sector.
    /// </summary>
    /// <param name="drive">The drive.</param>
    internal void Removed(AltairDiskDrive drive)
    {
        if (_selected == drive) { Deselect(); }
    }

    private long CurrentSector => (long)(_cycle / AltairDiskTiming.SectorCycles);

    private int CurrentOffset => (int)(_cycle % AltairDiskTiming.SectorCycles);

    // What the disk's turning brings: a trim erase's end, and a sector's start.
    private void Advance()
    {
        if (_trimErase && _cycle >= _trimEndsAt)
        {
            // A write begun meanwhile carries the trim erase on, to its own end.
            _trimErase = Writing;
            _trimEndsAt = ulong.MaxValue;
            UpdateHead();
        }

        if (_cycle >= _nextSector)
        {
            if (_selected is not null) { StartSector(); }
            _nextSector += AltairDiskTiming.SectorCycles;
        }

        _nextEvent = _trimErase ? Math.Min(_nextSector, _trimEndsAt) : _nextSector;
    }

    // A sector's pulse from the selected drive ends a write, clears NRDA, requests an interrupt when they are enabled,
    // and at sector 0, with the head settled, verifies the index. The board also needs the pulses of sector 31 and the
    // index since the drive was selected, which a head takes long enough to load and settle always to have had.
    private void StartSector()
    {
        if (Writing) { FinishWrite(); }
        _held = Assembled(CurrentSector - 1, AltairDiskTiming.SectorCycles - 1, out _);
        _heldArrival = long.MinValue;
        Interrupt |= InterruptEnabled;
        _indexVerified |= Sector == 0 && Settled;
    }

    private bool Settled => _headLoad && _cycle >= _settledAt;

    private bool MayStep
    {
        get
        {
            if (Writing || _trimErase || _cycle < _settlingUntil) { return false; }
            if (!_stepped) { return true; }
            ulong since = _cycle - _stepAt;
            return since is >= AltairDiskTiming.StepCycles and < StepWindowEnd or >= StepSettled;
        }
    }

    private byte Status()
    {
        if (_selected is not { } drive) { return 0xFF; }
        AdvanceWrite();
        byte status = 0xFF & ~0x18;
        if (_writeReady) { status &= unchecked((byte)~EnterNewWriteData); }
        if (MayStep) { status &= unchecked((byte)~MoveHead); }
        if (Settled) { status &= unchecked((byte)~HeadStatus); }
        if (_interruptEnable()) { status &= unchecked((byte)~InterruptsEnabled); }
        if (drive.AtTrackZero(_cycle)) { status &= unchecked((byte)~TrackZero); }
        _ = Data(out long arrival);
        if (arrival > _taken) { status &= unchecked((byte)~NewReadData); }

        return status;
    }

    private byte SectorPosition()
    {
        if (!_indexVerified || !Settled) { return 0xFF; }
        int sectorTrue = CurrentOffset < AltairDiskTiming.SectorTrueCycles ? 0 : 1;
        return (byte)(0xC0 | (Sector << 1) | sectorTrue);
    }

    // The byte in the data register, and when it was assembled (arrival), or long.MinValue when it is no news. That
    // depends only on where the disk is and what the head did, not on what has looked at the port.
    private byte Data(out long arrival) => Assembled(CurrentSector, CurrentOffset, out arrival);

    // The register at an offset into a sector: the last byte assembled in the sector since the head began reading this
    // track (_readSince), or with none, the byte it held.
    private byte Assembled(long sector, int offset, out long arrival)
    {
        arrival = _heldArrival;
        if (Writing || !HeadDown || offset < AltairDiskTiming.FirstByteCycles) { return _held; }
        if (_selected is not { } drive || drive.Disk is not { } disk) { return _held; }

        Load(sector, drive, disk);
        int since = offset - AltairDiskTiming.FirstByteCycles - _readDelay;
        if (_readDelay < 0 || since < 0) { return _held; }
        int last = since / AltairDiskTiming.ByteCycles;
        long assembled = (sector * AltairDiskTiming.SectorCycles) + offset - (since % AltairDiskTiming.ByteCycles);
        if (assembled < (long)_readSince) { return _held; }
        arrival = assembled;

        // Zeros follow the sector's 137 bytes.
        return last < AltairDisk.SectorBytes ? _sector[last] : (byte)0;
    }

    // Holds the register's byte, and when it was assembled, before the head stops reading or moves: a byte waiting stays
    // waiting, with NRDA, until it is read or the next sector starts.
    private void Hold() => _held = Data(out _heldArrival);

    // Loads or unloads the drive's head, as the head load flip-flop, a write or its trim erase asks. A head loaded reads
    // from the next byte to be assembled.
    private void UpdateHead()
    {
        bool down = _selected is not null && (_headLoad || Writing || _trimErase);
        if (down == HeadDown) { return; }
        Hold();
        _readSince = _cycle;
        HeadDown = down;
    }

    // Reads this sector's bytes as the controller assembles them, once for each sector and track.
    private void Load(long sector, AltairDiskDrive drive, AltairDisk disk)
    {
        if (sector == _readSector && drive.Track == _readTrack) { return; }
        disk.ReadSector(drive.Track, (int)(sector % AltairDisk.SectorsPerTrack), _sector);
        int bit = Align(_sector);
        _readDelay = bit < 0 ? -1 : bit * AltairDiskTiming.BitCycles;
        _readSector = sector;
        _readTrack = drive.Track;
    }

    // The controller assembles bytes from the first one bit it sees, so a sector whose first byte lacks bit 7 reads
    // shifted from that bit, each byte coming that many bit times later; a blank sector, with no one bit, gives none.
    // Returns the bits skipped, or -1 for a sector with no one bit.
    private static int Align(Span<byte> sector)
    {
        int bit = 0;
        while (bit < sector.Length * 8 && (sector[bit / 8] & (0x80 >> (bit % 8))) == 0) { bit++; }
        if (bit == sector.Length * 8) { return -1; }
        if (bit == 0) { return 0; }
        Span<byte> aligned = stackalloc byte[AltairDisk.SectorBytes];
        for (int index = 0; index < aligned.Length; index++)
        {
            int value = 0;
            for (int shift = 0; shift < 8; shift++)
            {
                int source = bit + (index * 8) + shift;
                int set = source < sector.Length * 8 && (sector[source / 8] & (0x80 >> (source % 8))) != 0 ? 1 : 0;
                value = (value << 1) | set;
            }

            aligned[index] = (byte)value;
        }

        aligned.CopyTo(sector);
        return bit;
    }

    private void Select(byte value)
    {
        if ((value & 0x80) != 0)
        {
            Deselect();
            return;
        }

        int number = value & 0x0F;
        AltairDiskDrive? drive = number < _drives.Length ? _drives[number] : null;
        if (drive == _selected && drive is not null) { return; }
        bool selected = _selected is not null;
        Deselect();

        // A drive selected in another's place finds the controller disabled by the other's letting go.
        if (selected || drive?.Disk is null) { return; }
        _selected = drive;
    }

    private void Deselect()
    {
        if (Writing) { FinishWrite(); }
        _headLoad = false;
        _trimErase = false;
        _indexVerified = false;
        InterruptEnabled = false;
        Interrupt = false;
        Hold();
        _selected = null;
        UpdateHead();
        _readSector = -1;
    }

    private void Command(byte value)
    {
        if (_selected is not { } drive) { return; }
        if ((value & 0x03) != 0)
        {
            // The head reads the new track from its next byte. A step that cannot move it, out at track 0 or in at track
            // 76, leaves what it reads alone, though the step and settle times still start.
            byte held = Data(out long arrival);
            if (drive.Step(_cycle, inward: (value & 0x02) == 0))
            {
                _held = held;
                _heldArrival = arrival;
                _readSince = _cycle;
            }

            StartStep();
        }

        if ((value & 0x04) != 0)
        {
            _headLoad = true;
            StartSettling();
        }
        else if ((value & 0x08) != 0)
        {
            // The status shows the head unloaded at once, though a write and its trim erase keep it down until they end.
            _headLoad = false;
        }

        if ((value & 0x80) != 0 && !Writing) { StartWrite(); }
        UpdateHead();
        if ((value & 0x20) != 0)
        {
            InterruptEnabled = false;
            Interrupt = false;
        }
        else if ((value & 0x10) != 0)
        {
            InterruptEnabled = true;
        }
    }

    // Whether the last step's first hold-off is running.
    private bool Stepping => _stepped && _cycle - _stepAt < AltairDiskTiming.StepCycles;

    private void StartStep()
    {
        StartSettling();
        if (_stepped && _cycle - _stepAt >= StepWindowEnd) { _settlingUntil = _stepAt + StepSettled; }
        _stepped = true;
        _stepAt = _cycle;
    }

    // A step or a head load starts the settle time, but one during a step's first hold-off does not start it again, as
    // the same line triggers it.
    private void StartSettling()
    {
        if (!Stepping) { _settledAt = _cycle + AltairDiskTiming.HeadLoadCycles; }
    }

    private void StartWrite()
    {
        Hold();
        Writing = true;
        _writeAt = _cycle;
        _nextLoad = _cycle + AltairDiskTiming.FirstWriteLoadCycles;
        _nextRequest = _nextLoad + AltairDiskTiming.WriteRequestCycles;
        _writeOrigin = null;
        _writeSent = false;
        _writeReady = false;
        Array.Clear(_written);
    }

    // Does what the write circuit has done by now: each byte time it takes the port's byte, once the 8080 has sent one,
    // and a bit time later asks for the next, once the write clear time has passed.
    private void AdvanceWrite()
    {
        if (!Writing) { return; }
        ulong sector = _nextSector - AltairDiskTiming.SectorCycles;
        while (true)
        {
            if (_nextLoad <= _cycle && _nextLoad < _nextSector && _nextLoad < _nextRequest)
            {
                if (_writeSent) { TakeByte(sector); }
                _nextLoad += AltairDiskTiming.ByteCycles;
            }
            else if (_nextRequest <= _cycle && _nextRequest < _nextSector && _nextRequest < _nextLoad)
            {
                _writeReady |= _nextRequest - sector >= AltairDiskTiming.WriteClearCycles;
                _nextRequest += AltairDiskTiming.ByteCycles;
            }
            else
            {
                break;
            }
        }
    }

    // A write from before the sector's data makes its first byte the sector's first, wherever it falls, as a read finds
    // it by its first one bit. A write enabled in the middle of the data puts its bytes where they fall in it.
    private void TakeByte(ulong sector)
    {
        ulong data = sector + AltairDiskTiming.DataCycles;
        _writeOrigin ??= _writeAt < data ? _nextLoad : data;
        long index = ((long)(_nextLoad - _writeOrigin.Value) + (AltairDiskTiming.ByteCycles / 2)) / AltairDiskTiming.ByteCycles;
        if (index < AltairDisk.SectorBytes) { _written[index] = _writeData; }
    }

    // Ends a write, at its sector's end or cut short, and puts what it wrote in the disk's sector, whose bytes that
    // passed the head before the write began, or after it was cut short, stay.
    private void FinishWrite()
    {
        AdvanceWrite();
        Writing = false;
        _writeReady = false;
        _readSince = _cycle;
        _readSector = -1;
        if (_trimErase || _cycle - _writeAt >= AltairDiskTiming.TrimEraseStartCycles)
        {
            _trimErase = true;
            _trimEndsAt = _cycle + AltairDiskTiming.TrimEraseCycles;
        }

        UpdateHead();
        if (_selected is not { } drive || drive.Disk is not { } disk || disk.IsWriteProtected) { return; }
        long absolute = (long)(_writeAt / AltairDiskTiming.SectorCycles);
        int sector = (int)(absolute % AltairDisk.SectorsPerTrack);
        Span<byte> bytes = stackalloc byte[AltairDisk.SectorBytes];
        disk.ReadSector(drive.Track, sector, bytes);
        ulong passes = ((ulong)absolute * AltairDiskTiming.SectorCycles) + AltairDiskTiming.DataCycles;
        for (int index = 0; index < bytes.Length; index++, passes += AltairDiskTiming.ByteCycles)
        {
            if (passes + AltairDiskTiming.ByteCycles > _writeAt && passes < _cycle) { bytes[index] = _written[index]; }
        }

        disk.WriteSector(drive.Track, sector, bytes);
    }
}
