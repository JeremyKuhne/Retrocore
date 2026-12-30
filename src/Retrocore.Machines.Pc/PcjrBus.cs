// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's system board, but for the processor: its memory and ports, and the wait states that each asks for.
/// </summary>
/// <remarks>
///  <para>
///   From "System Board" and its diagrams in the <i>IBM PCjr Technical Reference</i> (November 1983). Memory: 64K or
///   128K of RAM from <c>00000h</c>, 64K being there twice; a window on 16K of it at <c>B8000h</c>, there twice; the
///   cartridges from <c>D0000h</c>; and the BIOS and Cassette BASIC at <c>F0000h</c>.
///  </para>
///  <para>
///   The board decodes ten bits of a port's address, and each chip answers to eight ports or more: the 8259 from
///   <c>20h</c>, the 8253 from <c>40h</c>, the 8255 from <c>60h</c>, the NMI's port from <c>A0h</c>, the SN76496 from
///   <c>C0h</c>, the diskette adapter from <c>F0h</c>, the joysticks from <c>200h</c>, the serial port from <c>2F8h</c>
///   and the video from <c>3D0h</c>. There is no DMA. An address or a port where nothing answers reads <c>FFh</c>.
///  </para>
///  <para>
///   ROM takes the 8088's four clocks. A port takes two wait states more, and a write to the sound chip as many as its
///   32 clocks need; a read there, where the chip never answers, stops the processor until a reset. All RAM is the
///   video's too. Of the three RAM cycles in 16 dots of the 14.31818 MHz clock the processor has one, so that a cycle
///   waits for that place and then for the RAM's 350 ns: up to five wait states. The manual gives the average, two, and
///   the 1.1 µs from one place to the next, but not where in the 6845's character the place is, which is taken here to
///   be the start of every 16 dots since the machine was turned on.
///  </para>
/// </remarks>
public sealed class PcjrBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    // The dots from one of the processor's places at the RAM to the next.
    private const int DotsPerTurn = 16;

    // The RAM's 350 ns.
    private const int RamCycleDots = 5;

    private const int PortWaits = 2;
    private const byte OpenBus = 0xFF;
    private const uint RamSpace = 0x20000;
    private const uint WindowStart = 0xB8000;
    private const uint WindowEnd = 0xC0000;

    private const int TimerLine = 0;
    private const int SerialLine = 3;
    private const int VerticalSyncLine = 5;
    private const int DisketteLine = 6;
    private const int PrinterLine = 7;

    // Port A0h.
    private const int NmiEnable = 0x80;
    private const int InfraredTest = 0x40;
    private const int Timer1FromTimer0 = 0x20;

    // How long the receiver takes one burst of the 40 kHz carrier for the next: its output is high from a burst's first
    // edge to four periods after the last.
    private const int CarrierClocks = PcTiming.ClockHertz / 10_000;

    private readonly byte[] _ram;
    private readonly byte[] _rom;
    private readonly PcjrCartridge?[] _cartridges = new PcjrCartridge?[2];
    private readonly PcPrinterAdapter? _printer;

    // A port being written, with the byte above it, or -1. A chip takes the byte as the command ends, in T4: the BIOS's
    // video test counts on an interrupt that a write lets through coming too late for the instruction's end.
    private int _portWrite = -1;

    private int _turnDots;
    private int _timerClocks;
    private byte _nmiControl;
    private bool _keyboardData;
    private bool _keyboardLatch;
    private bool _timer2Output;
    private int _carrier;
    private bool _adaptersAwake = true;
    private ulong _asleepClocks;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has.</param>
    /// <exception cref="ArgumentOutOfRangeException">There can't be that much RAM.</exception>
    internal PcjrBus(PcjrRoms roms, PcjrOptions options)
    {
        if (options.RamKilobytes is not (64 or 128))
        {
            throw new ArgumentOutOfRangeException(nameof(options), "The PCjr's RAM is 64K or 128K.");
        }

        _ram = new byte[options.RamKilobytes * 1024];
        _rom = roms.Bios.ToArray();
        Video = new(_ram, roms.Characters.Span);
        Diskette = options.HasDisketteDrive ? new() : null;
        _printer = options.HasPrinterAttachment ? new() : null;
        Typing = new(
            PcTiming.ClockHertz,
            () => IsKeyboardHeard ? Keyboard.Pending : 1,
            (key, down) => Keyboard.SetKey(key, down),
            Peek,
            KeyOf);

        Action wake = WakeAdapters;
        Keyboard.Wake = Typing.Wake = Joysticks.Wake = Cassette.Wake = wake;
        Serial.SetWake(wake);
        if (_printer is { } printer) { printer.Printer.Port.Wake = wake; }

        Timer.SetGate(0, level: true);
        Timer.SetGate(1, level: true);
        Reset();
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public PcjrVideo Video { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public PcjrSound Sound { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public PcjrKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public PcTyping Typing { get; }

    /// <summary>
    ///  Gets the joysticks, which the PC's Game Control Adapter has the same way.
    /// </summary>
    public PcGameAdapter Joysticks { get; } = new();

    /// <summary>
    ///  Gets the recorder on the cassette port.
    /// </summary>
    public PcCassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the serial port.
    /// </summary>
    public PcSerialAdapter Serial { get; } = PcSerialAdapter.ForPcjr();

    /// <summary>
    ///  Gets the diskette drive adapter, or null when the machine has none.
    /// </summary>
    public PcjrDisketteAdapter? Diskette { get; }

    /// <summary>
    ///  Gets the printer port, or null when the machine has none.
    /// </summary>
    public PcPrinterPort? Printer => _printer?.Printer;

    /// <summary>
    ///  Gets the 8259.
    /// </summary>
    public Pic8259 Interrupts { get; } = new();

    /// <summary>
    ///  Gets the 8253.
    /// </summary>
    public Pit8253 Timer { get; } = new();

    /// <summary>
    ///  Gets the 8255.
    /// </summary>
    public Ppi8255 Parallel { get; } = new();

    /// <summary>
    ///  Gets the lines the processor sees in its next clock, but for READY.
    /// </summary>
    internal I8086Signals Signals =>
        (Interrupts.Interrupt ? I8086Signals.InterruptRequest : 0)
            | (_keyboardLatch && (_nmiControl & NmiEnable) != 0 ? I8086Signals.NonMaskableInterrupt : 0);

    // Whether a code that starts now reaches the NMI's routine.
    private bool IsKeyboardHeard => (_nmiControl & NmiEnable) != 0 && !_keyboardLatch;

    /// <summary>
    ///  Gets a slot's cartridge.
    /// </summary>
    /// <param name="slot">0 for the left slot, 1 for the right one.</param>
    /// <returns>The cartridge, or null when the slot is empty.</returns>
    public PcjrCartridge? Cartridge(int slot) => _cartridges[slot];

    /// <summary>
    ///  Gets where a slot's cartridge answers. The slots are the same, so one that doesn't replace the system board's
    ///  ROMs has the standard place, unless the slot before it has a cartridge there.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <returns>The address.</returns>
    public uint CartridgeAddress(int slot)
    {
        if (_cartridges[slot] is { ReplacesBase: true }) { return PcjrCartridge.BaseAddress; }
        return slot == 1 && _cartridges[0] is { ReplacesBase: false }
            ? PcjrCartridge.OptionalAddress
            : PcjrCartridge.StandardAddress;
    }

    /// <summary>
    ///  Puts a cartridge into a slot, or takes it out.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <param name="cartridge">The cartridge, or null for none.</param>
    internal void SetCartridge(int slot, PcjrCartridge? cartridge) => _cartridges[slot] = cartridge;

    /// <summary>
    ///  Gets what is at an address.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <returns>The area.</returns>
    public PcjrMemoryArea AreaAt(uint address)
    {
        address &= 0xFFFFF;
        if (address < RamSpace) { return PcjrMemoryArea.Ram; }
        if (address is >= WindowStart and < WindowEnd) { return PcjrMemoryArea.VideoWindow; }
        if (address < PcjrCartridge.OptionalAddress) { return PcjrMemoryArea.Empty; }
        for (int slot = 0; slot < _cartridges.Length; slot++)
        {
            if (_cartridges[slot] is not null && PcjrCartridge.Has(address - CartridgeAddress(slot)))
            {
                return PcjrMemoryArea.Cartridge;
            }
        }

        return address >= PcjrCartridge.BaseAddress ? PcjrMemoryArea.Rom : PcjrMemoryArea.Empty;
    }

    /// <summary>
    ///  Reads memory with no side effect.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address)
    {
        address &= 0xFFFFF;
        if (address < RamSpace) { return _ram[address & (uint)(_ram.Length - 1)]; }
        if (address is >= WindowStart and < WindowEnd) { return _ram[Video.WindowAddress((int)address)]; }
        if (address < PcjrCartridge.OptionalAddress) { return OpenBus; }
        for (int slot = 0; slot < _cartridges.Length; slot++)
        {
            if (_cartridges[slot]?[address - CartridgeAddress(slot)] is { } value) { return value; }
        }

        return address >= PcjrCartridge.BaseAddress ? _rom[address - PcjrCartridge.BaseAddress] : OpenBus;
    }

    /// <summary>
    ///  Writes memory, as the processor does; a write to ROM or to nothing is lost.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <param name="value">The byte.</param>
    internal void Poke(uint address, byte value)
    {
        address &= 0xFFFFF;
        if (address < RamSpace)
        {
            Video.WriteMemory((int)address & (_ram.Length - 1), value);
        }
        else if (address is >= WindowStart and < WindowEnd)
        {
            Video.WriteMemory(Video.WindowAddress((int)address), value);
        }
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I8086BusAccess>.Read(uint address, I8086BusAccess access, out ushort value)
    {
        switch (access.Cycle)
        {
            case I8086BusCycle.IoRead:
                value = ReadPort((int)address & 0x3FF);
                return BusResponse.AcknowledgedAfter(PortWaits);
            case I8086BusCycle.InterruptAcknowledge:
                value = Interrupts.Acknowledge();
                return BusResponse.Acknowledged;
            default:
                value = Peek(address);
                return BusResponse.AcknowledgedAfter(MemoryWaits(address));
        }
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I8086BusAccess>.Write(uint address, I8086BusAccess access, ushort value)
    {
        if (access.Cycle != I8086BusCycle.IoWrite)
        {
            Poke(address, (byte)value);
            return BusResponse.AcknowledgedAfter(MemoryWaits(address));
        }

        const int SoundWaits =
            ((PcjrSound.WriteClocks * PcjrSound.DotsPerGeneratorClock) + PcTiming.DotsPerClock - 1)
                / PcTiming.DotsPerClock;

        int port = (int)address & 0x3FF;
        _portWrite = port | (value << 16);
        return BusResponse.AcknowledgedAfter(IsSound(port) ? SoundWaits : PortWaits);
    }

    /// <summary>
    ///  Gets whether a port is the sound chip's, which holds a read of it for ever.
    /// </summary>
    /// <param name="port">The port, of which ten bits count.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsSound(int port) => (port & 0x3F8) == 0xC0;

    /// <summary>
    ///  Gets the wait states of a memory cycle whose T3 is the clock that runs now.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <returns>The wait states.</returns>
    private int MemoryWaits(uint address)
    {
        address &= 0xFFFFF;
        if (address >= RamSpace && address is not (>= WindowStart and < WindowEnd)) { return 0; }

        // The cycle asked as T2 started, and has until the end of T3 or of the last wait state.
        int turn = -(_turnDots - PcTiming.DotsPerClock) & (DotsPerTurn - 1);
        int late = turn + RamCycleDots - (2 * PcTiming.DotsPerClock);
        return late <= 0 ? 0 : (late + PcTiming.DotsPerClock - 1) / PcTiming.DotsPerClock;
    }

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port, ten bits.</param>
    /// <returns>The byte.</returns>
    internal byte ReadPort(int port)
    {
        switch (port >> 3)
        {
            case 0x20 >> 3:
                return Interrupts.Read(port & 1);
            case 0x40 >> 3:
                return Timer.Read(port & 3);
            case 0x60 >> 3:
                Parallel.PortCInput = PortC;
                return Parallel.Read(port & 3);
            case 0xA0 >> 3:
                _keyboardLatch = false;
                return OpenBus;
            case 0xF0 >> 3 or 0xF8 >> 3 when Diskette is not null:
                return Diskette.ReadPort(port);
            case 0x200 >> 3:
                return Joysticks.ReadPort(port);
            case 0x2F8 >> 3:
                return Serial.ReadPort(port);
            case 0x378 >> 3 when _printer is not null:
                return _printer.ReadPort(port);
            case 0x3D0 >> 3 or 0x3D8 >> 3:
                return Video.Read(port);
            default:
                return OpenBus;
        }
    }

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port, ten bits.</param>
    /// <param name="value">The byte.</param>
    internal void WritePort(int port, byte value)
    {
        switch (port >> 3)
        {
            case 0x20 >> 3:
                Interrupts.Write(port & 1, value);
                break;
            case 0x40 >> 3:
                Timer.Write(port & 3, value);
                break;
            case 0x60 >> 3:
                Parallel.Write(port & 3, value);
                UpdatePortB();
                break;
            case 0xA0 >> 3:
                _nmiControl = value;
                if ((value & InfraredTest) != 0) { WakeAdapters(); }
                break;
            case 0xC0 >> 3:
                Sound.Write(value);
                break;
            case 0xF0 >> 3 or 0xF8 >> 3 when Diskette is not null:
                Diskette.WritePort(port, value);
                break;
            case 0x200 >> 3:
                Joysticks.WritePort(port, value);
                break;
            case 0x2F8 >> 3:
                CatchUpAdapters();
                Serial.WritePort(port, value);
                break;
            case 0x378 >> 3 when _printer is not null:
                CatchUpAdapters();
                _printer.WritePort(port, value);
                break;
            case 0x3D0 >> 3 or 0x3D8 >> 3:
                Video.Write(port, value);
                break;
        }
    }

    /// <summary>
    ///  Runs one of the processor's clocks of everything else, once the processor has run it.
    /// </summary>
    /// <param name="state">The processor's bus state.</param>
    internal void Clock(I8086BusState state)
    {
        const int Dots = PcTiming.DotsPerClock;
        if (state == I8086BusState.T4 && _portWrite >= 0)
        {
            WritePort(_portWrite & 0x3FF, (byte)(_portWrite >> 16));
            _portWrite = -1;
        }

        _turnDots = (_turnDots + Dots) & (DotsPerTurn - 1);
        if (++_timerClocks == PcTiming.ClocksPerTimerClock)
        {
            _timerClocks = 0;
            ClockTimer();
        }

        Video.Advance(Dots);
        if (_adaptersAwake) { ClockCassette(); }
        Sound.Advance(Dots);

        // The synchronous sound sink can wake a device before it takes its clock.
        if (_adaptersAwake)
        {
            ClockAwake();
            return;
        }

        // An infrared test started on the next clock compares with this clock's output.
        _timer2Output = Timer.Output(2);
        ClockVideoAndDiskette();
        _asleepClocks++;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ClockCassette()
    {
        Cassette.Clock(Timer.Output(2));
        Sound.Cassette = Cassette.Input;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ClockAwake()
    {
        CatchUpAdapters();
        _adaptersAwake = false;
        Joysticks.Clock();
        Typing.Clock();
        ClockKeyboard();
        Serial.Clock();
        Interrupts.SetRequest(SerialLine, Serial.InterruptRequests != 0);
        ClockVideoAndDiskette();
        if (_printer is { } printer)
        {
            printer.Clock();
            Interrupts.SetRequest(PrinterLine, printer.InterruptRequests != 0);
        }

        _adaptersAwake |= Keyboard.IsActive
            || _carrier > 0
            || (_nmiControl & InfraredTest) != 0
            || Typing.Pending != 0
            || Joysticks.IsActive
            || (Cassette.Motor && Cassette.Tape is not null)
            || Sound.Cassette != Cassette.Input
            || Serial.IsActive
            || _printer?.Printer.Port.IsIdle == false;
    }

    private void ClockVideoAndDiskette()
    {
        Interrupts.SetRequest(VerticalSyncLine, Video.VerticalSync);
        if (Diskette is { } diskette)
        {
            diskette.Clock();
            Interrupts.SetRequest(DisketteLine, diskette.Interrupt);
        }
    }

    private void WakeAdapters() => _adaptersAwake = true;

    private void CatchUpAdapters()
    {
        if (_asleepClocks == 0) { return; }
        Serial.CatchUpIdle(_asleepClocks);
        _printer?.Printer.CatchUpIdle(_asleepClocks);
        _asleepClocks = 0;
    }

    /// <summary>
    ///  Takes the board's reset line, which the RAM, the timer, the interrupt controller and the sound chip don't have.
    /// </summary>
    internal void Reset()
    {
        CatchUpAdapters();
        _portWrite = -1;
        _nmiControl = 0;
        Parallel.Reset();
        UpdatePortB();
        Video.Reset();
        Serial.Reset();
        Diskette?.Reset();
        _printer?.Reset();
    }

    // The 8255's port C: no modem, whose bit is 0 for one, the diskette adapter and the memory expansion, the same, no
    // cable to the keyboard, and the keyboard's, the timer's and the cassette's lines. With the motor off, the relay
    // gives the cassette's input what the machine sends.
    private byte PortC
    {
        get
        {
            bool timer = Timer.Output(2);
            bool cassette = Cassette.Motor ? Cassette.Input : timer;
            int lines = 0x82
                | (_keyboardLatch ? 0x01 : 0)
                | (Diskette is null ? 0x04 : 0)
                | (_ram.Length < RamSpace ? 0x08 : 0)
                | (cassette ? 0x10 : 0)
                | (timer ? 0x20 : 0)
                | (_keyboardData ? 0x40 : 0);

            return (byte)lines;
        }
    }

    // Bit 0 is the gate of the timer's counter 2, bit 1 lets its wave out, bit 3 or 4 stops the cassette's motor, and
    // the sound has the others.
    private void UpdatePortB()
    {
        byte control = Parallel.PortB;
        Timer.SetGate(2, (control & 0x01) != 0);
        Cassette.Motor = (control & 0x18) == 0;
        if (Cassette.Motor && Cassette.Tape is not null) { WakeAdapters(); }
        Sound.Control = control;
        Sound.Timer = (control & 0x02) != 0 && Timer.Output(2);
    }

    // Counter 1's clock is the others', or counter 0's output, whose falling edges it counts.
    private void ClockTimer()
    {
        bool before = Timer.Output(0);
        Timer.Clock(0);
        bool after = Timer.Output(0);
        if ((_nmiControl & Timer1FromTimer0) == 0 || (before && !after)) { Timer.Clock(1); }
        Timer.Clock(2);
        Interrupts.SetRequest(TimerLine, after);
        Sound.Timer = (Parallel.PortB & 0x02) != 0 && Timer.Output(2);
    }

    // The keyboard's line rises to set the latch, which asks for the NMI. In the infrared link's test counter 2 drives a
    // diode by the receiver, which gives a high level for as long as it sees the carrier.
    private void ClockKeyboard()
    {
        Keyboard.Clock();
        bool output = Timer.Output(2);
        if (_carrier > 0) { _carrier--; }
        if ((_nmiControl & InfraredTest) != 0 && output != _timer2Output) { _carrier = CarrierClocks; }
        _timer2Output = output;
        bool data = Keyboard.Data || _carrier > 0;
        if (data && !_keyboardData) { _keyboardLatch = true; }
        _keyboardData = data;
    }

    // The characters that the PC has keys for and the PCjr gives with Alt.
    private static (PcKey Key, PcKey? With)? KeyOf(int code) => code switch
    {
        '\\' => (PcKey.Slash, PcKey.Alt),
        '`' => (PcKey.Quote, PcKey.Alt),
        '|' => (PcKey.LeftBracket, PcKey.Alt),
        '~' => (PcKey.RightBracket, PcKey.Alt),
        _ => PcTyping.Key(code)
    };
}
