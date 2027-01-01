// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I80286;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM Personal Computer AT's system board: what the 80286 reads and writes, two DMA and two interrupt
///  controllers, the 8254 timer, the battery's clock and the keyboard controller.
/// </summary>
/// <remarks>
///  <para>
///   From IBM's <i>Personal Computer AT Technical Reference</i> (1502494, March 1984). RAM is at 0 and from
///   <c>100000h</c>, and the 64K of ROM at <c>F0000h</c> and again at <c>FF0000h</c>. The keyboard controller can hold
///   the processor's address line 20 low, which gives programs the 8088's wraparound at a megabyte.
///  </para>
///  <para>
///   A bus cycle of RAM or ROM has one wait state. On the 8-bit part of the board or its channel, and where nothing
///   answers, a byte has four and a word's two bytes ten between them. A DMA cycle is five clocks of
///   the 8237s, which run at half the processor's rate, and a refresh five of the processor's.
///  </para>
///  <para>
///   A clone's channel has a clock of its own (<see cref="AtOptions.ChannelClockHertz"/>), as the NEAT chipset's
///   external mode has: Chips and Technologies' <i>CS8221 New Enhanced AT (NEAT) Data Book</i>, October 1987, sections
///   1.2 and 1.3. RAM and ROM are the board's, with one of the processor's wait states (register <c>6Bh</c>, bit 5). A
///   cycle of the channel, a refresh and the 8237s take the time that they take in an AT with a processor at the
///   channel's clock, in whole clocks (section 1.3.1 has the AT's wait states, which register <c>62h</c> can set).
///  </para>
///  <para>
///   The display adapters and the diskette adapter are the PC's, whose clock is 4.77 MHz, so they run on that clock
///   here, beside the processor's. The speaker and the timer do too.
///  </para>
///  <para>
///   Known limits: memory has no parity errors and no card reports one, so the NMI never comes; there is no 80287, and
///   DMA channels other than the diskette's have no device, so the second 8237's move nothing, and nor does a transfer
///   from memory to memory. A clone has no page mode, no slower ROM, no clocks lost between its two sides and none of the
///   chipset's registers.
///  </para>
/// </remarks>
public sealed partial class AtBus : ISignaledBus<uint, ushort, I80286BusAccess>
{
    private const uint AddressMask = 0xFF_FFFF;
    private const uint ExtendedStart = 0x10_0000;
    private const uint RomStart = 0x0F_0000;
    private const uint HighRomStart = 0xFF_0000;
    private const uint AddressLine20 = 0x10_0000;

    // The wait states of the board's memory, in the processor's clocks, and the AT's of its channel, in the channel's.
    private const int BoardWaits = 1;
    private const int WordWaits = 1;
    private const int ByteWaits = 4;
    private const int SplitWaits = 10;

    // A bus cycle's clocks without wait states.
    private const int CycleClocks = 2;

    // The channel's wait states, in the processor's clocks.
    private readonly int _wordWaits;
    private readonly int _byteWaits;
    private readonly int _splitWaits;

    private readonly byte[] _ram;
    private readonly byte[] _extended;
    private readonly byte[] _rom;
    private readonly PcCards _channel;
    private IPcCard[] Cards => _channel.Slots;
    private readonly Dma8237 _dma = new();
    private readonly Dma8237 _secondDma = new();
    private readonly byte[] _pages = new byte[16];
    private byte _portB;
    private byte _diskShortcut;
    private bool _hasDiskShortcut;
    private int _clockAddress;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has.</param>
    /// <param name="cards">The cards in its slots.</param>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have what the options say.</exception>
    internal AtBus(AtRoms roms, AtOptions options, PcCards cards)
    {
        if (options.RamKilobytes is not (256 or 512 or 640))
        {
            throw new ArgumentOutOfRangeException(
                nameof(options),
                options.RamKilobytes,
                "An AT has 256, 512 or 640 KB of RAM below the display adapter.");
        }

        if (options.ExtendedKilobytes is < 0 or > AtOptions.MostExtendedKilobytes || options.ExtendedKilobytes % 512 != 0)
        {
            throw new ArgumentOutOfRangeException(
                nameof(options),
                options.ExtendedKilobytes,
                "An AT has up to 14,848 KB of RAM above the first megabyte, in steps of 512.");
        }

        ArgumentOutOfRangeException.ThrowIfLessThan(options.ClockHertz, PcTiming.ClockHertz, nameof(options));
        ArgumentOutOfRangeException.ThrowIfZero(options.Drives.Count, nameof(options));
        int channelHertz = options.ChannelClockHertz ?? options.ClockHertz;
        ArgumentOutOfRangeException.ThrowIfLessThan(channelHertz, PcTiming.ClockHertz, nameof(options));
        ArgumentOutOfRangeException.ThrowIfGreaterThan(channelHertz, options.ClockHertz, nameof(options));
        _wordWaits = ChannelClocks(WordWaits + CycleClocks) - CycleClocks;
        _byteWaits = ChannelClocks(ByteWaits + CycleClocks) - CycleClocks;
        _splitWaits = ChannelClocks(SplitWaits + CycleClocks) - CycleClocks;
        _refreshClocks = ChannelClocks(RefreshClocks) - HoldReleaseClocks;

        // Whole clocks, so a clone's 8237s run at 4 MHz, or 4.17 at 25 MHz.
        _dmaPeriod = _dmaPhase = options.ClockHertz * DmaDivisor / channelHertz;
        _channelStep = (long)PcTiming.Clock.Numerator;
        _channelPeriod = (long)PcTiming.Clock.Denominator * options.ClockHertz;
        _crystalPeriod = options.ClockHertz;
        _ram = new byte[options.RamKilobytes * 1024];

        // The top 128K of the 16 megabytes is the ROM's, and the BIOS looks for no memory there.
        _extended = new byte[options.ExtendedKilobytes * 1024];
        _rom = roms.System.ToArray();
        _channel = cards;
        cards.SetWake(WakeAdapters);
        Diskettes = new([.. options.Drives]);
        FixedDisks = new(WriteFixedDiskTypes);
        Keyboard = new(options.ClockHertz)
        {
            Jumpers = JumpersOf(options)
        };

        // The typist waits for a keyboard that tests itself, or that a program has turned off.
        AtKeyboard keyboard = Keyboard.Keyboard;
        Typing = new(options.ClockHertz, () => keyboard.TakesKeys ? keyboard.Pending : 1, keyboard.SetKey, Peek);
        Typing.Wake = Keyboard.Wake = keyboard.Wake = WakeInputs;
        Interrupts.Attach(2, SecondInterrupts);
        AtConfiguration.Write(Clock, options);
        Clock.SetTime(options.StartTime ?? DateTime.Now);
        WritePortB(value: 0);

        // The processor's clocks that the channel's take, a part of one as a whole.
        int ChannelClocks(int clocks) => (int)((((long)clocks * options.ClockHertz) + channelHertz - 1) / channelHertz);
    }

    /// <summary>
    ///  Gets the RAM below the display adapter.
    /// </summary>
    public ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Gets the RAM from the first megabyte up.
    /// </summary>
    public ReadOnlySpan<byte> ExtendedRam => _extended;

    /// <summary>
    ///  Gets the first 8237, of channels 0 to 3, which move bytes.
    /// </summary>
    public Dma8237 Dma => ExposeDma(_dma);

    /// <summary>
    ///  Gets the second 8237, of channels 4 to 7: the first one's, and three that move words.
    /// </summary>
    public Dma8237 SecondDma => ExposeDma(_secondDma);

    /// <summary>
    ///  Gets the first 8259, of interrupts 0 to 7.
    /// </summary>
    public Pic8259 Interrupts { get; } = new();

    /// <summary>
    ///  Gets the second 8259, of interrupts 8 to 15, on the first one's line 2.
    /// </summary>
    public Pic8259 SecondInterrupts { get; } = new(isMaster: false);

    /// <summary>
    ///  Gets the 8254.
    /// </summary>
    public Pit8253 Timer { get; } = new(is8254: true);

    /// <summary>
    ///  Gets the battery's clock, whose memory holds what the machine has.
    /// </summary>
    public Mc146818 Clock { get; } = new() { IsValid = true };

    /// <summary>
    ///  Gets the keyboard controller, with the keyboard.
    /// </summary>
    public AtKeyboardController Keyboard { get; }

    /// <summary>
    ///  Gets the typist, for text from the host.
    /// </summary>
    public PcTyping Typing { get; }

    /// <summary>
    ///  Gets the speaker.
    /// </summary>
    public PcSpeaker Speaker { get; } = new();

    /// <summary>
    ///  Gets the diskette drive adapter.
    /// </summary>
    public AtDisketteAdapter Diskettes { get; }

    /// <summary>
    ///  Gets the same adapter's fixed disk half.
    /// </summary>
    public AtFixedDiskAdapter FixedDisks { get; }

    /// <summary>
    ///  Gets or sets whether port <c>E0h</c> is there, which only Retrocore has: while its bit 0 is set, the disks' turns
    ///  and the heads' moves take almost no time. Retrocore's own BIOS sets it while <c>INT 13h</c> runs, so a program that
    ///  drives the controllers itself finds the disks as they are.
    /// </summary>
    public bool HasDiskShortcut
    {
        get => _hasDiskShortcut;
        set
        {
            _hasDiskShortcut = value;
            WriteDiskShortcut(_diskShortcut);
        }
    }

    /// <summary>
    ///  Gets whether port <c>70h</c>'s bit 7 lets the NMI through.
    /// </summary>
    public bool IsNmiEnabled { get; private set; }

    /// <summary>
    ///  Gets the last byte written to port <c>80h</c>, where the BIOS says which of its tests it has come to.
    /// </summary>
    public byte Checkpoint => _pages[0];

    /// <summary>
    ///  Gets what is at an address.
    /// </summary>
    /// <param name="address">The address, of which 24 bits count.</param>
    /// <returns>The area.</returns>
    public PcMemoryArea AreaAt(uint address)
    {
        address &= AddressMask;
        if (IsRam(address)) { return PcMemoryArea.Ram; }
        if (IsRom(address)) { return PcMemoryArea.Rom; }
        return CardAt(address)?.AreaAt(address) ?? PcMemoryArea.Empty;
    }

    /// <summary>
    ///  Reads memory with no side effect, as if address line 20 were let through.
    /// </summary>
    /// <param name="address">The address, of which 24 bits count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address)
    {
        address &= AddressMask;
        return CardAt(address) is { } card ? card.PeekMemory(address) : ReadBoard(address);
    }

    /// <summary>
    ///  Writes RAM or a card's memory for a debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Poke(uint address, byte value) => WriteMemory(address & AddressMask, value);

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I80286BusAccess>.Read(uint address, I80286BusAccess access, out ushort value)
    {
        if (access.Cycle == I80286BusCycle.InterruptAcknowledge)
        {
            value = Interrupts.Acknowledge();
            return Start(_byteWaits, isPort: true, address, word: null);
        }

        bool isPort = access.IsPort;
        address = isPort ? address & 0xFFFF : Gate(address);
        if (isPort && access.IsWord && IsFixedDiskData(address))
        {
            value = FixedDisks.ReadData(isWord: true);
            return Start(_wordWaits, isPort, address, word: null);
        }

        value = isPort ? ReadPort((int)address) : ReadMemory(address);
        if (access.IsWord)
        {
            value |= (ushort)((isPort ? ReadPort((int)address + 1) : ReadMemory(address + 1)) << 8);
        }

        return Start(WaitsOf(address, access), isPort, address, word: null, access.IsWord);
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, I80286BusAccess>.Write(uint address, I80286BusAccess access, ushort value)
    {
        switch (access.Cycle)
        {
            case I80286BusCycle.IoWrite:
                address &= 0xFFFF;
                if (access.IsWord && IsFixedDiskData(address))
                {
                    FixedDisks.WriteData(value, isWord: true);
                    return Start(_wordWaits, isPort: true, address, word: null);
                }

                WritePort((int)address, (byte)value);
                if (access.IsWord) { WritePort((int)address + 1, (byte)(value >> 8)); }
                break;
            case I80286BusCycle.MemoryWrite:
                address = Gate(address);
                WriteMemory(address, (byte)value);
                if (access.IsWord) { WriteMemory(address + 1, (byte)(value >> 8)); }
                break;
            default:
                return default;
        }

        return Start(WaitsOf(address, access), access.IsPort, address, value, access.IsWord);
    }

    private Dma8237 ExposeDma(Dma8237 controller)
    {
        // A caller can keep the chip and later change its pins without going through the bus.
        _dmaExposed = true;
        _dmaAwake = true;
        return controller;
    }

    // The keyboard controller's inputs: 10h for 512K on the board, 20h for no manufacturing jumper, and 40h for a
    // monochrome display.
    private static byte JumpersOf(AtOptions options)
    {
        int jumpers = 0x20;
        if (options.RamKilobytes > 256) { jumpers |= 0x10; }
        bool isMonochrome = options.Adapter == PcAdapter.Mda
            || options is { Adapter: PcAdapter.Ega, EgaMonitor: EgaMonitor.Monochrome }
            || options is { Adapter: PcAdapter.Vga, VgaMonitor: VgaMonitor.Monochrome };

        if (isMonochrome) { jumpers |= 0x40; }
        return (byte)jumpers;
    }

    // The one 16-bit port of the channel's cards.
    private static bool IsFixedDiskData(uint port) => (port & 0x3FF) == 0x1F0;

    private void WriteFixedDiskTypes() =>
        AtConfiguration.WriteFixedDisks(Clock, FixedDisks.Drives[0].Type, FixedDisks.Drives[1].Type);

    // The ROM at the top is there whatever the gate does, as a reset starts in it. The manual doesn't say how.
    private uint Gate(uint address) =>
        Keyboard.IsA20Enabled || address >= HighRomStart ? address : address & ~AddressLine20;

    private bool IsRam(uint address) => address < _ram.Length || address - ExtendedStart < _extended.Length;

    private static bool IsRom(uint address) => address is >= RomStart and < ExtendedStart or >= HighRomStart;

    private int WaitsOf(uint address, I80286BusAccess access)
    {
        bool isWide = !access.IsPort && (IsRam(address) || IsRom(address));
        return isWide ? BoardWaits : access.IsWord ? _splitWaits : _byteWaits;
    }

    // The card that holds a cycle at one of its ports.
    private IPcCard? PortCardAt(int port)
    {
        if (port < 0x100) { return null; }
        foreach (IPcCard card in Cards)
        {
            if (card.HasPort(port) && card.SelectPort(port)) { return card; }
        }

        return null;
    }

    // Cards see 20 address lines, and the board tells them when the others are 0.
    private IPcCard? CardAt(uint address)
    {
        if (address >= RomStart || address < _ram.Length) { return null; }
        foreach (IPcCard card in Cards)
        {
            if (card.AreaAt(address) != PcMemoryArea.Empty) { return card; }
        }

        return null;
    }

    private byte ReadBoard(uint address)
    {
        if (address < _ram.Length) { return _ram[address]; }
        if (IsRom(address)) { return _rom[address & 0xFFFF]; }
        uint extended = address - ExtendedStart;
        return extended < _extended.Length ? _extended[extended] : (byte)0xFF;
    }

    private byte ReadMemory(uint address) =>
        CardAt(address) is { } card ? card.ReadMemory(address) : ReadBoard(address);

    private void WriteMemory(uint address, byte value)
    {
        uint extended = address - ExtendedStart;
        if (address < _ram.Length)
        {
            _ram[address] = value;
        }
        else if (extended < _extended.Length)
        {
            _extended[extended] = value;
        }
        else
        {
            CardAt(address)?.WriteMemory(address, value);
        }
    }

    // The board has the ports below 100h. The cards get the whole address of the others, of which most see ten bits, as
    // the disks do.
    private byte ReadPort(int port)
    {
        if (port >= 0x100)
        {
            if ((port & 0x3F8) == 0x3F0) { return Diskettes.ReadPort(port); }
            if ((port & 0x3F8) == 0x1F0) { return FixedDisks.ReadPort(port); }
            foreach (IPcCard card in Cards)
            {
                if (card.HasPort(port)) { return card.ReadPort(port); }
            }

            return 0xFF;
        }

        switch (port >> 4)
        {
            case 0x0 or 0x1:
                return _dma.Read(port & 0x0F);
            case 0x2 or 0x3:
                return Interrupts.Read(port & 1);
            case 0x4 or 0x5:
                return Timer.Read(port & 3);
            case 0x6:
                return (port & 1) != 0 ? PortB : Keyboard.Read(isStatus: (port & 4) != 0);
            case 0x7:
                return (port & 1) != 0 ? ReadClock() : (byte)0xFF;
            case 0x8 or 0x9:
                return _pages[port & 0x0F];
            case 0xA or 0xB:
                return SecondInterrupts.Read(port & 1);
            case 0xC or 0xD:
                return _secondDma.Read((port >> 1) & 0x0F);
            default:
                return 0xFF;
        }
    }

    // A read may end the interrupt, and the next may come before the clock's next tick would show that.
    private byte ReadClock()
    {
        byte value = Clock.Read(_clockAddress);
        SecondInterrupts.SetRequest(0, Clock.Interrupt);
        return value;
    }

    private void WritePort(int port, byte value)
    {
        if (port >= 0x100)
        {
            if ((port & 0x3F8) == 0x3F0)
            {
                Diskettes.WritePort(port, value);
                if ((port & 0x3FF) == 0x3F6) { FixedDisks.WriteControl(value); }
                return;
            }

            if ((port & 0x3F8) == 0x1F0)
            {
                FixedDisks.WritePort(port, value);
                return;
            }

            foreach (IPcCard card in Cards)
            {
                if (!card.HasPort(port)) { continue; }

                // A guest strobe resets the printer's divider; first account for clocks before the write.
                if (card is PcPrinterAdapter or Mda) { CatchUpAdapters(); }
                card.WritePort(port, value);
            }

            return;
        }

        switch (port >> 4)
        {
            case 0x0 or 0x1:
                _dmaAwake = true;
                _dma.Write(port & 0x0F, value);
                break;
            case 0x2 or 0x3:
                Interrupts.Write(port & 1, value);
                break;
            case 0x4 or 0x5:
                Timer.Write(port & 3, value);
                break;
            case 0x6 when (port & 1) != 0:
                WritePortB(value);
                break;
            case 0x6:
                Keyboard.Write(isCommand: (port & 4) != 0, value);
                break;
            case 0x7 when (port & 1) != 0:
                Clock.Write(_clockAddress, value);
                SecondInterrupts.SetRequest(0, Clock.Interrupt);
                break;
            case 0x7:
                _clockAddress = value & (Mc146818.Size - 1);
                IsNmiEnabled = (value & 0x80) == 0;
                break;
            case 0x8 or 0x9:
                _pages[port & 0x0F] = value;
                break;
            case 0xA or 0xB:
                SecondInterrupts.Write(port & 1, value);
                break;
            case 0xC or 0xD:
                _dmaAwake = true;
                _secondDma.Write((port >> 1) & 0x0F, value);
                break;
            case 0xE when port == 0xE0:
                WriteDiskShortcut(value);
                break;
        }
    }

    private void WriteDiskShortcut(byte value)
    {
        _diskShortcut = value;
        Diskettes.IsQuick = FixedDisks.IsQuick = _hasDiskShortcut && (value & 1) != 0;
    }

    /// <summary>
    ///  Gets port <c>61h</c>: what was written to bits 0 to 3, a bit that each refresh turns over, and the timer's
    ///  third output. Bits 6 and 7 would say that memory had an error.
    /// </summary>
    public byte PortB => (byte)(_portB | (_refreshToggle ? 0x10 : 0) | (Timer.Output(2) ? 0x20 : 0));

    private void WritePortB(byte value)
    {
        _portB = (byte)(value & 0x0F);
        Timer.SetGate(2, (value & 0x01) != 0);
        Speaker.IsDriven = (value & 0x02) != 0 && Timer.Output(2);
    }
}
