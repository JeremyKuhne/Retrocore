// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's bus as the 8502 sees it, in C128 mode and C64 mode: the MMU's banking over 128K of RAM and the ROMs,
///  the 8502's port, the colour RAM and the I/O. <see cref="Z80"/> is the same bus as the Z80 sees it.
/// </summary>
/// <remarks>
///  <para>
///   What answers an address is <see cref="C128Pla"/>'s, and where RAM lands is <see cref="C128Mmu.Translate"/>'s.
///   A function ROM selected with no ROM in its socket reads as the open bus, <c>$FF</c> here (<em>Mapping</em>'s
///   <c>$FF00</c> entry: "unpredictable changing values").
///  </para>
///  <para>
///   The 8502's port at <c>$00</c> (direction) and <c>$01</c> (data), from <em>Mapping</em>'s entries for those
///   locations and the guide's chapter 16 ("Other functions"): bit 0 (LORAM) picks the colour RAM bank the processor
///   sees and bit 1 (HIRAM) the one the VIC-IIe sees; bit 2 (CHAREN), low, shows the VIC-IIe the character ROM; bits
///   3-5 are the cassette's write, key sense and motor lines; bit 6 reads the CAPS LOCK key, high while it is up; bit 7
///   has no line and reads 0. As inputs, bit 4 reads low while a Datasette key is down (<em>Mapping</em>'s
///   <c>$01</c>), bit 6 while CAPS LOCK is down, and lines 0-3 and 5 read high. A write to <c>$00</c> or <c>$01</c>
///   also writes the RAM there, not with its value but with the last byte the VIC-IIe fetched, as on the 64 (VICE's
///   <c>ram0001</c> programs).
///  </para>
///  <para>
///   The Datasette (<see cref="Cassette"/>), in both modes, as on the 64 (the guide's chapter 16: "The cassette port
///   is implemented using the zero page ports available on the 8502"; <em>Mapping</em>'s <c>$01</c> and its CIA 1
///   entry: "The timers and FLAG input line are used in reading from and writing to tape"): bit 3 writes, the motor
///   runs while bit 5 drives low (<em>Mapping</em>: "Setting this bit to %0 turns on the 9-volt power supply to the
///   motor"), and
///   the tape's read line is CIA 1's FLAG. Bit 5 as an input reads high here and leaves the motor off; whether the
///   128's motor driver holds the pin low as the 64's does is open, and matters little, as both kernals make it an
///   output at reset (the port's direction <c>$2F</c>).
///  </para>
///  <para>
///   The I/O at <c>$D000-$DFFF</c> (the CP/M BIOS's equates in the guide's appendix K and <em>Mapping</em>'s chapter
///   8): the VIC-IIe at <c>$D000</c>, the SID at <c>$D400</c>, the MMU at <c>$D500</c>, the VDC at <c>$D600</c>, the
///   colour RAM at <c>$D800</c>, CIA 1 at <c>$DC00</c> and CIA 2 at <c>$DD00</c>, and the expansion port's I/O 1 and
///   I/O 2 at <c>$DE00</c> and <c>$DF00</c>. The VIC-IIe, the SID and the CIAs are the 64's chips (<see cref="VicII"/>,
///   <see cref="Sid"/>, <see cref="Cia6526"/>); the VIC-IIe's two registers the VIC-II lacks are here
///   (<em>Mapping</em>'s <c>$D02F</c> and <c>$D030</c>): XSCAN, whose bits 0-2 are the keyboard's K0-K2 lines (<see
///   cref="C128Keyboard"/>) and read back, the rest reading 1, and CLKRATE, whose bit 0 asks for 2 MHz and bit 1 is the
///   test bit, the rest reading 1. The VDC is <see cref="C128Vdc"/>.
///  </para>
///  <para>
///   What the VIC-IIe reads (<see cref="IVicIIMemory"/>): 16K of one RAM bank, the bank the RCR's bit 6 picks
///   (<see cref="C128Mmu.VideoBank"/>) and the 16K within it CIA 2's PA0-PA1 pick, inverted, as on the 64. While
///   CHAREN is low it sees the character ROM's 128 set at <c>$1000-$1FFF</c> of every 16K (<em>Mapping</em>'s
///   <c>$01</c>), and it reads the colour RAM bank HIRAM picks.
///  </para>
///  <para>
///   C64 mode, while the MCR's bit 6 is set (<see cref="C128Mmu.C64Mode"/>): the guide's chapter 16 ("C64 mode":
///   "the C128 basically becomes a C64", its ROMs "look like Commodore 64 ROMs", cartridges "obey the Commodore 64
///   rules for mapping") and chapter 13 (the MCR: "MMU disappears from memory map"). The 8721 PLA then decodes as the
///   64's PLA does (<see cref="C64Pla"/>), from the port's LORAM, HIRAM and CHAREN and the expansion port's GAME and
///   EXROM, with C64 mode's ROM (251913-01) as BASIC and the kernal, the character ROM's 64 set (its first 4K, the
///   64's 901225) at <c>$D000</c> and, for the VIC-IIe, at <c>$1000-$1FFF</c> of its banks at <c>$0000</c> and
///   <c>$8000</c> (chapter 8: "In C64 mode the character ROM is available only in banks 0 and 2"). The MMU's
///   registers are gone from <c>$D500</c> and <c>$FF00</c>; the rest of the I/O stays, the VDC and the VIC-IIe's two
///   registers with it (<em>Mapping</em>'s appendix E). The colour RAM has one bank (chapter 8, "Color RAM banking":
///   the second "is not available in C64 mode"), which is the one LORAM and HIRAM pick when high, bank 1 (VICE's
///   <c>c64modemmu-16</c>). The MMU "is still used by the hardware to manage memory" (chapter 16): the banks and page
///   pointers set in C128 mode still apply, as <see cref="C128Mmu"/> says. The kernal's C64_MODE is called in the
///   system map, whose bank is 0, and leaves the other registers as they were.
///  </para>
///  <para>
///   A 64 cartridge (<see cref="C64Cartridge"/>) drives the expansion port's GAME and EXROM, which the MMU reads in its
///   MCR (<see cref="C128Mmu.GameLow"/>) and the kernal's reset tests to enter C64 mode (<em>Mapping</em>'s
///   <c>$E242</c>), and answers at ROML and ROMH in C64 mode and at I/O 1 and I/O 2 in either mode. Its freeze button
///   pulls NMI and maps the cartridge in Ultimax at the processor's next read of <c>$FFFA</c>, its NMI vector fetch,
///   as on the 64 (<see cref="FreezeCartridge"/>).
///  </para>
/// </remarks>
internal sealed class C128Bus : IBus<ushort, byte>, IVicIIMemory, IRamExpansionBus
{
    private const byte OpenBus = 0xFF;

    // Where the character ROM's 128 sets, upper and lower case, start, which 128 mode maps (its first 4K are the
    // 64's), and their size.
    private const int C128SetsStart = 0x1000;
    private const int C128SetsSize = 0x1000;

    // The port's direction and data registers.
    private byte _portDirection;
    private byte _portData;

    // The kernal's count of the keys in its buffer, NDX, and the most it holds, XMAX as the kernal sets it.
    private const int KeyCount = 0xD0;
    private const int KeyBufferSize = 10;

    private readonly byte[] _ram = new byte[0x20000];
    private readonly byte[] _colourRam = new byte[0x800];
    private readonly byte[] _basicLow;
    private readonly byte[] _basicHigh;
    private readonly byte[] _kernal;
    private readonly byte[] _characters;
    private readonly byte[] _c64;

    // The internal function ROM socket's ROM, its $8000-$BFFF and its $C000-$FFFF; empty when the socket is.
    private byte[] _internalFunction = [];

    // The VIC-IIe's own registers: XSCAN's three lines and CLKRATE's two bits, at power-on (assumed) high and 1 MHz.
    private byte _keyLines = 7;
    private byte _clockRate;

    // The CIAs keep time against the bus's clock, which Tick advances, and the bus keeps their interrupts from one look
    // to the next, looking again only once the clock says one of them may have changed them.
    private readonly CycleClock _ciaClock = new();
    private bool _cia1Interrupt;
    private bool _cia2Interrupt;
    private readonly double _mainsHertz;
    private double _mainsPhase;

    // The keyboard's version when the CIAs' inputs were last set; a joystick's change makes it an old one.
    private int _keyboardVersion;

    // What CIA 1 pulls on the fast serial bus through its drivers: DATA from SP and SRQ from CNT, while FSDIR is high.
    private bool _fastDataLow;
    private bool _fastClockLow;
    private bool _restore;
    private int _restorePulse;

    /// <summary>
    ///  Creates the bus at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">
    ///  The VIC-IIe, by the VIC-II it extends: the 8564 is an NTSC 6567R8's, the 8566 a PAL 6569's.
    /// </param>
    public C128Bus(C128Roms roms, VicIIModel model = VicIIModel.Mos6567R8)
    {
        ArgumentNullException.ThrowIfNull(roms);
        _basicLow = roms.BasicLow.ToArray();
        _basicHigh = roms.BasicHigh.ToArray();
        _kernal = roms.Kernal.ToArray();
        _characters = roms.Characters.ToArray();
        _c64 = roms.C64.ToArray();
        Cia1 = new(_ciaClock, Cia6526Revision.Mos6526);
        Cia2 = new(_ciaClock, Cia6526Revision.Mos6526);
        Vic = new(this, model);
        Sid = new(SidModel.Mos6581, Vic.CpuHertz);
        Vdc = new(Vic.CpuHertz);
        Vdc.KnowGlyphs(_characters.AsSpan(C128SetsStart, C128SetsSize));
        Keyboard = new(Vic.CpuHertz);
        _mainsHertz = model == VicIIModel.Mos6569 ? 50 : 60;
        Z80 = new(this);
        SerialPort = Serial.Attach();
        byte tapVideo = model == VicIIModel.Mos6569 ? TapFormat.Pal : TapFormat.Ntsc;
        Cassette = new(
            "cassette",
            "Cassette",
            "8502 port: bit 4 senses the keys, bit 5 runs the motor, bit 3 writes; CIA 1: FLAG reads the tape",
            Vic.CpuHertz,
            TapFormat.C64Machine,
            tapVideo);

        UpdateInputs();
    }

    /// <summary>
    ///  Gets the VIC-IIe.
    /// </summary>
    public VicII Vic { get; }

    /// <summary>
    ///  Gets the VDC, the 80-column chip.
    /// </summary>
    public C128Vdc Vdc { get; }

    /// <summary>
    ///  Gets the SID.
    /// </summary>
    public Sid Sid { get; }

    /// <summary>
    ///  Gets CIA 1, which scans the keyboard.
    /// </summary>
    public Cia6526 Cia1 { get; }

    /// <summary>
    ///  Gets CIA 2, which picks the VIC-IIe's 16K and drives the serial bus.
    /// </summary>
    public Cia6526 Cia2 { get; }

    /// <summary>
    ///  Gets the RS-232 interface on the user port, or null: CIA 2's port B, PA2 and FLAG.
    /// </summary>
    internal UserPortRs232? Rs232 { get; set; }

    /// <summary>
    ///  Gets the serial bus, where <see cref="C128Machine.AddDisk(Serial.Cbm1541Roms, int)"/> connects 1541s,
    ///  <see cref="C128Machine.AddDisk(Serial.Cbm1571Roms, int)"/> 1571s and
    ///  <see cref="C128Machine.AddDisk(Serial.Cbm1581Roms, int)"/> 1581s.
    /// </summary>
    public SerialBus Serial { get; } = new();

    /// <summary>
    ///  Gets the 128's own port on the serial bus.
    /// </summary>
    public SerialPort SerialPort { get; }

    /// <summary>
    ///  Gets the Datasette on the cassette port. A TAP image it saves names the 64, whose format it shares, and the
    ///  VIC-IIe's standard.
    /// </summary>
    public CommodoreDatasette Cassette { get; }

    /// <summary>
    ///  Gets or sets what reads the 8502's program counter, for the VIC-IIe's c-accesses before it has the bus.
    /// </summary>
    internal Func<ushort>? ProgramCounter { get; set; }

    /// <summary>
    ///  Gets the keyboard: the 64's matrix, the 128's keys on K0-K2, and CAPS LOCK.
    /// </summary>
    public C128Keyboard Keyboard { get; }

    /// <summary>
    ///  Gets the paddles in the control ports: port 1's X and Y, then port 2's, each 0-255, or <c>$FF</c> where none is
    ///  connected. The SID reads the port CIA 1's PA6 and PA7 choose, as on the 64.
    /// </summary>
    public byte[] Paddles { get; } = [0xFF, 0xFF, 0xFF, 0xFF];

    /// <summary>
    ///  Gets or sets the 1351 mouse in control port 1, or null: it sets that port's paddles and joystick as the SID
    ///  reads them.
    /// </summary>
    internal Commodore1351Mouse? Mouse { get; set; }

    /// <summary>
    ///  Gets or sets the switches of the joystick in control port 1, which pull CIA 1's port B lines 0-4 low, the
    ///  keyboard's rows: up, down, left, right and the fire button, as on the 64.
    /// </summary>
    public CommodoreJoystick Joystick1
    {
        get;
        set
        {
            field = value;
            _keyboardVersion = Keyboard.Version - 1;
        }
    }

    /// <summary>
    ///  Gets or sets the switches of the joystick in control port 2, which pull CIA 1's port A lines 0-4 low, the
    ///  keyboard's columns, as on the 64.
    /// </summary>
    public CommodoreJoystick Joystick2
    {
        get;
        set
        {
            field = value;
            _keyboardVersion = Keyboard.Version - 1;
        }
    }

    /// <summary>
    ///  Gets the levels XSCAN drives on the keyboard's K0-K2 lines, in bits 0-2.
    /// </summary>
    public int KeyLines => _keyLines;

    /// <summary>
    ///  Gets whether CLKRATE asks for 2 MHz.
    /// </summary>
    public bool FastClock => (_clockRate & 1) != 0;

    /// <summary>
    ///  Gets or sets whether an access has reached one of the I/O chips the 1 MHz clock drives since the machine last
    ///  cleared it: the PLA's /IOACC, which has the VIC-IIe stretch a 2 MHz cycle (the guide's chapter 16, "Clock
    ///  stretching"). The chips are the VIC-IIe, the SID, the CIAs and I/O 1 and 2. The VDC is left out, as
    ///  <em>Mapping</em>'s <c>$D030</c> says it keeps up at 2 MHz, though the guide's chapter 16 ("The programmed
    ///  logic array") lists it in the PLA's I/O group with the others; the MMU and the colour RAM are left out too
    ///  (inferred: the guide lists neither in the group, and the colour RAM is static RAM). MAME's traces can't settle
    ///  the three, as MAME doesn't model the stretching.
    /// </summary>
    public bool ClockedIoAccessed { get; set; }

    /// <summary>
    ///  Gets the VIC-IIe's 16K within its RAM bank: <c>$0000</c>, <c>$4000</c>, <c>$8000</c> or <c>$C000</c>, as CIA
    ///  2's PA0 and PA1 choose, inverted.
    /// </summary>
    public int VideoBank => (~Cia2.PortAOutput & 3) << 14;

    /// <summary>
    ///  Gets whether CIA 1, the VIC-IIe or a RAM expansion unit asserts IRQ.
    /// </summary>
    public bool InterruptRequested
    {
        get
        {
            LookAtCias();
            return _cia1Interrupt || Vic.InterruptRequested || RamExpansion?.InterruptRequested == true;
        }
    }

    /// <summary>
    ///  Gets whether CIA 2, RESTORE or a cartridge asserts NMI.
    /// </summary>
    public bool NonMaskableInterruptRequested
    {
        get
        {
            LookAtCias();
            return _cia2Interrupt || _restorePulse > 0 || Cartridge?.Nmi == true;
        }
    }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public C128Mmu Mmu { get; } = new();

    /// <summary>
    ///  Gets the bus as the Z80 sees it.
    /// </summary>
    public C128Z80Bus Z80 { get; }

    /// <summary>
    ///  Puts a ROM in the internal function ROM socket, or empties it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The MMU's configuration register maps a function ROM at <c>$8000-$BFFF</c> (bits 2-3 <c>%01</c> for the
    ///   internal one, <c>%10</c> the external, a cartridge's: <see cref="FunctionCartridge"/>) and at
    ///   <c>$C000-$FFFF</c> (bits 4-5), the I/O, when selected, covering <c>$D000-$DFFF</c> (<see cref="C128Pla"/>). A
    ///   ROM's first 16K is the low space's and its second the high space's. The socket takes only a 32K ROM (the
    ///   guide's chapter 16, "Read only memory": "All internal C128 function ROMs will be the 32K x 8 variety"). The
    ///   kernal looks for a ROM in all four spaces (chapter 13, START's step 8, POLL), whose text allows 16K in the
    ///   internal low space too; the socket follows chapter 16. An empty socket reads as an open bus.
    ///  </para>
    /// </remarks>
    /// <param name="rom">The ROM: 32K, or empty to empty the socket.</param>
    /// <exception cref="InvalidDataException">The ROM has another length.</exception>
    public void InsertFunctionRom(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is not (0 or 0x8000))
        {
            throw new InvalidDataException($"A function ROM is 32K; this one is {rom.Length} bytes.");
        }

        _internalFunction = rom.ToArray();
    }

    /// <summary>
    ///  Gets whether the internal function ROM socket has a ROM.
    /// </summary>
    public bool HasFunctionRom => _internalFunction.Length != 0;

    /// <summary>
    ///  Gets the 128 cartridge in the expansion port, or null: its ROMs are the external function ROM, which only C128
    ///  mode maps, and it leaves GAME and EXROM high.
    /// </summary>
    public C128Cartridge? FunctionCartridge { get; private set; }

    /// <summary>
    ///  Puts a 128 cartridge in the expansion port, or takes it out, as with the power off: the machine should be reset
    ///  after, as the kernal looks for it then.
    /// </summary>
    /// <param name="cartridge">The cartridge, or null for none.</param>
    /// <exception cref="InvalidOperationException">A 64 cartridge or a RAM expansion unit is in the port.</exception>
    public void InsertFunctionCartridge(C128Cartridge? cartridge)
    {
        if (cartridge is not null)
        {
            RefuseFullPort(Cartridge is not null || RamExpansion is not null);
        }

        FunctionCartridge = cartridge;
        cartridge?.Reset();
    }

    // The expansion port takes one thing.
    private static void RefuseFullPort(bool full)
    {
        if (full)
        {
            throw new InvalidOperationException("A cartridge or a RAM expansion unit is in the expansion port.");
        }
    }

    /// <summary>
    ///  Gets the 64 cartridge in the expansion port, or null.
    /// </summary>
    public C64Cartridge? Cartridge { get; private set; }

    /// <summary>
    ///  Puts a 64 cartridge in the expansion port, or takes it out, as with the power off: the machine should be reset
    ///  after. Its GAME and EXROM lines reach the MMU, so the kernal's reset finds it and enters C64 mode.
    /// </summary>
    /// <param name="cartridge">The cartridge, or null for none.</param>
    /// <exception cref="InvalidOperationException">A 128 cartridge or a RAM expansion unit is in the port.</exception>
    public void InsertCartridge(C64Cartridge? cartridge)
    {
        if (cartridge is not null)
        {
            RefuseFullPort(FunctionCartridge is not null || RamExpansion is not null);
        }

        Cartridge = cartridge;
        cartridge?.Reset();
        FollowCartridge();
    }

    /// <summary>
    ///  Gets the RAM expansion unit in the expansion port, or null: its registers are at I/O 2 in both modes.
    /// </summary>
    public CommodoreRamExpansion? RamExpansion { get; private set; }

    /// <summary>
    ///  Puts a RAM expansion unit in the expansion port, as with the power off.
    /// </summary>
    /// <param name="unit">The unit.</param>
    /// <exception cref="InvalidOperationException">A cartridge is in the port.</exception>
    public void InsertRamExpansion(CommodoreRamExpansion unit)
    {
        RefuseFullPort(Cartridge is not null || FunctionCartridge is not null);

        RamExpansion = unit;
    }

    /// <summary>
    ///  Gets or sets whether the RAM expansion unit holds the processors off the bus in this cycle. A read the 8502
    ///  is held at then has no side effects, as it makes it again once it has the bus, and its writes don't reach memory.
    /// </summary>
    internal bool ProcessorHeld { get; set; }

    /// <summary>
    ///  Presses the 64 cartridge's freeze button, if it has one: it pulls NMI, and maps itself in Ultimax when the
    ///  processor fetches the NMI vector, which C64 mode's map then shows (C128 mode's map does not follow GAME and
    ///  EXROM).
    /// </summary>
    /// <returns>Whether the cartridge has the button.</returns>
    public bool FreezeCartridge()
    {
        bool frozen = Cartridge?.Freeze() == true;
        FollowCartridge();
        return frozen;
    }

    /// <summary>
    ///  Gets the 128K of RAM, bank 1's from <c>$10000</c>.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the port's level on each line: the data register where a line is an output, and where it is an input,
    ///  high but for bit 4 while a Datasette key is down and bit 6 while CAPS LOCK is down; bit 7 has no line and reads
    ///  0.
    /// </summary>
    public byte PortLines
    {
        get
        {
            int inputs = (Keyboard.CapsLock ? 0x3F : 0x7F) & (Cassette.KeyDown ? ~0x10 : 0xFF);
            return (byte)(((_portData & _portDirection) | (inputs & ~_portDirection)) & 0x7F);
        }
    }

    /// <summary>
    ///  Gets the colour RAM bank the processor sees: LORAM, the port's bit 0, in C128 mode; bank 1 in C64 mode.
    /// </summary>
    public int ProcessorColourBank => Mmu.C64Mode ? 1 : PortLines & 1;

    /// <summary>
    ///  Gets the lines the PLA decodes C64 mode's map from: LORAM, HIRAM and CHAREN from the port, and the expansion
    ///  port's GAME and EXROM as the MMU's MCR reads them, each bit set where the line is high (<see cref="C64Pla"/>).
    /// </summary>
    public int C64Lines => (PortLines & 7) | (Mmu.GameLine ? C64Pla.Game : 0) | (Mmu.ExRomLine ? C64Pla.ExRom : 0);

    /// <summary>
    ///  Resets what the system's RESET line resets here: the MMU, which leaves C64 mode, the port, the CIAs, the SID
    ///  and a cartridge. The VIC-IIe keeps its state, as the VIC-II has no reset line (the kernal's IOINIT sets
    ///  CLKRATE, <em>Mapping</em>'s <c>$D030</c>), and so does the VDC, whose reset is not settled.
    /// </summary>
    public void Reset()
    {
        Mmu.Reset();
        _portDirection = 0;
        _portData = 0;
        Cia1.Reset();
        Cia2.Reset();
        Sid.Reset();
        Cartridge?.Reset();
        FunctionCartridge?.Reset();
        RamExpansion?.Reset();
        ProcessorHeld = false;
        FollowCartridge();
        UpdateInputs();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the VIC-IIe holds BA low the 8502 is held at a read it repeats, so that read has no side effects.
    ///  </para>
    /// </remarks>
    public byte Read(ushort address)
    {
        // A freezer maps itself in at the processor's next read of $FFFA, which in practice is the NMI vector fetch.
        if (address == 0xFFFA && Cartridge is { FreezePending: true } cartridge)
        {
            cartridge.EnterFreeze();
            FollowCartridge();
        }

        return address switch
        {
            0 => _portDirection,
            1 => PortLines,
            _ => ReadMemory(address, sideEffects: !Vic.BusUnavailable && !ProcessorHeld)
        };
    }

    /// <summary>
    ///  Reads without a read's side effects, such as clearing a CIA's interrupt flags.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte a read would return.</returns>
    public byte Peek(ushort address) => address switch
    {
        0 => _portDirection,
        1 => PortLines,
        _ => ReadMemory(address, sideEffects: false)
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        // A write that follows the one that gave a RAM expansion unit the bus finds the processor's lines cut off, as
        // on the 64.
        if (ProcessorHeld)
        {
            return;
        }

        // The port keeps the value inside the 8502: RAM takes whatever is on the bus, the last byte the VIC-IIe
        // fetched.
        if (address == 0)
        {
            _portDirection = value;
            value = Vic.LastFetch;
        }
        else if (address == 1)
        {
            _portData = value;
            value = Vic.LastFetch;
        }

        WriteMemory(address, value);

        // The unit sees the processor's address, whatever is mapped there. The guide of the 1700 says the Z80 must not
        // be in control when a transfer is asked for, so its writes here start none.
        if (address == 0xFF00)
        {
            RamExpansion?.FF00Written();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The unit sees the configuration register's map, but its RAM is the bank the RAM configuration register gives the
    ///   VIC-IIe, all 64K of it, with no common RAM (<em>Mapping</em>, in its entry for the unit's register
    ///   <c>$DF02</c>) and no page moved (inferred, as the MMU takes it for the VIC-IIe). It can't reach the MMU or the
    ///   VDC (<em>Commodore 128 Programmer's Reference Guide</em>, "The shared address bus"), so <c>$FF00-$FF04</c> are what the map has around them.
    ///  </para>
    /// </remarks>
    byte IRamExpansionBus.ReadForDma(ushort address)
    {
        if (Mmu.C64Mode)
        {
            return ReadC64(address, sideEffects: true, dma: true);
        }

        C128Bank bank = C128Pla.ProcessorMap(Mmu.Configuration, write: false)[address >> 10];
        return bank switch
        {
            C128Bank.Ram => _ram[(Mmu.VideoBank << 16) | address],
            C128Bank.Io => ReadIo(address & 0xFFF),
            _ => ReadRom(bank, address)
        };
    }

    /// <inheritdoc/>
    void IRamExpansionBus.WriteForDma(ushort address, byte value)
    {
        if (Mmu.C64Mode)
        {
            WriteC64(address, value, dma: true);
        }
        else if (C128Pla.ProcessorMap(Mmu.Configuration, write: false)[address >> 10] == C128Bank.Io)
        {
            WriteIo(address & 0xFFF, value);
        }
        else
        {
            _ram[(Mmu.VideoBank << 16) | address] = value;
        }
    }

    /// <summary>
    ///  Reads the memory map, as either processor sees it past the 8502's port.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="sideEffects">Whether an I/O read has its side effects.</param>
    /// <param name="z80">Whether the Z80 reads, whose memory cycles miss the I/O block in C128 mode.</param>
    /// <returns>The byte.</returns>
    internal byte ReadMemory(int address, bool sideEffects = true, bool z80 = false)
    {
        if (Mmu.C64Mode)
        {
            return ReadC64(address, sideEffects);
        }

        if ((uint)(address - 0xFF00) <= 4)
        {
            return Mmu.ReadHigh(address - 0xFF00);
        }

        C128Bank bank = C128Pla.ProcessorMap(Configuration(z80), write: false)[address >> 10];
        return bank switch
        {
            C128Bank.Ram => _ram[Mmu.Translate(address)],
            C128Bank.Io => ReadIo(address & 0xFFF, sideEffects),
            _ => ReadRom(bank, address)
        };
    }

    // The configuration a processor's memory cycles see in C128 mode: the Z80 reaches the I/O block with I/O cycles, so
    // what is under it answers its memory cycles.
    private int Configuration(bool z80) => Mmu.Configuration | (z80 ? 1 : 0);

    // C128 mode's ROMs.
    private byte ReadRom(C128Bank bank, int address) =>
        bank switch
        {
            C128Bank.BasicLow => _basicLow[address - 0x4000],
            C128Bank.BasicHigh => _basicHigh[address - 0x8000],
            C128Bank.Kernal => _kernal[address - 0xC000],
            C128Bank.CharacterRom => _characters[0x1000 | (address & 0xFFF)],
            C128Bank.InternalFunctionRom => _internalFunction.Length != 0 ? _internalFunction[address - 0x8000] : OpenBus,
            C128Bank.ExternalFunctionRom => FunctionCartridge?.Read(address) ?? OpenBus,
            _ => OpenBus
        };

    /// <summary>
    ///  Writes the memory map, as either processor sees it past the 8502's port.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    /// <param name="z80">Whether the Z80 writes, whose memory cycles miss the I/O block in C128 mode.</param>
    internal void WriteMemory(int address, byte value, bool z80 = false)
    {
        if (Mmu.C64Mode)
        {
            WriteC64(address, value);
            return;
        }

        if ((uint)(address - 0xFF00) <= 4)
        {
            Mmu.WriteHigh(address - 0xFF00, value);
            return;
        }

        C128Bank readBank = C128Pla.ProcessorMap(Configuration(z80), write: false)[address >> 10];
        if (readBank == C128Bank.Io)
        {
            WriteIo(address & 0xFFF, value);
        }
        else
        {
            _ram[Mmu.Translate(address, readBank == C128Bank.Ram)] = value;
        }
    }

    /// <summary>
    ///  Reads the I/O block.
    /// </summary>
    /// <param name="offset">The offset from <c>$D000</c>.</param>
    /// <param name="sideEffects">
    ///  Whether the read has its side effects, such as clearing a CIA's interrupt flags.
    /// </param>
    /// <returns>The byte.</returns>
    internal byte ReadIo(int offset, bool sideEffects = true)
    {
        ClockedIoAccessed |= sideEffects && IsClocked(offset);
        switch (offset >> 8)
        {
            case 5 or 6 when RamExpansion is { HasBus: true }:
                return OpenBus;
            case < 4:
                return ReadVic(offset, sideEffects);
            case 4:
                return sideEffects ? Sid.Read(offset) : Sid.Peek(offset);
            case 5:
                return Mmu.C64Mode ? OpenBus : Mmu.ReadIo(offset);
            case 6:
                return sideEffects ? Vdc.Read(offset) : Vdc.Peek(offset);
            case >= 8 and < 0xC:
                return (byte)(_colourRam[(ProcessorColourBank << 10) | (offset & 0x3FF)] | 0xF0);
            case 0xC:
                UpdateInputs(lightPen: sideEffects);
                return sideEffects ? Cia1.Read((byte)offset) : Cia1.Peek((byte)offset);
            case 0xD:
                UpdateInputs(lightPen: sideEffects);
                return sideEffects ? Cia2.Read((byte)offset) : Cia2.Peek((byte)offset);
            case 0xE when Cartridge is not null:
                byte? io1 = Cartridge.ReadIo1(0xD000 | offset, sideEffects);
                FollowCartridge();
                return io1 ?? OpenBus;
            case 0xE or 0xF when FunctionCartridge is not null:
                return FunctionCartridge.ReadIo(0xD000 | offset) ?? OpenBus;
            case 0xF when RamExpansion is not null:
                // The unit does not answer itself while it has the bus (inferred).
                return RamExpansion.HasBus ? OpenBus : RamExpansion.Read(offset, sideEffects);
            case 0xF when Cartridge is not null:
                byte? io2 = Cartridge.ReadIo2(0xD000 | offset, sideEffects);
                FollowCartridge();
                return io2 ?? OpenBus;
            default:
                return OpenBus;
        }
    }

    /// <summary>
    ///  Writes the I/O block.
    /// </summary>
    /// <param name="offset">The offset from <c>$D000</c>.</param>
    /// <param name="value">The byte.</param>
    internal void WriteIo(int offset, byte value)
    {
        ClockedIoAccessed |= IsClocked(offset);
        switch (offset >> 8)
        {
            case 5 or 6 when RamExpansion is { HasBus: true }:
                break;
            case < 4 when (offset & 0x3F) == 0x2F:
                _keyLines = (byte)(value & 7);
                Vic.TakeRegisterBus(value);
                UpdateInputs();
                break;
            case < 4 when (offset & 0x3F) == 0x30:
                _clockRate = (byte)(value & 3);
                Vic.TakeRegisterBus(value);
                break;
            case < 4:
                Vic.Write(offset, value);
                break;
            case 4:
                Sid.Write(offset, value);
                break;
            case 5 when !Mmu.C64Mode:
                Mmu.WriteIo(offset, value);
                break;
            case 6:
                Vdc.Write(offset, value);
                break;
            case >= 8 and < 0xC:
                _colourRam[(ProcessorColourBank << 10) | (offset & 0x3FF)] = (byte)(value & 0x0F);
                break;
            case 0xC:
                Cia1.Write((byte)offset, value);
                UpdateInputs();
                break;
            case 0xD:
                Cia2.Write((byte)offset, value);
                UpdateInputs();
                break;
            case 0xE or 0xF when FunctionCartridge is not null:
                FunctionCartridge.WriteIo(0xD000 | offset, value);
                break;
            case 0xE:
                Cartridge?.WriteIo1(0xD000 | offset, value);
                FollowCartridge();
                break;
            case 0xF when RamExpansion is not null:
                if (!RamExpansion.HasBus)
                {
                    RamExpansion.Write(offset, value);
                }

                break;
            case 0xF:
                Cartridge?.WriteIo2(0xD000 | offset, value);
                FollowCartridge();
                break;
        }
    }

    // C64 mode's map, as the 64's PLA decodes it; the MMU translates a processor's RAM, and a RAM
    // expansion unit's is the VIC-IIe's bank.
    private byte ReadC64(int address, bool sideEffects, bool dma = false) =>
        C64Pla.ProcessorMap(C64Lines, write: false)[address >> 12] switch
        {
            C64Bank.Ram => _ram[dma ? (Mmu.VideoBank << 16) | address : Mmu.Translate(address)],
            C64Bank.Basic => C64Rom(address & 0x1FFF),
            C64Bank.Kernal => C64Rom(0x2000 | (address & 0x1FFF)),
            C64Bank.CharacterRom => _characters[address & 0x0FFF],
            C64Bank.Io => ReadIo(address & 0xFFF, sideEffects),
            C64Bank.RomL => Cartridge?.ReadRomL(address) ?? OpenBus,
            C64Bank.RomH => Cartridge?.ReadRomH(address) ?? OpenBus,
            _ => OpenBus
        };

    private void WriteC64(int address, byte value, bool dma = false)
    {
        switch (C64Pla.ProcessorMap(C64Lines, write: true)[address >> 12])
        {
            case C64Bank.Ram:
                _ram[dma ? (Mmu.VideoBank << 16) | address : RamAddress((ushort)address)] = value;
                break;
            case C64Bank.Io:
                WriteIo(address & 0xFFF, value);
                break;
            case C64Bank.RomL or C64Bank.RomH:
                // Only in Ultimax: the cartridge's RAM may take it.
                Cartridge?.WriteRom(address, value);
                break;
        }
    }

    private byte C64Rom(int offset) => offset < _c64.Length ? _c64[offset] : OpenBus;

    // Has the MMU read the cartridge's GAME and EXROM again, as they may have moved.
    private void FollowCartridge()
    {
        Mmu.GameLow = Cartridge is { Game: false };
        Mmu.ExRomLow = Cartridge is { ExRom: false };
    }

    // Whether an offset into the I/O block is one of the chips the 1 MHz clock drives (see ClockedIoAccessed).
    private static bool IsClocked(int offset) => (offset >> 8) is < 5 or >= 0xC;

    /// <inheritdoc/>
    byte IVicIIMemory.Fetch(int address)
    {
        address &= 0x3FFF;
        if (Mmu.C64Mode)
        {
            return C64Pla.Video(address, (Cia2.PortAOutput & 1) != 0, C64Lines) switch
            {
                C64Bank.CharacterRom => _characters[address & 0x0FFF],

                // In Ultimax the VIC-IIe's $3000-$3FFF, in each bank, is ROMH's last 4K, as on the 64.
                C64Bank.RomH => Cartridge?.ReadRomH(0x1000 | (address & 0x0FFF)) ?? OpenBus,
                _ => _ram[(Mmu.VideoBank << 16) | VideoBank | address]
            };
        }

        return IsCharacterRom(address)
            ? _characters[0x1000 | (address & 0x0FFF)]
            : _ram[(Mmu.VideoBank << 16) | VideoBank | address];
    }

    /// <inheritdoc/>
    byte IVicIIMemory.FetchColour(int index) => _colourRam[(VideoColourBank << 10) | (index & 0x3FF)];

    /// <inheritdoc/>
    byte IVicIIMemory.ProcessorByte() => ProgramCounter is { } counter
        ? _ram[Mmu.Translate(counter())]
        : (byte)0xFF;

    /// <inheritdoc/>
    bool IVicIIMemory.IsCharacterRom(int address) => Mmu.C64Mode
        ? C64Pla.Video(address & 0x3FFF, (Cia2.PortAOutput & 1) != 0, C64Lines) == C64Bank.CharacterRom
        : IsCharacterRom(address & 0x3FFF);

    /// <summary>
    ///  Gets the colour RAM bank the VIC-IIe sees: HIRAM, the port's bit 1, in C128 mode; bank 1 in C64 mode.
    /// </summary>
    public int VideoColourBank => Mmu.C64Mode ? 1 : (PortLines >> 1) & 1;

    /// <summary>
    ///  Runs the VIC-IIe's cycle, which comes before the processor's access in it.
    /// </summary>
    internal void TickVideo() => Vic.Tick();

    /// <summary>
    ///  Advances the other devices one bus cycle, after the processor's access in it.
    /// </summary>
    internal void Tick()
    {
        _ciaClock.Advance();
        _mainsPhase += _mainsHertz;
        if (_mainsPhase >= Vic.CpuHertz)
        {
            _mainsPhase -= Vic.CpuHertz;
            Cia1.TodTick();
            Cia2.TodTick();
        }

        // The SID reads its paddles every 512 cycles, so they are routed to it just before.
        if (Sid.ReadsPaddlesNext)
        {
            if (Mouse is { } mouse) { Joystick1 = mouse.Read(Paddles); }
            ControlPortPaddles.Route(Sid, Cia1.PortA, Paddles);
        }

        Sid.Tick();
        Vdc.Tick();

        // BASIC 7.0 leaves the keys in the kernal's buffer while it stores a line: over a second in a long program,
        // where more than ten would be typed.
        bool z80 = Mmu.Z80Enabled;
        Keyboard.Tick(z80, full: _ram[KeyCount] == KeyBufferSize && !z80 && !Mmu.C64Mode);

        // The tape's read line is CIA 1's FLAG, whose falling edge interrupts. The motor runs while bit 5 drives low;
        // bit 3 writes. The guide's CIA 1 map also names FLAG the serial bus's SRQ input, which is not wired here:
        // with it the boot's fast byte sets FLAG where MAME's trace does not (C128OracleTests), so it waits for the
        // oracle question to be settled.
        int driven = _portData & _portDirection;
        Cassette.Tick(motor: (driven & 0x20) == 0 && (_portDirection & 0x20) != 0, write: (driven & 0x08) != 0);
        if (Cia1.Flag != Cassette.Read)
        {
            Cia1.Flag = Cassette.Read;
        }

        if (Rs232 is { } rs232) { TickRs232(rs232); }

        UpdateFastSerial();
        if (_keyboardVersion != Keyboard.Version)
        {
            _keyboardVersion = Keyboard.Version;
            UpdateInputs();
        }

        if (_restorePulse > 0)
        {
            _restorePulse--;
        }

        // RESTORE triggers a 556 timer, whose short pulse is the NMI, as on the 64.
        if (_restore != Keyboard.Main.Restore)
        {
            _restore = Keyboard.Main.Restore;
            if (_restore)
            {
                _restorePulse = 64;
            }
        }
    }

    /// <summary>
    ///  Sets the levels the CIAs read from outside: the keyboard's and the joysticks', through both of CIA 1's ports,
    ///  and the serial bus's, after pulling its lines as CIA 2's PA3-PA5 drive them, through PA6 (CLK) and PA7 (DATA), as on the 64.
    /// </summary>
    /// <param name="lightPen">Whether to move the VIC-IIe's light pen pin too, which a peek does not.</param>
    internal void UpdateInputs(bool lightPen = true)
    {
        // Each stick pulls its port's lines low, which the matrix carries to the other port as a key would.
        byte stick1 = (byte)~((int)Joystick1 & 0x1F);
        byte stick2 = (byte)~((int)Joystick2 & 0x1F);
        byte columns = (byte)(Cia1.PortAOutput & stick2);
        byte rows = (byte)(Cia1.PortBOutput & stick1);
        Cia1.PortBInput = (byte)(Keyboard.ReadRows(columns, _keyLines) & stick1);
        Cia1.PortAInput = (byte)(Keyboard.Main.ReadColumns(rows) & stick2);

        // The VIC-IIe's light pen pin is CIA 1's PB4, as on the 64.
        if (lightPen)
        {
            Vic.LightPen = (Cia1.PortB & 0x10) != 0;
        }

        byte serial = Cia2.PortAOutput;
        SerialPort.Pull(SerialLines.Atn, (serial & 0x08) != 0);
        SerialPort.Pull(SerialLines.Clock, (serial & 0x10) != 0);
        SerialPort.Pull(SerialLines.Data, (serial & 0x20) != 0 || _fastDataLow);
        SerialPort.Pull(SerialLines.Srq, _fastClockLow);
        SerialLines sampled = Serial.SampledBy(SerialPort);
        int clock = (sampled & SerialLines.Clock) == 0 ? 0x40 : 0;
        int data = (sampled & SerialLines.Data) == 0 ? 0x80 : 0;
        Cia2.PortAInput = (byte)(0x3F | clock | data);
    }

    // Received data is CIA 2's FLAG as well as its PB0, so that a start bit's fall interrupts.
    private void TickRs232(UserPortRs232 rs232)
    {
        if (rs232.Tick((Cia2.PortAOutput & 0x04) != 0)) { Cia2.Flag = rs232.ReceivedData; }
        Cia2.PortBInput = rs232.PortB(Cia2.PortBOutput);
    }

    /// <summary>
    ///  Connects CIA 1's serial port to the fast serial bus (the guide's chapter 16, "Fast hardware"): with FSDIR high
    ///  its drivers put SP on DATA and CNT on SRQ, pulling each line while the pin is low, as the bits go out
    ///  uninverted (<em>1571 Internals</em>, 5.2.6); with FSDIR low they bring DATA to SP and SRQ to CNT. In C64 mode
    ///  the input direction is disabled, so CIA 1 hears nothing from the bus.
    /// </summary>
    internal void UpdateFastSerial()
    {
        bool output = Mmu.FastSerialOut;
        bool dataLow = output && !Cia1.SerialDataOutput;
        bool clockLow = output && !Cia1.CntOutput;
        if (dataLow != _fastDataLow || clockLow != _fastClockLow)
        {
            _fastDataLow = dataLow;
            _fastClockLow = clockLow;
            SerialPort.Pull(SerialLines.Data, (Cia2.PortAOutput & 0x20) != 0 || dataLow);
            SerialPort.Pull(SerialLines.Srq, clockLow);
        }

        bool dataHigh = true;
        bool clockHigh = true;
        if (!output && !Mmu.C64Mode)
        {
            SerialLines sampled = Serial.SampledBy(SerialPort);
            dataHigh = (sampled & SerialLines.Data) == 0;
            clockHigh = (sampled & SerialLines.Srq) == 0;
        }

        // SP is read only as CNT rises, so it is set first.
        Cia1.SerialDataInput = dataHigh;
        if (Cia1.Cnt != clockHigh)
        {
            Cia1.Cnt = clockHigh;
        }
    }

    // The VIC-IIe's registers, with XSCAN and CLKRATE its own.
    private byte ReadVic(int offset, bool sideEffects)
    {
        offset &= 0x3F;
        if (offset is not (0x2F or 0x30))
        {
            return sideEffects ? Vic.Read(offset) : Vic.Peek(offset);
        }

        byte value = (byte)(offset == 0x2F ? _keyLines | 0xF8 : _clockRate | 0xFC);
        if (sideEffects)
        {
            Vic.TakeRegisterBus(value);
        }

        return value;
    }

    // The character ROM answers the VIC-IIe at $1000-$1FFF of each 16K while CHAREN is low.
    private bool IsCharacterRom(int address) => (PortLines & 4) == 0 && (address & 0x3000) == 0x1000;

    // Takes the CIAs' interrupts again if the clock has reached an event of theirs, or something has read or changed
    // them, since the last look; both are looked at, so each catches up to its next event.
    private void LookAtCias()
    {
        if (!_ciaClock.Due)
        {
            return;
        }

        _ciaClock.Rest();
        _cia1Interrupt = Cia1.InterruptRequested;
        _cia2Interrupt = Cia2.InterruptRequested;
        _ciaClock.Wake(Cia1.NextEventCycle);
        _ciaClock.Wake(Cia2.NextEventCycle);
    }

    /// <summary>
    ///  Reads the Z80's BIOS ROM: the kernal chip's <c>$D000-$DFFF</c>.
    /// </summary>
    /// <param name="address">The Z80's address, <c>$0000-$0FFF</c>.</param>
    /// <returns>The byte.</returns>
    internal byte ReadBios(int address) => _kernal[0x1000 | (address & 0xFFF)];

    /// <summary>
    ///  Gets what answers the 8502's read of an address, as the MMU and the PLA map it now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public C128MemoryArea Area(ushort address) => Area(address, write: false, z80: false);

    /// <summary>
    ///  Gets what the 8502's write to an address reaches, as the MMU and the PLA map writes now: the RAM under a ROM,
    ///  the I/O and the MMU's registers where they are mapped, and in C64 mode's Ultimax what the cartridge maps.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public C128MemoryArea WriteArea(ushort address) => Area(address, write: true, z80: false);

    /// <summary>
    ///  Gets what answers a processor's memory read or write, as the MMU and the PLA map it now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <param name="z80">
    ///  Whether the access is the Z80's, which reaches neither the 8502's port at <c>$00</c> and <c>$01</c> nor, in
    ///  C128 mode, the I/O block.
    /// </param>
    /// <returns>The area.</returns>
    internal C128MemoryArea Area(ushort address, bool write, bool z80)
    {
        if (!z80 && address < 2)
        {
            return C128MemoryArea.ProcessorPort;
        }

        if (Mmu.C64Mode)
        {
            return C64Pla.Processor(address, C64Lines, write) switch
            {
                C64Bank.Ram => RamAddress(address) < 0x10000 ? C128MemoryArea.Ram0 : C128MemoryArea.Ram1,
                C64Bank.Basic => C128MemoryArea.C64Basic,
                C64Bank.Kernal => C128MemoryArea.C64Kernal,
                C64Bank.CharacterRom => C128MemoryArea.CharacterRom,
                C64Bank.Io => IoArea(address),
                C64Bank.RomL or C64Bank.RomH => C128MemoryArea.Cartridge,
                _ => C128MemoryArea.None
            };
        }

        int configuration = Configuration(z80);
        return C128Pla.Processor(address, configuration, write) switch
        {
            C128Bank.Ram => RamAddress(address, z80) < 0x10000 ? C128MemoryArea.Ram0 : C128MemoryArea.Ram1,
            C128Bank.BasicLow or C128Bank.BasicHigh => C128MemoryArea.Basic,
            C128Bank.Kernal => C128MemoryArea.Kernal,
            C128Bank.CharacterRom => C128MemoryArea.CharacterRom,
            C128Bank.InternalFunctionRom => PeekInternal(address) is null
                ? C128MemoryArea.None
                : C128MemoryArea.InternalFunctionRom,
            C128Bank.ExternalFunctionRom => PeekExternal(address) is null
                ? C128MemoryArea.None
                : C128MemoryArea.ExternalFunctionRom,
            C128Bank.Io => IoArea(address),
            C128Bank.Mmu => C128MemoryArea.Mmu,
            _ => C128MemoryArea.None
        };
    }

    // The chip at an address of the I/O block; C64 mode has no MMU at $D500.
    private C128MemoryArea IoArea(int address) => ((address >> 8) & 0xF) switch
    {
        < 4 => C128MemoryArea.Vic,
        4 => C128MemoryArea.Sid,
        5 => Mmu.C64Mode ? C128MemoryArea.None : C128MemoryArea.Mmu,
        6 => C128MemoryArea.Vdc,
        7 => C128MemoryArea.None,
        < 0xC => C128MemoryArea.ColourRam,
        < 0xE => C128MemoryArea.Cia,
        _ => C128MemoryArea.ExpansionIo
    };

    /// <summary>
    ///  Gets the RAM address, bank 1's from <c>$10000</c>, that a processor reaches at an address where it reaches RAM,
    ///  with the MMU's common RAM and page relocation: what its write there stores to.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="z80">Whether the access is the Z80's, whose memory cycles miss the I/O block in C128 mode.</param>
    /// <returns>The RAM address.</returns>
    public int RamAddress(ushort address, bool z80 = false) => Mmu.Translate(address, Mmu.C64Mode
        ? C64Pla.Processor(address, C64Lines, write: false) == C64Bank.Ram
        : C128Pla.Processor(address, Configuration(z80), write: false) == C128Bank.Ram);

    /// <summary>
    ///  Reads a ROM's byte at its own addresses, whatever is mapped there now, for the debugger: BASIC 7.0 at
    ///  <c>$4000-$BFFF</c>, the kernal at <c>$C000-$FFFF</c>, the character ROM at <c>$D000-$DFFF</c> (the 128's set in
    ///  C128 mode, the 64's in C64 mode, as the 8502 reads it), a function ROM from <c>$8000</c>, and C64 mode's BASIC
    ///  at <c>$A000-$BFFF</c> and kernal at <c>$E000-$FFFF</c>; null for another area or address.
    /// </summary>
    /// <param name="area">The ROM.</param>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or null where the ROM has none.</returns>
    public byte? PeekRom(C128MemoryArea area, ushort address) => area switch
    {
        C128MemoryArea.Basic when address is >= 0x4000 and < 0x8000 => _basicLow[address - 0x4000],
        C128MemoryArea.Basic when address is >= 0x8000 and < 0xC000 => _basicHigh[address - 0x8000],
        C128MemoryArea.Kernal when address >= 0xC000 => _kernal[address - 0xC000],
        C128MemoryArea.CharacterRom when address is >= 0xD000 and < 0xE000 =>
            _characters[(Mmu.C64Mode ? 0 : 0x1000) | (address & 0xFFF)],
        C128MemoryArea.InternalFunctionRom => PeekInternal(address),
        C128MemoryArea.ExternalFunctionRom => PeekExternal(address),
        C128MemoryArea.C64Basic when address is >= 0xA000 and < 0xC000 => C64Rom(address & 0x1FFF),
        C128MemoryArea.C64Kernal when address >= 0xE000 => C64Rom(0x2000 | (address & 0x1FFF)),
        _ => null
    };

    // A function ROM's byte at an address from $8000, or null outside it.
    private byte? PeekInternal(ushort address) =>
        address >= 0x8000 && HasFunctionRom ? _internalFunction[address - 0x8000] : null;

    private byte? PeekExternal(ushort address) => address >= 0x8000 ? FunctionCartridge?.Read(address) : null;

    /// <summary>
    ///  Reads the I/O at an address in <c>$D000-$DFFF</c> without a read's side effects, whatever is mapped there
    ///  now, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or null outside the I/O's addresses.</returns>
    public byte? PeekIo(ushort address) =>
        address is >= 0xD000 and < 0xE000 ? ReadIo(address & 0xFFF, sideEffects: false) : null;

    /// <summary>
    ///  Gets the colour RAM, both banks: the second from <c>$400</c>.
    /// </summary>
    public Span<byte> ColourRam => _colourRam;
}
