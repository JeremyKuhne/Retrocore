// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines.OhioScientific;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  The Model 400's 6502-based 412A board and its external serial terminal under the debugger.
/// </summary>
internal sealed partial class Osi400DebugTarget
    : Osi400DebugTargetBase<Mos6502Stepper<Osi400DebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);
    private readonly Osi400Machine _machine;

    /// <summary>
    ///  Creates the 6502 target.
    /// </summary>
    /// <param name="machine">The 6502 Model 400 machine.</param>
    /// <param name="monitorSource">The monitor source filename.</param>
    /// <param name="monitorFolder">The monitor source folder.</param>
    /// <param name="monitorOrigin">The monitor's assembled address.</param>
    internal Osi400DebugTarget(
        Osi400Machine machine,
        string monitorSource,
        string monitorFolder,
        int monitorOrigin)
        : base(machine, machine.Bus, machine.Configuration, monitorSource, monitorFolder, monitorOrigin)
    {
        _machine = machine;
        Stepper = new(new Core(machine), machine.Bus.Peek);
    }

    /// <summary>
    ///  Builds the 6502 target for direct callers.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target at its reset handler.</returns>
    internal static Osi400DebugTarget Launch(JsonObject args) => Osi400DebugTargetFactory.Launch6502(args);

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override ushort ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : register.Bits >= 16 ? (int)(value & 0xFFFF) : null;

    /// <inheritdoc/>
    public override (ushort Target, int Length)? CallAt(ushort address) =>
        Peek(address) == 0x20
            ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3)
            : null;

    /// <inheritdoc/>
    public override string? Trap(ushort address) => Peek(address) == 0x00 ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    protected override string ModelName => "412A";

    /// <inheritdoc/>
    protected override string ModelDescription => "412A/414A, 6502 at 1 MHz";

    /// <inheritdoc/>
    protected override string ModelDetails => "The 6502 version of the Model 400 board.";
}
