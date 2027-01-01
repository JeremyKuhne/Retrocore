// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The system board of an IBM PC or a PC XT, but for the processor: its memory and ports, the interrupt controller, the
///  timer, the 8255, the keyboard's register and the speaker, and the cards in its slots.
/// </summary>
/// <remarks>
///  <para>
///   From "System Board" and its diagrams for the 64/256K board in the <i>IBM Personal Computer Technical Reference</i>
///   (April 1983). The board decodes ten bits of a port's address. Each of its chips answers to 32 ports below <c>100h</c>
///   and sees only some of the lowest five bits, so its registers are there more than once: the 8237 from <c>00h</c>, the
///   8259 from <c>20h</c>, the 8253 from <c>40h</c>, the 8255 from <c>60h</c>, the DMA page registers from <c>80h</c>
///   and the NMI's mask from <c>A0h</c>. Nothing drives the bus at the other addresses, and a read there gives
///   <c>FFh</c>.
///  </para>
///  <para>
///   The XT's board, from the same parts of the <i>IBM Personal Computer XT Technical Reference</i> (April 1983), differs
///   in its 64K of ROM, its one block of switches, which port C reads in two halves, and the cassette port that it
///   doesn't have: port C has the speaker's line in its place. Its logic for waits and DMA is the IBM PC's, but for
///   one input: a DMA cycle can start during the processor's halt cycle, which here it waits out.
///  </para>
///  <para>
///   Memory has no parity errors, so the NMI, which reports them, never comes. There is no 8087.
///  </para>
/// </remarks>
public sealed partial class PcBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    private const uint RomStart = 0xF0000;
    private const uint BasicStart = 0xF6000;
    private const uint BiosStart = 0xFE000;

    private readonly byte[] _ram;
    private readonly byte[] _rom = new byte[0x100000 - RomStart];
    private readonly uint _romStart;
    private readonly bool _isXt;
    private readonly PcCards _channel;
    private IPcCard[] Cards => _channel.Slots;
    private readonly PcSwitches _switches;
    private readonly byte[] _pages = new byte[4];

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has.</param>
    /// <param name="cards">The cards in its slots.</param>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have what the options say.</exception>
    internal PcBus(PcRoms roms, PcOptions options, PcCards cards)
    {
        _switches = PcSwitches.For(options);
        _ram = new byte[options.RamKilobytes * 1024];
        _rom.AsSpan().Fill(0xFF);
        roms.Basic.Span.CopyTo(_rom.AsSpan((int)(BasicStart - RomStart)));
        roms.Bios.Span.CopyTo(_rom.AsSpan(_rom.Length - roms.Bios.Length));
        _isXt = options.Model == PcModel.Ibm5160;
        _romStart = roms.Basic.IsEmpty ? 0x100000 - (uint)roms.Bios.Length : BasicStart;
        _channel = cards;
        FixedDisks = cards.FixedDisks;
        Diskettes = new([.. options.Drives]);
        Keyboard = new(options.Keyboard);
        Typing = new(PcTiming.ClockHertz, () => Keyboard.Pending, Keyboard.SetKey, Peek);
        Action wake = WakeAdapters;
        Keyboard.Wake = Typing.Wake = Cassette.Wake = wake;
        cards.SetWake(wake);
        Parallel.PortBInput = 0xFF;
        UpdatePortB();
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Gets the 8237.
    /// </summary>
    public Dma8237 Dma { get; } = new();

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
    ///  Gets the keyboard.
    /// </summary>
    public PcKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the typist.
    /// </summary>
    public PcTyping Typing { get; }

    /// <summary>
    ///  Gets the speaker.
    /// </summary>
    public PcSpeaker Speaker { get; } = new();

    /// <summary>
    ///  Gets the recorder on the cassette port.
    /// </summary>
    public PcCassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the diskette drive adapter.
    /// </summary>
    public PcDisketteAdapter Diskettes { get; }

    /// <summary>
    ///  Gets the fixed disk adapter, or null without one.
    /// </summary>
    public XtFixedDiskAdapter? FixedDisks { get; }

    /// <summary>
    ///  Gets whether port <c>A0h</c> lets the NMI through.
    /// </summary>
    public bool IsNmiEnabled { get; private set; }

    /// <summary>
    ///  Gets what is at an address.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <returns>The area.</returns>
    public PcMemoryArea AreaAt(uint address)
    {
        address &= 0xFFFFF;
        if (address < _ram.Length) { return PcMemoryArea.Ram; }
        if (address >= _romStart) { return PcMemoryArea.Rom; }
        return CardAt(address) is { } card ? card.AreaAt(address) : PcMemoryArea.Empty;
    }

    /// <summary>
    ///  Reads memory with no side effect.
    /// </summary>
    /// <param name="address">The address, of which 20 bits count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address)
    {
        address &= 0xFFFFF;
        if (address < _ram.Length) { return _ram[address]; }
        if (address >= RomStart) { return _rom[address - RomStart]; }
        return CardAt(address)?.PeekMemory(address) ?? 0xFF;
    }

    /// <summary>
    ///  Writes RAM or a card's memory for a debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Poke(uint address, byte value) => WriteMemory(address & 0xFFFFF, value);

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I8086BusAccess>.Read(uint address, I8086BusAccess access, out ushort value)
    {
        value = access.Cycle switch
        {
            I8086BusCycle.InterruptAcknowledge => Interrupts.Acknowledge(),
            I8086BusCycle.IoRead => ReadPort((int)address & 0xFFFF),
            _ => ReadMemory(address)
        };

        return default;
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I8086BusAccess>.Write(uint address, I8086BusAccess access, ushort value)
    {
        switch (access.Cycle)
        {
            case I8086BusCycle.IoWrite:
                _portWrite = ((int)address & 0xFFFF) | ((byte)value << 16);
                break;
            case I8086BusCycle.MemoryWrite:
                WriteMemory(address, (byte)value);
                break;
        }

        return default;
    }

    // The board decodes ten bits. The cards get the whole address, of which most see ten bits too.
    private static bool IsBoardPort(int port) => (port & 0x300) == 0;

    // The card that holds a cycle at one of its ports.
    private IPcCard? PortCardAt(int port)
    {
        if (IsBoardPort(port)) { return null; }
        foreach (IPcCard card in Cards)
        {
            if (card.HasPort(port) && card.SelectPort(port)) { return card; }
        }

        return null;
    }

    private IPcCard? CardAt(uint address)
    {
        foreach (IPcCard card in Cards)
        {
            if (card.AreaAt(address) != PcMemoryArea.Empty) { return card; }
        }

        return null;
    }

    private byte ReadMemory(uint address)
    {
        if (address < _ram.Length) { return _ram[address]; }
        if (address >= RomStart) { return _rom[address - RomStart]; }
        return CardAt(address)?.ReadMemory(address) ?? 0xFF;
    }

    private void WriteMemory(uint address, byte value)
    {
        if (address < _ram.Length)
        {
            _ram[address] = value;
        }
        else if (address < RomStart)
        {
            CardAt(address)?.WriteMemory(address, value);
        }
    }

    private byte ReadPort(int port)
    {
        if (!IsBoardPort(port))
        {
            if ((port & 0x3F8) == 0x3F0) { return Diskettes.ReadPort(port); }
            foreach (IPcCard card in Cards)
            {
                if (!card.HasPort(port)) { continue; }
                WakeAdapters();
                return card.ReadPort(port);
            }

            return 0xFF;
        }

        switch ((port & 0xFF) >> 5)
        {
            case 0:
                return Dma.Read(port & 0x0F);
            case 1:
                return Interrupts.Read(port & 1);
            case 2:
                return Timer.Read(port & 3);
            case 3:
                // While the keyboard's register is cleared, the IBM PC's switches are in its place, and nothing in the XT.
                Parallel.PortAInput = (Parallel.PortB & 0x80) == 0 ? Keyboard.Data : _isXt ? (byte)0xFF : _switches.First;
                Parallel.PortCInput = PortC;
                return Parallel.Read(port & 3);
            default:
                return 0xFF;
        }
    }

    private void WritePort(int port, byte value)
    {
        if (!IsBoardPort(port))
        {
            if ((port & 0x3F8) == 0x3F0)
            {
                Diskettes.WritePort(port, value);
                return;
            }

            foreach (IPcCard card in Cards)
            {
                if (!card.HasPort(port)) { continue; }
                // A printer strobe starts its pulse at this clock, not at the start of sleep.
                CatchUpAdapters();
                WakeAdapters();
                card.WritePort(port, value);
            }

            return;
        }

        switch ((port & 0xFF) >> 5)
        {
            case 0:
                Dma.Write(port & 0x0F, value);
                break;
            case 1:
                Interrupts.Write(port & 1, value);
                break;
            case 2:
                // A count loads on a whole pulse of the timer's clock, so one written while it is high waits for the next.
                _timerWrite = (port & 3) | (value << 16);
                if (!IsTimerClockHigh) { WriteTimer(); }
                break;
            case 3:
                WakeAdapters();
                Parallel.Write(port & 3, value);
                UpdatePortB();
                break;
            case 4:
                _pages[port & 3] = (byte)(value & 0x0F);
                break;
            case 5:
                IsNmiEnabled = (value & 0x80) != 0;
                break;
        }
    }

    // Port B bit 2 chooses between the second block's first four switches and its fifth. The cassette's input follows
    // the timer's output, inverted, while its motor is off, and the recorder's while it is on. In the XT, bit 3 chooses
    // between the one block's halves, and the speaker's line, low while it is driven, is in the cassette's place.
    private byte PortC
    {
        get
        {
            byte portB = Parallel.PortB;
            bool timer = Timer.Output(2);
            if (_isXt)
            {
                int half = (portB & 0x08) != 0 ? _switches.First >> 4 : _switches.First & 0x0F;
                return (byte)(half | (Speaker.IsDriven ? 0 : 0x10) | (timer ? 0x20 : 0));
            }

            int switches = (portB & 0x04) != 0 ? _switches.Second & 0x0F : (_switches.Second >> 4) | 0x0E;
            bool cassette = Cassette.Motor ? Cassette.Input : !timer;
            return (byte)(switches | (cassette ? 0x10 : 0) | (timer ? 0x20 : 0));
        }
    }

    private void UpdatePortB()
    {
        byte portB = Parallel.PortB;
        Timer.SetGate(2, (portB & 0x01) != 0);
        Speaker.IsDriven = (portB & 0x02) != 0 && Timer.Output(2);
        Cassette.Motor = !_isXt && (portB & 0x08) == 0;
        Keyboard.HoldClock = (portB & 0x40) == 0;
        Keyboard.Clear = (portB & 0x80) != 0;
    }
}
