// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Machines.Imsai;

namespace Retrocore.Hosting;

internal sealed partial class ImsaiFloppyDebugProcessor
{
    /// <summary>
    ///  Reaches the FIF's 8080 for the stepper, which only follows it: the machine steps it.
    /// </summary>
    /// <param name="processor">The processor.</param>
    internal readonly struct Core(I8080Processor<ImsaiFloppyBus> processor) : II8080Core
    {
        /// <inheritdoc/>
        public I8080Registers Registers => processor.Registers;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => processor.IsInstructionBoundary;

        /// <inheritdoc/>
        public bool IsIdle => processor.IsWaiting;

        /// <inheritdoc/>
        public bool IsPoweredOff => false;

        /// <inheritdoc/>
        public bool FetchedOpcode => processor.FetchedOpcode;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => processor.LastCycle;

        /// <inheritdoc/>
        public bool Acknowledged => processor.LastCycle.Operation == BusOperation.InterruptAcknowledge;

        /// <inheritdoc/>
        public bool PushesWithoutFetch => false;

        /// <inheritdoc/>
        public ulong CycleCount => processor.CycleCount;

        /// <inheritdoc/>
        public void StepCycle() => throw new NotSupportedException("The machine steps the FIF.");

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
