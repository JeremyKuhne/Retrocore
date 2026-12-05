// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Isa;
using Retrocore.Machines.Osi;

namespace Retrocore.Debug;

/// <summary>
///  A Model 400 with a 6800 under the debugger, running OSI's 68A serial monitor: the 68A 8K at <c>$FE00</c>, or the
///  68A2 at <c>$FF00</c>.
/// </summary>
/// <remarks>
///  <para>
///   In <c>WAI</c> the 6800 idles, between instructions but not at a boundary the debugger stops at, until an
///   interrupt takes it on, as the Color Computer's 6809 does in <c>CWAI</c>. A debugger step over <c>WAI</c> goes on
///   through the wait for now; nothing wired on a Model 400 interrupts the CPU, so it fails with "Source stepping exceeded its
///   explicit instruction budget." A later change makes it stop at the wait.
///  </para>
/// </remarks>
internal sealed partial class Osi400M6800DebugTarget : Osi400DebugTarget<M6800Stepper<Osi400M6800DebugTarget.Core>>
{
    private const byte SwiOpcode = 0x3F;

    private static readonly DebugRegisters s_registers = new(M6800Isa.Description);

    private readonly Osi400M6800Machine _machine;
    private readonly string _monitor;

    /// <summary>
    ///  Wraps a machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="monitor">
    ///  <c>68a</c> for the 68A 8K at <c>$FE00</c>, or <c>68a2</c> for the 68A2 at <c>$FF00</c>.
    /// </param>
    internal Osi400M6800DebugTarget(Osi400M6800Machine machine, string monitor)
        : base(machine)
    {
        _machine = machine;
        _monitor = monitor;
        Stepper = new(new Core(machine), this);
    }

    /// <inheritdoc/>
    public override string ThreadName => "OSI 400 6800";

    /// <inheritdoc/>
    public override string Cpu => M6800Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6800Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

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
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "X"];

    /// <inheritdoc/>
    public override (ushort Target, int Length)? CallAt(ushort address) => M6800CallStack.CallAt(this, address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 68A's SWI vector starts the monitor again, OSI's breakpoint, so an SWI stops as the 6502's BRK does.
    ///  </para>
    /// </remarks>
    public override string? Trap(ushort address) => Peek(address) == SwiOpcode ? $"SWI at ${address:X4}." : null;

    /// <inheritdoc/>
    private protected override string Model => Osi400Launch.M6800;

    /// <inheritdoc/>
    private protected override HardwareRow ModelRow => new(
        "model",
        "OSI Model 400",
        "6800 at 1 MHz",
        "Ohio Scientific's Superboard, the 415A kit: reset starts the 68A serial monitor.");

    /// <inheritdoc/>
    private protected override string PromsValue =>
        _monitor == "68a2" ? "68A2 at $FF00, answering $FE00 too" : "68A 8K at $FE00 and $FF00";

    /// <inheritdoc/>
    private protected override IEnumerable<(Func<string, AssemblyResult> Assemble, string Source, Osi400MemoryArea Area, ReadOnlyMemory<byte> Prom)> Proms(
        string folder)
    {
        int page = _monitor == "68a2" ? 0xFF : 0xFE;
        byte[] prom = new byte[Osi400Roms.PromSize];
        for (int index = 0; index < prom.Length; index++)
        {
            prom[index] = _machine.Bus.Peek((ushort)((page << 8) + index));
        }

        yield return (
            path => Osi400SdkModules.Assemble68A(path, page),
            Osi400SdkModules.Monitor68ASource,
            Osi400MemoryArea.Prom,
            prom);
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
    }
}
