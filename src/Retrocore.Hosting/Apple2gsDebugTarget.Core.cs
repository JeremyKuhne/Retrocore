// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2gs;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class Apple2gsDebugTarget
{
    /// <summary>
    ///  Reaches the Apple IIgs's 65C816 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="appleSoft">Follows AppleSoft's statements.</param>
    internal readonly struct Core(Apple2gsMachine machine, AppleSoftInterpreter appleSoft) : IW65C816Core
    {
        /// <inheritdoc/>
        public W65C816Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public W65C816Sequence Sequence => machine.Processor.Sequence;

        /// <inheritdoc/>
        public bool InInstruction => machine.Processor.InInstruction;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => machine.Processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => machine.Processor.Status;

        /// <inheritdoc/>
        public bool StartedInstruction => machine.Processor.StartedInstruction;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.Processor.LastCycle;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle()
        {
            machine.StepCycle();
            if (machine.Processor.StartedInstruction)
            {
                ProcessorCycle cycle = machine.Processor.LastCycle;
                appleSoft.ObserveFetch(cycle.Address, (byte)cycle.Value);
            }
        }
    }
}
