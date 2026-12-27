// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an IBM PCjr: its 8088, memory and ports, screen, cartridges, diskette, cassette and sound.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 8088's 20-bit ones, a segment times 16 plus an offset. The program counter is <c>CS:IP</c>'s, and
///   the stack pointer is <c>SP</c> alone, an offset in the stack segment.
///  </para>
/// </remarks>
internal sealed partial class PcjrDebugTarget
    : PcFamilyDebugTarget<I8086Stepper<PcjrDebugTarget.Core>>, ISegmentedProgramLoader
{
    // The RAM that the BIOS keeps for the screen, at the end.
    private const int VideoKilobytes = 16;

    // The 64K of ROM, and Cassette BASIC's 32K in it.
    private const int RomAddress = 0xF_0000;
    private const int BasicAddress = 0xF_6000;
    private const int BasicSize = 0x8000;

    private static readonly DebugRegisters s_registers = new(I8086Isa.Description);

    private readonly PcjrMachine _machine;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal PcjrDebugTarget(PcjrMachine machine)
        : base(
            machine,
            machine.Bus.Video,
            machine.Bus.Printer,
            machine.Bus.Joysticks,
            machine.Bus.Serial,
            machine.CassetteDrive,
            machine.Bus.Diskette is { } diskette ? [diskette.Slot] : [],
            hardDisks: [],
            machine.CartridgeSlots)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal PcjrMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "IBM PCjr 8088";

    /// <inheritdoc/>
    public override string Cpu => I8086Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8086Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => I8086Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new address keeps the code segment when its 64K holds the address, and otherwise gets the segment of the 64K
    ///   it is in.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get
        {
            I8086Registers registers = _machine.Processor.Registers;
            return I8086Frames.Address(registers.CS, registers.IP);
        }
        set
        {
            I8086Registers registers = _machine.Processor.Registers;
            _machine.Processor.Registers = I8086Frames.MovedTo(registers, value);
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the diskette controller is busy, or the cassette plays or
    ///   records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        (FastDisk && _machine.Bus.Diskette is { Drives.IsBusy: true })
            || (FastCassette && _machine.CassetteDrive.Activity != DeviceActivity.Idle);

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => PcjrMemoryArea.Ram;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   With 64K, a program is below the screen's 16K, past what the BIOS and BASIC use.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => RamSize > 0x1_0000 ? base.DefaultLoadAddress : 0x2000;

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Interrupt vectors", 0x0_0000, 0x400, "ram"),
        new("BIOS data", 0x0_0400, 0x100, "ram"),
        new("Video window", 0xB_8000, 0x8000, "ram"),
        .. CartridgeRegion(0),
        .. CartridgeRegion(1),
        new("Cassette BASIC", BasicAddress, BasicSize, "rom"),
        new("BIOS", 0xF_E000, 0x2000, "rom")
    ];

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        I8086Frames.PointsTo(_machine.Processor.Registers, register.Name, (ushort)value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        I8086CallStack.CallAt(this, I8086Frames.MovedTo(_machine.Processor.Registers, address).CS, address);

    /// <summary>
    ///  Gets the diskette drive, or <see langword="null"/> in a machine without it.
    /// </summary>
    internal FloppyDrive? BootDrive => _machine.Bus.Diskette?.Slot;

    /// <inheritdoc/>
    public ushort CodeSegment => _machine.Processor.Registers.CS;

    /// <inheritdoc/>
    public void Settle()
    {
        I8086ProgramStart.Settle(new Core(_machine), _machine.Bus.Interrupts);
        Stepper.Forget();
    }

    /// <inheritdoc/>
    public void Enter(ushort segment, ushort entry)
    {
        _machine.Processor.Registers =
            I8086ProgramStart.Registers((RamSize / 1024) - VideoKilobytes, segment, entry);

        Stepper.Forget();
    }

    // The SDK's build has zeros where Cassette BASIC goes.
    private bool HasCassetteBasic => Enumerable.Range(BasicAddress, BasicSize).Any(address => Peek((uint)address) != 0);

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The BIOS's source, with IBM's dump of it too.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        byte[] bios = new byte[PcjrRoms.BiosSize];
        for (int index = 0; index < bios.Length; index++) { bios[index] = Peek((uint)(RomAddress + index)); }
        PcSdkModules.AddPcjr(debug, directory, bios);
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", "IBM PCjr", "8088 at 4.77 MHz", "IBM's PCjr, the 4860 (1983)."),
        new(
            "rom",
            "ROM",
            HasCassetteBasic ? "BIOS and Cassette BASIC" : "BIOS",
            "MAME's dumps from romDirectory, RETROCORE_PCJR_ROMS or the cache's pcjr-roms/extract folder, or the SDK's "
                + "build of the same BIOS, without Cassette BASIC."),
        new(
            "memory",
            "Memory",
            $"{RamSize / 1024} KB of RAM",
            "All of it is the video's too, and the BIOS keeps the last 16 KB for the screen. The launch's ramKilobytes "
                + "option: 64, or 128 with IBM's memory expansion."),
        .. DeviceRows
    ];

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (ICartridgeSlot<PcjrCartridge> slot, "insert"):
                MediaActions.CartridgeGeneration(slot, args);
                Insert(
                    slot,
                    args.String("path") ?? throw new ArgumentException("path is required."),
                    args.String("sha256") ?? args.String("sourceHash"));

                Stepper.Forget();
                break;
            case (ICartridgeSlot<PcjrCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                slot.Eject();
                Stepper.Forget();
                break;
            default:
                base.DeviceAction(device, action, args);
                break;
        }
    }

    /// <inheritdoc/>
    protected override string Name => "IBM PCjr";

    /// <inheritdoc/>
    protected override string MachineKind => DebugMachines.Pcjr;

    /// <inheritdoc/>
    protected override int RamSize => _machine.Bus.Ram.Length;

    /// <inheritdoc/>
    protected override void SetKey(PcKey key, bool isDown) => _machine.Bus.Keyboard.SetKey(key, isDown);

    /// <inheritdoc/>
    protected override void ReleaseAll() => _machine.Bus.Keyboard.ReleaseAll();

    /// <inheritdoc/>
    protected override bool IsKey(PcKey key) => key == PcjrKeyboard.FunctionKey || base.IsKey(key);

    /// <inheritdoc/>
    protected override string SerialPortText => "The PCjr's own, at port 2F8h, which its BIOS makes COM1";

    /// <inheritdoc/>
    protected override string JoystickPortText => "In the PCjr's two connectors, at port 201h";

    /// <inheritdoc/>
    protected override HardwareRow SoundRow => new(
        "sound",
        "Sound",
        SoundMode == "off" ? "off" : "SN76496 and timer",
        "Three tones and noise, the timer's tones and the cassette, of which port 61h chooses one, and the beeper; the "
            + "launch's sound option: speaker or off.");

    /// <inheritdoc/>
    protected override IReadOnlyList<HardwareRow> CartridgeRows =>
        [.. Enumerable.Range(0, _machine.CartridgeSlots.Count).Select(CartridgeRow)];

    private HardwareRow CartridgeRow(int number)
    {
        ICartridgeSlot<PcjrCartridge> slot = _machine.CartridgeSlots[number];
        return new(
            slot.Id,
            slot.Info.Name,
            slot.Cartridge is null
                ? "none"
                : $"{Path.GetFileName(slot.Media?.Label)} (${_machine.Bus.CartridgeAddress(number):X5})",
            $"The {(number == 0 ? "left" : "right")} slot. A cartridge that goes in or comes out resets the machine. The "
                + $"launch's {slot.Id} option.",
            [slot.Id]);
    }

    private IEnumerable<DebugRegion> CartridgeRegion(int slot) => _machine.Bus.Cartridge(slot) is null
        ? []
        :
        [
            new(
                _machine.CartridgeSlots[slot].Info.Name,
                (int)_machine.Bus.CartridgeAddress(slot),
                PcjrCartridge.MaximumSize,
                "rom")
        ];
}
