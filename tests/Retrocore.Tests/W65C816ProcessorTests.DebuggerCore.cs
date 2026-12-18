// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Connects the debugger stepper to the real CPU without a machine or ROM.
    /// </summary>
    /// <param name="cpu">The CPU running on the test bus.</param>
    private readonly struct DebuggerCore(W65C816Processor<TestBus> cpu) : IW65C816Core
    {
        /// <inheritdoc/>
        public W65C816Registers Registers => cpu.Registers;

        /// <inheritdoc/>
        public W65C816Sequence Sequence => cpu.Sequence;

        /// <inheritdoc/>
        public bool InInstruction => cpu.InInstruction;

        /// <inheritdoc/>
        public bool IsTakingInterrupt => cpu.IsTakingInterrupt;

        /// <inheritdoc/>
        public bool IsInstructionBoundary => cpu.IsInstructionBoundary;

        /// <inheritdoc/>
        public ProcessorExecutionStatus Status => cpu.Status;

        /// <inheritdoc/>
        public bool StartedInstruction => cpu.StartedInstruction;

        /// <inheritdoc/>
        public ProcessorCycle LastCycle => cpu.LastCycle;

        /// <inheritdoc/>
        public ulong CycleCount => cpu.CycleCount;

        /// <inheritdoc/>
        public void StepCycle() => cpu.StepCycle();
    }
}
