// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Machines.Chips;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The IMSAI 8080's S-100 bus: RAM from address 0, the SIO 2 serial board with its terminal, and the CP-A front panel.
/// </summary>
/// <remarks>
///  <para>
///   Addresses past the RAM, and ports no board answers, read $FF, as the MPU-A's pull-ups leave the bus. The SIO 2 is
///   at port 0, where IMSAI's software expects it, with the terminal on channel A. <c>IN $FF</c> reads the panel's high
///   8 switches, and <c>OUT $FF</c> sets its 8 PROGRAMMED OUTPUT lights. The PIC-8 has no reset line in its manual, so
///   RESET leaves it as it is.
///  </para>
/// </remarks>
public sealed class ImsaiBus : IS100Bus
{
    /// <summary>
    ///  The front panel's port.
    /// </summary>
    public const byte FrontPanelPort = 0xFF;

    private readonly byte[] _memory = new byte[0x10000];
    private readonly int _ramSize;
    private readonly ImsaiInterruptLevels _levels;

    /// <summary>
    ///  Builds the bus for a configuration.
    /// </summary>
    /// <param name="configuration">The boards and switches.</param>
    internal ImsaiBus(ImsaiConfiguration configuration)
    {
        _ramSize = configuration.RamKilobytes * 1024;
        Array.Fill(_memory, (byte)0xFF, _ramSize, _memory.Length - _ramSize);
        _levels = configuration.InterruptLevels;
        if (configuration.MemoryProtection) { Protection = new(configuration.RamKilobytes); }
        if (configuration.PriorityInterrupts) { Interrupts = new(_levels, configuration.ClockIntervals); }
        Sio = new(basePort: 0, configuration.BaudRate);
        Terminal = new(Sio.ChannelA, ImsaiTiming.CyclesPerFrame) { UpperCase = configuration.UpperCase };
        FrontPanel.Switches = configuration.Switches;
        if (!configuration.FloppyFirmware.IsEmpty)
        {
            Floppy = new(this, configuration.FloppyFirmware.Span, configuration.FloppyDrives);
        }
    }

    /// <summary>
    ///  Gets the SIO 2.
    /// </summary>
    public ImsaiSio2 Sio { get; }

    /// <summary>
    ///  Gets the terminal, on the SIO 2's channel A.
    /// </summary>
    public SerialTerminal Terminal { get; }

    /// <summary>
    ///  Gets the front panel. The machine powers up stopped, as one with the Rev. 4 modification does.
    /// </summary>
    public S100FrontPanel FrontPanel { get; } = new(running: false);

    /// <summary>
    ///  Gets the FIF floppy system, or null without one.
    /// </summary>
    public ImsaiFloppyController? Floppy { get; }

    /// <summary>
    ///  Gets the RAM 4A boards' write protection, or null without it.
    /// </summary>
    public ImsaiMemoryProtection? Protection { get; }

    /// <summary>
    ///  Gets the PIC-8 priority interrupt and clock board, or null without one.
    /// </summary>
    public ImsaiPic8? Interrupts { get; }

    /// <summary>
    ///  Gets the byte last written to the panel's port, or 0 since a reset. A 0 bit lights its PROGRAMMED OUTPUT light.
    /// </summary>
    public byte ProgrammedOutput { get; private set; }

    /// <inheritdoc/>
    public byte Read(ushort address) => FrontPanel.DrivesData ? FrontPanel.DataOut : _memory[address];

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address < _ramSize && Protection?.Allows(address) != false) { _memory[address] = value; }
    }

    /// <summary>
    ///  Writes RAM for a debugger, past the write protection.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Poke(ushort address, byte value)
    {
        if (address < _ramSize) { _memory[address] = value; }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => _memory[address];

    /// <summary>
    ///  Gets what backs an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public ImsaiMemoryArea Area(ushort address) => address < _ramSize ? ImsaiMemoryArea.Ram : ImsaiMemoryArea.None;

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        if (FrontPanel.DrivesData) { return FrontPanel.DataOut; }

        // The 8080 puts the port on both halves of the address bus. The SIO 2 decodes the low half and the panel the
        // high one, which are the same.
        byte number = (byte)port;
        if (Sio.Answers(number)) { return Sio.Read(number); }
        if (number == ImsaiMemoryProtection.Port && Protection is { } protection) { return protection.Read(); }
        return number == FrontPanelPort ? FrontPanel.HighSwitches : (byte)0xFF;
    }

    /// <inheritdoc/>
    public byte PeekPort(byte port)
    {
        if (Sio.Answers(port)) { return Sio.Peek(port); }
        if (port == ImsaiMemoryProtection.Port && Protection is { } protection) { return protection.Peek(); }
        return port == FrontPanelPort ? FrontPanel.HighSwitches : (byte)0xFF;
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte number = (byte)port;
        if (Sio.Answers(number))
        {
            Sio.Write(number, value);
        }
        else if (number == FrontPanelPort)
        {
            ProgrammedOutput = value;
        }
        else if (number == ImsaiFloppyController.Port)
        {
            Floppy?.Send(value);
        }
        else if (number == ImsaiMemoryProtection.Port)
        {
            Protection?.Write(value);
        }
        else if (number == ImsaiPic8.Port)
        {
            Interrupts?.Write(value);
        }
    }

    /// <summary>
    ///  Advances the boards one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Sio.Tick();
        Terminal.Tick();
    }

    /// <summary>
    ///  Advances the PIC-8 one CPU cycle, after the CPU's.
    /// </summary>
    /// <param name="processor">The CPU.</param>
    internal void TickInterrupts(I8080Processor<ImsaiBus> processor)
    {
        if (Interrupts is not { } board) { return; }
        int lines = 0;
        if (Protection is { Interrupts: true }) { lines |= 1 << _levels.MemoryProtection; }
        if (Sio.InterruptA) { lines |= 1 << _levels.SerialA; }
        if (Sio.InterruptB) { lines |= 1 << _levels.SerialB; }
        board.Tick(processor, lines);
    }

    /// <summary>
    ///  EXTERNAL CLEAR: resets the interface boards alone.
    /// </summary>
    internal void ExternalClear()
    {
        Sio.Reset();
        Terminal.Reset();
        Floppy?.Reset();
        Protection?.Reset();
    }

    /// <summary>
    ///  RESET: resets the boards and the front panel, whose PROGRAMMED OUTPUT lights all light.
    /// </summary>
    internal void Reset()
    {
        ExternalClear();
        ProgrammedOutput = 0;
        FrontPanel.Reset(stops: true);
    }
}
