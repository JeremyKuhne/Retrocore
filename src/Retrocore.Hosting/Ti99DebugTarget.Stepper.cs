// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;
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
    ///   new workspace's R13-R15); <see cref="Tms9900CallStack"/> follows them from each step's registers and opcode.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The machine.</param>
    internal struct ProcessorStepper(Ti99Machine machine) : IStepper
    {
        private bool _entered;

        // Where the GPL interpreter fetches an instruction, and what it fetches as TI BASIC and Extended BASIC start;
        // and the console's power-up, which leaves them. 1 is none, before they are watched for.
        private ushort _fetch = 1;
        private ushort _basicStart = 1;
        private ushort _extendedStart = 1;
        private ushort _powerUp = 1;

        /// <summary>
        ///  Gets the calls the steps have followed.
        /// </summary>
        internal Tms9900CallStack Calls { get; } = new(machine.Console.Bus.Peek);

        /// <summary>
        ///  Gets the memory cycles the last step ran; none after <see cref="Run"/>.
        /// </summary>
        internal List<ProcessorCycle> Cycles { get; } = [];

        /// <summary>
        ///  Gets where in the console ROM the GPL interpreter fetches an instruction, or 1 before
        ///  <see cref="WatchGpl"/>.
        /// </summary>
        internal readonly ushort GplFetch => _fetch;

        /// <summary>
        ///  Gets the first instruction, in GROM, of the BASIC that has started, with no reset of the console since, or 0.
        /// </summary>
        internal ushort BasicStarted { get; private set; }

        /// <summary>
        ///  Gets or sets the address of the next byte the GROMs give, which is one before the counter they all keep.
        /// </summary>
        internal readonly ushort GromAddress
        {
            get
            {
                int next = machine.Console.Bus.Groms[0].Address;
                return (ushort)((next & ~(Tmc0430.Space - 1)) | ((next - 1) & (Tmc0430.Space - 1)));
            }
            set
            {
                foreach (Tmc0430 grom in machine.Console.Bus.Groms)
                {
                    grom.WriteAddress((byte)(value >> 8));
                    grom.WriteAddress((byte)value);
                }
            }
        }

        /// <summary>
        ///  Gets the view of GPL that is told of each of the interpreter's fetches; null before <see cref="WatchGpl"/>.
        /// </summary>
        internal GplDebugProcessor? Gpl { get; private set; }

        /// <summary>
        ///  Follows GPL for its view.
        /// </summary>
        /// <param name="gpl">The view.</param>
        /// <param name="fetch">Where in the console ROM the GPL interpreter fetches an instruction.</param>
        /// <param name="powerUp">The console ROM's first instruction after a reset.</param>
        internal void WatchGpl(GplDebugProcessor gpl, ushort fetch, ushort powerUp)
        {
            Gpl = gpl;
            _fetch = fetch;
            _powerUp = powerUp;
        }

        /// <summary>
        ///  Follows whether TI BASIC runs, for <see cref="BasicStarted"/>.
        /// </summary>
        /// <param name="start">TI BASIC's first instruction, in GROM.</param>
        internal void WatchBasic(ushort start) => _basicStart = start;

        /// <summary>
        ///  Follows whether a cartridge's Extended BASIC runs, for <see cref="BasicStarted"/>.
        /// </summary>
        /// <param name="start">Its first instruction, in GROM.</param>
        internal void WatchExtendedBasic(ushort start) => _extendedStart = start;

        /// <inheritdoc/>
        public readonly IDebugCallStack CallStack => Calls;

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
            Tms9900Processor<Ti99Bus> processor = machine.Console.Processor;
            bool running = !processor.IsIdle && !processor.Hold;
            Tms9900Registers before = processor.Registers;
            // The processor fetches the word at the even address below an odd PC.
            ushort pc = (ushort)(before.ProgramCounter & 0xFFFE);
            byte high = machine.Console.Bus.Peek(pc), low = machine.Console.Bus.Peek((ushort)(pc + 1));
            ushort opcode = (ushort)((high << 8) | low);

            // Run keeps none, as its list would only grow.
            Cycles.Clear();
            machine.Console.Bus.Trace = Cycles;
            StepStop stop = machine.Console.Step();
            machine.Console.Bus.Trace = null;
            _entered = stop == StepStop.InterruptEntered;
            FollowGpl();

            // A pass of the idle state or a clock of the hold state ran no instruction.
            bool ran = running || stop is StepStop.InterruptEntered or StepStop.ResetCompleted;
            if (ran) { Calls.Complete(before, processor.Registers, stop, opcode); }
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
            Cycles.Clear();
            Tms9900Processor<Ti99Bus> processor = machine.Console.Processor;
            ulong end = processor.Clocks + (ulong)Math.Max(cycles, 0);
            while (processor.Clocks < end)
            {
                machine.Console.Step();
                FollowGpl();
            }

            _entered = false;
            Calls.Reset();
        }

        // Follows GPL and sees TI BASIC start and the console reset, at the instruction that is next.
        private void FollowGpl()
        {
            ushort next = machine.Console.Processor.Registers.ProgramCounter;
            if (next == _fetch)
            {
                ushort address = GromAddress;
                if (address == _basicStart || address == _extendedStart) { BasicStarted = address; }
                Gpl?.Fetches(address);
            }
            else if (next == _powerUp)
            {
                BasicStarted = 0;
                Gpl?.Forget();
            }
        }
    }
}
