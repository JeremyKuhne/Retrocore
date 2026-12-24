// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Machines.Chips;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The IMSAI 8080's S-100 bus: RAM from address 0, a serial board with the terminal, and the CP-A front panel.
/// </summary>
/// <remarks>
///  <para>
///   Addresses past the RAM, and ports no board answers, read $FF, as the MPU-A's pull-ups leave the bus. The SIO 2 is
///   at port 0, where IMSAI's software expects it, with the terminal on one of its channels, unless the MIO takes both. <c>IN
///   $FF</c> reads the panel's high 8 switches, and <c>OUT $FF</c> sets its 8 PROGRAMMED OUTPUT lights. The PIC-8 has
///   no reset line in its manual, so RESET leaves it as it is.
///  </para>
/// </remarks>
public sealed class ImsaiBus : IS100Bus
{
    /// <summary>
    ///  The front panel's port.
    /// </summary>
    public const byte FrontPanelPort = 0xFF;

    /// <summary>
    ///  The MIO's first port when it is beside the SIO 2.
    /// </summary>
    public const byte SecondMioPort = 0x40;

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
        if (configuration.Vio) { _ramSize = Math.Min(_ramSize, ImsaiVio.BaseAddress); }
        Array.Fill(_memory, (byte)0xFF, _ramSize, _memory.Length - _ramSize);
        if (configuration.Vio)
        {
            Memory<byte> screen = _memory.AsMemory(ImsaiVio.BaseAddress, ImsaiVio.ScreenSize);
            screen.Span.Clear();
            Vio = new(screen, configuration.VioCharacters);
            configuration.VioFirmware.CopyTo(_memory.AsMemory(ImsaiVio.BaseAddress + ImsaiVio.ScreenSize));
        }

        _levels = configuration.InterruptLevels;
        if (configuration.MemoryProtection) { Protection = new(configuration.RamKilobytes); }
        if (configuration.PriorityInterrupts) { Interrupts = new(_levels, configuration.ClockIntervals); }
        if (configuration.Mio != ImsaiMioPlacement.Terminal) { Sio = new(basePort: 0, configuration.BaudRate); }
        if (configuration.Mio != ImsaiMioPlacement.None)
        {
            Mio = new(Sio is null ? (byte)0 : SecondMioPort, configuration.BaudRate, configuration.CassetteBitRate);
        }

        if (configuration.LinePrinter) { Printer = new(); }
        Usart8251? channel = configuration.TerminalOnChannelB ? Sio?.ChannelB : Sio?.ChannelA;
        ISerialLine line = channel ?? (ISerialLine?)Mio ?? throw new InvalidOperationException("No board has the terminal.");
        Terminal = new(line, ImsaiTiming.CyclesPerFrame) { UpperCase = configuration.UpperCase };
        FrontPanel.Switches = configuration.Switches;
        if (!configuration.FloppyFirmware.IsEmpty)
        {
            Floppy = new(this, configuration.FloppyFirmware.Span, configuration.FloppyDrives);
        }
    }

    /// <summary>
    ///  Gets the SIO 2, or null when the MIO is in its place.
    /// </summary>
    public ImsaiSio2? Sio { get; }

    /// <summary>
    ///  Gets the MIO, or null without one.
    /// </summary>
    public ImsaiMio? Mio { get; }

    /// <summary>
    ///  Gets the LIF line printer interface, or null without one.
    /// </summary>
    public ImsaiLinePrinter? Printer { get; }

    /// <summary>
    ///  Gets the VIO-C video board, or null without one.
    /// </summary>
    public ImsaiVio? Vio { get; }

    /// <summary>
    ///  Gets the terminal, on one of the SIO 2's channels or the MIO's serial port.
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
        if (address < _ramSize)
        {
            Deposit(address, value);
        }
        else if (Area(address) == ImsaiMemoryArea.VioScreen)
        {
            Vio?.Write(address - ImsaiVio.BaseAddress, value);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The FIF writes the computer's memory this way too, so neither it nor the panel reaches the VIO-C.
    ///  </para>
    /// </remarks>
    public void Deposit(ushort address, byte value)
    {
        if (address < _ramSize && Protection?.Allows(address) != false) { _memory[address] = value; }
    }

    /// <summary>
    ///  Writes RAM, past the write protection, or the VIO-C's screen for a debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Poke(ushort address, byte value)
    {
        if (address < _ramSize)
        {
            _memory[address] = value;
        }
        else
        {
            Write(address, value);
        }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => _memory[address];

    /// <summary>
    ///  Gets what backs an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public ImsaiMemoryArea Area(ushort address)
    {
        if (address < _ramSize) { return ImsaiMemoryArea.Ram; }
        if (Vio is null || address < ImsaiVio.BaseAddress) { return ImsaiMemoryArea.None; }
        return address < ImsaiVio.BaseAddress + ImsaiVio.ScreenSize
            ? ImsaiMemoryArea.VioScreen
            : ImsaiMemoryArea.VioFirmware;
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        if (FrontPanel.DrivesData) { return FrontPanel.DataOut; }

        // The 8080 puts the port on both halves of the address bus. The SIO 2 decodes the low half and the panel the
        // high one, which are the same.
        byte number = (byte)port;
        if (Sio is { } sio && sio.Answers(number)) { return sio.Read(number); }
        if (Mio is { } mio && mio.Answers(number)) { return mio.Read(number); }
        if (number == ImsaiMemoryProtection.Port && Protection is { } protection) { return protection.Read(); }
        if (number == ImsaiLinePrinter.Port && Printer is { } printer) { return printer.Status; }
        return number == FrontPanelPort ? FrontPanel.HighSwitches : (byte)0xFF;
    }

    /// <inheritdoc/>
    public byte PeekPort(byte port)
    {
        if (Sio is { } sio && sio.Answers(port)) { return sio.Peek(port); }
        if (Mio is { } mio && mio.Answers(port)) { return mio.Peek(port); }
        if (port == ImsaiMemoryProtection.Port && Protection is { } protection) { return protection.Peek(); }
        if (port == ImsaiLinePrinter.Port && Printer is { } printer) { return printer.Status; }
        return port == FrontPanelPort ? FrontPanel.HighSwitches : (byte)0xFF;
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte number = (byte)port;
        if (Sio is { } sio && sio.Answers(number))
        {
            sio.Write(number, value);
        }
        else if (Mio is { } mio && mio.Answers(number))
        {
            mio.Write(number, value);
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
        else if (number == ImsaiLinePrinter.Port)
        {
            Printer?.Write(value);
        }
    }

    /// <summary>
    ///  Advances the boards one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Sio?.Tick();
        Mio?.Tick();
        Vio?.Tick();
        Printer?.Tick();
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
        if (Sio is { InterruptA: true }) { lines |= 1 << _levels.SerialA; }
        if (Sio is { InterruptB: true }) { lines |= 1 << _levels.SerialB; }
        board.Tick(processor, lines);
    }

    /// <summary>
    ///  EXTERNAL CLEAR: resets the interface boards alone.
    /// </summary>
    internal void ExternalClear()
    {
        Sio?.Reset();
        Mio?.Reset();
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
        Vio?.Reset();
        ProgrammedOutput = 0;
        FrontPanel.Reset(stops: true);
    }
}
