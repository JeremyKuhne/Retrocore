// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Acorn;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug;

internal sealed partial class BbcDebugTarget
{
    /// <summary>
    ///  Reaches the machine's 6502 for the stepper, following BASIC's PROC and FN calls.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(BbcDebugTarget target, BbcMachine machine) : IMos6502Core
    {
        /// <inheritdoc/>
        public ProcessorRegisters Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool InInstruction => machine.Processor.CurrentOpCode is not null;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.FetchedOpcode;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => machine.Processor.Status;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The bus's 2 MHz cycles, with the extra cycles a 1 MHz device's access is stretched by, so running at real
        ///   speed keeps to the machine's clock.
        ///  </para>
        /// </remarks>
        public ulong CycleCount => (ulong)machine.Bus.Cycles;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();

        /// <inheritdoc/>
        public void Stepped(in ProcessorRegisters before, ProcessorCycle cycle)
        {
            // Only an opcode fetch runs the instruction at the boundary: an IRQ taken there leaves the PC where it
            // was, so the same boundary comes again after RTI, and observing both would count a PROC's call or return
            // twice.
            if (target._basicRom is not null && machine.Processor.FetchedOpcode)
            {
                target.ObserveBasicCall(before.ProgramCounter);
            }
        }

        /// <inheritdoc/>
        public void RanCycle()
        {
        }

        /// <inheritdoc/>
        public void Forget()
        {
        }
    }
}
