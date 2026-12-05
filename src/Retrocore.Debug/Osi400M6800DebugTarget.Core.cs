// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.OhioScientific;

namespace Retrocore.Debug;

internal sealed partial class Osi400M6800DebugTarget
{
    /// <summary>
    ///  Adapts the machine's processor to the cycle stepper.
    /// </summary>
    /// <param name="machine">The 6800 Model 400 machine.</param>
    internal readonly struct Core(Osi400M6800Machine machine) : IM6800Core
    {
        /// <inheritdoc/>
        public M6800Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => machine.Processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public bool IsWaiting => machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        public void StepCycle() => machine.StepCycle();
    }
}
