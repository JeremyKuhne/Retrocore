// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  What MITS's two floppy controllers, the 88-DCDD (<see cref="AltairDiskController"/>) and the 88-MDS
///  (<see cref="AltairMinidiskController"/>), have in common: three ports at $08 that select a drive, command it, and pass
///  the bytes of the hard sector under its head as the disk turns.
/// </summary>
/// <remarks>
///  <para>
///   Port $08 selects a drive when written and reads the drive status, whose bits are low when true: 0 ENWD (enter new
///   write data), 1 head movement allowed, 2 head loaded and settled, 5 the 8080's INTE, 6 track 0, 7 NRDA (new read data
///   available); bits 3 and 4 read 0 while a drive is selected. Port $09 commands the drive when written and reads the
///   sector position: bits 1-5 the sector under the head, bit 0 low for Sector True, bits 6 and 7 set, or $FF until the
///   head is settled and the index verified. Port $0A reads a sector's bytes and takes those to write. With no drive
///   selected the status and position read $FF.
///  </para>
///  <para>
///   The controller works out where the disk is from the cycle count, as if it turned all the time. A sector's 137 bytes
///   come one each byte time, each holding the data port until the next replaces it, which MITS's two-bytes-a-pass read
///   loops rely on; NRDA is asserted as each arrives and cleared by reading the port or by the next sector's start. An
///   image holds a sector's 137 bytes alone; the zeros MITS's software leaves the controller writing after them follow
///   until the sector ends.
///  </para>
///  <para>
///   A write runs from its write enable to the next sector's start. It writes zeros until the 8080 sends a byte, and
///   from then takes the data port's value each byte time, whether or not the 8080 has sent a new one. ENWD asks for a
///   byte each byte time once the write clear time has passed. Writes to a write-protected disk are lost, as the
///   drive's write gate would refuse them.
///  </para>
///  <para>
///   After a drive is selected the sector position shows only from the first sector 0 to begin with the head settled:
///   the board's index verification flip-flop, which deselecting clears, holds it off until the index hole has set the
///   sector counter. With its interrupts enabled the controller requests one at every sector's start, which the 8080's
///   next interrupt acknowledge clears. Its request is taken as jumpered to the bus's INT line; the board's other
///   choice is a vectored interrupt line. The bus's power-on clear alone resets the controller, so RESET and CLR leave
///   it as it is.
///  </para>
/// </remarks>
public abstract class AltairFloppyController
{
    /// <summary>
    ///  The controller's first port: drive select and status.
    /// </summary>
    public const byte Port = 0x08;

    private const byte EnterNewWriteData = 0x01;
    private const byte MoveHead = 0x02;
    private const byte HeadStatus = 0x04;
    private const byte InterruptsEnabled = 0x20;
    private const byte TrackZero = 0x40;
    private const byte NewReadData = 0x80;

    private readonly AltairDiskDrive[] _drives;
    private readonly Func<bool> _interruptEnable;
    private readonly AltairFloppyTiming _timing;
    private readonly byte[] _sector = new byte[AltairDisk.SectorBytes];
    private readonly byte[] _written = new byte[AltairDisk.SectorBytes];
    private ulong _busyUntil;
    private ulong _nextSector;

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

    /// <summary>
    ///  Builds the controller with its drives.
    /// </summary>
    /// <param name="layout">Its drives' disks.</param>
    /// <param name="timing">Its timing, and its drives'.</param>
    /// <param name="drives">The drives, numbered from 0.</param>
    /// <param name="maximumDrives">The most drives it can address.</param>
    /// <param name="interruptEnable">Reads the 8080's INTE, which the status register shows.</param>
    private protected AltairFloppyController(
        AltairDiskLayout layout,
        in AltairFloppyTiming timing,
        int drives,
        int maximumDrives,
        Func<bool> interruptEnable)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(drives);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives, maximumDrives);
        Layout = layout;
        _timing = timing;
        _interruptEnable = interruptEnable;
        _nextSector = (ulong)timing.SectorCycles;
        NextEvent = _nextSector;
        _drives = new AltairDiskDrive[drives];
        for (int index = 0; index < drives; index++) { _drives[index] = new(this, index); }
    }

    /// <summary>
    ///  Gets what the controller is called.
    /// </summary>
    public abstract string Name { get; }

    /// <summary>
    ///  Gets the layout of the disks its drives take.
    /// </summary>
    public AltairDiskLayout Layout { get; }

    /// <summary>
    ///  Gets the drives.
    /// </summary>
    public IReadOnlyList<AltairDiskDrive> Drives => _drives;

    /// <summary>
    ///  Gets the selected drive, or null.
    /// </summary>
    public AltairDiskDrive? Selected { get; private set; }

    /// <summary>
    ///  Gets whether the controller's sector interrupts are enabled. Letting go of the selected drive
    ///  disables them.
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
    ///  Gets whether the selected drive's head is on the disk: loaded, or kept there by a write.
    /// </summary>
    internal bool HeadDown { get; private set; }

    /// <summary>
    ///  Gets whether the selected disk is doing I/O or was accessed during the last revolution.
    /// </summary>
    public bool IsBusy => Selected?.Media is not null && (Cycle < _busyUntil || Writing);

    /// <summary>
    ///  Gets the sector under the heads, from 0.
    /// </summary>
    public int Sector => (int)(CurrentSector % Layout.SectorsPerTrack);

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
                if (Selected is { } drive) { Command(drive, value); }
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

    private void MarkDiskAccess() => _busyUntil = Cycle + (ulong)(_timing.SectorCycles * Layout.SectorsPerTrack);

    /// <summary>
    ///  Advances one CPU cycle: the disk turns.
    /// </summary>
    internal void Tick()
    {
        if (++Cycle >= NextEvent) { Advance(); }
    }

    /// <summary>
    ///  The 8080 acknowledges an interrupt, whichever board's, which clears the controller's request.
    /// </summary>
    internal void AcknowledgeInterrupt() => Interrupt = false;

    /// <summary>
    ///  Takes a disk out of a drive the controller is using: the drive is no longer ready, so the controller lets go
    ///  of it. A write in progress keeps the bytes it has written.
    /// </summary>
    /// <param name="drive">The drive.</param>
    internal void Removed(AltairDiskDrive drive)
    {
        if (Selected == drive) { Deselect(); }
    }

    private long CurrentSector => (long)(Cycle / (ulong)_timing.SectorCycles);

    private int CurrentOffset => (int)(Cycle % (ulong)_timing.SectorCycles);

    /// <summary>
    ///  Gets the CPU cycles so far.
    /// </summary>
    private protected ulong Cycle { get; private set; }

    /// <summary>
    ///  Gets or sets the next cycle with something for <see cref="Tick"/> to do.
    /// </summary>
    private protected ulong NextEvent { get; set; }

    /// <summary>
    ///  Gets whether the status shows the head loaded and settled.
    /// </summary>
    private protected abstract bool Settled { get; }

    /// <summary>
    ///  Gets whether the status allows a step.
    /// </summary>
    private protected abstract bool MayStep { get; }

    /// <summary>
    ///  Takes a write to the first port, which selects a drive.
    /// </summary>
    /// <param name="value">The value.</param>
    private protected abstract void Select(byte value);

    /// <summary>
    ///  Takes a write to the second port, which commands the selected drive.
    /// </summary>
    /// <param name="drive">The selected drive.</param>
    /// <param name="value">The value.</param>
    private protected abstract void Command(AltairDiskDrive drive, byte value);

    /// <summary>
    ///  Does what the disk's turning brings: a sector's start.
    /// </summary>
    private protected virtual void Advance()
    {
        if (Cycle >= _nextSector)
        {
            if (Selected is not null) { StartSector(); }
            _nextSector += (ulong)_timing.SectorCycles;
        }

        NextEvent = _nextSector;
    }

    /// <summary>
    ///  Takes a sector's pulse from the selected drive, which ends a write, clears NRDA, requests an interrupt when they
    ///  are enabled, and at sector 0, with the head settled, verifies the index. The boards also need the pulse of the
    ///  last sector and the index's since the drive was selected, which a head takes long enough to load and settle
    ///  always to have had.
    /// </summary>
    private protected virtual void StartSector()
    {
        if (Writing) { FinishWrite(); }
        _held = Assembled(CurrentSector - 1, _timing.SectorCycles - 1, out _);
        _heldArrival = long.MinValue;
        Interrupt |= InterruptEnabled;
        _indexVerified |= Sector == 0 && Settled;
    }

    /// <summary>
    ///  Selects a drive, whose index has yet to be verified.
    /// </summary>
    /// <param name="drive">The drive.</param>
    private protected void Take(AltairDiskDrive drive) => Selected = drive;

    /// <summary>
    ///  Lets go of the selected drive. A write in progress keeps the bytes it has written.
    /// </summary>
    private protected virtual void Deselect()
    {
        if (Writing) { FinishWrite(); }
        _indexVerified = false;
        InterruptEnabled = false;
        Interrupt = false;
        Hold();
        Selected = null;
        SetHead(down: false, Cycle);
        _readSector = -1;
    }

    /// <summary>
    ///  Loads or unloads the drive's head. A head loaded reads from the next byte to be assembled.
    /// </summary>
    /// <param name="down">Whether the head is on the disk.</param>
    /// <param name="readsFrom">The cycle it reads from.</param>
    private protected void SetHead(bool down, ulong readsFrom)
    {
        if (down == HeadDown) { return; }
        Hold();
        _readSince = readsFrom;
        HeadDown = down;
    }

    /// <summary>
    ///  Steps the drive's head. It reads the new track from its next byte; a step that cannot move it, out at track 0 or in
    ///  at the last, leaves what it reads alone.
    /// </summary>
    /// <param name="drive">The selected drive.</param>
    /// <param name="value">The command, whose bit 1 steps out and otherwise its bit 0 in.</param>
    /// <param name="arrival">The cycles until the drive's track 0 line shows the step.</param>
    private protected void Step(AltairDiskDrive drive, byte value, int arrival)
    {
        byte held = Data(out long assembled);
        if (!drive.Step(Cycle, inward: (value & 0x02) == 0, arrival)) { return; }
        _held = held;
        _heldArrival = assembled;
        _readSince = Math.Max(_readSince, Cycle);
    }

    /// <summary>
    ///  Enables the sector interrupts for a command's bit 4, or disables them for its bit 5.
    /// </summary>
    /// <param name="value">The command.</param>
    private protected void CommandInterrupts(byte value)
    {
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

    /// <summary>
    ///  Does what the end of a write brings besides its bytes.
    /// </summary>
    /// <param name="cycles">How long the write went on.</param>
    private protected virtual void WriteEnded(ulong cycles)
    {
    }

    private byte Status()
    {
        if (Selected is not { } drive) { return 0xFF; }
        AdvanceWrite();
        byte status = 0xFF & ~0x18;
        if (_writeReady) { status &= unchecked((byte)~EnterNewWriteData); }
        if (MayStep) { status &= unchecked((byte)~MoveHead); }
        if (Settled) { status &= unchecked((byte)~HeadStatus); }
        if (_interruptEnable()) { status &= unchecked((byte)~InterruptsEnabled); }
        if (drive.AtTrackZero(Cycle)) { status &= unchecked((byte)~TrackZero); }
        _ = Data(out long arrival);
        if (arrival > _taken) { status &= unchecked((byte)~NewReadData); }

        return status;
    }

    private byte SectorPosition()
    {
        if (!_indexVerified || !Settled) { return 0xFF; }
        int sectorTrue = CurrentOffset < _timing.SectorTrueCycles ? 0 : 1;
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
        if (Writing || !HeadDown || offset < _timing.FirstByteCycles) { return _held; }
        if (Selected is not { } drive || drive.Disk is not { } disk) { return _held; }

        Load(sector, drive, disk);
        int since = offset - _timing.FirstByteCycles - _readDelay;
        if (_readDelay < 0 || since < 0) { return _held; }
        int last = since / _timing.ByteCycles;
        long assembled = (sector * _timing.SectorCycles) + offset - (since % _timing.ByteCycles);
        if (assembled < (long)_readSince) { return _held; }
        arrival = assembled;

        // Zeros follow the sector's 137 bytes.
        return last < AltairDisk.SectorBytes ? _sector[last] : (byte)0;
    }

    // Holds the register's byte, and when it was assembled, before the head stops reading or moves: a byte waiting stays
    // waiting, with NRDA, until it is read or the next sector starts.
    private void Hold() => _held = Data(out _heldArrival);

    // Reads this sector's bytes as the controller assembles them, once for each sector and track.
    private void Load(long sector, AltairDiskDrive drive, AltairDisk disk)
    {
        if (sector == _readSector && drive.Track == _readTrack) { return; }
        disk.ReadSector(drive.Track, (int)(sector % Layout.SectorsPerTrack), _sector);
        int bit = Align(_sector);
        _readDelay = bit < 0 ? -1 : bit * _timing.BitCycles;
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

    /// <summary>
    ///  Starts a write, unless one is going on.
    /// </summary>
    private protected void StartWrite()
    {
        if (Writing) { return; }
        Hold();
        Writing = true;
        _writeAt = Cycle;
        _nextLoad = Cycle + (ulong)_timing.FirstWriteLoadCycles;
        _nextRequest = _nextLoad + (ulong)_timing.WriteRequestCycles;
        _writeOrigin = null;
        _writeSent = false;
        _writeReady = false;
        Array.Clear(_written);
    }

    // Does what the write circuit has done by now: each byte time it takes the port's byte, once the 8080 has sent one,
    // and then (a bit time later on the 88-DCDD) asks for the next, once the write clear time has passed.
    private void AdvanceWrite()
    {
        if (!Writing) { return; }
        ulong sector = _nextSector - (ulong)_timing.SectorCycles;
        while (true)
        {
            if (_nextLoad <= Cycle && _nextLoad < _nextSector && _nextLoad <= _nextRequest)
            {
                if (_writeSent) { TakeByte(sector); }
                _nextLoad += (ulong)_timing.ByteCycles;
            }
            else if (_nextRequest <= Cycle && _nextRequest < _nextSector && _nextRequest < _nextLoad)
            {
                _writeReady |= _nextRequest - sector >= (ulong)_timing.WriteClearCycles;
                _nextRequest += (ulong)_timing.ByteCycles;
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
        ulong data = sector + (ulong)_timing.DataCycles;
        _writeOrigin ??= _writeAt < data ? _nextLoad : data;
        long index = ((long)(_nextLoad - _writeOrigin.Value) + (_timing.ByteCycles / 2)) / _timing.ByteCycles;
        if (index < AltairDisk.SectorBytes) { _written[index] = _writeData; }
    }

    // Ends a write, at its sector's end or cut short, and puts what it wrote in the disk's sector, whose bytes that
    // passed the head before the write began, or after it was cut short, stay.
    private void FinishWrite()
    {
        AdvanceWrite();
        Writing = false;
        _writeReady = false;
        _readSince = Math.Max(_readSince, Cycle);
        _readSector = -1;
        WriteEnded(Cycle - _writeAt);
        if (Selected is not { } drive || drive.Disk is not { } disk || disk.IsWriteProtected) { return; }
        long absolute = (long)(_writeAt / (ulong)_timing.SectorCycles);
        int sector = (int)(absolute % Layout.SectorsPerTrack);
        Span<byte> bytes = stackalloc byte[AltairDisk.SectorBytes];
        disk.ReadSector(drive.Track, sector, bytes);
        ulong passes = (ulong)((absolute * _timing.SectorCycles) + _timing.DataCycles);
        for (int index = 0; index < bytes.Length; index++, passes += (ulong)_timing.ByteCycles)
        {
            if (passes + (ulong)_timing.ByteCycles > _writeAt && passes < Cycle) { bytes[index] = _written[index]; }
        }

        disk.WriteSector(drive.Track, sector, bytes);
    }
}
