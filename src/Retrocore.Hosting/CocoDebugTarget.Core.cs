// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Machines.Coco;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class CocoDebugTarget
{
    /// <summary>
    ///  Reaches the machine's 6809 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(CocoMachine machine) : IM6809Core
    {
        /// <inheritdoc/>
        public bool IsHD6309 => machine.Processor.Variant == M6809Variant.HD6309;

        /// <inheritdoc/>
        public M6809Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsIdle => machine.Processor.IsHeld || machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool IsWaiting => machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.FetchedOpcode;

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
