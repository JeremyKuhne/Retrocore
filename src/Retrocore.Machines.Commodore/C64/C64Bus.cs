// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The 64's memory map and I/O: the 6510's port, the PLA's banking, the VIC-II, the CIAs and the colour RAM.
/// </summary>
/// <remarks>
///  <para>
///   The 6510's port is at <c>$00</c> (its data direction) and <c>$01</c> (its data). Bits 0-2 are LORAM, HIRAM and
///   CHAREN, which pull-ups hold high while they are inputs; bit 3 is the cassette's write line, bit 4 its key sense
///   (low while a key is down), and bit 5 its motor, which runs unless the bit drives high, the motor's driver holding
///   it low as an input. Bits 6 and 7 are not connected, and nothing pulls bit 3, which only drives the cassette: each
///   of the three, as an input, keeps the level it last drove for about 350,000 cycles before reading 0, as the 6510's
///   pins hold their charge. Lorenz's <c>cpuport</c> checks that the three keep their level; how long bit 3 keeps it is
///   taken from bits 6 and 7, unmeasured. A write to <c>$00</c> or <c>$01</c> also writes the RAM there with the byte
///   the VIC-II left on the bus, since the 6510 does not drive its data lines for its own port.
///  </para>
///  <para>
///   The I/O at <c>$D000</c>: the VIC-II at <c>$D000-$D3FF</c> (every 64 bytes), the SID at <c>$D400-$D7FF</c> (every
///   32), the colour RAM's nybbles at <c>$D800-$DBFF</c>, CIA 1 at <c>$DC00</c> and CIA 2 at <c>$DD00</c> (every 16),
///   and the expansion port's I/O 1 and I/O 2 at <c>$DE00</c> and <c>$DF00</c>. A read nothing answers sees the byte
///   the VIC-II read in the cycle's first half, and so do a colour RAM read's top four bits.
///  </para>
///  <para>
///   The SID's paddle inputs come through a 4066 switch that CIA 1's PA6 and PA7 pins drive: PA6 high connects control
///   port 1's two paddles, PA7 high port 2's. With both high the two resistances in parallel read lower than either,
///   taken here as the lower of the two; with neither, the SID reads <c>$FF</c>. Which pin chooses which port is from
///   the 64's references, not checked against the machine.
///  </para>
///  <para>
///   CIA 1 (<c>$DC00</c>), whose interrupt is the IRQ with the VIC-II's: port A drives the keyboard's columns and port
///   B reads its rows, and its PB4 is also the VIC-II's light pen pin, so a key of row 4 pulls it as a pen would, in
///   the cycle it goes down or the CIA's port changes; FLAG is the cassette's read line, which the Datasette drives.
///   CIA 2 (<c>$DD00</c>), whose interrupt is the NMI with RESTORE: PA0 and PA1 choose the VIC-II's bank
///   (inverted, so <c>%11</c> is <c>$0000</c>), PA3-PA5 drive the serial bus's ATN, CLK and DATA through inverters, and
///   PA6 and PA7 read CLK and DATA; the user port has PA2, port B and FLAG, where <see cref="Rs232"/> can be. Both
///   CIAs' TOD inputs take the mains: 60 Hz with an NTSC VIC-II, 50 Hz with the PAL one.
///  </para>
///  <para>
///   While BA is low, a read the held processor makes at the I/O gets the RAM under it, as the PLA selects RAM for a
///   read then, so it clears no flags; the processor reads again once BA is high. A reset's reads, which the processor
///   does not hold, also get the RAM, and are not repeated.
///  </para>
/// </remarks>
internal sealed class C64Bus : IBus<ushort, byte>, IVicIIMemory, IRamExpansionBus
{
    // VICE's debug cartridge's register, in the SID's last mirror.
    private const ushort DebugCartridgeAddress = 0xD7FF;

    // The 6510's port bits that nothing pulls as inputs, the cassette's write line (3) and the unconnected 6 and 7, and
    // how long they hold their level as inputs, in cycles.
    private const int FloatingBits = 0xC8;
    private const int FadeCycles = 350_000;

    private readonly byte[] _ram = new byte[0x10000];
    private readonly byte[] _colourRam = new byte[0x400];
    private readonly byte[] _basic;
    private readonly byte[] _kernal;
    private readonly byte[] _characters;
    private readonly double _mainsHertz;
    private byte _portDirection;
    private byte _portData;
    private byte _fadingBits;
    private readonly ulong[] _fadeEnd = new ulong[8];
    private ulong _cycles;
    private int _lines = C64Pla.Standard;

    // The PLA's banks for reads and writes, by 4K page, in the lines' current configuration.
    private C64Bank[] _readMap = C64Pla.ProcessorMap(C64Pla.Standard, write: false);
    private C64Bank[] _writeMap = C64Pla.ProcessorMap(C64Pla.Standard, write: true);
    private double _mainsPhase;
    private bool _restore;

    // The cassette port's motor and write lines, as the 6510's port drives them.
    private bool _motor;
    private bool _tapeWrite;

    private int _keyboardVersion;
    private CommodoreJoystick _joystick1;
    private CommodoreJoystick _joystick2;
    private int _restorePulse;

    // The CIAs keep time against the bus's clock, which Tick advances, and the bus keeps their interrupts from one look
    // to the next, looking again only once the clock says one of them may have changed them.
    private readonly CycleClock _ciaClock = new();
    private bool _cia1Interrupt;
    private bool _cia2Interrupt;

    /// <summary>
    ///  Creates the bus at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">The VIC-II.</param>
    /// <param name="sid">The SID.</param>
    /// <param name="cia">The CIAs' revision: the 6526 of the first 64s, or the 6526A or 8521 of later ones.</param>
    /// <param name="cartridge">The cartridge in the expansion port, or null.</param>
    /// <param name="ramExpansion">The RAM expansion unit there instead, or null.</param>
    /// <exception cref="ArgumentException">Both a cartridge and a RAM expansion unit are given.</exception>
    internal C64Bus(
        C64Roms roms,
        VicIIModel model,
        SidModel sid,
        Cia6526Revision cia = Cia6526Revision.Mos6526,
        C64Cartridge? cartridge = null,
        CommodoreRamExpansion? ramExpansion = null)
    {
        if (cartridge is not null && ramExpansion is not null)
        {
            throw new ArgumentException("The expansion port takes a cartridge or a RAM expansion unit, not both.");
        }

        Cartridge = cartridge;
        RamExpansion = ramExpansion;
        Cia1 = new(_ciaClock, cia);
        Cia2 = new(_ciaClock, cia);
        _basic = roms.Basic.ToArray();
        _kernal = roms.Kernal.ToArray();
        _characters = roms.Characters.ToArray();

        // RAM comes up in runs of $00 and $FF, as MAME fills it: $FF, then 64 bytes of each in turn.
        byte data = 0xFF;
        for (int offset = 0; offset < _ram.Length; offset++)
        {
            _ram[offset] = data;
            if (offset % 64 == 0)
            {
                data ^= 0xFF;
            }
        }

        Vic = new(this, model);
        Sid = new(sid, Vic.CpuHertz);
        _mainsHertz = model == VicIIModel.Mos6569 ? 50 : 60;
        Keyboard = new(Vic.CpuHertz, CommodoreKeyboardLayout.C64);
        SerialPort = Serial.Attach();
        byte tapVideo = model == VicIIModel.Mos6569 ? TapFormat.Pal : TapFormat.Ntsc;
        Cassette = new(
            "cassette",
            "Cassette",
            "6510 port: bit 4 senses the keys, bit 5 runs the motor, bit 3 writes; CIA 1: FLAG reads the tape",
            Vic.CpuHertz,
            TapFormat.C64Machine,
            tapVideo);

        UpdateLines();
        UpdateInputs();
    }

    /// <summary>
    ///  Gets the VIC-II.
    /// </summary>
    public VicII Vic { get; }

    /// <summary>
    ///  Gets the SID, at <c>$D400</c>.
    /// </summary>
    public Sid Sid { get; }

    /// <summary>
    ///  Gets the paddles in the control ports: port 1's X and Y, then port 2's, each 0-255, or <c>$FF</c> where none is
    ///  connected. The SID reads the port CIA 1's PA6 and PA7 choose.
    /// </summary>
    public byte[] Paddles { get; } = [0xFF, 0xFF, 0xFF, 0xFF];

    /// <summary>
    ///  Gets or sets the 1351 mouse in control port 1, or null: it sets that port's paddles and joystick as the SID
    ///  reads them.
    /// </summary>
    internal Commodore1351Mouse? Mouse { get; set; }

    /// <summary>
    ///  Gets CIA 1, at <c>$DC00</c>: the keyboard, the jiffy timer and the cassette's read line.
    /// </summary>
    public Cia6526 Cia1 { get; }

    /// <summary>
    ///  Gets CIA 2, at <c>$DD00</c>: the VIC-II's bank, the serial bus and the user port.
    /// </summary>
    public Cia6526 Cia2 { get; }

    /// <summary>
    ///  Gets the RS-232 interface on the user port, or null: CIA 2's port B, PA2 and FLAG.
    /// </summary>
    internal UserPortRs232? Rs232 { get; set; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public CommodoreKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets or sets whether VICE's debug cartridge is in: one write-only register at <c>$D7FF</c>, where test
    ///  programs write their result, 0 for a pass.
    /// </summary>
    internal bool DebugCartridge { get; set; }

    /// <summary>
    ///  Gets the first value written to the debug cartridge's register since power-on or a reset, or null if none
    ///  has been: the test program's result, as VICE exits on it.
    /// </summary>
    internal byte? DebugExit { get; private set; }

    /// <summary>
    ///  Gets the bus cycles run since power-on.
    /// </summary>
    internal ulong Cycles => _cycles;

    /// <summary>
    ///  Gets or sets the switches of the joystick in control port 1, which pull CIA 1's port B lines 0-4 low: up,
    ///  down, left, right and fire. They share the lines with the keyboard's rows, so the stick held while the kernal
    ///  scans reads as keys, and its fire button is the light pen's pin, PB4, too. A paddle pair's buttons are the
    ///  same port's left and right.
    /// </summary>
    public CommodoreJoystick Joystick1 { get; set; }

    /// <summary>
    ///  Gets or sets the switches of the joystick in control port 2, which pull CIA 1's port A lines 0-4 low, the
    ///  keyboard's columns: the stick reaches port B as a pressed key in a column it pulls would.
    /// </summary>
    public CommodoreJoystick Joystick2 { get; set; }

    /// <summary>
    ///  Gets the cartridge in the expansion port, or null: its ROML and ROMH, its EXROM and GAME lines, and I/O 1.
    /// </summary>
    public C64Cartridge? Cartridge { get; }

    /// <summary>
    ///  Gets the RAM expansion unit in the expansion port, or null: its registers are at I/O 2.
    /// </summary>
    public CommodoreRamExpansion? RamExpansion { get; }

    /// <summary>
    ///  Gets or sets whether the RAM expansion unit holds the processor off the bus in this cycle. A read it is held at
    ///  then has no side effects, as it makes it again once it has the bus, and its writes don't reach memory.
    /// </summary>
    internal bool ProcessorHeld { get; set; }

    /// <summary>
    ///  Gets the Datasette on the cassette port.
    /// </summary>
    public CommodoreDatasette Cassette { get; }

    /// <summary>
    ///  Gets the serial bus.
    /// </summary>
    public SerialBus Serial { get; } = new();

    /// <summary>
    ///  Gets the 64's connection to the serial bus: CIA 2's PA3, PA4 and PA5 pull ATN, CLK and DATA through inverters.
    /// </summary>
    public SerialPort SerialPort { get; }

    /// <summary>
    ///  Gets the colour RAM's nybbles.
    /// </summary>
    public Span<byte> ColourRam => _colourRam;

    /// <summary>
    ///  Gets the PLA's inputs: LORAM, HIRAM and CHAREN as the 6510's port drives them, and GAME and EXROM.
    /// </summary>
    public int BankLines => _lines;

    /// <summary>
    ///  Gets the VIC-II's bank's address: <c>$0000</c>, <c>$4000</c>, <c>$8000</c> or <c>$C000</c>, as CIA 2's PA0 and
    ///  PA1 choose, inverted.
    /// </summary>
    public int VideoBank => (~Cia2.PortAOutput & 3) << 14;

    /// <summary>
    ///  Gets whether CIA 1, the VIC-II or a RAM expansion unit asserts IRQ.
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
    ///  Gets whether CIA 2, RESTORE or a cartridge's freeze button asserts NMI.
    /// </summary>
    public bool NonMaskableInterruptRequested
    {
        get
        {
            LookAtCias();
            return _cia2Interrupt || _restorePulse > 0 || Cartridge?.Nmi == true;
        }
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        // A freezer maps itself in at the processor's next read of $FFFA, which in practice is the NMI vector fetch.
        if (address == 0xFFFA && Cartridge is { FreezePending: true } cartridge)
        {
            cartridge.EnterFreeze();
            UpdateLines();
        }

        if (Vic.BusUnavailable || ProcessorHeld)
        {
            return address >= 2 && _readMap[address >> 12] == C64Bank.Io
                ? _ram[address]
                : Peek(address);
        }

        return address < 2 ? ReadPort(address) : ReadMapped(address, sideEffects: true);
    }

    /// <summary>
    ///  Reads without a read's side effects, such as clearing a CIA's interrupt flags, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte a read would return.</returns>
    public byte Peek(ushort address) => address < 2 ? ReadPort(address) : ReadMapped(address, sideEffects: false);

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        // A write that follows the one that gave a RAM expansion unit the bus, as a read-modify-write's second does,
        // finds the processor's lines cut off (the 128 Programmer's Reference Guide, chapter 16, "DMA capability").
        if (ProcessorHeld)
        {
            return;
        }

        if (address < 2)
        {
            WritePort(address, value);
            _ram[address] = Vic.LastFetch;
            return;
        }

        switch (_writeMap[address >> 12])
        {
            case C64Bank.Ram:
                _ram[address] = value;
                break;
            case C64Bank.Io:
                WriteIo(address, value);
                break;
            case C64Bank.RomL or C64Bank.RomH:
                // Only in Ultimax: the cartridge's RAM may take it.
                Cartridge?.WriteRom(address, value);
                break;
        }

        // The unit sees the processor's address, whatever the PLA maps there.
        if (address == 0xFF00)
        {
            RamExpansion?.FF00Written();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The unit sees the PLA's map, but RAM at <c>$00</c> and <c>$01</c>, as the port there is inside the 6510.
    ///  </para>
    /// </remarks>
    byte IRamExpansionBus.ReadForDma(ushort address) => ReadMapped(address, sideEffects: true);

    /// <inheritdoc/>
    void IRamExpansionBus.WriteForDma(ushort address, byte value)
    {
        switch (_writeMap[address >> 12])
        {
            case C64Bank.Ram:
                _ram[address] = value;
                break;
            case C64Bank.Io:
                WriteIo(address, value);
                break;
        }
    }

    /// <summary>
    ///  Gets what backs an address, as the PLA maps it now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public C64MemoryArea Area(ushort address) => Area(address, _readMap);

    /// <summary>
    ///  Gets what a write to an address reaches, as the PLA maps writes now: RAM under BASIC, the kernal, the
    ///  character ROM and a cartridge's ROM, the I/O while it is mapped, and in Ultimax what the cartridge maps.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public C64MemoryArea WriteArea(ushort address) => Area(address, _writeMap);

    private static C64MemoryArea Area(ushort address, C64Bank[] map)
    {
        if (address < 2)
        {
            return C64MemoryArea.ProcessorPort;
        }

        return map[address >> 12] switch
        {
            C64Bank.Ram => C64MemoryArea.Ram,
            C64Bank.Basic => C64MemoryArea.Basic,
            C64Bank.Kernal => C64MemoryArea.Kernal,
            C64Bank.CharacterRom => C64MemoryArea.CharacterRom,
            C64Bank.RomL or C64Bank.RomH => C64MemoryArea.Cartridge,
            C64Bank.Io => (address >> 8) switch
            {
                < 0xD4 => C64MemoryArea.Vic,
                < 0xD8 => C64MemoryArea.Sid,
                < 0xDC => C64MemoryArea.ColourRam,
                < 0xDE => C64MemoryArea.Cia,
                _ => C64MemoryArea.ExpansionIo
            },
            _ => C64MemoryArea.None
        };
    }

    /// <summary>
    ///  Copies bytes into RAM, under whatever is mapped over it, for loading a program.
    /// </summary>
    /// <param name="address">The first address.</param>
    /// <param name="bytes">The bytes.</param>
    /// <exception cref="ArgumentException">The bytes run past <c>$FFFF</c>, or onto the 6510's port.</exception>
    public void Load(ushort address, ReadOnlySpan<byte> bytes)
    {
        if (address < 2 || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("The bytes must fit in RAM from $0002 to $FFFF.", nameof(bytes));
        }

        bytes.CopyTo(_ram.AsSpan(address));
    }

    /// <summary>
    ///  Reads the RAM at an address, under whatever the PLA maps over it, for the debugger and loading.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte PeekRam(ushort address) => _ram[address];

    /// <summary>
    ///  Reads the I/O at an address in <c>$D000-$DFFF</c> without a read's side effects, whatever the PLA maps there
    ///  now, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or null outside the I/O's addresses.</returns>
    public byte? PeekIo(ushort address) =>
        address is >= 0xD000 and < 0xE000 ? ReadIo(address, sideEffects: false) : null;

    /// <summary>
    ///  Reads a ROM's byte at its own addresses, whatever the PLA maps there now: BASIC at <c>$A000-$BFFF</c>, the
    ///  kernal at <c>$E000-$FFFF</c>, the character ROM at <c>$D000-$DFFF</c>; null for another bank or address.
    /// </summary>
    /// <param name="bank">
    ///  The ROM: <see cref="C64Bank.Basic"/>, <see cref="C64Bank.Kernal"/> or <see cref="C64Bank.CharacterRom"/>.
    /// </param>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or null where the ROM has none.</returns>
    public byte? PeekRom(C64Bank bank, ushort address) => bank switch
    {
        C64Bank.Basic when address is >= 0xA000 and < 0xC000 => _basic[address & 0x1FFF],
        C64Bank.Kernal when address >= 0xE000 => _kernal[address & 0x1FFF],
        C64Bank.CharacterRom when address is >= 0xD000 and < 0xE000 => _characters[address & 0x0FFF],
        _ => null
    };

    /// <inheritdoc/>
    byte IVicIIMemory.Fetch(int address)
    {
        address &= 0x3FFF;
        return C64Pla.Video(address, (Cia2.PortAOutput & 1) != 0, _lines) switch
        {
            C64Bank.CharacterRom => _characters[address & 0x0FFF],
            // In Ultimax the VIC-II's $3000-$3FFF, in each bank, is ROMH's last 4K, as the processor's $F000 is.
            C64Bank.RomH => Cartridge?.ReadRomH(0x1000 | (address & 0x0FFF)) ?? Vic.LastFetch,
            _ => _ram[VideoBank | address]
        };
    }

    /// <inheritdoc/>
    byte IVicIIMemory.FetchColour(int index) => _colourRam[index & 0x3FF];

    /// <inheritdoc/>
    byte IVicIIMemory.ProcessorByte() => ProgramCounter is { } counter ? _ram[counter()] : (byte)0xFF;

    /// <summary>
    ///  Gets or sets what reads the processor's program counter, for the VIC-II's c-accesses before it has the bus.
    /// </summary>
    internal Func<ushort>? ProgramCounter { get; set; }

    /// <inheritdoc/>
    bool IVicIIMemory.IsCharacterRom(int address) =>
        C64Pla.Video(address & 0x3FFF, (Cia2.PortAOutput & 1) != 0, _lines) == C64Bank.CharacterRom;

    /// <summary>
    ///  Resets the CIAs and the 6510's port, as the RESET line does.
    /// </summary>
    internal void ResetDevices()
    {
        Cia1.Reset();
        Cia2.Reset();
        Sid.Reset();
        Cartridge?.Reset();
        RamExpansion?.Reset();
        ProcessorHeld = false;
        DebugExit = null;
        _portDirection = 0;
        _portData = 0;
        _fadingBits = 0;
        UpdateLines();
        UpdateInputs();
    }

    /// <summary>
    ///  Runs the VIC-II's cycle, which comes before the processor's access in it.
    /// </summary>
    internal void TickVideo() => Vic.Tick();

    /// <summary>
    ///  Advances the other devices one bus cycle, after the processor's access in it.
    /// </summary>
    internal void Tick()
    {
        _cycles++;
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
            UpdatePaddles();
        }

        Sid.Tick();
        Keyboard.Tick();

        // The tape's read line is CIA 1's FLAG, whose falling edge interrupts.
        Cassette.Tick(_motor, _tapeWrite);
        if (Cia1.Flag != Cassette.Read)
        {
            Cia1.Flag = Cassette.Read;
        }

        if (Rs232 is { } rs232) { TickRs232(rs232); }

        // A key or a stick that changes moves CIA 1's ports, and so the light pen's pin, at once.
        // The last values seen are kept here only, so a debugger's peek, which reads the sticks too, cannot hide a
        // change from the light pen.
        if (_keyboardVersion != Keyboard.Version || _joystick1 != Joystick1 || _joystick2 != Joystick2)
        {
            _keyboardVersion = Keyboard.Version;
            _joystick1 = Joystick1;
            _joystick2 = Joystick2;
            UpdateInputs();
        }

        if (_restorePulse > 0)
        {
            _restorePulse--;
        }

        // RESTORE triggers a 556 timer, whose short pulse is the NMI.
        if (_restore != Keyboard.Restore)
        {
            _restore = Keyboard.Restore;
            if (_restore)
            {
                _restorePulse = 64;
            }
        }
    }

    /// <summary>
    ///  Sets the levels the CIAs read from outside: the keyboard's and the joysticks', through both of CIA 1's ports,
    ///  and the serial bus's, after pulling its lines as CIA 2 drives them.
    /// </summary>
    /// <param name="lightPen">Whether to move the VIC-II's light pen pin too, which a debugger's peek does not.</param>
    internal void UpdateInputs(bool lightPen = true)
    {
        // Each stick pulls its port's lines low, which the matrix carries to the other port as a key would: the
        // columns the processor drives meet port 2's stick, and the rows port 1's.
        byte stick1 = (byte)~((int)Joystick1 & 0x1F);
        byte stick2 = (byte)~((int)Joystick2 & 0x1F);
        byte columns = (byte)(Cia1.PortAOutput & stick2);
        byte rows = (byte)(Cia1.PortBOutput & stick1);
        Cia1.PortBInput = (byte)(Keyboard.ReadRows(columns) & stick1);
        Cia1.PortAInput = (byte)(Keyboard.ReadColumns(rows) & stick2);

        // The VIC-II's light pen pin is CIA 1's PB4, so a key of row 4 pulls it too.
        if (lightPen)
        {
            Vic.LightPen = (Cia1.PortB & 0x10) != 0;
        }

        byte serial = Cia2.PortAOutput;
        SerialPort.Pull(SerialLines.Atn, (serial & 0x08) != 0);
        SerialPort.Pull(SerialLines.Clock, (serial & 0x10) != 0);
        SerialPort.Pull(SerialLines.Data, (serial & 0x20) != 0);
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
    ///  Gives the SID the paddles of the port CIA 1's PA6 and PA7 choose.
    /// </summary>
    internal void UpdatePaddles() => ControlPortPaddles.Route(Sid, Cia1.PortA, Paddles);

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

    private byte ReadPort(ushort address)
    {
        if (address == 0)
        {
            return _portDirection;
        }

        // Inputs: bits 0-2 pulled up, the cassette's sense high with no key down, the motor low, and the floating bits
        // (3, 6 and 7) their fading charge.
        int fading = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            if ((FloatingBits & (1 << bit)) != 0 && _cycles < _fadeEnd[bit])
            {
                fading |= _fadingBits & (1 << bit);
            }
        }

        int inputs = 0x07 | (Cassette.KeyDown ? 0 : 0x10) | fading;
        return (byte)((_portData & _portDirection) | (inputs & ~_portDirection));
    }

    private void WritePort(ushort address, byte value)
    {
        if (address == 0)
        {
            // Floating bits turned from outputs into inputs keep the level they drove.
            int released = _portDirection & ~value & FloatingBits;
            _fadingBits = (byte)((_fadingBits & ~released) | (_portData & released));
            for (int bit = 0; bit < 8; bit++)
            {
                if ((released & (1 << bit)) != 0)
                {
                    _fadeEnd[bit] = _cycles + FadeCycles;
                }
            }

            _portDirection = value;
        }
        else
        {
            _portData = value;
        }

        UpdateLines();
    }

    private void UpdateLines()
    {
        int port = (_portData & _portDirection) | (~_portDirection & 0x07);
        _lines = (Cartridge?.Lines ?? (C64Pla.Game | C64Pla.ExRom)) | (port & 7);
        _readMap = C64Pla.ProcessorMap(_lines, write: false);
        _writeMap = C64Pla.ProcessorMap(_lines, write: true);

        // The motor runs unless bit 5 drives high: the motor driver's transistor holds the pin low as an input, which
        // is why it reads 0, so an input (as at power-on, until the kernal sets the port's direction) runs it too. The
        // write line is bit 3's level, which as an input keeps what it last drove; it is not let fall when the read's
        // fade ends, which only a write after a long float could tell.
        _motor = (_portData & _portDirection & 0x20) == 0;
        _tapeWrite = (((_portData & _portDirection) | (_fadingBits & ~_portDirection)) & 0x08) != 0;
    }

    private byte ReadMapped(ushort address, bool sideEffects)
    {
        switch (_readMap[address >> 12])
        {
            case C64Bank.Ram:
                return _ram[address];
            case C64Bank.Basic:
                return _basic[address & 0x1FFF];
            case C64Bank.Kernal:
                return _kernal[address & 0x1FFF];
            case C64Bank.CharacterRom:
                return _characters[address & 0x0FFF];
            case C64Bank.Io:
                return ReadIo(address, sideEffects);
            case C64Bank.RomL:
                return Cartridge?.ReadRomL(address) ?? Vic.LastFetch;
            case C64Bank.RomH:
                return Cartridge?.ReadRomH(address) ?? Vic.LastFetch;
            default:
                return Vic.LastFetch;
        }
    }

    private byte ReadIo(ushort address, bool sideEffects)
    {
        switch ((address >> 8) & 0xF)
        {
            case 0 or 1 or 2 or 3:
                return sideEffects ? Vic.Read(address) : Vic.Peek(address);
            case 4 or 5 or 6 or 7:
                return sideEffects ? Sid.Read(address) : Sid.Peek(address);
            case 8 or 9 or 0xA or 0xB:
                return (byte)((Vic.LastFetch & 0xF0) | _colourRam[address & 0x3FF]);
            case 0xC:
                UpdateInputs(sideEffects);
                return sideEffects ? Cia1.Read((byte)address) : Cia1.Peek((byte)address);
            case 0xD:
                UpdateInputs(sideEffects);
                return sideEffects ? Cia2.Read((byte)address) : Cia2.Peek((byte)address);
            case 0xE when Cartridge is not null:
                byte? io1 = Cartridge.ReadIo1(address, sideEffects);
                FollowCartridge();
                return io1 ?? Vic.LastFetch;
            case 0xF when RamExpansion is not null:
                // The unit does not answer itself while it has the bus (inferred).
                return RamExpansion.HasBus ? Vic.LastFetch : RamExpansion.Read(address, sideEffects);
            case 0xF when Cartridge is not null:
                byte? io2 = Cartridge.ReadIo2(address, sideEffects);
                FollowCartridge();
                return io2 ?? Vic.LastFetch;
            default:
                return Vic.LastFetch;
        }
    }

    private void WriteIo(ushort address, byte value)
    {
        switch ((address >> 8) & 0xF)
        {
            case 0 or 1 or 2 or 3:
                Vic.Write(address, value);
                break;
            case 4 or 5 or 6 or 7:
                Sid.Write(address, value);
                if (address == DebugCartridgeAddress && DebugCartridge)
                {
                    DebugExit ??= value;
                }

                break;
            case 8 or 9 or 0xA or 0xB:
                _colourRam[address & 0x3FF] = (byte)(value & 0x0F);
                break;
            case 0xC:
                Cia1.Write((byte)address, value);
                UpdateInputs();
                break;
            case 0xD:
                Cia2.Write((byte)address, value);
                UpdateInputs();
                break;
            case 0xE:
                Cartridge?.WriteIo1(address, value);
                FollowCartridge();
                break;
            case 0xF when RamExpansion is not null:
                if (!RamExpansion.HasBus)
                {
                    RamExpansion.Write(address, value);
                }

                break;
            case 0xF:
                Cartridge?.WriteIo2(address, value);
                FollowCartridge();
                break;
        }
    }

    /// <summary>
    ///  Presses the cartridge's freeze button, if it has one: it pulls NMI, and maps itself in Ultimax when the
    ///  processor fetches the NMI vector.
    /// </summary>
    /// <returns>Whether the cartridge has the button.</returns>
    internal bool FreezeCartridge()
    {
        bool frozen = Cartridge?.Freeze() == true;
        FollowCartridge();
        return frozen;
    }

    // Maps the memory again if the cartridge has moved its EXROM or GAME line.
    private void FollowCartridge()
    {
        if (Cartridge is not null && (_lines & (C64Pla.Game | C64Pla.ExRom)) != Cartridge.Lines)
        {
            UpdateLines();
        }
    }
}
