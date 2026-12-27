// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's memory and I/O: four slots of 64K of which each 16K page of the Z80's space shows one, the video display
///  processor, the sound chip, the 8255 and the printer port. This part has the SVI-728's.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the schematics STM-728-001 to -009 in Spectravideo's <i>SVI-728 Service &amp; Technical Manual</i>
///   (PDF pages 128 to 136), and the <i>MSX Technical Data Book</i> for the standard's names.
///  </para>
///  <para>
///   Slots: 0 is the 32K ROM, 1 the 64K of RAM, 2 the cartridge, and 3 the expansion bus, with a
///   <see cref="MsxDiskInterface"/> or nothing. The ROM is four 2764s that A13 and A14 choose between (STM-728-006), so it
///   repeats at <c>$8000</c>-<c>$FFFF</c>; the sheet also allows two 27128s in place of two of them, chosen with A15
///   too, which would leave that empty. The 8255's port A selects the slots, two bits a page from page 0 in bits 0
///   and 1. From a reset until the 8255 is first written, every page shows slot 0, so the Z80 starts in the ROM. An
///   address where nothing answers reads <c>$FF</c>: the bus floats, and that is the model's choice for it.
///  </para>
///  <para>
///   Ports, with only A7 to A3 decoded, so each repeats through its eight, and every other port empty:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$90</c>-<c>$97</c>, the printer. Written even: bit 0 is <c>STROBE</c>. Written odd: the character. Read: bit
///     1 is <c>BUSY</c>.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$98</c>-<c>$9F</c>, the video display processor: even its data, odd its control and status.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$A0</c>-<c>$A7</c>, the sound chip: with A1 clear, a write gives the register's number (even) or its byte
///     (odd); with A1 set, a read gives its byte.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$A8</c>-<c>$AF</c>, the 8255 (<see cref="Ppi8255"/>): port A selects the slots, B reads the keyboard's row
///     and C has, from bit 0, the row's number in four bits, the cassette's motor (0 is on) and output, the CAPS LOCK
///     light (0 is on) and the software sound bit.
///    </description>
///   </item>
///  </list>
///  <para>
///   The sound chip's port A reads the joystick that port B's bit 6 selects, in the bits of <see cref="MsxJoystick"/>
///   (0 is closed), bit 6 tied low, but high on the FS-A1WX and FS-A1ST, and the tape in bit 7. Port B's bits 0 and 1
///   drive the first joystick's pins 6 and 7 through open collector gates and bits 2 and 3 the second's, so a 0 there
///   reads as a closed trigger; bits 4 and 5 drive their pins 8, which is the common side of a joystick's switches,
///   so they read closed only while it is 0.
///  </para>
/// </remarks>
public sealed partial class MsxBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of the SVI-728's RAM, and of the Z80's space.
    /// </summary>
    public const int RamSize = 0x10000;

    // The slots of the SVI-728.
    private const int RomSlot = 0;
    private const int RamSlot = 1;
    private const int CartridgeSlotNumber = 2;
    private const int ExpansionSlot = 3;

    private const byte OpenBus = 0xFF;

    // Bit 6 of the sound chip's port A: whether the kana are at the places of the JIS keyboard, not in the order of the
    // syllabary. The BIOS copies it to KANAMD. The FS-A1WX's jumper J4 ties it to 5 volts (its engine's KLS input), as
    // the FS-A1ST's schematic does.
    private const byte JisArrangement = 0x40;

    private readonly byte[] _bios;
    private readonly byte[] _subRom;
    private readonly byte[] _ram;

    // The video display processor: one of the two.
    private readonly Tms9918? _tms9918;
    private readonly V9938? _v9938;
    private readonly MsxCartridgeSlot _cartridgeSlot;
    private readonly MsxCartridgeSlot? _secondCartridgeSlot;
    private readonly MsxJoystick[] _joysticks = new MsxJoystick[2];

    // Whether the 8255 has been written since the reset (IC37), which lets its port A select the slots.
    private bool _slotsEnabled;

    // The printer's two latches.
    private bool _strobe = true;
    private byte _printerData;

    private readonly MsxTc8566DiskInterface? _tc8566;
    private readonly IMsxDiskInterface? _clockedDisk;
    private bool _adaptersAwake;
    private long _boardClock;
    private long _nextPcmClock = long.MaxValue;
    private long _nextDiskClock = long.MaxValue;
    private long _nextBoardClock = long.MaxValue;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The MSX.</param>
    /// <param name="roms">The ROMs.</param>
    /// <param name="pal">Whether an SVI-728 or CX5M is a PAL one. The NMS 8250 is, and the others aren't.</param>
    /// <param name="diskInterface">The disk interface, or null for none.</param>
    /// <param name="fmUnit">The CX5M's FM unit, or null for none.</param>
    internal MsxBus(
        MsxModel model,
        MsxRoms roms,
        bool pal,
        IMsxDiskInterface? diskInterface,
        MsxFmUnit? fmUnit = null)
    {
        Model = model;
        DiskInterface = diskInterface;
        FmUnit = fmUnit;
        Audio.FmUnit = fmUnit?.Sound;
        Keyboard = new(model);
        if (model != MsxModel.Svi728)
        {
            _cartridgeSlot = new(NmsCartridgeSlot, CartridgeSlotIds.Cartridge, "Cartridge 1");

            // The CX5M's second slot is where its disk interface goes.
            if (model != MsxModel.Cx5m || diskInterface is null)
            {
                _secondCartridgeSlot = new(NmsSecondCartridgeSlot, CartridgeSlotIds.SecondCartridge, "Cartridge 2");
            }
        }
        else
        {
            _cartridgeSlot = new(CartridgeSlotNumber, CartridgeSlotIds.Cartridge, "Cartridge");
        }

        _bios = roms.Bios.ToArray();
        _subRom = roms.SubRom.ToArray();
        if (model == MsxModel.Nms8250)
        {
            _ram = new byte[NmsRamSize];
            _v9938 = new(palMonitor: true, MsxTiming.V9938ClocksPerCycle);
            Clock = new();
            Video = _v9938;
        }
        else if (IsPanasonic)
        {
            _ram = new byte[model == MsxModel.FsA1st ? StRamSize : WxRamSize];
            _resetStatus = ResetStatus;
            _kanjiDriver = roms.KanjiDriver.ToArray();
            _musicRom = roms.Music.ToArray();
            Firmware = new(roms.Firmware.Span);
            if (model == MsxModel.FsA1st)
            {
                SystemIc = new();
                Audio.System = SystemIc;
            }
            else
            {
                PanasonicPorts = new();
            }

            Kanji = new(roms.KanjiFont.Span);
            Audio.Music = new();
            _v9938 = new V9958(palMonitor: false, MsxTiming.V9938ClocksPerCycle);
            Clock = new();
            Video = _v9938;
            _wxPages = new WxPage[16];
            RebuildWxPages();
        }
        else
        {
            _ram = new byte[model == MsxModel.Cx5m ? Cx5mRamSize : RamSize];
            _tms9918 = new(pal ? Tms9918Model.Tms9929A : Tms9918Model.Tms9918A, MsxTiming.VideoClocksPerCycle);
            Video = _tms9918;
        }

        Typing = new(Keyboard, Video);
        CassetteDrive = new(this);
        if (IsFirstGeneration) { return; }

        Action wake = WakeAdapters;
        PrinterPort.Wake = Typing.Wake = Cassette.Wake = wake;
        if (DiskInterface is MsxTc8566DiskInterface tc8566)
        {
            _tc8566 = tc8566;
            tc8566.AttachClock(this);
        }
        else
        {
            _clockedDisk = DiskInterface;
        }

        _adaptersAwake = FmUnit is not null || _clockedDisk is not null;
        if (Clock is not null)
        {
            SetCrystalDeadline();
            SetBoardDeadline();
        }
    }

    /// <summary>
    ///  Gets the MSX.
    /// </summary>
    public MsxModel Model { get; }

    /// <summary>
    ///  Gets whether the machine is an MSX of the first generation, with a <see cref="Tms9918"/>.
    /// </summary>
    public bool IsFirstGeneration => Model is MsxModel.Svi728 or MsxModel.Cx5m;

    /// <summary>
    ///  Gets the video display processor: <see cref="Tms9918"/> or <see cref="V9938"/>.
    /// </summary>
    public IVideoSource Video { get; }

    /// <summary>
    ///  Gets the SVI-728's or CX5M's video display processor, or null for another model.
    /// </summary>
    public Tms9918? Tms9918 => _tms9918;

    /// <summary>
    ///  Gets an MSX2's video display processor, the later models' <see cref="V9958"/> among them, or null on an MSX of
    ///  the first generation.
    /// </summary>
    public V9938? V9938 => _v9938;

    /// <summary>
    ///  Gets the 8255.
    /// </summary>
    public Ppi8255 Ppi { get; } = new();

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public MsxAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public MsxKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public MsxTyping Typing { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public MsxCassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public MsxCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets whether the machine has a cassette port: every model but the FS-A1ST.
    /// </summary>
    public bool HasCassette => Model != MsxModel.FsA1st;

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; } = new(MsxTiming.ClockHertz, "ports $90 and $91");

    /// <summary>
    ///  Gets or sets the cartridge, in the SVI-728's slot 2 or the other models' slot 1, or null for none.
    /// </summary>
    public MsxCartridge? Cartridge
    {
        get => _cartridgeSlot.Current;
        set => _cartridgeSlot.SetDirect(value);
    }

    /// <summary>
    ///  Gets the cartridge slot as a device.
    /// </summary>
    public ICartridgeSlot<MsxCartridge> CartridgeSlot => _cartridgeSlot;

    /// <summary>
    ///  Gets or sets the cartridge in slot 2 of a model that has one, or null for none.
    /// </summary>
    /// <exception cref="InvalidOperationException">The model has no second slot.</exception>
    public MsxCartridge? SecondCartridge
    {
        get => _secondCartridgeSlot?.Current;
        set => (_secondCartridgeSlot ?? throw NoSecondSlot()).SetDirect(value);
    }

    /// <summary>
    ///  Gets the second cartridge slot as a device, or null on a model without one.
    /// </summary>
    public ICartridgeSlot<MsxCartridge>? SecondCartridgeSlot => _secondCartridgeSlot;

    /// <summary>
    ///  Gets the disk interface, on the SVI-728's expansion bus, in the CX5M's slot 2, the NMS 8250's 3-3 or the others'
    ///  3-2, or null for none.
    /// </summary>
    public IMsxDiskInterface? DiskInterface { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Bios => _bios;

    /// <summary>
    ///  Gets the RAM, by its own addresses (<see cref="RamIndex"/>).
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets whether the cassette's motor runs.
    /// </summary>
    public bool CassetteMotor => (Ppi.PortC & 0x10) == 0;

    /// <summary>
    ///  Gets whether the CAPS LOCK light is on.
    /// </summary>
    public bool CapsLight => (Ppi.PortC & 0x40) == 0;

    /// <summary>
    ///  Gets whether the Z80's INT is held: by the video display processor, or the CX5M's FM unit.
    /// </summary>
    public bool InterruptRequest =>
        (_tms9918?.InterruptRequest ?? _v9938?.InterruptRequest ?? false) || FmUnit?.Interrupt == true;

    /// <summary>
    ///  Sets the cartridge a launch chose.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    public void MountCartridgeAtLaunch(CartridgeMount<MsxCartridge> mount) => _cartridgeSlot.MountAtLaunch(mount);

    /// <summary>
    ///  Sets the cartridge a launch chose for the second slot.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    /// <exception cref="InvalidOperationException">The model has no second slot.</exception>
    public void MountSecondCartridgeAtLaunch(CartridgeMount<MsxCartridge> mount) =>
        (_secondCartridgeSlot ?? throw NoSecondSlot()).MountAtLaunch(mount);

    /// <summary>
    ///  Sets a debugger-loaded cartridge overlay, distinct from an image.
    /// </summary>
    /// <param name="cartridge">The program's cartridge.</param>
    public void MountCartridgeOverlay(MsxCartridge cartridge) => _cartridgeSlot.MountOverlay(cartridge);

    private static InvalidOperationException NoSecondSlot() => new("The machine has no second cartridge slot.");

    /// <summary>
    ///  Sets a joystick's switches.
    /// </summary>
    /// <param name="port">The joystick, 0 or 1.</param>
    /// <param name="switches">Those closed.</param>
    public void SetJoystick(int port, MsxJoystick switches) => _joysticks[port] = switches;

    /// <summary>
    ///  Gets a joystick's closed switches.
    /// </summary>
    /// <param name="port">The joystick, 0 or 1.</param>
    /// <returns>Those closed.</returns>
    public MsxJoystick Joystick(int port) => _joysticks[port];

    /// <summary>
    ///  Gets the slot an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The slot, 0 to 3.</returns>
    public int SlotAt(ushort address) => _slotsEnabled ? (Ppi.PortA >> ((address >> 14) * 2)) & 3 : RomSlot;

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public MsxMemoryArea AreaAt(ushort address) => Model switch
    {
        MsxModel.Cx5m => Cx5mAreaAt(address),
        MsxModel.Nms8250 => NmsAreaAt(address),
        MsxModel.FsA1wx or MsxModel.FsA1st => WxAreaAt(address),
        _ => SviAreaAt(address)
    };

    private MsxMemoryArea SviAreaAt(ushort address) => SlotAt(address) switch
    {
        RomSlot => MsxMemoryArea.Rom,
        RamSlot => MsxMemoryArea.Ram,
        CartridgeSlotNumber when Cartridge is { } cartridge && cartridge.Answers(address) => MsxMemoryArea.Cartridge,
        ExpansionSlot when DiskInterface is { } disks && disks.Answers(address) => MsxMemoryArea.DiskInterface,
        _ => MsxMemoryArea.Empty
    };

    /// <inheritdoc/>
    public byte Read(ushort address) => Model switch
    {
        MsxModel.Cx5m => Cx5mRead(address),
        MsxModel.Nms8250 => NmsRead(address),
        MsxModel.FsA1wx or MsxModel.FsA1st => WxRead(address),
        _ => SviRead(address)
    };

    private byte SviRead(ushort address) => SlotAt(address) switch
    {
        RomSlot => _bios[address & (MsxRoms.BiosSize - 1)],
        RamSlot => _ram[address],
        CartridgeSlotNumber => Cartridge?.Read(address) ?? OpenBus,
        _ => DiskInterface?.Read(address) ?? OpenBus
    };

    /// <summary>
    ///  Reads memory for a debugger, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => AreaAt(address) switch
    {
        MsxMemoryArea.DiskInterface => DiskInterface?.Peek(address) ?? OpenBus,
        MsxMemoryArea.FmRegisters => FmUnit?.Peek(address) ?? OpenBus,
        _ => Read(address)
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (Model == MsxModel.Nms8250)
        {
            NmsWrite(address, value);
            return;
        }

        if (Model == MsxModel.Cx5m)
        {
            Cx5mWrite(address, value);
            return;
        }

        if (IsPanasonic)
        {
            WxWrite(address, value);
            return;
        }

        switch (SlotAt(address))
        {
            case RamSlot:
                _ram[address] = value;
                break;
            case CartridgeSlotNumber:
                Cartridge?.Write(address, value);
                break;
            case ExpansionSlot:
                DiskInterface?.Write(address, value);
                break;
        }
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        int low = port & 0xFF;
        if (Model == MsxModel.Nms8250) { return NmsIn(low); }
        if (IsPanasonic) { return WxIn(low); }
        switch (low >> 3)
        {
            case 0x90 >> 3:
                return ReadPrinter();
            case 0x98 >> 3:
                return ((low & 1) == 0 ? _tms9918?.ReadData() : _tms9918?.ReadStatus()) ?? OpenBus;
            // Only the CX5M's board looks at A0 here.
            case 0xA0 >> 3 when (low & 2) != 0 && (Model != MsxModel.Cx5m || (low & 1) == 0):
                return ReadSound();
            case 0xA8 >> 3:
                return ReadPpi(low);
            default:
                return OpenBus;
        }
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        int low = port & 0xFF;
        if (Model == MsxModel.Nms8250)
        {
            NmsOut(low, value);
            return;
        }

        if (IsPanasonic)
        {
            WxOut(low, value);
            return;
        }

        switch (low >> 3)
        {
            case 0x90 >> 3 when (low & 1) == 0:
                WriteStrobe(value);
                break;
            case 0x90 >> 3:
                _printerData = value;
                break;
            case 0x98 >> 3 when (low & 1) == 0:
                _tms9918?.WriteData(value);
                break;
            case 0x98 >> 3:
                _tms9918?.WriteControl(value);
                break;
            case 0xA0 >> 3 when (low & 3) == 0:
                Audio.Chip.LatchAddress(value);
                break;
            case 0xA0 >> 3 when (low & 3) == 1:
                Audio.Chip.Write(value);
                break;
            case 0xA8 >> 3:
                WritePpi(low, value);
                break;
        }
    }

    // The port's BUSY.
    private byte ReadPrinter() =>
        PrinterPort.Lines.HasFlag(PrinterLines.Busy) ? OpenBus : (byte)(OpenBus & ~2);

    private void WriteStrobe(byte value)
    {
        bool strobe = (value & 1) != 0;
        if (_strobe && !strobe) { PrinterPort.Strobe(_printerData); }
        _strobe = strobe;
    }

    private byte ReadSound()
    {
        Audio.Chip.PortAInput = ReadJoystick();
        return Audio.Chip.Read();
    }

    private byte ReadPpi(int register)
    {
        Ppi.PortBInput = Keyboard.Read(Ppi.PortC & 0x0F);
        return Ppi.Read(register);
    }

    private void WritePpi(int register, byte value)
    {
        Ppi.Write(register, value);
        _slotsEnabled = true;
    }

    /// <summary>
    ///  Runs one board clock on a first-generation MSX.
    /// </summary>
    internal void Tick()
    {
        RunVideo();
        int portC = Ppi.PortC;
        Audio.Tick((portC & 0x80) != 0, Cartridge?.Scc, SecondCartridge?.Scc);
        FmUnit?.Tick();
        PrinterPort.Advance(1);
        DiskInterface?.Tick();
        if (Typing.IsActive) { Typing.Tick(); }
        if ((portC & 0x10) == 0) { Cassette.Tick((portC & 0x20) != 0); }
    }

    /// <summary>
    ///  Runs one board clock on the MSX2 and later boards.
    /// </summary>
    internal void TickEnhanced()
    {
        RunVideo();
        int portC = Ppi.PortC;
        Audio.Tick((portC & 0x80) != 0, Cartridge?.Scc, SecondCartridge?.Scc);
        long next = _boardClock + 1;
        if (_adaptersAwake || next == _nextBoardClock) { TickAdapters(portC, next); }
        _boardClock = next;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickAdapters(int portC, long next)
    {
        _adaptersAwake = false;
        FmUnit?.Tick();
        if (!PrinterPort.IsIdle) { PrinterPort.Advance(1); }
        _clockedDisk?.Tick();
        if (next == _nextDiskClock) { _tc8566?.Settle(next); }
        if (Typing.IsActive) { Typing.Tick(); }
        if (Cassette.Mode != TapeMode.Stopped && (portC & 0x10) == 0) { Cassette.Tick((portC & 0x20) != 0); }
        _adaptersAwake |= FmUnit is not null
            || _clockedDisk is not null
            || !PrinterPort.IsIdle
            || Typing.IsActive
            || Cassette.Mode != TapeMode.Stopped;

        if (next != _nextBoardClock) { return; }
        if (next == _nextCrystalClock) { TickClock(next); }
        if (next == _nextPcmClock)
        {
            SystemIc?.LatchSample();
            _nextPcmClock = long.MaxValue;
        }

        SetBoardDeadline();
    }

    private void WakeAdapters() => _adaptersAwake = true;

    /// <summary>
    ///  Gets the most recent board clock for settling attached devices.
    /// </summary>
    internal long BoardClock => _boardClock;

    /// <summary>
    ///  Sets the next board clock on which the disk controller has work.
    /// </summary>
    /// <param name="next">The next clock, or <see cref="long.MaxValue"/> if none.</param>
    internal void SetDiskDeadline(long next)
    {
        _nextDiskClock = next;
        SetBoardDeadline();
    }

    private void SetBoardDeadline() =>
        _nextBoardClock = Math.Min(_nextDiskClock, Math.Min(_nextCrystalClock, _nextPcmClock));

    /// <summary>
    ///  Runs the video display processor for one of the Z80's clocks.
    /// </summary>
    internal void RunVideo()
    {
        _tms9918?.Run(MsxTiming.VideoClocksPerCycle);
        _v9938?.Run(MsxTiming.V9938ClocksPerCycle);
    }

    /// <summary>
    ///  Resets what the board's reset line reaches, the cartridges' banks among it; the RAM and the video display
    ///  processor's memory keep what they hold. The NMS 8250's line doesn't reach the V9938, whose own reset pin is
    ///  open (its service manual, PDF page 14), nor the mapper's registers; the FS-A1WX's and FS-A1ST's reach their
    ///  V9958.
    /// </summary>
    internal void Reset()
    {
        _tms9918?.Reset();
        _subslots = 0;
        _clockEnabled = false;
        Ppi.Reset();
        Audio.Chip.Reset();
        _slotsEnabled = false;
        _strobe = true;
        Cartridge?.Reset();
        SecondCartridge?.Reset();
        DiskInterface?.Reset();
        FmUnit?.Reset();
        if (IsPanasonic) { ResetWx(); }
        _cartridgeSlot.AcknowledgeReset();
        _secondCartridgeSlot?.AcknowledgeReset();
    }

    // The sound chip's port A.
    private byte ReadJoystick()
    {
        int portB = Audio.Chip.PortB;
        int selected = (portB >> 6) & 1;
        int closed = (portB & (0x10 << selected)) == 0 ? (int)_joysticks[selected] & 0x3F : 0;

        // Pins 6 and 7, pulled low by the port's own gates.
        closed |= (~(portB >> (selected * 2)) & 3) << 4;
        int tape = !HasCassette || Cassette.Input ? 0x80 : 0;
        return (byte)((~closed & 0x3F) | (Keyboard.IsJapanese ? JisArrangement : 0) | tape);
    }
}
