// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Osi;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class Osi400M6800DebugTarget
{
    /// <summary>
    ///  Reaches the machine's 6800 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(Osi400M6800Machine machine) : IM6800Core
    {
        /// <inheritdoc/>
        public M6800Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsIdle => machine.Processor.IsHeld || machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool IsWaiting => machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.LastCycle.IsOpcodeFetch;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => machine.Processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.Processor.LastCycle;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();
    }
}
