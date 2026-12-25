// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The SVI-728's memory and I/O: four slots of 64K of which each 16K page of the Z80's space shows one, the video
///  display processor, the sound chip, the 8255 and the printer port.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the schematics STM-728-001 to -009 in Spectravideo's <i>SVI-728 Service &amp; Technical Manual</i>
///   (PDF pages 128 to 136), and the <i>MSX Technical Data Book</i> for the standard's names.
///  </para>
///  <para>
///   Slots: 0 is the 32K ROM, 1 the 64K of RAM, 2 the cartridge, and 3 the expansion bus, with a <see cref="MsxDiskInterface"/>
///   or nothing. The
///   ROM is four 2764s that A13 and A14 choose between (STM-728-006), so it repeats at <c>$8000</c>-<c>$FFFF</c>; the
///   sheet also allows two 27128s in place of two of them, chosen with A15 too, which would leave that empty. The
///   8255's port A selects the slots, two bits a page from page 0 in bits 0 and 1. From a reset until the 8255 is
///   first written, every page shows slot 0, so the Z80 starts in the ROM. An address where nothing answers reads
///   <c>$FF</c>: the bus floats, and that is the model's choice for it.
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
///   (0 is closed), bit 6 tied low and the tape in bit 7. Port B's bits 0 and 1 drive the first joystick's pins 6 and 7
///   through open collector gates and bits 2 and 3 the second's, so a 0 there reads as a closed trigger; bits 4 and 5
///   drive their pins 8, which is the common side of a joystick's switches, so they read closed only while it is 0.
///  </para>
/// </remarks>
public sealed class MsxBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x10000;

    /// <summary>
    ///  The slot the ROM is in.
    /// </summary>
    public const int RomSlot = 0;

    /// <summary>
    ///  The slot the RAM is in.
    /// </summary>
    public const int RamSlot = 1;

    /// <summary>
    ///  The cartridge's slot.
    /// </summary>
    public const int CartridgeSlotNumber = 2;

    /// <summary>
    ///  The expansion bus's slot.
    /// </summary>
    public const int ExpansionSlot = 3;

    private const byte OpenBus = 0xFF;

    private readonly byte[] _bios;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly MsxCartridgeSlot _cartridgeSlot = new();
    private readonly MsxJoystick[] _joysticks = new MsxJoystick[2];

    // Whether the 8255 has been written since the reset (IC37), which lets its port A select the slots.
    private bool _slotsEnabled;

    // The printer's two latches.
    private bool _strobe = true;
    private byte _printerData;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="video">The video display processor's model.</param>
    /// <param name="diskInterface">The disk interface on the expansion bus, or null for none.</param>
    internal MsxBus(MsxRoms roms, Tms9918Model video, MsxDiskInterface? diskInterface)
    {
        DiskInterface = diskInterface;
        _bios = roms.Bios.ToArray();
        Video = new(video, MsxTiming.VideoClocksPerCycle);
        Typing = new(Keyboard, Video.CyclesPerFrame);
        CassetteDrive = new(this);
    }

    /// <summary>
    ///  Gets the video display processor.
    /// </summary>
    public Tms9918 Video { get; }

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
    public MsxKeyboard Keyboard { get; } = new();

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
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; } = new(MsxTiming.ClockHertz, "ports $90 and $91");

    /// <summary>
    ///  Gets or sets the cartridge in slot 2, or null for none.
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
    ///  Gets the disk interface on the expansion bus, or null for none.
    /// </summary>
    public MsxDiskInterface? DiskInterface { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Bios => _bios;

    /// <summary>
    ///  Gets the RAM.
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
    ///  Gets whether the Z80's INT is held: by the video display processor.
    /// </summary>
    public bool InterruptRequest => Video.InterruptRequest;

    /// <summary>
    ///  Sets the cartridge a launch chose.
    /// </summary>
    /// <param name="mount">The cartridge and its source.</param>
    public void MountCartridgeAtLaunch(CartridgeMount<MsxCartridge> mount) => _cartridgeSlot.MountAtLaunch(mount);

    /// <summary>
    ///  Sets a debugger-loaded cartridge overlay, distinct from an image.
    /// </summary>
    /// <param name="cartridge">The program's cartridge.</param>
    public void MountCartridgeOverlay(MsxCartridge cartridge) => _cartridgeSlot.MountOverlay(cartridge);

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
    public MsxMemoryArea AreaAt(ushort address) => SlotAt(address) switch
    {
        RomSlot => MsxMemoryArea.Rom,
        RamSlot => MsxMemoryArea.Ram,
        CartridgeSlotNumber when Cartridge is { } cartridge && cartridge.Answers(address) => MsxMemoryArea.Cartridge,
        ExpansionSlot when DiskInterface is not null && MsxDiskInterface.Answers(address) => MsxMemoryArea.DiskInterface,
        _ => MsxMemoryArea.Empty
    };

    /// <inheritdoc/>
    public byte Read(ushort address) => SlotAt(address) switch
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
    public byte Peek(ushort address) =>
        SlotAt(address) == ExpansionSlot ? DiskInterface?.Peek(address) ?? OpenBus : Read(address);

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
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
        switch (low >> 3)
        {
            case 0x90 >> 3:
                return PrinterPort.Lines.HasFlag(PrinterLines.Busy) ? OpenBus : (byte)(OpenBus & ~2);
            case 0x98 >> 3:
                return (low & 1) == 0 ? Video.ReadData() : Video.ReadStatus();
            case 0xA0 >> 3 when (low & 2) != 0:
                Audio.Chip.PortAInput = ReadJoystick();
                return Audio.Chip.Read();
            case 0xA8 >> 3:
                Ppi.PortBInput = Keyboard.Read(Ppi.PortC & 0x0F);
                return Ppi.Read(low);
            default:
                return OpenBus;
        }
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        int low = port & 0xFF;
        switch (low >> 3)
        {
            case 0x90 >> 3 when (low & 1) == 0:
                bool strobe = (value & 1) != 0;
                if (_strobe && !strobe) { PrinterPort.Strobe(_printerData); }
                _strobe = strobe;
                break;
            case 0x90 >> 3:
                _printerData = value;
                break;
            case 0x98 >> 3 when (low & 1) == 0:
                Video.WriteData(value);
                break;
            case 0x98 >> 3:
                Video.WriteControl(value);
                break;
            case 0xA0 >> 3 when (low & 3) == 0:
                Audio.Chip.LatchAddress(value);
                break;
            case 0xA0 >> 3 when (low & 3) == 1:
                Audio.Chip.Write(value);
                break;
            case 0xA8 >> 3:
                Ppi.Write(low, value);
                _slotsEnabled = true;
                break;
        }
    }

    /// <summary>
    ///  Runs one Z80 clock of everything but the Z80.
    /// </summary>
    internal void Tick()
    {
        Video.Run(MsxTiming.VideoClocksPerCycle);
        int portC = Ppi.PortC;
        Audio.Tick((portC & 0x80) != 0, Cartridge?.Scc);
        PrinterPort.Advance(1);
        DiskInterface?.Chip.Tick();
        if (Typing.IsActive) { Typing.Tick(); }
        if ((portC & 0x10) == 0) { Cassette.Tick((portC & 0x20) != 0); }
    }

    /// <summary>
    ///  Resets what the board's reset line reaches, the cartridge's banks among it; the RAM and the video display
    ///  processor's memory keep what they hold.
    /// </summary>
    internal void Reset()
    {
        Video.Reset();
        Ppi.Reset();
        Audio.Chip.Reset();
        _slotsEnabled = false;
        _strobe = true;
        Cartridge?.Reset();
        DiskInterface?.Reset();
        _cartridgeSlot.AcknowledgeReset();
    }

    // The sound chip's port A.
    private byte ReadJoystick()
    {
        int portB = Audio.Chip.PortB;
        int selected = (portB >> 6) & 1;
        int closed = (portB & (0x10 << selected)) == 0 ? (int)_joysticks[selected] & 0x3F : 0;

        // Pins 6 and 7, pulled low by the port's own gates.
        closed |= (~(portB >> (selected * 2)) & 3) << 4;
        return (byte)((~closed & 0x3F) | (Cassette.Input ? 0x80 : 0));
    }
}
