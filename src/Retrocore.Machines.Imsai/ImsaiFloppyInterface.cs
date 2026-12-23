// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The FIF's floppy interface board (FIB): the drives' control lines and status, and the two shift registers that turn
///  bytes and their clocks into a disk's bit cells and back.
/// </summary>
/// <remarks>
///  <para>
///   By the FIB's theory of operation and Rev. 3 schematic in IMSAI's <i>Floppy Disk System</i> manual (1977,
///   pp. 3-5 to 3-15). It has no logic for sectors: the firmware on the IFM board reads and writes every gap, mark and
///   CRC, and the board only holds the IFM's CPU with READY until the byte, or the mark, it asks for has come.
///  </para>
///  <para>
///   <b>Not modeled:</b> the data separator, which here always tells clock pulses from data, whether or not the
///   firmware has let it synchronize; and the phase of a write, which here starts at a cell's edge.
///  </para>
/// </remarks>
public sealed class ImsaiFloppyInterface
{
    /// <summary>
    ///  The IFM's CPU cycles in a bit cell: 4 µs.
    /// </summary>
    internal const int CyclesPerCell = 8;

    // The registers, by the low three bits of the address.
    private const int SyncReadData = 0;
    private const int SyncReadClocks = 1;
    private const int ReadData = 2;
    private const int ReadClocks = 3;
    private const int Status = 4;
    private const int Control1 = 4 + 1;
    private const int Control2 = 4 + 2;
    private const int LoadData = 4 + 3;

    private const byte WriteEnabledStatus = 0x01;
    private const byte IndexStatus = 0x02;
    private const byte TrackZeroStatus = 0x04;

    private const byte HeadLoad = 0x10;
    private const byte WriteEnable = 0x02;
    private const byte StepPulse = 0x04;
    private const byte StepOut = 0x08;
    private const byte InterruptRequest = 0x10;
    private const byte HighHalf = 0x20;
    private const byte ClearIndex = 0x80;

    // The bit of the clock register whose missing pulse shows that a mark is whole in the registers.
    private const byte MarkBit = 0x20;

    // The bit counter's output that says a byte is done, and the count a load waits for.
    private const int ByteDone = 8;

    private readonly ImsaiFloppyDrive[] _drives;
    private byte _control1;
    private byte _control2;
    private int _phase;
    private int _cell;
    private bool _index;

    // The shift registers, their bit counter, and the clocks as the last read of the data found them.
    private byte _data;
    private byte _clocks;
    private byte _clocksRead;
    private int _count;

    // Writing began, and no byte has been loaded yet: the board writes zeros.
    private bool _writesZeros;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="drives">The drives on it, 1-4.</param>
    internal ImsaiFloppyInterface(int drives)
    {
        _drives = new ImsaiFloppyDrive[drives];
        for (int number = 0; number < drives; number++) { _drives[number] = new(this, number); }
    }

    /// <summary>
    ///  Gets the drives.
    /// </summary>
    public IReadOnlyList<ImsaiFloppyDrive> Drives => _drives;

    /// <summary>
    ///  Gets the selected drive, or null.
    /// </summary>
    public ImsaiFloppyDrive? Selected { get; private set; }

    /// <summary>
    ///  Gets whether the head is loaded against the disk.
    /// </summary>
    public bool HeadLoaded => (_control1 & HeadLoad) != 0;

    /// <summary>
    ///  Gets whether the drive writes.
    /// </summary>
    public bool Writing => (_control2 & WriteEnable) != 0;

    /// <summary>
    ///  Gets whether the board asks to interrupt the computer, as the firmware does at the end of a command string. A
    ///  jumper takes it to one of the bus's interrupt lines; here none is fitted.
    /// </summary>
    public bool RequestsInterrupt => (_control2 & InterruptRequest) != 0;

    /// <summary>
    ///  Gets the high bit of the computer's addresses that the IFM reaches.
    /// </summary>
    internal ushort WindowBase => (_control2 & HighHalf) != 0 ? (ushort)0x8000 : (ushort)0;

    /// <summary>
    ///  Gets whether the board interrupts the IFM's CPU: no selected drive is ready.
    /// </summary>
    internal bool Interrupts => Selected?.Disk is null;

    /// <summary>
    ///  Gets whether the board lets an access finish. A drive that is not ready holds nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="writes">Whether the CPU writes it.</param>
    /// <param name="value">The byte it writes.</param>
    /// <returns>Whether READY is high.</returns>
    internal bool IsReady(ushort address, bool writes, byte value)
    {
        int register = address & 7;
        if (register == (writes ? LoadData : ReadData)) { return _count >= ByteDone || Interrupts; }
        return register != SyncReadData || writes || (_clocks & MarkBit) == 0 || Interrupts;
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Read(ushort address)
    {
        switch (address & 7)
        {
            case SyncReadData:
            case ReadData:
                _clocksRead = _clocks;
                _count = 0;
                return _data;
            case SyncReadClocks:
            case ReadClocks:
                return _clocksRead;
            case Status:
                return PeekStatus();
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Reads a register without changing the board.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(ushort address) => (address & 7) switch
    {
        SyncReadData or ReadData => _data,
        SyncReadClocks or ReadClocks => _clocksRead,
        Status => PeekStatus(),
        _ => 0xFF
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address & 7)
        {
            case Control1:
                Control(value);
                break;
            case Control2:
                Move(value);
                break;
            case LoadData:
                _count = 0;
                break;
        }
    }

    /// <summary>
    ///  Clears the control lines, as RESET does.
    /// </summary>
    internal void Reset()
    {
        Move(value: 0);
        Control(value: 0);
    }

    /// <summary>
    ///  Advances the board one of the IFM's CPU cycles.
    /// </summary>
    /// <param name="waits">Whether the CPU waits in an access to the board.</param>
    /// <param name="address">Its address.</param>
    /// <param name="writes">Whether it is a write.</param>
    /// <param name="value">The byte it writes.</param>
    internal void Tick(bool waits, ushort address, bool writes, byte value)
    {
        if (++_phase < CyclesPerCell) { return; }
        _phase = 0;
        if (++_cell == ImsaiFloppyTrack.Cells) { _cell = 0; }
        if (Selected is not { Disk: not null } drive) { return; }
        if (_cell == 0) { _index = true; }
        if (!HeadLoaded) { return; }
        _count = waits && !writes && (address & 7) == SyncReadData ? 0 : (_count + 1) & 15;
        if (!Writing)
        {
            byte read = drive.Read(_cell);
            Shift((read & ImsaiFloppyTrack.Data) != 0, (read & ImsaiFloppyTrack.Clock) != 0);
            return;
        }

        int data = _writesZeros ? 0 : _data >> 7;
        int clock = _writesZeros ? 1 : _clocks >> 7;
        drive.Write(_cell, (byte)((data * ImsaiFloppyTrack.Data) | (clock * ImsaiFloppyTrack.Clock)));
        if (waits && writes && (address & 7) == LoadData && (_count & 7) == 0)
        {
            // Address bits 3 and 4 take clock pulses out, for the marks.
            _data = value;
            _clocks = (byte)(((address & 0x10) != 0 ? 0xD7 : 0xFF) & ((address & 0x08) != 0 ? 0xEF : 0xFF));
            _writesZeros = false;
            return;
        }

        Shift(data: false, clock: true);
    }

    private void Shift(bool data, bool clock)
    {
        _data = (byte)((_data << 1) | (data ? 1 : 0));
        _clocks = (byte)((_clocks << 1) | (clock ? 1 : 0));
    }

    private void Control(byte value)
    {
        Selected?.Flush();
        _control1 = value;
        Selected = null;
        for (int number = 0; number < _drives.Length; number++)
        {
            if ((value & (1 << number)) != 0)
            {
                Selected = _drives[number];
                break;
            }
        }
    }

    private void Move(byte value)
    {
        byte before = _control2;
        _control2 = value;
        if ((value & ClearIndex) != 0) { _index = false; }
        if ((value & StepPulse) != 0 && (before & StepPulse) == 0) { Selected?.Step((value & StepOut) != 0); }
        if ((value & WriteEnable) != 0 && (before & WriteEnable) == 0) { _writesZeros = true; }
        if ((value & WriteEnable) == 0 && (before & WriteEnable) != 0) { Selected?.Flush(); }
    }

    // The bits the board does not drive read 1.
    private byte PeekStatus()
    {
        int status = 0xF0;
        if (Selected?.Disk is { IsWriteProtected: false }) { status |= WriteEnabledStatus; }
        if (_index) { status |= IndexStatus; }
        if (Selected is { Track: 0 }) { status |= TrackZeroStatus; }
        return (byte)status;
    }
}
