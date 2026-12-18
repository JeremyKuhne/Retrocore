// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

internal sealed partial class Ti99DebugTarget
{
    /// <summary>
    ///  Runs the TI-99/4A a processor step at a time: an instruction, the RESET, LOAD or interrupt sequence, one pass
    ///  of the idle state, or a clock of the hold state, each with the clocks it took on the other chips.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The TMS 9900 core runs a whole instruction or sequence in a step, so the processor is always between them.
    ///   Its calls leave no frames on a stack (<c>BL</c> keeps the return in R11, <c>BLWP</c> and <c>XOP</c> in the
    ///   new workspace's R13-R15), and the stepper follows none.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The machine.</param>
    internal struct ProcessorStepper(Ti99Machine machine) : IStepper
    {
        private bool _entered;

        /// <inheritdoc/>
        public readonly IDebugCallStack CallStack => NoCallStack.Instance;

        /// <summary>
        ///  Gets whether the last step was an interrupt's or LOAD's sequence, which ends at its handler's first
        ///  instruction, as <see cref="IDebugProcessor.IsTakingInterrupt"/>.
        /// </summary>
        /// <remarks>
        ///  <para>
        ///   The whole response is one step, so this holds at the handler's boundary, until the next step, rather than
        ///   only within the response; the debugger reads it just after the step.
        ///  </para>
        /// </remarks>
        public readonly bool IsTakingInterrupt => _entered;

        /// <inheritdoc/>
        public readonly bool InInstruction => false;

        /// <inheritdoc/>
        public readonly ulong CycleCount => machine.Console.Processor.Clocks;

        /// <inheritdoc/>
        public readonly bool IsInstructionBoundary => true;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The processor is idle in the idle state, which <c>IDLE</c> starts and an interrupt or LOAD ends, and while
        ///   HOLD keeps it off the bus.
        ///  </para>
        /// </remarks>
        public readonly bool IsIdle => machine.Console.Processor.IsIdle || machine.Console.Processor.IsHeld;

        /// <inheritdoc/>
        public readonly bool IsWaiting => machine.Console.Processor.IsIdle;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   A step fetches an opcode when it runs an instruction: <c>IDLE</c> as well, which ends its step in the idle
        ///   state. The sequences, the idle state's passes and the hold state's clocks fetch none.
        ///  </para>
        /// </remarks>
        public bool Step()
        {
            bool running = !machine.Console.Processor.IsIdle && !machine.Console.Processor.Hold;
            StepStop stop = machine.Console.Step();
            _entered = stop == StepStop.InterruptEntered;
            return stop == StepStop.InstructionRetired || (running && stop == StepStop.Waiting);
        }

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The cycles are processor clocks; the run ends after the step that reaches them.
        ///  </para>
        /// </remarks>
        public void Run(int cycles)
        {
            machine.Console.Run((ulong)Math.Max(cycles, 0));
            _entered = false;
        }
    }
}
