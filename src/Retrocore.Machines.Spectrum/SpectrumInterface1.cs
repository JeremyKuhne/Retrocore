// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  Sinclair's ZX Interface 1 of 1983: 8K of ROM that takes the place of the Spectrum's, and the ports of up to eight ZX
///  Microdrives, an RS-232 port and the ZX Net.
/// </summary>
/// <remarks>
///  <para>
///   From Sinclair's circuit diagram of 4 July 1983. Its chip, a ULA, has the signals that the diagram shows; what it does with
///   them is from Ian Logan's <i>Spectrum Microdrive Book</i> (1983), chapters 1 and 2, the Sinclair Wiki's page on the
///   Interface 1, and what its ROM needs.
///  </para>
///  <para>
///   <b>The ROM</b> comes in as the Z80 fetches an instruction at <c>$0008</c>, where every error goes, or
///   <c>$1708</c>, in <c>CLOSE #</c>, and goes out after one that it fetches at <c>$0700</c>. The diagram has A13 at the chip's
///   decoder only, and not at the ROM, so the 8K is there twice, from <c>$0000</c> and from <c>$2000</c>. A cartridge
///   in a ZX Interface 2 behind it keeps both ROMs off the bus.
///  </para>
///  <para>
///   <b>The ports</b> are chosen by A3 and A4 alone. With both 0, as at <c>$E7</c>, a byte goes to or comes from the
///   tape. With A4 0, <c>$EF</c>, a write has the drives' line and clock in bits 0 and 1, read (1) or write (0) in bit 2,
///   erasing (0) in bit 3, CTS in bit 4 and in bit 5 whether the network makes the Z80 wait; and a read has in bit 0 that the
///   cartridge may be written (1), in bit 1 that no block's bytes come (1), in bit 2 that a gap passes (1), and DTR in bit
///   3. With A3 0, <c>$F7</c>, bit 0 of a write is the network's or, while the drives' line is 1, the RS-232 port's
///   output, and a read has the network in bit 0 and the RS-232 port's input in bit 7.
///  </para>
///  <para>
///   <b>The Z80 waits</b> at <c>$E7</c> for the tape: 50 µs pass from byte to byte. Reading where no bytes come doesn't
///   wait here, though it stops a real Spectrum until its reset (comp.sys.sinclair FAQ, "Port 0xe7").
///  </para>
///  <para>
///   <b>The serial port</b> is <see cref="Serial"/>. Its output goes to 0, the state between characters, when the drives'
///   line gives bit 0 to the network. Nothing is on the network, so its wait does nothing, and its input is what the
///   Interface 1 itself puts on it.
///  </para>
/// </remarks>
public sealed class SpectrumInterface1
{
    /// <summary>
    ///  The size of the ROM.
    /// </summary>
    public const int RomSize = 0x2000;

    /// <summary>
    ///  The most Microdrives.
    /// </summary>
    public const int MaximumDrives = 8;

    // The address lines that choose the ports: with both high it is none.
    private const int PortLines = 0x18;
    private const int TapePort = 0x00;
    private const int ControlPort = 0x08;
    private const int LinePort = 0x10;

    // The control port, written.
    private const byte CommsData = 0x01;
    private const byte CommsClock = 0x02;
    private const byte ReadNotWrite = 0x04;
    private const byte NoErase = 0x08;
    private const byte ClearToSend = 0x10;
    private const byte Stopped = 0xEE;
    private const byte AfterReset = 0xEF;

    // The control port, read.
    private const byte NotProtected = 0x01;
    private const byte NoSync = 0x02;
    private const byte Gap = 0x04;
    private const byte DataTerminalReady = 0x08;
    private const byte ControlBits = 0x1F;

    // The network's and the RS-232 port's, read.
    private const byte NetworkInput = 0x01;
    private const byte SerialInput = 0x80;

    private const int NoByte = MicrodriveCartridge.Blank;

    // The addresses whose fetches bring the ROM in and take it out.
    private const ushort ErrorEntry = 0x0008;
    private const ushort CloseEntry = 0x1708;
    private const ushort Exit = 0x0700;

    private readonly byte[] _rom;
    private readonly byte[] _image;
    private readonly int _clockHertz;

    private byte _control = AfterReset;
    private bool _output;

    // The part of a cell that has passed, in cells times the clock.
    private int _phase;

    // The byte that came from the tape or goes to it, or NoByte.
    private int _byte = NoByte;

    // What the tape gave: the last two cells, and whether it is in a block's bytes or in a gap.
    private int _last = NoByte;
    private int _beforeLast = NoByte;
    private bool _isSynchronized;
    private bool _isGap = true;

    /// <summary>
    ///  Creates the interface.
    /// </summary>
    /// <param name="rom">
    ///  Its 8K ROM, copied: <c>if1-1.rom</c> or <c>if1-2.rom</c> of MAME's <c>spectrum_intf1</c> set.
    /// </param>
    /// <param name="drives">The Microdrives joined to it, 0 to 8.</param>
    /// <param name="clockHertz">The machine's clock.</param>
    /// <exception cref="ArgumentException">The ROM isn't 8K.</exception>
    public SpectrumInterface1(ReadOnlySpan<byte> rom, int drives, int clockHertz)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"The Interface 1's ROM is 8K, not {rom.Length} bytes.", nameof(rom));
        }

        ArgumentOutOfRangeException.ThrowIfNegative(drives);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives, MaximumDrives);
        ArgumentOutOfRangeException.ThrowIfLessThan(clockHertz, MicrodriveCartridge.CellsPerSecond);
        _rom = rom.ToArray();
        _image = [.. _rom, .. _rom];
        _clockHertz = clockHertz;
        Serial = new(clockHertz);
        Drives = [.. Enumerable.Range(1, drives).Select(number => new MicrodriveUnit(number, "ZX Interface 1"))];
    }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the Microdrives, the first at the interface.
    /// </summary>
    public IReadOnlyList<MicrodriveUnit> Drives { get; }

    /// <summary>
    ///  Gets the RS-232 port.
    /// </summary>
    public SpectrumSerialPort Serial { get; }

    /// <summary>
    ///  Gets whether the ROM is in the place of the Spectrum's.
    /// </summary>
    public bool IsPagedIn { get; private set; }

    /// <summary>
    ///  Gets the 16K that the Z80 sees with the ROM in.
    /// </summary>
    internal byte[] Image => _image;

    /// <summary>
    ///  Gets whether a port is one of the interface's.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPort(ushort port) => (port & PortLines) != PortLines;

    /// <summary>
    ///  Follows the Z80's fetches.
    /// </summary>
    /// <param name="address">The address of an instruction.</param>
    /// <param name="isRead">Whether the Z80 has read it, and not just put the address on the bus.</param>
    /// <returns>Whether the ROM came in or went out.</returns>
    internal bool Fetch(ushort address, bool isRead)
    {
        bool isIn = isRead ? IsPagedIn && address != Exit : IsPagedIn || address is ErrorEntry or CloseEntry;
        if (isIn == IsPagedIn) { return false; }
        IsPagedIn = isIn;
        return true;
    }

    /// <summary>
    ///  Takes the ROM out and stops the drives, as its own way out of an error does: reading, not erasing, and no motor
    ///  on.
    /// </summary>
    internal void Leave()
    {
        IsPagedIn = false;
        WriteControl(Stopped);
        foreach (MicrodriveUnit drive in Drives) { drive.Clock(select: false); }
        IsTurning = false;
        EndBlock();
    }

    /// <summary>
    ///  Takes the ROM out and sets the ports' outputs, as the reset line does. The drives haven't the line, so one that
    ///  runs goes on.
    /// </summary>
    internal void Reset()
    {
        IsPagedIn = false;
        _control = AfterReset;
        _output = false;
        _byte = NoByte;
    }

    /// <summary>
    ///  Gets whether the Z80 waits for the tape at a port.
    /// </summary>
    /// <param name="port">The port that it reads or writes.</param>
    /// <returns>Whether it does.</returns>
    internal bool Holds(ushort port) => (port & PortLines) == TapePort
        && (Writes ? _byte != NoByte && IsTurning : _byte == NoByte && _isSynchronized);

    /// <summary>
    ///  Reads one of the ports.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="bus">What is on the bus, for the bits that nothing drives.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort port, byte bus)
    {
        switch (port & PortLines)
        {
            case TapePort:
                if (Writes || _byte == NoByte) { return 0xFF; }
                byte value = (byte)_byte;
                _byte = NoByte;
                return value;
            case ControlPort:
                int status = (_isSynchronized ? 0 : NoSync)
                    | (_isGap ? Gap : 0)
                    | (Serial.IsReady ? DataTerminalReady : 0)
                    | (Selected is { Cartridge.IsWriteProtected: false } ? NotProtected : 0);

                return (byte)((bus & ~ControlBits) | status);
            default:
                int inputs = (!SendsSerial && !_output ? NetworkInput : 0) | (Serial.Input ? SerialInput : 0);
                return (byte)((bus & ~(NetworkInput | SerialInput)) | inputs);
        }
    }

    /// <summary>
    ///  Writes one of the ports.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The value.</param>
    internal void Write(ushort port, byte value)
    {
        switch (port & PortLines)
        {
            case TapePort:
                if (Writes) { _byte = value; }
                break;
            case ControlPort:
                WriteControl(value);
                break;
            default:
                _output = (value & 1) != 0;
                break;
        }
    }

    private void WriteControl(byte value)
    {
        int changed = _control ^ value;
        bool falls = (_control & ~value & CommsClock) != 0;
        _control = value;
        if ((changed & ReadNotWrite) != 0)
        {
            _byte = NoByte;
            EndBlock();
        }

        if (!falls) { return; }

        // The line reaches the drives inverted.
        bool select = (value & CommsData) == 0;
        foreach (MicrodriveUnit drive in Drives) { select = drive.Clock(select); }
        IsTurning = Selected is not null;
        if (!IsTurning) { EndBlock(); }
    }

    /// <summary>
    ///  Gets whether a Microdrive's motor runs.
    /// </summary>
    internal bool IsTurning { get; private set; }

    private bool Writes => (_control & ReadNotWrite) == 0;

    private bool SendsSerial => (_control & CommsData) != 0;

    // The first drive whose motor runs. The ROM runs one at a time.
    private MicrodriveUnit? Selected
    {
        get
        {
            foreach (MicrodriveUnit drive in Drives)
            {
                if (drive.IsSelected) { return drive; }
            }

            return null;
        }
    }

    /// <summary>
    ///  Runs a T-state of the RS-232 port, and of a Microdrive whose motor runs.
    /// </summary>
    internal void Tick()
    {
        Serial.Tick(SendsSerial && _output, (_control & ClearToSend) != 0);
        if (!IsTurning) { return; }
        _phase += MicrodriveCartridge.CellsPerSecond;
        if (_phase < _clockHertz) { return; }
        _phase -= _clockHertz;
        PassCell();
    }

    private void PassCell()
    {
        if (Selected is not { } drive) { return; }
        bool erase = (_control & NoErase) == 0;
        if (Writes)
        {
            drive.Write(erase, _byte);
            _byte = NoByte;
            return;
        }

        int value = drive.Read(erase, out bool starts);
        if (value == NoByte || starts) { EndBlock(); }
        _isGap = value == NoByte;
        if (_isSynchronized)
        {
            _byte = value;
        }
        else if (value == 0xFF && _last == 0xFF && _beforeLast == 0)
        {
            _isSynchronized = true;
            _byte = NoByte;
        }

        _beforeLast = _last;
        _last = value;
    }

    private void EndBlock()
    {
        _isSynchronized = false;
        _isGap = true;
        _last = _beforeLast = NoByte;
    }
}
