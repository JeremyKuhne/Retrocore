// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Isa;
using Retrocore.Machines.OhioScientific;

namespace Retrocore.Debug;

/// <summary>
///  The Model 400's 6800-based 413A board and its external serial terminal under the debugger.
/// </summary>
internal sealed partial class Osi400M6800DebugTarget
    : Osi400DebugTargetBase<M6800Stepper<Osi400M6800DebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(M6800Isa.Description);
    private readonly Osi400M6800Machine _machine;

    /// <summary>
    ///  Creates the 6800 target.
    /// </summary>
    /// <param name="machine">The 6800 Model 400 machine.</param>
    /// <param name="monitorSource">The monitor source filename.</param>
    /// <param name="monitorFolder">The monitor source folder.</param>
    /// <param name="monitorOrigin">The monitor's assembled address.</param>
    /// <param name="monitorSymbols">Predefined symbols used to assemble the monitor.</param>
    internal Osi400M6800DebugTarget(
        Osi400M6800Machine machine,
        string monitorSource,
        string monitorFolder,
        int monitorOrigin,
        IReadOnlyDictionary<string, long> monitorSymbols)
        : base(machine, machine.Bus, machine.Configuration, monitorSource, monitorFolder, monitorOrigin, monitorSymbols)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
    }

    /// <inheritdoc/>
    public override string Cpu => M6800Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6800Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6800Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override ushort ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set
        {
            M6800Registers registers = _machine.Processor.Registers;
            registers.PC = value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.S;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override int StackMask => 0xFFFF;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "X"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Direct page", 0, 256);

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => register.Bits >= 16
        ? (int)(value & 0xFFFF)
        : null;

    /// <inheritdoc/>
    public override (ushort Target, int Length)? CallAt(ushort address) =>
        M6800CallStack.CallAt(this, address, _machine.Processor.Registers.X);

    /// <inheritdoc/>
    public override string? Trap(ushort address) => Peek(address) == 0x3F ? $"SWI at ${address:X4}." : null;

    /// <inheritdoc/>
    protected override string ModelName => "413A";

    /// <inheritdoc/>
    protected override string ModelDescription => "413A/415A, MC6800 at 1 MHz";

    /// <inheritdoc/>
    protected override string ModelDetails => "The 6800 version of the Model 400 board.";

}
