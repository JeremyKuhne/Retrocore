// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug;

internal sealed partial class AtariDebugTarget
{
    /// <summary>
    ///  Reaches the machine's 6502 for the stepper, letting go of a held key once it is due.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(AtariDebugTarget target, AtariMachine machine) : IMos6502Core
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
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();

        /// <inheritdoc/>
        public void Stepped(in ProcessorRegisters before, ProcessorCycle cycle)
        {
            target.ReleaseWhenDue();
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
