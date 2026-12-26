// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Mega II: a IIe's memory switches and soft switches over the 128 KB of slow RAM in banks <c>$E0</c> (main) and
///  <c>$E1</c> (auxiliary).
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/AppleIIgsHardware.md</c>, by their numbers there: the switches from [1 ch.
///   3, Tables 3-1 and 3-3] [2 App. E], the State register from [1 ch. 3, Table 3-2] with bits 7 and 2 as [4 IIgs #30]
///   corrects them, the Slot register from [2 App. E] and the video counters from [4 IIgs #39]. The FPI holds copies of
///   the switches that map memory, for banks <c>$00</c> and <c>$01</c>; here both read this one set.
///  </para>
///  <para>
///   An access through an odd bank reaches auxiliary memory only while bit 0 of the New-Video register is set;
///   otherwise the Mega II ignores the bank bit and the switches choose [1 ch. 2, "Mega II auxiliary memory bank
///   access"].
///  </para>
///  <para>
///   Its own interrupts, enabled in <c>$C041</c>, are at the start of vertical blanking and every 0.26667 second [2 ch.
///   8], which this model takes to be every 16th blanking. Either sets its bit in <c>$C046</c> whether or not it is
///   enabled, and requests the interrupt while both are set. A reset is taken to clear all of them.
///  </para>
///  <para>
///   The registers of the other chips on the slow side are reached through it: the <see cref="Adb"/>'s and the
///   <see cref="Vgc"/>'s. The Command and Option keys, bits 7 and 6 of the modifier register, are the IIe's Open and
///   Closed Apple keys, and read at <c>$C061</c> and <c>$C062</c> with the game port's buttons [1 ch. 6,
///   Table 6-5] [2 App. E].
///  </para>
///  <para>
///   The built-in disk port's <see cref="Iwm"/> answers <c>$C0E0</c>-<c>$C0EF</c>, with its <see cref="Disks"/>, while
///   the Slot register leaves slot 6 to it [1 ch. 8, Table 8-2], and the Disk Interface register, <c>$C031</c>, keeps
///   its two bits [1 ch. 7, Table 7-2]. The cards in the <see cref="Slots"/> answer at the slots' ports, those
///   of slots 1, 2, 5, 6 and 7 once the Slot register gives them to their cards.
///  </para>
///  <para>
///   The speaker and the sound chip meet in the amplifier, whose volume the Sound GLU sets [6, sheet 8]. The chip's
///   output swings 10 volts [1 ch. 5, Table 5-8] through 10 kilohms and the speaker's line 5 through 470 kilohms, so a
///   full-scale scan is 94 times the speaker, and one of 32 oscillators at full volume nearly three times. The
///   amplifier would clip long before that, and here the sum is clipped, with the speaker alone at a quarter of full
///   scale at the highest volume. The volume's steps are taken to be equal, as the curve of the amplifier's control is
///   in no document here.
///  </para>
///  <para>
///   Not modeled yet, and reading 0: the game port's fourth switch, <c>$C060</c>, the Mega II's own mouse, which the
///   machine does not use, and the test-mode registers. A read of a switch with no state to give sees the
///   byte the video fetched in its cycle, as on the IIe. A look without a read's effects gives 0 for the serial
///   controller's and the IWM's registers.
///  </para>
/// </remarks>
public sealed class MegaII
{
    private const ushort LanguageCardStart = 0xD000;
    private const byte QuarterSecond = 0x10;
    private const byte Blanking = 0x08;
    private const int BlankingsPerQuarterSecond = 16;

    // The IWM's clock is 7.16 MHz, half the machine's.
    private const int ClocksPerIwmClock = 2;

    // The sound chip's clock is 7.16 MHz too.
    private const int PeriodsPerService = Es5503.ServiceClocks * 2;
    private const float SpeakerLevel = 0.25f;
    private const float DocLevel = SpeakerLevel * (10f / 10) / (5f / 470);

    // A Mockingboard has its own two outputs, from 0 to 1, which the volume does not change. By this level their sum
    // swings half as far as the speaker at the highest volume, as each does against the speaker on the IIe.
    private const float CardLevel = SpeakerLevel / 2;
    private const Apple2Switches FastReadSwitches =
        Apple2Switches.AltZeroPage
            | Apple2Switches.Store80
            | Apple2Switches.Page2
            | Apple2Switches.HiRes
            | Apple2Switches.RamRead;

    private readonly Apple2gsBus _host;
    private readonly Apple2gsClock _clock;
    private readonly byte[] _ram = new byte[0x2_0000];
    private bool _prewrite;
    private bool _internalC8;
    private bool _romBank;
    private byte _interruptEnables;
    private byte _interruptFlags;
    private ulong _blankings;
    private ulong _nextService;

    /// <summary>
    ///  Creates the Mega II as a reset leaves it.
    /// </summary>
    /// <param name="clock">The clock its cycles and counters run from.</param>
    /// <param name="host">The machine, as the cards in the slots use it.</param>
    /// <param name="characters">The character generator, or empty for none.</param>
    internal MegaII(Apple2gsClock clock, Apple2gsBus host, ReadOnlySpan<byte> characters)
    {
        _host = host;
        _clock = clock;
        Slots = new(host);
        Video = new(this, clock, characters);
        PrinterPort = new(Scc, channelB: false, "serial1", "Printer port", "RS-422 serial port");
        ModemPort = new(Scc, channelB: true, "serial2", "Modem port", "RS-422 serial port");
        Scc.Transmitted = (channelB, value) => (channelB ? ModemPort : PrinterPort).Send(value);
        Disks = new(Iwm, () => _clock.Now / ClocksPerIwmClock);
        Reset();
        clock.MegaII = this;
    }

    /// <summary>
    ///  Gets the slow RAM: bank <c>$E0</c>, then bank <c>$E1</c>.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the IIe's soft switches.
    /// </summary>
    public Apple2Switches Switches { get; private set; }

    /// <summary>
    ///  Gets whether <c>$D000</c>-<c>$FFFF</c> reads the language card's RAM rather than ROM.
    /// </summary>
    public bool LanguageCardRead { get; private set; }

    /// <summary>
    ///  Gets whether writes to <c>$D000</c>-<c>$FFFF</c> reach the language card's RAM.
    /// </summary>
    public bool LanguageCardWrite { get; private set; }

    /// <summary>
    ///  Gets whether <c>$D000</c>-<c>$DFFF</c> is the language card's bank 2 rather than bank 1.
    /// </summary>
    public bool LanguageCardBank2 { get; private set; }

    /// <summary>
    ///  Gets the New-Video register, <c>$C029</c>.
    /// </summary>
    public byte NewVideo { get; private set; }

    /// <summary>
    ///  Gets the Slot register, <c>$C02D</c>: a set bit gives a slot's <c>$Cn00</c> page to its card, a clear one to
    ///  the built-in firmware.
    /// </summary>
    public byte SlotSelect { get; private set; }

    /// <summary>
    ///  Gets the ADB GLU: the keyboard, mouse and Apple Desktop Bus registers.
    /// </summary>
    public AdbGlu Adb { get; } = new();

    /// <summary>
    ///  Gets the Video Graphics Controller's registers, and the real-time clock on them.
    /// </summary>
    public Vgc Vgc { get; } = new();

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public Apple2gsVideo Video { get; }

    /// <summary>
    ///  Gets the paddles and buttons.
    /// </summary>
    public Apple2GamePort GamePort { get; } = new();

    /// <summary>
    ///  Gets or sets whether the keyboard microcontroller holds the first button's line for the Open Apple key.
    /// </summary>
    public bool OpenApple { get; set; }

    /// <summary>
    ///  Gets or sets whether the keyboard microcontroller holds the second button's line for the Option key.
    /// </summary>
    public bool Option { get; set; }

    /// <summary>
    ///  Gets the Sound GLU, with the sound chip.
    /// </summary>
    public SoundGlu Sound { get; } = new();

    /// <summary>
    ///  Gets the speaker's and the sound chip's sound, which takes a level for each Mega II cycle, 65 of them in the
    ///  912 clock periods of a line.
    /// </summary>
    public PcmIntegrator Audio { get; } = new(sampleRate: 48_000, new ClockRate(213_281_250, 209));

    /// <summary>
    ///  Gets the disk port's controller.
    /// </summary>
    public Iwm Iwm { get; } = new();

    /// <summary>
    ///  Gets the serial controller, whose channel A is port 1 and channel B port 2. Its clock is the color reference,
    ///  and both channels have the 3.6864 MHz crystal on RTxC [6, sheet 4].
    /// </summary>
    public Scc8530 Scc { get; } = new(
        ticksPerSecond: 14_318_182,
        pclk: 3_579_545,
        rtxcA: 3_686_400,
        rtxcB: 3_686_400);

    /// <summary>
    ///  Gets port 1, for a printer. A far end that is ready asserts its handshake input, which is the controller's CTS,
    ///  and its general purpose input, DCD.
    /// </summary>
    public SccSerialPort PrinterPort { get; }

    /// <summary>
    ///  Gets the printer on port 1, or null without one.
    /// </summary>
    public ISerialPrinter? Printer { get; private set; }

    /// <summary>
    ///  Connects a printer to port 1.
    /// </summary>
    /// <param name="printer">
    ///  The printer, or the serial interface of one, whose ticks are the machine's clock's.
    /// </param>
    /// <exception cref="InvalidOperationException">There is one already.</exception>
    internal void ConnectPrinter(ISerialPrinter printer)
    {
        if (Printer is not null) { throw new InvalidOperationException("The printer port has a printer."); }
        PrinterPort.Connect(printer);
        Printer = printer;
    }

    /// <summary>
    ///  Gets port 2, for a modem.
    /// </summary>
    public SccSerialPort ModemPort { get; }

    /// <summary>
    ///  Gets the slots, and the cards in them.
    /// </summary>
    public Apple2gsSlots Slots { get; }

    /// <summary>
    ///  Gets the disk port's drives.
    /// </summary>
    public DiskPort Disks { get; }

    /// <summary>
    ///  Gets the Disk Interface register, <c>$C031</c>: in bit 7 the head, and in bit 6 whether the disk port is for
    ///  3.5 drives.
    /// </summary>
    public byte DiskInterface { get; private set; }

    /// <summary>
    ///  Gets whether any chip requests an interrupt.
    /// </summary>
    public bool InterruptRequest =>
        (_interruptFlags & _interruptEnables) != 0
            || Vgc.InterruptRequest
            || Adb.InterruptRequest
            || Sound.Doc.InterruptRequest
            || Scc.InterruptRequest
            || Slots.InterruptRequest;

    /// <summary>
    ///  Gets the speaker's toggle state.
    /// </summary>
    public bool Speaker { get; private set; }

    /// <summary>
    ///  Gets the State register, <c>$C068</c>: eight switches in one byte.
    /// </summary>
    public byte State
    {
        get
        {
            int state = 0;
            if (Has(Apple2Switches.AltZeroPage)) { state |= 0x80; }
            if (Has(Apple2Switches.Page2)) { state |= 0x40; }
            if (Has(Apple2Switches.RamRead)) { state |= 0x20; }
            if (Has(Apple2Switches.RamWrite)) { state |= 0x10; }
            if (!LanguageCardRead) { state |= 0x08; }
            if (LanguageCardBank2) { state |= 0x04; }
            if (_romBank) { state |= 0x02; }
            if (Has(Apple2Switches.InternalCxRom)) { state |= 0x01; }
            return (byte)state;
        }
    }

    /// <summary>
    ///  Puts the switches as a reset leaves them, keeping the RAM: main memory, and the language card reading ROM and
    ///  writing its bank 2 [1 ch. 3].
    /// </summary>
    internal void Reset()
    {
        Switches = Apple2Switches.Text;
        LanguageCardRead = false;
        LanguageCardWrite = true;
        LanguageCardBank2 = true;
        NewVideo = 0;
        SlotSelect = 0;
        _prewrite = false;
        _internalC8 = false;
        _romBank = false;
        _interruptEnables = 0;
        _interruptFlags = 0;
        Adb.Reset();
        Vgc.Reset();
        Iwm.Run(_clock.Now / ClocksPerIwmClock);
        Iwm.Reset();
        Sound.Reset();
        Scc.Reset();
        Slots.Reset();
        SetDiskInterface(0);
        _host.InvalidateReadPages();
    }

    /// <summary>
    ///  Starts one of its cycles: fetches the video's bytes, runs the sound chip, gives its sound and the speaker's,
    ///  and sets the interrupts that have come due.
    /// </summary>
    internal void StartCycle()
    {
        Video.Scan();
        Slots.Tick();
        while (_nextService <= _clock.CycleStart)
        {
            Sound.Doc.Service();
            _nextService += PeriodsPerService;
        }

        if (Audio.Listening)
        {
            float level = (Speaker ? SpeakerLevel : -SpeakerLevel) + (Sound.Doc.Level * DocLevel);
            Audio.Tick((level * (Sound.Volume + 1) / 16) + (Slots.MixSound() * CardLevel));
        }
        else { Audio.Tick(level: 0); }

        if (_blankings == _clock.Blankings) { return; }
        _blankings = _clock.Blankings;
        _interruptFlags |= Blanking;
        if (_blankings % BlankingsPerQuarterSecond == 0) { _interruptFlags |= QuarterSecond; }
    }

    /// <summary>
    ///  Gets whether an access through an even bank reaches auxiliary memory, by the IIe's rules: ALTZP for the first
    ///  two pages and the language card, 80STORE with PAGE2 (and HIRES) for the display pages, and RAMRD or RAMWRT for
    ///  the rest [1 ch. 3].
    /// </summary>
    /// <param name="address">The address in the bank, outside <c>$C000</c>-<c>$CFFF</c>.</param>
    /// <param name="write">Whether it is a write.</param>
    /// <returns>Whether it is auxiliary memory.</returns>
    internal bool IsAuxiliary(ushort address, bool write)
    {
        if (address is < 0x0200 or >= LanguageCardStart) { return Has(Apple2Switches.AltZeroPage); }
        bool displayPage = address is >= 0x0400 and < 0x0800
            || (address is >= 0x2000 and < 0x4000 && Has(Apple2Switches.HiRes));

        if (displayPage && Has(Apple2Switches.Store80)) { return Has(Apple2Switches.Page2); }
        return Has(write ? Apple2Switches.RamWrite : Apple2Switches.RamRead);
    }

    /// <summary>
    ///  Gets where in a bank's 64 KB a language-card address is stored: bank 1 of <c>$D000</c>-<c>$DFFF</c> is the RAM
    ///  that <c>$C000</c>-<c>$CFFF</c> shows when the language card is off [1 ch. 3, Figure 3-4].
    /// </summary>
    /// <param name="address">The address, <c>$D000</c> or above.</param>
    /// <returns>The offset.</returns>
    internal int LanguageCardOffset(ushort address) =>
        address < 0xE000 && !LanguageCardBank2 ? address - 0x1000 : address;

    /// <summary>
    ///  Gets where an access through bank <c>$E0</c> or <c>$E1</c>, or a shadowed write, lands in <see cref="Ram"/>.
    /// </summary>
    /// <param name="oddBank">Whether the bank is odd.</param>
    /// <param name="address">The address in the bank, outside <c>$C000</c>-<c>$CFFF</c>.</param>
    /// <param name="write">Whether it is a write.</param>
    /// <returns>The offset.</returns>
    internal int RamOffset(bool oddBank, ushort address, bool write)
    {
        bool auxiliary = (oddBank && (NewVideo & 1) != 0) || IsAuxiliary(address, write);
        int offset = address >= LanguageCardStart ? LanguageCardOffset(address) : address;
        return (auxiliary ? 0x1_0000 : 0) | offset;
    }

    /// <summary>
    ///  Gets whether a <c>$C100</c>-<c>$CFFF</c> address reads the built-in ROM rather than a card: with INTCXROM all
    ///  of it, else each slot by the Slot register, slot 3 by SLOTC3ROM, and <c>$C800</c>-<c>$CFFF</c> while slot 3's
    ///  built-in firmware holds it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it reads ROM.</returns>
    internal bool IsInternalRom(ushort address)
    {
        if (Has(Apple2Switches.InternalCxRom)) { return true; }
        if (address >= 0xC800) { return _internalC8; }
        int slot = (address >> 8) & 7;
        return slot == 3 ? !Has(Apple2Switches.SlotC3Rom) : (SlotSelect & (1 << slot)) == 0;
    }

    /// <summary>
    ///  Follows an access to <c>$C100</c>-<c>$CFFF</c>: one to slot 3's built-in firmware page, or a card's page, gives
    ///  it <c>$C800</c>-<c>$CFFF</c>, and one to <c>$CFFF</c> takes that from all of them, as on the IIe.
    /// </summary>
    /// <param name="address">The address.</param>
    internal void AccessSlotRom(ushort address)
    {
        if (address == 0xCFFF)
        {
            _internalC8 = false;
            Slots.Access(address);
            return;
        }

        if (!IsInternalRom(address)) { Slots.Access(address); }
        if ((address & 0xFF00) == 0xC300 && !Has(Apple2Switches.SlotC3Rom)) { _internalC8 = true; }
    }

    /// <summary>
    ///  Reads a <c>$C000</c>-<c>$C0FF</c> address, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address) => address switch
    {
        <= 0xC010 or (>= 0xC024 and <= 0xC027) => Adb.Peek(address),
        0xC011 => Flag(LanguageCardBank2),
        0xC012 => Flag(LanguageCardRead),
        0xC013 => Flag(Has(Apple2Switches.RamRead)),
        0xC014 => Flag(Has(Apple2Switches.RamWrite)),
        0xC015 => Flag(Has(Apple2Switches.InternalCxRom)),
        0xC016 => Flag(Has(Apple2Switches.AltZeroPage)),
        0xC017 => Flag(Has(Apple2Switches.SlotC3Rom)),
        0xC018 => Flag(Has(Apple2Switches.Store80)),

        // Set in blanking, the opposite of the IIe [4 IIgs #40].
        0xC019 => Flag(_clock.IsVerticalBlanking),
        0xC01A => Flag(Has(Apple2Switches.Text)),
        0xC01B => Flag(Has(Apple2Switches.Mixed)),
        0xC01C => Flag(Has(Apple2Switches.Page2)),
        0xC01D => Flag(Has(Apple2Switches.HiRes)),
        0xC01E => Flag(Has(Apple2Switches.AlternateCharacters)),
        0xC01F => Flag(Has(Apple2Switches.Column80)),
        0xC022 or 0xC023 or 0xC02B or 0xC033 or 0xC034 => Vgc.Peek(address),
        0xC029 => NewVideo,
        0xC02D => SlotSelect,
        0xC02E => (byte)(_clock.VerticalCounter >> 1),
        0xC02F => (byte)((_clock.VerticalCounter << 7) | _clock.HorizontalCounter),
        0xC031 => DiskInterface,
        >= 0xC03C and <= 0xC03F => Sound.Peek(address),
        0xC041 => _interruptEnables,
        0xC046 => InterruptFlags,
        0xC061 => Flag(GamePort.Button(0) || OpenApple),
        0xC062 => Flag(GamePort.Button(1) || Option),
        0xC063 => Flag(GamePort.Button(2)),
        >= 0xC064 and <= 0xC067 => Flag(GamePort.Timing(address & 3, _clock.Cycles)),
        0xC068 => State,
        >= 0xC090 when Slots.AnswersPort(address, SlotSelect) =>
            Slots.PeekPort(address, SlotSelect, Video.FloatingBus),
        0xC030 or (>= 0xC050 and <= 0xC05F) or 0xC070 or (>= 0xC080 and <= 0xC08F) => Video.FloatingBus,
        _ => 0
    };

    /// <summary>
    ///  Reads a <c>$C000</c>-<c>$C0FF</c> address, with what the read does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort address)
    {
        byte value = address switch
        {
            <= 0xC010 or (>= 0xC024 and <= 0xC027) => Adb.Read(address),
            0xC038 or 0xC039 => Scc.ReadControl(channelB: address == 0xC038),
            0xC03A or 0xC03B => Scc.ReadData(channelB: address == 0xC03A),
            >= 0xC03C and <= 0xC03F => Sound.Read(address),
            >= 0xC0E0 and <= 0xC0EF when IsDiskPort => Iwm.Read(address & 0x0F, _clock.Now / ClocksPerIwmClock),
            >= 0xC090 when Slots.AnswersPort(address, SlotSelect) =>
                Slots.ReadPort(address, SlotSelect, Video.FloatingBus),
            _ => Peek(address)
        };

        Access(address, write: false);
        return value;
    }

    /// <summary>
    ///  Writes a <c>$C000</c>-<c>$C0FF</c> address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address)
        {
            case >= 0xC010 and <= 0xC01F: Adb.ClearStrobe(); break;
            case (>= 0xC021 and <= 0xC023) or 0xC02B or (>= 0xC032 and <= 0xC034): Vgc.Write(address, value); break;
            case 0xC026: Adb.WriteCommand(value); break;
            case 0xC027: Adb.WriteStatus(value); break;
            case 0xC029: NewVideo = value; break;
            case 0xC02D: SlotSelect = value; break;
            case 0xC031: SetDiskInterface(value); break;
            case 0xC038 or 0xC039: Scc.WriteControl(channelB: address == 0xC038, value); break;
            case 0xC03A or 0xC03B: Scc.WriteData(channelB: address == 0xC03A, value); break;
            case >= 0xC03C and <= 0xC03F: Sound.Write(address, value); break;
            case 0xC041: _interruptEnables = (byte)(value & (QuarterSecond | Blanking)); break;
            case 0xC068: SetState(value); break;
            case >= 0xC0E0 and <= 0xC0EF when IsDiskPort:
                Iwm.Write(address & 0x0F, value, _clock.Now / ClocksPerIwmClock);
                break;
            case >= 0xC090: Slots.WritePort(address, SlotSelect, value); break;
            default: Access(address, write: true); break;
        }
    }

    /// <summary>
    ///  Brings the serial controller and what is sent to its ports to the present.
    /// </summary>
    /// <param name="now">The period at the end of the processor clock.</param>
    internal void RunSerial(ulong now)
    {
        if (Printer is null
            && PrinterPort.Sender.IsIdle
            && ModemPort.Sender.IsIdle
            && Scc.TryAdvanceWithoutEvent(now))
        {
            return;
        }

        RunActiveSerial(now);
    }

    private void RunActiveSerial(ulong now)
    {
        int elapsed = (int)Math.Min(now - Scc.Now, int.MaxValue);
        Scc.RunTo(now);
        PrinterPort.Sender.Advance(elapsed);
        ModemPort.Sender.Advance(elapsed);
        Printer?.Advance(elapsed);
    }

    private void SetDiskInterface(byte value)
    {
        DiskInterface = (byte)(value & 0xC0);
        Disks.Select(is35: (value & 0x40) != 0, select: (value & 0x80) != 0);
    }

    private bool IsDiskPort => (SlotSelect & (1 << 6)) == 0;

    // Bits 7, 6, 2 and 1 are the Mega II's own mouse's [2 App. E], which the machine does not use.
    private byte InterruptFlags
    {
        get
        {
            int flags = _interruptFlags;
            if (!Has(Apple2Switches.DoubleHiRes)) { flags |= 0x20; }
            if (InterruptRequest) { flags |= 0x01; }
            return (byte)flags;
        }
    }

    private static byte Flag(bool set) => set ? (byte)0x80 : (byte)0;

    private bool Has(Apple2Switches flag) => (Switches & flag) != 0;

    private void Set(Apple2Switches flag, bool on)
    {
        Apple2Switches before = Switches;
        Switches = on ? Switches | flag : Switches & ~flag;
        if (((before ^ Switches) & FastReadSwitches) != 0) { _host.InvalidateReadPages(); }
    }

    private void SetLanguageCardMapping(bool read, bool bank2)
    {
        if (LanguageCardRead == read && LanguageCardBank2 == bank2) { return; }
        LanguageCardRead = read;
        LanguageCardBank2 = bank2;
        _host.InvalidateReadPages();
    }

    private void SetState(byte value)
    {
        Set(Apple2Switches.AltZeroPage, (value & 0x80) != 0);
        Set(Apple2Switches.Page2, (value & 0x40) != 0);
        Set(Apple2Switches.RamRead, (value & 0x20) != 0);
        Set(Apple2Switches.RamWrite, (value & 0x10) != 0);
        SetLanguageCardMapping(read: (value & 0x08) == 0, bank2: (value & 0x04) != 0);
        _romBank = (value & 0x02) != 0;
        Set(Apple2Switches.InternalCxRom, (value & 0x01) != 0);
    }

    // The switches an address alone changes: $C000-$C00F by writing only, the display's and the language card's by
    // reading or writing.
    private void Access(ushort address, bool write)
    {
        bool odd = (address & 1) != 0;
        switch (address)
        {
            case <= 0xC00F when write:
                Apple2Switches flag = ((address >> 1) & 7) switch
                {
                    0 => Apple2Switches.Store80,
                    1 => Apple2Switches.RamRead,
                    2 => Apple2Switches.RamWrite,
                    3 => Apple2Switches.InternalCxRom,
                    4 => Apple2Switches.AltZeroPage,
                    5 => Apple2Switches.SlotC3Rom,
                    6 => Apple2Switches.Column80,
                    _ => Apple2Switches.AlternateCharacters
                };

                Set(flag, odd);
                break;
            case 0xC030:
                Speaker = !Speaker;
                break;
            case 0xC047:
                _interruptFlags = 0;
                break;
            case 0xC050 or 0xC051:
                Set(Apple2Switches.Text, odd);
                break;
            case 0xC052 or 0xC053:
                Set(Apple2Switches.Mixed, odd);
                break;
            case 0xC054 or 0xC055:
                Set(Apple2Switches.Page2, odd);
                break;
            case 0xC056 or 0xC057:
                Set(Apple2Switches.HiRes, odd);
                break;
            case 0xC05E or 0xC05F:
                Set(Apple2Switches.DoubleHiRes, !odd);
                break;
            case 0xC070:
                GamePort.Trigger(_clock.Cycles);
                break;
            case >= 0xC080 and <= 0xC08F:
                AccessLanguageCard(address, write);
                break;
        }
    }

    // Two reads in a row of an odd address enable writing, and any access to an even one disables it [1 ch. 3, Table
    // 3-1]; a write between the reads starts the count again, as on the IIe.
    private void AccessLanguageCard(ushort address, bool write)
    {
        bool odd = (address & 1) != 0;
        if (!odd) { LanguageCardWrite = false; }
        else if (!write && _prewrite) { LanguageCardWrite = true; }

        _prewrite = odd && !write;
        SetLanguageCardMapping(read: (address & 3) is 0 or 3, bank2: (address & 8) == 0);
    }
}