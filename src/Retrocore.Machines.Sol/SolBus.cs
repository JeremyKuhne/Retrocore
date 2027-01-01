// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.S100;

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol-20 and Sol-10 memory and I/O bus: S-100 expansion RAM and slots (on the Sol-20), the onboard
///  <c>$C000</c>–<c>$CFFF</c> personality ROM, system RAM and display RAM block, the 4-<c>DBIN</c> <c>PHANTOM</c>
///  startup circuit (<c>U76</c> <c>74LS175</c> and <c>U22</c> <c>74LS136</c>), and onboard ports <c>$F8</c>–<c>$FF</c>
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.3.3 p. VIII-12, §8.5.1–§8.5.3 pp. VIII-13..22;
///  schematic <c>102002</c>, Sheets 1–3, pp. X-14..16).
/// </summary>
public sealed class SolBus : IS100Bus
{
    /// <summary>
    ///  Serial interface status (read) and control (write) port (<c>$F8</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte SerialStatusPort = 0xF8;

    /// <summary>
    ///  Serial interface data port (<c>$F9</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte SerialDataPort = 0xF9;

    /// <summary>
    ///  General system status (read) and tape/parallel control (write) port (<c>$FA</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte SystemStatusPort = 0xFA;

    /// <summary>
    ///  Cassette tape interface UART data port (<c>$FB</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte TapeDataPort = 0xFB;

    /// <summary>
    ///  Encoded keyboard data port (<c>$FC</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte KeyboardDataPort = 0xFC;

    /// <summary>
    ///  Parallel interface data port (<c>$FD</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte ParallelDataPort = 0xFD;

    /// <summary>
    ///  Display status (read) and scroll/blanking control (write) port (<c>$FE</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte DisplayControlPort = 0xFE;

    /// <summary>
    ///  Sense switch (<c>S2</c>) input port (<c>$FF</c>, Table 8-1, p. VIII-20).
    /// </summary>
    public const byte SenseSwitchPort = 0xFF;

    /// <summary>
    ///  Normal base address of the 2 KB personality module window (<c>$C000</c>–<c>$C7FF</c>, §8.3.3 p. VIII-12).
    /// </summary>
    public const ushort PersonalityBase = 0xC000;

    /// <summary>
    ///  Size of the personality module address window in bytes (2 KB).
    /// </summary>
    public const int PersonalitySize = 0x800;

    /// <summary>
    ///  Normal base address of the 1 KB onboard static system RAM (<c>$C800</c>–<c>$CBFF</c>, §8.3.3 p. VIII-12).
    /// </summary>
    public const ushort SystemRamBase = 0xC800;

    /// <summary>
    ///  Size of the onboard static system RAM in bytes (1 KB).
    /// </summary>
    public const int SystemRamSize = 0x400;

    /// <summary>
    ///  Normal base address of the 1 KB onboard display RAM (<c>$CC00</c>–<c>$CFFF</c>, §8.3.3 p. VIII-12).
    /// </summary>
    public const ushort DisplayRamBase = SolDisplay.BaseAddress;

    /// <summary>
    ///  Size of the onboard display RAM in bytes (1 KB).
    /// </summary>
    public const int DisplayRamSize = SolDisplay.RamSize;

    // Number of trailing DBIN edges after POC* during which U76 (74LS175) asserts PHANTOM (102002 Sheet 1, p. X-14).
    private const int InitialPhantomReads = 4;

    // Unused bit 5 (INT5) of port $FA floats high via U65/U66 (102002 Sheet 1, p. X-14).
    private const byte SystemStatusFloatingBit = 0x20;

    private readonly byte[] _s100Memory = new byte[0x10000];
    private readonly SolMemoryArea[] _s100Areas = new SolMemoryArea[0x100];
    private readonly IS100Card?[] _pageCards = new IS100Card?[0x100];
    private readonly IS100Card?[] _portCards = new IS100Card?[0x100];
    private readonly IS100Card[] _cards;
    private readonly byte[] _personalityRom = new byte[PersonalitySize];
    private readonly byte[] _systemRam = new byte[SystemRamSize];
    private bool _hasPortCards;

    // Set at T1 by SolMachine when a CPU memory cycle targets onboard Display RAM so T3 does not shift MEM GO by 21 dots.
    private bool _inMachineDisplayCycle;

    /// <summary>
    ///  Creates the Sol bus for the specified configuration, ROMs, and optional S-100 expansion cards.
    /// </summary>
    /// <param name="configuration">The validated Sol configuration.</param>
    /// <param name="roms">The validated personality and character generator ROMs.</param>
    /// <param name="cards">Optional S-100 expansion cards fitted in the Sol-20 backplane.</param>
    /// <exception cref="ArgumentException">
    ///  More cards are supplied than <see cref="SolConfiguration.SlotCount"/>, two cards answer the same 256-byte page,
    ///  or a card overlaps the onboard <c>$C000</c>–<c>$CFFF</c> block.
    /// </exception>
    internal SolBus(SolConfiguration configuration, SolRoms roms, IReadOnlyList<IS100Card>? cards = null)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);

        Configuration = configuration;
        Roms = roms;

        int ramBytes = configuration.EffectiveRamKilobytes * 1024;
        _s100Memory.AsSpan(ramBytes).Fill(0xFF);
        _s100Areas.AsSpan(0, ramBytes >> 8).Fill(SolMemoryArea.Ram);

        if (cards is { Count: > 0 })
        {
            if (cards.Count > configuration.SlotCount)
            {
                throw new ArgumentException(
                    configuration.SlotCount == 0
                        ? "The Sol-10 has no S-100 expansion slots."
                        : $"The Sol-20 has {configuration.SlotCount} S-100 expansion slots, not {cards.Count}.",
                    nameof(cards));
            }

            _cards = new IS100Card[cards.Count];
            for (int index = 0; index < cards.Count; index++)
            {
                IS100Card card = cards[index] ?? throw new ArgumentNullException(nameof(cards));
                _cards[index] = card;
                MapCard(card);
            }
        }
        else
        {
            _cards = [];
        }

        // MM5204 EPROMs erase to $00, so trailing bytes inside a populated socket read $00. On a 1 KB personality
        // module (such as CONSOL), the upper sockets at $C400-$C7FF are unpopulated and float high ($FF) via U65/U66.
        roms.Personality.Span.CopyTo(_personalityRom);
        if (roms.IsOneKilobytePersonality)
        {
            _personalityRom.AsSpan(SolRoms.HalfPersonalitySize).Fill(0xFF);
        }

        ReadOnlySpan<byte> characterRom = roms.CharacterGenerator.IsEmpty
            ? SolCharacterPatterns.For(configuration.CharacterSet)
            : roms.CharacterGenerator.Span;

        Display = new(configuration, characterRom);
        Keyboard = new(configuration.Model, configuration.UpperCase);
        Serial = new(configuration, Keyboard);
        Parallel = new();
        Cassette = new();
    }

    /// <summary>
    ///  Gets the machine configuration.
    /// </summary>
    public SolConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the ROM images fitted in the machine.
    /// </summary>
    public SolRoms Roms { get; }

    /// <summary>
    ///  Gets the onboard video display section.
    /// </summary>
    public SolDisplay Display { get; }

    /// <summary>
    ///  Gets the capacitive keyboard.
    /// </summary>
    public SolKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the onboard serial interface (ports <c>$F8</c> and <c>$F9</c>).
    /// </summary>
    public SolSerial Serial { get; }

    /// <summary>
    ///  Gets the onboard parallel data interface (ports <c>$FA</c> and <c>$FD</c>).
    /// </summary>
    public SolParallel Parallel { get; }

    /// <summary>
    ///  Gets the onboard CUTS cassette interface (ports <c>$FA</c> and <c>$FB</c>).
    /// </summary>
    public SolCassette Cassette { get; }

    /// <summary>
    ///  Gets cassette Recorder 1 (<c>TAPE 1</c>).
    /// </summary>
    public SolCassetteDrive Cassette1 => Cassette.Cassette1;

    /// <summary>
    ///  Gets cassette Recorder 2 (<c>TAPE 2</c>).
    /// </summary>
    public SolCassetteDrive Cassette2 => Cassette.Cassette2;

    /// <summary>
    ///  Gets the S-100 expansion cards fitted in the backplane.
    /// </summary>
    public IReadOnlyList<IS100Card> Cards => _cards;

    /// <summary>
    ///  Gets the remaining <c>DBIN</c> read cycles (<c>4</c> down to <c>0</c>) for which <c>U76</c> (<c>74LS175</c>)
    ///  keeps <c>PHANTOM</c> asserted after reset (<c>102002</c> Sheet 1, p. X-14).
    /// </summary>
    public int PhantomReadsRemaining { get; private set; } = InitialPhantomReads;

    /// <summary>
    ///  Gets whether the post-reset <c>PHANTOM</c> address swap is currently active (<see cref="PhantomReadsRemaining"/>
    ///  is positive).
    /// </summary>
    public bool IsPhantomActive => PhantomReadsRemaining > 0;

    /// <summary>
    ///  Gets the last control byte written to serial control port <c>$F8</c>.
    /// </summary>
    public byte SerialControl => Serial.Control;

    /// <summary>
    ///  Gets the last data byte written to serial data port <c>$F9</c>.
    /// </summary>
    public byte SerialLastData { get; private set; }

    /// <summary>
    ///  Gets the tape and parallel control latch written at port <c>$FA</c> (<c>U97</c> <c>74LS175</c> and <c>U52</c>
    ///  <c>74LS109</c>, cleared on <c>POC*</c>; §8.5.3 p. VIII-19; <c>102002</c> Sheet 3, p. X-16).
    /// </summary>
    public byte TapeControl { get; private set; }

    /// <summary>
    ///  Gets the last data byte written to cassette tape data port <c>$FB</c>.
    /// </summary>
    public byte TapeLastData { get; private set; }

    /// <summary>
    ///  Gets the last byte latched at parallel output port <c>$FD</c>.
    /// </summary>
    public byte ParallelOutput => Parallel.Output;

    /// <summary>
    ///  Reports whether <paramref name="address"/> currently decodes to the onboard 4 KB block (<c>MEM SEL</c> from
    ///  <c>U22</c> <c>74LS136</c> and <c>U23</c> <c>74LS42</c> on <c>102002</c> Sheet 2, p. X-15): <c>$0000</c>–<c>$0FFF</c>
    ///  while <see cref="IsPhantomActive"/> is <see langword="true"/>, and <c>$C000</c>–<c>$CFFF</c> otherwise.
    /// </summary>
    /// <param name="address">The 16-bit CPU address.</param>
    /// <returns><see langword="true"/> if onboard decoding asserts <c>MEM SEL</c> (adding one wait state).</returns>
    public bool IsOnboardMemory(ushort address) =>
        (address & 0xF000) == (IsPhantomActive ? 0x0000 : 0xC000);

    /// <summary>
    ///  Reports whether <paramref name="address"/> currently decodes to onboard Display RAM (<c>PAGE CC*</c> from
    ///  <c>U34</c> <c>74LS42</c> on <c>102002</c> Sheet 2, p. X-15): <c>$0C00</c>–<c>$0FFF</c> while
    ///  <see cref="IsPhantomActive"/> is <see langword="true"/>, and <c>$CC00</c>–<c>$CFFF</c> otherwise.
    /// </summary>
    /// <param name="address">The 16-bit CPU address.</param>
    /// <returns><see langword="true"/> if onboard decoding asserts <c>PAGE CC*</c>.</returns>
    public bool IsDisplayRam(ushort address) =>
        IsOnboardMemory(address) && (address & 0x0FFF) >= (PersonalitySize + SystemRamSize);

    /// <summary>
    ///  Clocks <c>U75</c> (<c>MEM GO</c>) high at <c>T1</c> (<c>PSYNC · φ2*</c>) of a CPU memory cycle targeting
    ///  onboard Display RAM (<c>102002</c> Sheet 4, p. X-17; §8.5.4 p. VIII-29), starting the 28-dot contention
    ///  blanking window at <c>T1</c> before <c>T1</c>–<c>T3</c> advance.
    /// </summary>
    internal void BeginDisplayRamCycle()
    {
        _ = Display.ReadRam(0);
        _inMachineDisplayCycle = true;
    }

    /// <summary>
    ///  Gets the memory area currently answering <paramref name="address"/>, reflecting the active
    ///  <see cref="IsPhantomActive"/> mapping.
    /// </summary>
    /// <param name="address">The 16-bit CPU address.</param>
    /// <returns>The <see cref="SolMemoryArea"/> answering <paramref name="address"/>.</returns>
    public SolMemoryArea Area(ushort address) =>
        // While PHANTOM is active, $C000-$CFFF is swapped away from onboard U23 and falls through to S-100 ($FF).
        IsOnboardMemory(address) ? OnboardArea(address & 0x0FFF) : _s100Areas[address >> 8];

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        byte value = ReadCore(address, fromCpu: true);
        if (PhantomReadsRemaining > 0)
        {
            PhantomReadsRemaining--;
        }

        return value;
    }

    /// <inheritdoc/>
    public byte ReadDma(ushort address) => ReadCore(address, fromCpu: false);

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private byte ReadCore(ushort address, bool fromCpu)
    {
        if (IsOnboardMemory(address))
        {
            int offset = address & 0x0FFF;
            if (offset < PersonalitySize)
            {
                return _personalityRom[offset];
            }

            if (offset < PersonalitySize + SystemRamSize)
            {
                return _systemRam[offset - PersonalitySize];
            }

            int displayOffset = offset - (PersonalitySize + SystemRamSize);
            if (fromCpu && _inMachineDisplayCycle)
            {
                _inMachineDisplayCycle = false;
                return Display.PeekRam(displayOffset);
            }

            return Display.ReadRam(displayOffset);
        }

        int page = address >> 8;
        return _pageCards[page] is { } card ? card.Read(address) : _s100Memory[address];
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (IsOnboardMemory(address))
        {
            int offset = address & 0x0FFF;
            if (offset is >= PersonalitySize and < (PersonalitySize + SystemRamSize))
            {
                _systemRam[offset - PersonalitySize] = value;
            }
            else if (offset >= PersonalitySize + SystemRamSize)
            {
                int displayOffset = offset - (PersonalitySize + SystemRamSize);
                if (_inMachineDisplayCycle)
                {
                    _inMachineDisplayCycle = false;
                    Display.PokeRam(displayOffset, value);
                }
                else
                {
                    Display.WriteRam(displayOffset, value);
                }
            }

            return;
        }

        if (_s100Areas[address >> 8] == SolMemoryArea.Ram)
        {
            _s100Memory[address] = value;
        }
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) =>
        IsOnboardMemory(address) ? PeekOnboard(address & 0x0FFF) : PeekS100(address);

    /// <summary>
    ///  Writes writable RAM directly for debugger inspection without triggering display contention or device side
    ///  effects.
    /// </summary>
    /// <param name="address">The 16-bit CPU address.</param>
    /// <param name="value">The byte to store.</param>
    internal void Poke(ushort address, byte value)
    {
        if (IsOnboardMemory(address))
        {
            int offset = address & 0x0FFF;
            if (offset is >= PersonalitySize and < (PersonalitySize + SystemRamSize))
            {
                _systemRam[offset - PersonalitySize] = value;
            }
            else if (offset >= PersonalitySize + SystemRamSize)
            {
                Display.PokeRam(offset - (PersonalitySize + SystemRamSize), value);
            }

            return;
        }

        if (_s100Areas[address >> 8] == SolMemoryArea.Ram)
        {
            _s100Memory[address] = value;
        }
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        // U23 (74LS20, 102002 Sheet 2, p. X-15; §8.5.2 p. VIII-16) takes ADR14-15 from U22's PHANTOM XOR gates,
        // swapping onboard $F8-$FF with $38-$3F while PHANTOM is active. S-100 A0-A7 carries (byte)port unmodified.
        byte rawPort = (byte)port;
        byte effectivePort = IsPhantomActive ? (byte)(rawPort ^ 0xC0) : rawPort;
        byte value = effectivePort switch
        {
            SerialStatusPort => Serial.Status,
            SerialDataPort => Serial.ReadData(),
            SystemStatusPort => SystemStatus,
            TapeDataPort => Cassette.ReadData(),
            KeyboardDataPort => Keyboard.ReadData(),
            ParallelDataPort => Parallel.ReadData(),
            DisplayControlPort => Display.Status,
            SenseSwitchPort => Configuration.SenseSwitches,
            _ => _hasPortCards && _portCards[rawPort] is { } card ? card.ReadPort(rawPort) : (byte)0xFF,
        };

        // U76 (74LS175) clocks on every trailing edge of DBIN, which fires on IN cycles as well as memory reads.
        if (PhantomReadsRemaining > 0)
        {
            PhantomReadsRemaining--;
        }

        return value;
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte rawPort = (byte)port;
        byte effectivePort = IsPhantomActive ? (byte)(rawPort ^ 0xC0) : rawPort;
        switch (effectivePort)
        {
            case SerialStatusPort:
                Serial.WriteControl(value);
                break;
            case SerialDataPort:
                SerialLastData = value;
                Serial.WriteData(value);
                break;
            case SystemStatusPort:
                TapeControl = value;
                Parallel.WriteControl(value);
                Cassette.WriteControl(value);
                break;
            case TapeDataPort:
                TapeLastData = value;
                Cassette.WriteData(value);
                break;
            case ParallelDataPort:
                Parallel.WriteData(value);
                break;
            case DisplayControlPort:
                Display.WriteControl(value);
                break;
            default:
                if (_hasPortCards && _portCards[rawPort] is { } card)
                {
                    card.WritePort(rawPort, value);
                }

                break;
        }
    }

    /// <inheritdoc/>
    public byte PeekPort(byte port)
    {
        byte effectivePort = IsPhantomActive ? (byte)(port ^ 0xC0) : port;
        return effectivePort switch
        {
            SerialStatusPort => Serial.Status,
            SerialDataPort => Serial.PeekData(),
            SystemStatusPort => SystemStatus,
            TapeDataPort => Cassette.PeekData(),
            KeyboardDataPort => Keyboard.PeekData(),
            ParallelDataPort => Parallel.PeekData(),
            DisplayControlPort => Display.Status,
            SenseSwitchPort => Configuration.SenseSwitches,
            _ => _hasPortCards && _portCards[port] is { } card ? card.PeekPort(port) : (byte)0xFF,
        };
    }

    /// <summary>
    ///  Advances onboard peripherals by one CPU clock state.
    /// </summary>
    internal void Tick()
    {
        Display.Clock();
        if (Keyboard.IsActive)
        {
            Keyboard.Tick();
        }

        if (Serial.IsActive)
        {
            Serial.Tick();
        }

        if (Parallel.IsActive)
        {
            Parallel.Tick();
        }

        if (Cassette.IsActive)
        {
            Cassette.Tick();
        }
    }

    /// <summary>
    ///  Asserts <c>POC*</c>: rearms the 4-<c>DBIN</c> <c>PHANTOM</c> counter, clears onboard control latches, and
    ///  resets onboard peripherals while preserving S-100 RAM, onboard system RAM, and display RAM.
    /// </summary>
    internal void Reset()
    {
        PhantomReadsRemaining = InitialPhantomReads;
        _inMachineDisplayCycle = false;
        TapeControl = 0;
        Serial.Reset();
        Parallel.Reset();
        Cassette.Reset();
        Keyboard.Reset();
        Display.Reset();
        for (int index = 0; index < _cards.Length; index++)
        {
            _cards[index].Reset();
        }
    }

    // Port $FA system status (Table 8-1, p. VIII-20; SolosEquates.asm):
    // bits 0..2 are active-low KDR, PDR, PXDR; bits 3..4 are TFE, TOE; bit 5 floats high; bits 6..7 are TDR, TTBE.
    private byte SystemStatus
    {
        get
        {
            int status = SystemStatusFloatingBit;
            if (!Keyboard.KeyReady) { status |= 0x01; }
            if (!Parallel.InputReady) { status |= 0x02; }
            if (!Parallel.OutputReady) { status |= 0x04; }
            if (Cassette.FramingError) { status |= 0x08; }
            if (Cassette.OverrunError) { status |= 0x10; }
            if (Cassette.DataReady) { status |= 0x40; }
            if (Cassette.TransmitBufferEmpty) { status |= 0x80; }
            return (byte)status;
        }
    }

    private SolMemoryArea OnboardArea(int offset) => offset switch
    {
        < SolRoms.HalfPersonalitySize => SolMemoryArea.PersonalityRom,
        < PersonalitySize => Roms.IsOneKilobytePersonality ? SolMemoryArea.None : SolMemoryArea.PersonalityRom,
        < (PersonalitySize + SystemRamSize) => SolMemoryArea.SystemRam,
        _ => SolMemoryArea.DisplayRam,
    };

    private byte PeekOnboard(int offset) => offset switch
    {
        < PersonalitySize => _personalityRom[offset],
        < (PersonalitySize + SystemRamSize) => _systemRam[offset - PersonalitySize],
        _ => Display.PeekRam(offset - (PersonalitySize + SystemRamSize)),
    };

    private byte PeekS100(ushort address) =>
        _pageCards[address >> 8] is { } card ? card.Peek(address) : _s100Memory[address];

    private void MapCard(IS100Card card)
    {
        for (int page = 0; page < _s100Areas.Length; page++)
        {
            MemoryKind kind = card.Answers((ushort)(page << 8));
            if (kind == MemoryKind.None)
            {
                continue;
            }

            if (page is >= 0xC0 and <= 0xCF)
            {
                throw new ArgumentException(
                    "An S-100 card cannot overlap the Sol's onboard $C000-$CFFF memory block.",
                    "cards");
            }

            if (_pageCards[page] is not null)
            {
                throw new ArgumentException(
                    $"Two S-100 cards cannot answer page ${page:X2}00.",
                    "cards");
            }

            _s100Areas[page] = kind switch
            {
                MemoryKind.Rom => SolMemoryArea.CardRom,
                MemoryKind.Io => SolMemoryArea.CardIo,
                _ => throw new ArgumentException("The Sol-20 takes no memory card.", "cards"),
            };

            _pageCards[page] = card;
        }

        for (int port = 0; port < _portCards.Length; port++)
        {
            if (!card.AnswersPort((byte)port))
            {
                continue;
            }

            if (port >= SerialStatusPort)
            {
                throw new ArgumentException(
                    "An S-100 card cannot overlap the Sol's onboard $F8-$FF ports.",
                    "cards");
            }

            if (_portCards[port] is not null)
            {
                throw new ArgumentException(
                    $"Two S-100 cards cannot answer port ${port:X2}.",
                    "cards");
            }

            _portCards[port] = card;
            _hasPortCards = true;
        }
    }
}