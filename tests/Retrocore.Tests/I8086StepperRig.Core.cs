// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Hosting;

namespace Retrocore.Tests;

internal sealed partial class I8086StepperRig
{
    /// <summary>
    ///  Reaches the 8088 for the stepper.
    /// </summary>
    /// <param name="processor">The 8088.</param>
    internal readonly struct Core(I8086Processor<I8086TestBus> processor) : II8086Core
    {
        /// <inheritdoc/>
        public I8086Registers Registers => processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsStarting => processor.IsStarting;

        /// <inheritdoc/>
        public bool IsHalted => processor.IsHalted;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public ulong CycleCount => processor.ClockCount;

        /// <inheritdoc/>
        public void StepCycle() => processor.StepCycle();
    }
}
