// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class C128DebugTarget
{
    /// <summary>
    ///  Reaches the machine's 8502 for the stepper, letting go of a held key once it is due.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A step is one of the 8502's cycles, or while the Z80 has the bus one of its T-states, in which the 8502 runs
    ///   none; its last cycle is then marked stalled, so the stepper sees no opcode fetch and follows no call in it.
    ///  </para>
    /// </remarks>
    /// <param name="target">The target.</param>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(C128DebugTarget target, C128Machine machine) : IMos6502Core
    {
        /// <inheritdoc/>
        public ProcessorRegisters Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool InInstruction => machine.Processor.CurrentOpCode is not null;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => machine.Processor.Status;

        /// <inheritdoc/>
        public bool IsJammed => machine.Processor.IsJammed;

        /// <inheritdoc/>
        public ulong CycleCount => machine.ProcessorCycles;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => Of(machine);

        /// <summary>
        ///  Gets the 8502's last cycle, marked stalled when the last step ran none of its cycles, so a step of the
        ///  Z80's is not taken for the 8502's last access again.
        /// </summary>
        /// <param name="machine">The machine.</param>
        /// <returns>The cycle.</returns>
        internal static ProcessorCycle Of(C128Machine machine) => machine.ProcessorStepped
            ? machine.Processor.LastCycle
            : machine.Processor.LastCycle with { IsStalled = true };

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();

        /// <inheritdoc/>
        public void Stepped(in ProcessorRegisters before, ProcessorCycle cycle)
        {
            target.ReleaseWhenDue();
            if (cycle.IsOpcodeFetch && !cycle.IsStalled) { target._returnedFromInterrupt = cycle.Value == RtiOpcode; }
        }

        /// <inheritdoc/>
        public void RanCycle() => target.ReleaseWhenDue();

        /// <inheritdoc/>
        public void Forget()
        {
            target._returnedFromInterrupt = false;
        }
    }
}
