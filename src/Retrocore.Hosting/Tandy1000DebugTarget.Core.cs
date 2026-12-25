// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Tandy1000;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class Tandy1000DebugTarget
{
    /// <summary>
    ///  Reaches the machine's 8088 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(Tandy1000Machine machine) : II8086Core
    {
        /// <inheritdoc/>
        public I8086Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsStarting => machine.Processor.IsStarting;

        /// <inheritdoc/>
        public bool IsHalted => machine.Processor.IsHalted;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => machine.Processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.ClockCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();
    }
}
