// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Machines.Imsai;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

internal sealed partial class ImsaiDebugTarget
{
    /// <summary>
    ///  Reaches the machine's 8080 for the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal readonly struct Core(ImsaiMachine machine) : II8080Core
    {
        /// <inheritdoc/>
        public I8080Registers Registers => machine.Processor.Registers;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   A state that the FIF holds the CPU in after an instruction belongs to the next one, so a step waits for the
        ///   CPU to run.
        ///  </para>
        /// </remarks>
        public bool IsInstructionBoundary => machine.Processor.IsInstructionBoundary && !machine.Processor.IsHolding;

        /// <inheritdoc/>
        public bool IsIdle => machine.Processor.IsWaiting;

        /// <inheritdoc/>
        public bool IsPoweredOff => false;

        /// <inheritdoc/>
        public bool FetchedOpcode => machine.Processor.FetchedOpcode;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => machine.LastCycle;

        /// <inheritdoc/>
        public bool Acknowledged => machine.LastCycle.Operation == BusOperation.InterruptAcknowledge;

        /// <inheritdoc/>
        public bool PushesWithoutFetch => false;

        /// <inheritdoc/>
        public ulong CycleCount => machine.Processor.CycleCount;

        /// <inheritdoc/>
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void StepCycle() => machine.StepCycle();

        /// <inheritdoc/>
        public void Completed()
        {
        }

        /// <inheritdoc/>
        public void RanCycle()
        {
        }
    }
}
