// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using System.Runtime.CompilerServices;
using Retrocore.Machines.Trs80;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model3DebugTarget
{
    /// <summary>
    ///  Reaches the machine's Z80 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(Trs80Model3Machine machine) : IZ80Core
    {
        /// <inheritdoc/>
        public Z80Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsWaiting => machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.FetchedOpcode;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => machine.Processor.IsTakingInterrupt;

        /// <inheritdoc/>
        public bool ChangedProcessor => false;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.Processor.LastCycle;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => machine.Processor.Status;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();
    }
}
