// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Atari;

/// <summary>
///  An Atari 8-bit computer's memory and chips, as the CPU and ANTIC see them.
/// </summary>
/// <remarks>
///  <para>
///   On the 400 and 800, RAM from <c>$0000</c> up to its size; the cartridges at <c>$8000-$BFFF</c>, each unmapping the RAM under it;
///   GTIA at <c>$D000</c>, POKEY at <c>$D200</c>, the PIA at <c>$D300</c> and ANTIC at <c>$D400</c>, each mirrored
///   through its page; and the OS ROM at <c>$D800-$FFFF</c>. Nothing else is connected, and the data bus floats
///   there; as in MAME's <c>a800</c>, <c>$C000-$CFFF</c> reads <c>$00</c> and the rest (<c>$D100</c>,
///   <c>$D500-$D7FF</c>, missing RAM) <c>$FF</c>.
///  </para>
///  <para>
///   The XL and XE have 64 KB of RAM (the 600XL 16 KB), under all but the registers, and the PIA's port B switches ROM over it: the OS at
///   <c>$C000-$FFFF</c>, the built-in BASIC, which the 1200XL lacks, at <c>$A000-$BFFF</c>, where a cartridge goes before it, and the
///   self-test at <c>$5000-$57FF</c>, which needs the OS's ROM on. The 130XE's port B also puts a bank of its second
///   64 KB at <c>$4000-$7FFF</c>, for the CPU, ANTIC or both; the self-test covers it, as in MAME's <c>a130xe</c>. A
///   write to ROM goes nowhere (Mapping the Atari, appendices 12 and 16; XL Addendum to the OS Manual, section 4).
///  </para>
/// </remarks>
public sealed class AtariBus : IBus<ushort, byte>
{
    private const byte PageRam = 0;
    private const byte PageRom = 1;
    private const byte PageIo = 2;
    private const byte PageEmpty = 3;
    private const byte PageZero = 4;
    private const byte PageLeft = 5;
    private const byte PageRight = 6;
    private const byte PageCartridgeControl = 7;

    // The XL's port B: the OS's ROM (rather than RAM), the built-in BASIC off, the 130XE's bank off for the CPU and for
    // ANTIC, and the self-test off. Bits 2 and 3 are the 130XE's bank, or the 1200XL's lights.
    private const byte OsEnabled = 0x01;
    private const byte BasicDisabled = 0x02;
    private const byte CpuExtended = 0x10;
    private const byte AnticExtended = 0x20;
    private const byte SelfTestDisabled = 0x80;

    // The self-test's place in the OS's ROM, under the chips' registers.
    private const int SelfTestOffset = 0x1000;

    // What a controller port's POT inputs hold with nothing plugged in: no resistance to charge the capacitor through,
    // so the count runs to its limit.
    private const byte UnconnectedPot = 0xFF;

    // How far behind the beam the pen's pulse comes, in colour clocks. The OS manual's appendix L has a normal-width
    // screen's left edge, colour clock 48, read 67.
    private const int PenDelay = 19;

    // GTIA's CONSOL, whose bit 3 is the speaker.
    private const int ConsoleRegister = 0x1F;

    private const byte PageBasic = 8;
    private const byte PageSelfTest = 9;
    private const byte PageExtended = 10;

    private readonly byte[] _memory = new byte[0x10000];
    private readonly byte[] _pages = new byte[256];

    // What ANTIC sees, which only the 130XE has apart from the CPU's.
    private readonly byte[] _anticPages;

    // The OS's ROM, addressed by the low 14 bits; the 400's and 800's lacks the first 6 KB.
    private readonly byte[] _os = new byte[0x4000];
    private readonly byte[] _basic;

    // The 130XE's second 64 KB, and where in it the bank at $4000 starts.
    private readonly byte[] _extended;
    private int _bank;

    // The pins of the XL's port B, which switch its memory: an input is pulled high.
    private byte _memoryControl = 0xFF;
    private readonly Atari810[] _810s;
    private readonly Atari1050[] _1050s;
    private readonly int _cpuHertz;
    private int _driveClock;

    // The hardware-level drives' clock, or 0 with none.
    private readonly int _driveHertz;

    private readonly Pokey _pokey = new();
    private readonly Pia6821 _pia = new() { FlagsOwnC2Output = true };

    // The next cycle whose Tick runs the devices, or 0 for the next one. The cycles up to _settled have been given to POKEY
    // and the sound.
    private long _nextTick;
    private long _settled;

    // The triggers held a cycle ago, for the edges that latch ANTIC's light pen registers.
    private byte _triggers;

    // The light pen: its port, and the pixel of the frame it points at, the line in the high half, or -1 while it is
    // lifted. The host sets them from its own thread.
    private int _penPort;
    private volatile int _penPixel = -1;

    /// <summary>
    ///  Converts a time given in cycles of the NTSC clock to cycles of this machine's, for the devices on the serial
    ///  bus, whose own clocks don't follow the computer's.
    /// </summary>
    /// <param name="ntscCycles">The time in NTSC cycles.</param>
    /// <returns>The time in this machine's cycles.</returns>
    internal long FromNtscCycles(long ntscCycles) => ntscCycles * _cpuHertz / AtariTiming.CpuHertz(AtariVideoStandard.Ntsc);

    /// <summary>
    ///  Constructs the bus at power-on.
    /// </summary>
    /// <param name="roms">The OS ROM.</param>
    /// <param name="model">The model.</param>
    /// <param name="ramSize">
    ///  The RAM in bytes: 8 KB to 48 KB, in 8 KB steps, on the 400 and 800, 16 or 64 KB on the 600XL, 128 KB on the 130XE
    ///  and 64 KB on the others.
    /// </param>
    /// <param name="standard">The television standard.</param>
    /// <param name="chip">GTIA or CTIA.</param>
    /// <param name="left">The left (or the 400's only) cartridge, or null.</param>
    /// <param name="right">The 800's right cartridge, or null.</param>
    /// <param name="diskDrives">How many disk drives are on the serial bus, 0-4: <c>D1:</c> and up.</param>
    /// <param name="driveKind">How the disk drives are emulated.</param>
    /// <param name="serialPorts">Whether the 850 Interface Module's serial ports are on the serial bus.</param>
    /// <exception cref="ArgumentException">
    ///  Hardware-level drives are asked for and <paramref name="roms"/> has no firmware for them, or the ROMs or a
    ///  cartridge are not the model's.
    /// </exception>
    internal AtariBus(
        AtariRoms roms,
        AtariModel model,
        int ramSize,
        AtariVideoStandard standard,
        AtariGraphicsChip chip,
        AtariCartridge? left,
        AtariCartridge? right,
        int diskDrives,
        AtariDiskDriveKind driveKind,
        bool serialPorts)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(diskDrives);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(diskDrives, 4);
        if (diskDrives != 0 && driveKind != AtariDiskDriveKind.CommandLevel && roms.DiskDrive.IsEmpty)
        {
            throw new ArgumentException("The disk drives need their firmware; the ROMs have none.", nameof(roms));
        }

        if (roms.IsXl != model.IsXl)
        {
            throw new ArgumentException("The XL and XE have a 16 KB OS and the 400 and 800 a 10 KB one.", nameof(roms));
        }

        if (model.HasBuiltInBasic && roms.Basic.IsEmpty)
        {
            throw new ArgumentException("The model needs its built-in BASIC; the ROMs have none.", nameof(roms));
        }

        if (model.IsXl)
        {
            if (ramSize != model.DefaultRamSize && !(model == AtariModel.Atari600XL && ramSize == 0x10000))
            {
                throw new ArgumentOutOfRangeException(
                    nameof(ramSize),
                    "RAM is 16 or 64 KB on the 600XL, 128 KB on the 130XE and 64 KB on the other XL and XE models.");
            }
        }
        else if (ramSize is < 0x2000 or > 0xC000 || (ramSize & 0x1FFF) != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(ramSize), "RAM is 8 KB to 48 KB in 8 KB steps.");
        }

        if (right is not null && (model != AtariModel.Atari800 || !right.IsRight))
        {
            throw new ArgumentException("Only the 800 has a right slot, and it takes a right-slot cartridge.", nameof(right));
        }

        if (left?.IsRight == true)
        {
            throw new ArgumentException("A right-slot cartridge goes in the right slot.", nameof(left));
        }

        Model = model;
        Roms = roms;
        RamSize = ramSize;
        Standard = standard;
        Left = left;
        Right = right;

        roms.Image.CopyTo(_os.AsSpan(_os.Length - roms.Image.Length));
        _basic = model.HasBuiltInBasic ? roms.Basic.ToArray() : [];
        _extended = model == AtariModel.Atari130XE ? new byte[0x10000] : [];
        _anticPages = model == AtariModel.Atari130XE ? new byte[256] : _pages;
        ClearRam();

        Gtia = new(chip, standard);
        MapMemory();
        Antic = new(this, Gtia, standard);
        Keyboard = new(_pokey, Gtia, Antic);
        Audio = new(this);
        Cassette = new(this);
        Sio = new(this);
        _cpuHertz = AtariTiming.CpuHertz(standard);
        AtariDiskDrive[] drives = new AtariDiskDrive[diskDrives];
        for (int drive = 0; drive < diskDrives; drive++)
        {
            if (driveKind == AtariDiskDriveKind.Atari810)
            {
                drives[drive] = new Atari810(this, drive + 1, roms.DiskDrive);
                continue;
            }

            if (driveKind == AtariDiskDriveKind.Atari1050)
            {
                drives[drive] = new Atari1050(this, drive + 1, roms.DiskDrive);
                continue;
            }

            AtariSioDiskDrive sio = new(this, drive + 1);
            Sio.Attach(sio);
            drives[drive] = sio;
        }

        Drives = drives;
        PrinterPort = new(this, _cpuHertz);
        Sio.Attach(PrinterPort);
        if (serialPorts) { SerialPorts = new(this, bootable: diskDrives == 0); }
        _810s = [.. drives.OfType<Atari810>()];
        _1050s = [.. drives.OfType<Atari1050>()];
        _driveHertz = _810s.Length != 0 ? Atari810.ClockHertz : _1050s.Length != 0 ? Atari1050.ClockHertz : 0;
        _pia.PortAInput = 0xFF;
        _pia.PortBInput = 0xFF;
        _pia.CA1 = true;
        _pia.CB1 = true;
        for (int pot = 0; pot < 8; pot++) { _pokey.SetPot(pot, UnconnectedPot); }
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public AtariModel Model { get; }

    /// <summary>
    ///  Gets the ROMs: the OS, the floating point package and the disk drives' firmware.
    /// </summary>
    public AtariRoms Roms { get; }

    /// <summary>
    ///  Gets the RAM in bytes.
    /// </summary>
    public int RamSize { get; }

    /// <summary>
    ///  Gets the television standard.
    /// </summary>
    public AtariVideoStandard Standard { get; }

    /// <summary>
    ///  Gets the left (or the 400's only) cartridge, or null.
    /// </summary>
    public AtariCartridge? Left { get; }

    /// <summary>
    ///  Gets the 800's right cartridge, or null.
    /// </summary>
    public AtariCartridge? Right { get; }

    /// <summary>
    ///  Gets ANTIC.
    /// </summary>
    public Antic Antic { get; }

    /// <summary>
    ///  Gets GTIA.
    /// </summary>
    public Gtia Gtia { get; }

    /// <summary>
    ///  Gets POKEY. Get it again each time: one that was kept isn't brought to now.
    /// </summary>
    public Pokey Pokey
    {
        get
        {
            Wake();
            return _pokey;
        }
    }

    /// <summary>
    ///  Gets the 6520 PIA: port A joysticks 1 and 2, port B joysticks 3 and 4, or on the XL and XE the memory's
    ///  switches, CA2 the SIO motor, CB2 the SIO command line, CA1 the SIO proceed
    ///  line and CB1 the SIO interrupt line.
    /// </summary>
    public Pia6821 Pia
    {
        get
        {
            Wake();
            return _pia;
        }
    }

    /// <summary>
    ///  Gets the keyboard, console keys and SYSTEM RESET.
    /// </summary>
    public AtariKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the sound: POKEY and the console speaker.
    /// </summary>
    public AtariAudio Audio { get; }

    /// <summary>
    ///  Gets the serial bus.
    /// </summary>
    public AtariSioBus Sio { get; }

    /// <summary>
    ///  Gets the 410 Program Recorder on the serial bus.
    /// </summary>
    public Atari410 Cassette { get; }

    /// <summary>
    ///  Gets the disk drives on the serial bus, <c>D1:</c> first.
    /// </summary>
    public IReadOnlyList<AtariDiskDrive> Drives { get; }

    /// <summary>
    ///  Gets whether the 1200XL's light L1 is on, which the OS lights while the keyboard is disabled: port B's bit 2,
    ///  driven low.
    /// </summary>
    public bool KeyboardLight => Model == AtariModel.Atari1200XL && (_pia.PortBOutput & 0x04) == 0;

    /// <summary>
    ///  Gets whether the 1200XL's light L2 is on, which the OS lights while the international character set is chosen:
    ///  port B's bit 3, driven low.
    /// </summary>
    public bool InternationalLight => Model == AtariModel.Atari1200XL && (_pia.PortBOutput & 0x08) == 0;

    /// <summary>
    ///  Sets whether the 1200XL's jumper J1 is on, which holds paddle 4's line low: the OS then goes to the self-test
    ///  when its power-up test of the ROM and RAM fails. The other three jumpers do nothing.
    /// </summary>
    /// <param name="installed">Whether it's on.</param>
    /// <exception cref="InvalidOperationException">The machine isn't a 1200XL.</exception>
    public void SetSelfTestJumper(bool installed)
    {
        if (Model != AtariModel.Atari1200XL)
        {
            throw new InvalidOperationException("Only the 1200XL has option jumpers.");
        }

        _pokey.SetPot(4, installed ? (byte)0 : UnconnectedPot);
    }

    /// <summary>
    ///  Gets the 850 Interface Module's printer port on the serial bus.
    /// </summary>
    public AtariPrinterPort PrinterPort { get; }

    /// <summary>
    ///  Gets the serial ports of the 850 Interface Module on the serial bus, or null when they aren't there.
    /// </summary>
    public Atari850? SerialPorts { get; }

    /// <summary>
    ///  Gets the machine cycles since power-on, DMA included.
    /// </summary>
    public long Cycles { get; private set; }

    /// <summary>
    ///  Gets whether a chip is asking for an IRQ: POKEY or either side of the PIA.
    /// </summary>
    public bool InterruptRequested => _pokey.InterruptRequest || _pia.InterruptA || _pia.InterruptB;

    /// <summary>
    ///  Sets the joysticks' directions, as port A and B read them: a clear bit for each direction pushed.
    /// </summary>
    /// <param name="stick">The joystick: 0-3, or 0-1 on the XL and XE.</param>
    /// <param name="directions">Bits 0-3: up, down, left, right, set when pushed.</param>
    public void SetJoystick(int stick, int directions)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)stick, (uint)Model.ControllerPorts, nameof(stick));
        int shift = (stick & 1) * 4;
        int mask = 0x0F << shift;
        int bits = (~directions & 0x0F) << shift;
        if (stick < 2)
        {
            _pia.PortAInput = (byte)((_pia.PortAInput & ~mask) | bits);
        }
        else
        {
            _pia.PortBInput = (byte)((_pia.PortBInput & ~mask) | bits);
        }
    }

    /// <summary>
    ///  Holds or lets go of a joystick's trigger button.
    /// </summary>
    /// <param name="stick">The joystick: 0-3, or 0-1 on the XL and XE.</param>
    /// <param name="held">Whether it is held.</param>
    public void SetTrigger(int stick, bool held)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)stick, (uint)Model.ControllerPorts, nameof(stick));
        int bit = 1 << stick;
        Gtia.Triggers = (byte)(held ? Gtia.Triggers | bit : Gtia.Triggers & ~bit);
    }

    /// <summary>
    ///  Turns a paddle, or unplugs it.
    /// </summary>
    /// <param name="paddle">
    ///  The paddle, 0-7, or 0-3 on the XL and XE: port 1 has 0 and 1, whose triggers are its joystick's left and right switches.
    /// </param>
    /// <param name="value">
    ///  What it reads: 228 turned all the way counterclockwise down to 1 all the way clockwise, or null for none.
    /// </param>
    public void SetPaddle(int paddle, int? value)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)paddle, (uint)Model.ControllerPorts * 2, nameof(paddle));
        if (value is { } count)
        {
            ArgumentOutOfRangeException.ThrowIfNegative(count, nameof(value));
            ArgumentOutOfRangeException.ThrowIfGreaterThan(count, 228, nameof(value));
        }

        _pokey.SetPot(paddle, value is { } position ? (byte)position : UnconnectedPot);
    }

    /// <summary>
    ///  Points a light pen at the picture, or lifts it. Its button is its port's joystick's up switch.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each frame, as the beam passes the pen, it pulls the port's trigger line low and ANTIC latches the beam's place
    ///   in <c>PENH</c> and <c>PENV</c>. It does so only over a pixel bright enough to see, as the manuals warn; they
    ///   give no level, and a quarter of full brightness is this model's. The pulse comes 19 colour clocks behind the
    ///   beam, by the OS manual's codes for the screen's left edge (appendix L).
    ///  </para>
    /// </remarks>
    /// <param name="port">The controller port: 0-3, or 0-1 on the XL and XE.</param>
    /// <param name="place">The pixel of the frame it points at, or null to lift it.</param>
    public void SetLightPen(int port, (int X, int Y)? place)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)port, (uint)Model.ControllerPorts, nameof(port));
        if (place is not { } at)
        {
            _penPixel = -1;
            return;
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)at.X, (uint)Atari.Gtia.FrameWidth, nameof(place));
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)at.Y, (uint)Atari.Gtia.FrameHeight, nameof(place));
        _penPort = port;
        _penPixel = (at.Y << 16) | at.X;
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        int page = address >> 8;
        return _pages[page] switch
        {
            PageRam => _memory[address],
            PageRom => _os[address & 0x3FFF],
            PageIo => ReadIo(address),
            PageCartridgeControl => CartridgeControl(address, value: null),
            PageLeft => ReadCartridge(address),
            byte kind => ReadOther(kind, address)
        };
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (_pages[address >> 8])
        {
            case PageRam:
                _memory[address] = value;
                break;
            case PageExtended:
                _extended[_bank | (address & 0x3FFF)] = value;
                break;
            case PageIo:
                WriteIo(address, value);
                break;
            case PageCartridgeControl:
                CartridgeControl(address, value);
                break;
            case PageLeft:
                Left?.Access(address);
                Left?.Write(address, value, Cycles);
                break;
        }
    }

    // A read by the CPU, which Bounty Bob's banks follow. ANTIC's (DmaRead) would on the real cartridge too, but don't here.
    private byte ReadCartridge(ushort address)
    {
        if (Left is not { } cartridge) { return 0xFF; }
        cartridge.Access(address);
        return cartridge.Read(address, Cycles);
    }

    /// <summary>
    ///  Reads memory without side effects, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    public byte Peek(ushort address) => Peek(_pages[address >> 8], address);

    private byte Peek(byte kind, ushort address) => kind switch
    {
        PageRam => _memory[address],
        PageRom => _os[address & 0x3FFF],
        PageIo => PeekIo(address),
        _ => ReadOther(kind, address)
    };

    // Reads the kinds of page without side effects that most reads aren't of.
    private byte ReadOther(byte kind, ushort address) => kind switch
    {
        PageZero => 0x00,
        PageLeft => Left?.Read(address) ?? 0xFF,
        PageCartridgeControl => ReadCartridgeControl(address),
        PageRight => Right?.Read(address) ?? 0xFF,
        PageBasic => _basic[address & 0x1FFF],
        PageSelfTest => _os[SelfTestOffset | (address & 0x07FF)],
        PageExtended => _extended[_bank | (address & 0x3FFF)],
        _ => 0xFF
    };

    /// <summary>
    ///  Writes RAM directly, with no side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value; ignored where there is no RAM.</param>
    public void Poke(ushort address, byte value)
    {
        switch (_pages[address >> 8])
        {
            case PageRam:
                _memory[address] = value;
                break;
            case PageExtended:
                _extended[_bank | (address & 0x3FFF)] = value;
                break;
        }
    }

    /// <summary>
    ///  Gets the memory area an address is in.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public AtariMemoryArea Area(ushort address) => address is >= 0xD000 and < 0xD800
        ? AtariMemoryArea.Io
        : _pages[address >> 8] switch
        {
            PageLeft => AtariMemoryArea.LeftCartridge,
            PageRight => AtariMemoryArea.RightCartridge,
            PageRam => AtariMemoryArea.Ram,
            PageRom => address is >= 0xD800 and < 0xE000 ? AtariMemoryArea.FloatingPoint : AtariMemoryArea.OperatingSystem,
            PageBasic => AtariMemoryArea.BuiltInBasic,
            PageSelfTest => AtariMemoryArea.SelfTest,
            PageExtended => AtariMemoryArea.ExtendedRam,
            _ => AtariMemoryArea.None
        };

    /// <summary>
    ///  Reads for ANTIC's DMA: memory, or a register as it stands, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    public byte DmaRead(ushort address) => Peek(_anticPages[address >> 8], address);

    /// <summary>
    ///  Ends a machine cycle: POKEY, the serial bus and its devices, and the sound move on, now or, while nothing but
    ///  their counters would change, later.
    /// </summary>
    internal void Tick()
    {
        Cycles++;
        if (Cycles < _nextTick && Gtia.Triggers == _triggers && _penPixel < 0)
        {
            if (_driveHertz != 0) { TickDrives(); }
            return;
        }

        TickDevices();
    }

    /// <summary>
    ///  Gets the level of POKEY's serial output, which is right without bringing it to now.
    /// </summary>
    internal bool SerialOutputLevel => _pokey.SerialOutputLevel;

    /// <summary>
    ///  Brings POKEY and the sound to now. Called before anything looks at them.
    /// </summary>
    internal void Settle()
    {
        int owed = (int)(Cycles - _settled);
        if (owed == 0) { return; }
        _settled = Cycles;
        _pokey.AdvanceQuiet(owed);
        Audio.Advance(owed);
    }

    /// <summary>
    ///  Brings POKEY and the sound to now and runs all the devices on the next cycle. Called before anything changes them.
    /// </summary>
    internal void Wake()
    {
        Settle();
        _nextTick = 0;
    }

    private void TickDevices()
    {
        // The cycles before this one were quiet. Paid first, because a sound sink may call back.
        int owed = (int)(Cycles - _settled) - 1;
        _settled = Cycles;

        // Past, but not the 0 that waking them sets.
        _nextTick = 1;
        if (owed > 0)
        {
            _pokey.AdvanceQuiet(owed);
            Audio.Advance(owed);
        }

        _pokey.Tick();
        Sio.Tick();
        PrinterPort.Tick();
        Cassette.Tick();
        Audio.Tick();

        // Every device can pull the data-in line low; it's high when none does.
        bool level = Cassette.Level;
        if (_driveHertz != 0) { level &= StepDrives(); }
        _pokey.SerialInputLevel = level;
        StepControllers();

        // Ends a C2 pulse, so CA2Output and CB2Output read true. The PIA can't end it lazily on the CPU's count, which
        // stops while ANTIC takes cycles. Nothing here watches a pulse: the cassette motor (CA2) and the command line
        // (CB2) answer only to the manual mode.
        _ = _pia.Tick();

        // Unless something woke them meanwhile, as a sound sink that presses the recorder's keys does.
        if (_nextTick != 0) { _nextTick = NextTick(); }
    }

    // Runs the hardware-level drives for a cycle in which the other devices are quiet.
    private void TickDrives()
    {
        bool level = Cassette.Level & StepDrives();
        if (level == _pokey.SerialInputLevel) { return; }

        // POKEY sees the line's new level from the next cycle on.
        Wake();
        _pokey.SerialInputLevel = level;
    }

    // Runs a cycle of the machine's clock on the hardware-level drives, and gives whether they all leave the data-in line
    // high. The 810s run at 500 kHz and the 1050s at 1 MHz, each cycle when its share of the clock comes due.
    private bool StepDrives()
    {
        _driveClock += _driveHertz;
        bool step = _driveClock >= _cpuHertz;
        if (step) { _driveClock -= _cpuHertz; }
        bool level = true;
        foreach (Atari810 drive in _810s)
        {
            if (step) { drive.StepCycle(); }
            level &= drive.SerialOutput;
        }

        foreach (Atari1050 drive in _1050s)
        {
            if (step) { drive.StepCycle(); }
            level &= drive.SerialOutput;
        }

        return level;
    }

    // The next cycle on which a device does more than count, if nothing changes one first, or 0 for the next one.
    private long NextTick()
    {
        if (!PrinterPort.IsIdle || !Cassette.IsIdle) { return 0; }
        int quiet = _pokey.QuietCycles;
        return quiet == 0 ? 0 : Math.Min(Cycles + quiet + 1, Sio.NextEvent);
    }

    // The controller ports' trigger lines: ANTIC latches the beam's place when one is pulled low, by a button or by the
    // light pen as the beam passes it.
    private void StepControllers()
    {
        byte triggers = Gtia.Triggers;
        if (triggers != _triggers)
        {
            if ((triggers & ~_triggers) != 0) { Antic.LatchPen(Antic.Cycle * 2); }
            _triggers = triggers;
        }

        int pixel = _penPixel;
        if (pixel < 0) { return; }

        // The pulse's colour clock, counted from the start of the pen's line; near the right edge it is in the next.
        int x = pixel & 0xFFFF;
        int y = pixel >> 16;
        int clock = AtariTiming.FirstVisibleClock + (x / 2) + PenDelay;
        int line = AtariTiming.FirstDisplayLine + y;
        if (clock >= AtariTiming.ColorClocksPerLine)
        {
            clock -= AtariTiming.ColorClocksPerLine;
            line++;
        }

        if (Antic.Cycle != clock >> 1 || Antic.Line != line || !Gtia.IsLit(x, y)) { return; }
        Gtia.PulseTrigger(_penPort);
        Antic.LatchPen(clock);
    }

    // The Atari wires A0 to the PIA's port select and A1 to its control select: $D300 PORTA, $D301 PORTB,
    // $D302 PACTL, $D303 PBCTL.
    private static int PiaRegister(ushort address) => ((address & 1) << 1) | ((address >> 1) & 1);

    /// <summary>
    ///  Resets the PIA, whose reset on the XL and XE also switches the memory to its power-on state.
    /// </summary>
    internal void ResetPia()
    {
        Wake();
        _pia.Reset();
        UpdateMemoryControl();
    }

    /// <summary>
    ///  Resets the cartridges to their power-on banks.
    /// </summary>
    internal void ResetCartridges()
    {
        Left?.Reset();
        Right?.Reset();
        MapMemory();
    }

    /// <summary>
    ///  Fills the RAM as it is at power-on. Atari RAM powers on in no fixed state; MAME's reads all ones.
    /// </summary>
    internal void ClearRam()
    {
        _memory.AsSpan(0, Math.Min(RamSize, _memory.Length)).Fill(0xFF);
        _extended.AsSpan().Fill(0xFF);
    }

    // The cartridge control page: the left cartridge (or the right) switches banks, and the RAM under $8000-$BFFF
    // follows RD4 and RD5.
    private byte CartridgeControl(ushort address, byte? value)
    {
        bool changed = Left?.Control(address, value) == true;
        changed |= Right?.Control(address, value) == true;
        if (changed) { MapMemory(); }
        return value ?? ReadCartridgeControl(address);
    }

    // Nothing but a SIC! cartridge drives the bus on the page, which then reads $FF.
    private byte ReadCartridgeControl(ushort address) => Left?.ReadControl(address) ?? 0xFF;

    // Maps the pages, for the CPU and for ANTIC.
    private void MapMemory()
    {
        for (int page = 0; page < 256; page++) { _pages[page] = PageKind(page, _memoryControl & CpuExtended); }
        if (Model == AtariModel.Atari130XE)
        {
            int extended = _memoryControl & AnticExtended;
            for (int page = 0; page < 256; page++) { _anticPages[page] = PageKind(page, extended); }
        }

        // The XL's GTIA senses a cartridge on its last trigger, which reads 1 with one at $A000 (Mapping the Atari, 1018):
        // it is taken to be the slot's RD5 line, so a cartridge that switches itself off reads as none.
        Gtia.NoCartridge = Model.IsXl && Left?.Rd5 != true;
    }

    // $8000-$9FFF: the right cartridge, the left one with RD4, or RAM; $A000-$BFFF: the left cartridge with RD5, the
    // built-in BASIC, or RAM. RAM keeps its contents while something covers it.
    private byte PageKind(int page, int extended)
    {
        byte ram = page < RamSize >> 8 ? PageRam : PageEmpty;
        if (page >= 0xC0) { return HighPageKind(page, ram); }
        if (page >= 0xA0)
        {
            if (Left?.Rd5 == true) { return PageLeft; }
            return _basic.Length != 0 && (_memoryControl & BasicDisabled) == 0 ? PageBasic : ram;
        }

        if (page >= 0x80)
        {
            if (Right?.Rd4 == true) { return PageRight; }
            return Left?.Rd4 == true ? PageLeft : ram;
        }

        if (Model.IsXl
            && page is >= 0x50 and < 0x58
            && (_memoryControl & (OsEnabled | SelfTestDisabled)) == OsEnabled)
        {
            return PageSelfTest;
        }

        return page >= 0x40 && extended == 0 && _extended.Length != 0 ? PageExtended : ram;
    }

    // The registers, and the OS around them: ROM, or on the XL RAM instead.
    private byte HighPageKind(int page, byte ram)
    {
        byte os = (_memoryControl & OsEnabled) != 0 ? PageRom : ram;
        return page switch
        {
            0xD0 or 0xD2 or 0xD3 or 0xD4 => PageIo,
            0xD5 => PageCartridgeControl,
            0xD1 or 0xD6 or 0xD7 => PageEmpty,
            < 0xD0 when !Model.IsXl => PageZero,
            _ => os
        };
    }

    // Maps the XL's memory by the PIA's port B when its pins change: an output drives its pin, and an input is pulled
    // high.
    private void UpdateMemoryControl()
    {
        if (!Model.IsXl) { return; }
        byte control = _pia.PortBOutput;
        if (control == _memoryControl) { return; }
        _memoryControl = control;
        _bank = (control & 0x0C) << 12;
        MapMemory();
    }

    private byte ReadIo(ushort address) => (address >> 8) switch
    {
        0xD0 => Gtia.Read(address),
        0xD2 => ReadPokey(address),
        0xD3 => ReadPia(address),
        _ => Antic.Read(address)
    };

    private byte PeekIo(ushort address) => (address >> 8) switch
    {
        0xD0 => Gtia.Read(address),
        0xD2 => ReadPokey(address),
        0xD3 => _pia.Peek(PiaRegister(address)),
        _ => Antic.Read(address)
    };

    // POKEY's reads have no side effects.
    private byte ReadPokey(ushort address)
    {
        Settle();
        return _pokey.Peek(address & 0x0F);
    }

    // A read can begin a pulse of the PIA's, or end an interrupt.
    private byte ReadPia(ushort address)
    {
        Wake();
        return _pia.Read(PiaRegister(address));
    }

    private void WriteIo(ushort address, byte value)
    {
        switch (address >> 8)
        {
            case 0xD0:
                if ((address & 0x1F) == ConsoleRegister) { Settle(); }
                Gtia.Write(address, value, Antic.Cycle);
                break;
            case 0xD2:
                Wake();
                _pokey.Write(address & 0x0F, value);
                break;
            case 0xD3:
                Wake();
                _pia.Write(PiaRegister(address), value);
                UpdateMemoryControl();
                break;
            default:
                Antic.Write(address, value);
                break;
        }
    }
}
