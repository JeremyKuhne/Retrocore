// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Adam's memory and I/O as the Z80 sees them through the MIOC (memory and I/O controller), with the devices on
///  them: the video display processor, the sound chip, the controllers, the cartridge and the ADAMnet master,
///  keyboard and Digital Data Pack drive.
/// </summary>
/// <remarks>
///  <para>
///   The memory map register (ports $60-$7F) picks the lower 32K (bits 0-1: SmartWriter and EOS, the 64K RAM's lower
///   half, expansion RAM, or OS7 with RAM above it) and the upper 32K (bits 2-3: RAM, expansion ROM, expansion RAM,
///   or the cartridge). The ADAMnet port ($20-$3F) holds the network reset (bit 0: falling, it resets the devices)
///   and EOS's enable (bit 1: $6000-$7FFF of the SmartWriter map read EOS's first half rather than its second).
///   Ports $80-$9F and $C0-$DF set the controllers' keypad and joystick modes, $A0-$BF are the video display
///   processor, $E0-$FF write the sound chip and read the controllers. The expansion RAM settings reach the 64K
///   memory expander's RAM, by the same address (the lower 32K its lower half), where it is in the right slot; without
///   it they read $FF, as the expansion ROM setting does, and ports nothing answers read 0. The maps follow MAME's
///   <c>adam.cpp</c> and <c>bus/adam/ram.cpp</c> (see <see cref="AdamMachine"/>).
///  </para>
/// </remarks>
public sealed class AdamBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x10000;

    private readonly byte[] _os7;
    private readonly byte[] _smartWriter;
    private readonly byte[] _eos;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _expanderRam;

    /// <summary>
    ///  Creates the bus with its devices.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="memoryExpander">Whether the 64K memory expander is in the right expansion slot.</param>
    internal AdamBus(AdamRoms roms, bool memoryExpander)
    {
        _expanderRam = memoryExpander ? new byte[RamSize] : [];
        _os7 = roms.Os7.ToArray();
        _smartWriter = roms.SmartWriter.ToArray();
        _eos = roms.Eos.ToArray();
        Video = new(Tms9918Model.Tms9928A, ColecoTiming.VideoClocksPerCycle);
        MasterPins = new(_ram, Net);
        Master = new(bus: default, MasterPins, roms.Master.Span);
        Master.AllowSleep();
        Keyboard = new(roms.Keyboard.Span, Net);
        Typing = new(Keyboard);
        Keyboard.Processor.Reset();
        if (!roms.DataPack.IsEmpty) { DataPack = new(roms.DataPack.Span, Net); }
        if (!roms.Printer.IsEmpty) { Printer = new(roms.Printer.Span, Net); }
        // Each node has its own bit on the line (master 1, keyboard 2, Data Pack 4, printer 8, disks 16 and 32), apart
        // from the device numbers the firmware answers to (the printer is device 2, the disk drives 4 and 5). As in
        // MAME's Adam, both disk drives are there with the firmware, the second set to DS2.
        if (!roms.Disk.IsEmpty)
        {
            Disk = new(roms.Disk.Span, Net, node: 16, second: false);
            Disk2 = new(roms.Disk.Span, Net, node: 32, second: true);
        }
    }

    /// <summary>
    ///  Gets the video display processor.
    /// </summary>
    public Tms9918 Video { get; }

    /// <summary>
    ///  Gets the OS7 ROM.
    /// </summary>
    public ReadOnlySpan<byte> Os7 => _os7;

    /// <summary>
    ///  Gets SmartWriter's three 8K ROMs (24K); SmartWriter's last 8K, at $6000, is the second half of
    ///  <see cref="Eos"/>.
    /// </summary>
    public ReadOnlySpan<byte> SmartWriter => _smartWriter;

    /// <summary>
    ///  Gets the EOS chip, 16K: EOS, then SmartWriter's last 8K.
    /// </summary>
    public ReadOnlySpan<byte> Eos => _eos;

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public ColecoAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the first controller.
    /// </summary>
    public ColecoController Controller1 { get; } = new();

    /// <summary>
    ///  Gets the second controller.
    /// </summary>
    public ColecoController Controller2 { get; } = new();

    /// <summary>
    ///  Gets whether the controllers read their keypads rather than their joysticks.
    /// </summary>
    public bool KeypadMode { get; private set; } = true;

    /// <summary>
    ///  Gets or sets the cartridge, or null for none.
    /// </summary>
    public ColecoCartridge? Cartridge { get; set; }

    /// <summary>
    ///  Gets the network's line.
    /// </summary>
    public AdamNet Net { get; } = new();

    /// <summary>
    ///  Gets the ADAMnet master 6801.
    /// </summary>
    public M6801Microcomputer<AdamNoBus, AdamMasterPins> Master { get; }

    /// <summary>
    ///  Gets what the master's pins connect to.
    /// </summary>
    public AdamMasterPins MasterPins { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public AdamKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the typing on the keyboard.
    /// </summary>
    public AdamTyping Typing { get; }

    /// <summary>
    ///  Gets the Digital Data Pack controller and its drives, or null without them.
    /// </summary>
    public AdamDataPackController? DataPack { get; }

    /// <summary>
    ///  Gets the printer, or null without it.
    /// </summary>
    public AdamPrinter? Printer { get; }

    /// <summary>
    ///  Gets the first disk drive (DS1), or null without it.
    /// </summary>
    public AdamDiskController? Disk { get; }

    /// <summary>
    ///  Gets the second disk drive (DS2), or null without it.
    /// </summary>
    public AdamDiskController? Disk2 { get; }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the memory expander's RAM, empty without the expander.
    /// </summary>
    public Span<byte> ExpanderRam => _expanderRam;

    /// <summary>
    ///  Gets whether the 64K memory expander is in the right expansion slot.
    /// </summary>
    public bool HasMemoryExpander => _expanderRam.Length != 0;

    /// <summary>
    ///  Gets the memory map register.
    /// </summary>
    public byte MemoryMap { get; private set; }

    /// <summary>
    ///  Gets the ADAMnet port: bit 0 the network reset, bit 1 EOS's enable.
    /// </summary>
    public byte NetPort { get; private set; }

    /// <summary>
    ///  Gets whether the machine started from the cartridge reset button, as a ColecoVision: the upper 32K's
    ///  expansion RAM setting then selects the cartridge.
    /// </summary>
    public bool GameMode { get; private set; }

    /// <inheritdoc/>
    public byte Read(ushort address) => AreaAt(address) switch
    {
        AdamMemoryArea.Cartridge => Cartridge?.Read(address - 0x8000) ?? 0xFF,
        AdamMemoryArea area => ReadBelowCartridge(area, address)
    };

    /// <summary>
    ///  Reads memory as the Z80 would but without effects: a bank-switching cartridge keeps its bank.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => AreaAt(address) switch
    {
        AdamMemoryArea.Cartridge => Cartridge?.Peek(address - 0x8000) ?? 0xFF,
        AdamMemoryArea area => ReadBelowCartridge(area, address)
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        switch (AreaAt(address))
        {
            case AdamMemoryArea.Ram:
                _ram[address] = value;
                break;
            case AdamMemoryArea.ExpanderRam:
                _expanderRam[address] = value;
                break;
        }
    }

    /// <summary>
    ///  Gets what an address reaches now, as the memory map register and the reset (game or computer) set it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public AdamMemoryArea AreaAt(ushort address)
    {
        if (address < 0x8000)
        {
            return (MemoryMap & 3) switch
            {
                0 => address < 0x6000 ? AdamMemoryArea.SmartWriter : AdamMemoryArea.Eos,
                1 => AdamMemoryArea.Ram,
                2 => ExpansionRam,
                _ => address < 0x2000 ? AdamMemoryArea.Os7 : AdamMemoryArea.Ram
            };
        }

        return ((MemoryMap >> 2) & 3) switch
        {
            0 => AdamMemoryArea.Ram,
            1 => AdamMemoryArea.Expansion,
            2 when !GameMode => ExpansionRam,
            _ => AdamMemoryArea.Cartridge
        };
    }

    // The expansion RAM settings' area: the expander's RAM, or nothing without it.
    private AdamMemoryArea ExpansionRam => !HasMemoryExpander ? AdamMemoryArea.Expansion : AdamMemoryArea.ExpanderRam;

    // An area's byte other than the cartridge's.
    private byte ReadBelowCartridge(AdamMemoryArea area, ushort address) => area switch
    {
        AdamMemoryArea.SmartWriter => _smartWriter[address],
        AdamMemoryArea.Eos => (NetPort & 2) != 0 ? _eos[address - 0x6000] : _eos[address - 0x4000],
        AdamMemoryArea.Ram => _ram[address],
        AdamMemoryArea.Os7 => _os7[address],
        AdamMemoryArea.ExpanderRam => _expanderRam[address],
        _ => 0xFF
    };

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte low = (byte)port;
        return (low >> 5) switch
        {
            1 => (byte)(NetPort & 0x0F),
            3 => (byte)(MemoryMap & 0x0F),
            5 => (low & 1) == 0 ? Video.ReadData() : Video.ReadStatus(),
            7 => ((low & 2) == 0 ? Controller1 : Controller2).Read(KeypadMode),
            _ => 0
        };
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        byte low = (byte)port;
        switch (low >> 5)
        {
            case 1:
                WriteNetPort(value);
                break;
            case 3:
                MemoryMap = value;
                break;
            case 4:
                KeypadMode = true;
                break;
            case 5:
                if ((low & 1) == 0)
                {
                    Video.WriteData(value);
                }
                else
                {
                    Video.WriteControl(value);
                }

                break;
            case 6:
                KeypadMode = false;
                break;
            case 7:
                Audio.Chip.Write(value);
                break;
        }
    }

    // Bit 0 falling resets the network's devices (not the master).
    private void WriteNetPort(byte value)
    {
        if ((NetPort & 1) != 0 && (value & 1) == 0)
        {
            Keyboard.Processor.Reset();
            DataPack?.Reset();
            Printer?.Reset();
            Disk?.Reset();
            Disk2?.Reset();
        }

        NetPort = value;
    }

    /// <summary>
    ///  Runs the video display processor, the sound and the typing for one Z80 T-state.
    /// </summary>
    internal void Tick()
    {
        Video.Run(ColecoTiming.VideoClocksPerCycle);
        Audio.Tick();
        if (Typing.IsActive) { Typing.Tick(); }
    }

    /// <summary>
    ///  Runs one E cycle of the network's 6801s, then strobes a DMA read's byte into the master's latch.
    /// </summary>
    internal void TickNet()
    {
        Master.StepOrSleep();
        Keyboard.Processor.StepCycle();
        DataPack?.StepCycle();
        Printer?.StepCycle();
        Disk?.StepCycle();
        Disk2?.StepCycle();
        if (MasterPins.InputStrobePending)
        {
            MasterPins.InputStrobePending = false;
            Master.StrobeInput();
        }
    }

    /// <summary>
    ///  Resets the MIOC as the reset switches do: to the computer's map (SmartWriter low, RAM high) or, for the
    ///  cartridge reset, the ColecoVision's (OS7 and RAM low, the cartridge high), and clears the ADAMnet port (EOS
    ///  off) without resetting the network's devices. The master 6801 resets with it,
    ///  and, as on the ColecoVision, the video display processor and the cartridge's bank; MAME's switches leave
    ///  those two alone. The RAM keeps what it holds.
    /// </summary>
    /// <param name="game">Whether it is the cartridge reset.</param>
    internal void Reset(bool game)
    {
        GameMode = game;
        MemoryMap = game ? (byte)0x0F : (byte)0;
        NetPort = 0;
        Video.Reset();
        Cartridge?.Reset();
        Master.Reset();
    }
}
