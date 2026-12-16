// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Machines.Trs80Model100;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model100DebugTarget
{
    /// <summary>
    ///  Reaches the machine's 80C85 for the stepper, following BASIC as each instruction ends, and switched off with the machine.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(Trs80Model100DebugTarget target, Trs80Model100Machine machine) : II8080Core
    {
        /// <inheritdoc/>
        public I8080Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsIdle => machine.IsPoweredOff || machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool IsPoweredOff => machine.IsPoweredOff;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.FetchedOpcode;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        public bool Acknowledged => machine.LastCycle.Operation == BusOperation.InterruptAcknowledge;

        /// <inheritdoc/>
        public bool PushesWithoutFetch => true;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();

        /// <inheritdoc/>
        public void Completed()
        {
            target.TrackBasic();
        }

        /// <inheritdoc/>
        public void RanCycle()
        {
            if (machine.Processor.IsInstructionBoundary && !machine.IsPoweredOff) { target.TrackBasic(); }
        }
    }
}
