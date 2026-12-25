// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines;
using Retrocore.Machines.Msx;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    /// <summary>
    ///  Reaches the machine's processor for the stepper: the one that runs, on the FS-A1ST, whose registers and calls go
    ///  on through its BIOS's change to the other.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(MsxMachine machine) : IZ80Core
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
        public bool ChangedProcessor => machine.ChangedProcessor;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => machine.Processor.Status;

        /// <inheritdoc/>
        public ulong CycleCount => ((IMachineClock)machine).Ticks;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();
    }
}
