// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Hosting;

internal sealed partial class AltoDebugTarget
{
    /// <summary>
    ///  Runs the Alto cycle by cycle, one microinstruction of whichever task has the processor each, and finds the
    ///  emulated instructions the emulator task runs.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   An emulated instruction starts where the standard microcode's emulator starts each one, at <c>EmuStart</c>
    ///   in ROM0 (<see cref="AltoMachine.EmulatorStart"/>), which fetches the word at PC, or at PC+1 when SKIP is set.
    ///   The emulator is between instructions while its next microinstruction is that one: in the MIR, waiting for the
    ///   memory or not, or, while another task has the processor, as the emulator's own next address. Other tasks'
    ///   microinstructions run within the emulated instructions they interrupt.
    ///  </para>
    ///  <para>
    ///   From <c>EmuStart</c> the microcode takes an interrupt instead of the instruction when NWW (R4) has channels
    ///   waiting and its bit 0 (the high bit, in the Alto's numbering), which disables interrupts, is clear (section
    ///   3.2; ROM0's <c>EmuCheckInterrupts</c> and <c>EmuNextPc</c>): it saves PC and starts the channel's routine, or
    ///   resumes at PC, without running the instruction there. That is an interrupt's response, not an instruction.
    ///   No other task runs between <c>EmuStart</c> and that test, as neither microinstruction has TASK.
    ///  </para>
    ///  <para>
    ///   The emulator's calls (JSR and its kin) put the return address in AC3 and leave no frames on a stack.
    ///   <see cref="AltoCallStack"/> follows them from each instruction's start and the next one's.
    ///  </para>
    ///  <para>
    ///   While the emulator task runs Mesa, it doesn't come to <c>EmuStart</c>, so all of that is within the
    ///   one emulated instruction that started it. <see cref="MesaDebugProcessor"/> follows Mesa's byte codes.
    ///  </para>
    /// </remarks>
    internal struct EmulatorStepper : IStepper
    {
        // The emulator's NWW, the interrupts waiting, in the standard microcode (3.2).
        private const int NwwRegister = 4;

        private readonly AltoMachine _machine;
        private readonly int _start;
        private readonly MesaDebugProcessor _mesa;
        private readonly AltoCallStack _calls;
        private bool _responding;
        private bool _left;

        /// <summary>
        ///  Creates the stepper.
        /// </summary>
        /// <param name="machine">The machine.</param>
        /// <param name="calls">The calls to follow.</param>
        /// <param name="mesa">The view of Mesa to tell of each cycle.</param>
        public EmulatorStepper(AltoMachine machine, AltoCallStack calls, MesaDebugProcessor mesa)
        {
            _mesa = mesa;
            _calls = calls;
            _machine = machine;
            _start = machine.EmulatorStart;
        }

        /// <inheritdoc/>
        public readonly IDebugCallStack CallStack => _calls;

        /// <inheritdoc/>
        public readonly bool InInstruction => !_responding && !IsInstructionBoundary;

        /// <summary>
        ///  Gets whether the emulator has left an instruction boundary for an interrupt's response, as
        ///  <see cref="IDebugProcessor.IsTakingInterrupt"/>.
        /// </summary>
        public readonly bool IsTakingInterrupt => _responding && !IsInstructionBoundary;

        /// <inheritdoc/>
        public readonly ulong CycleCount => _machine.Engine.Cycles;

        /// <inheritdoc/>
        public readonly bool IsInstructionBoundary
        {
            get
            {
                AltoEngine<AltoMachine> engine = _machine.Engine;
                return engine.InstructionTask == AltoTasks.Emulator
                    ? engine.InstructionAddress == _start && engine.InstructionBank == AltoMicrocodeBank.Rom0
                    : engine.GetMicroProgramCounter(AltoTasks.Emulator) == _start
                        && engine.GetMicrocodeBank(AltoTasks.Emulator) == AltoMicrocodeBank.Rom0;
            }
        }

        /// <inheritdoc/>
        public readonly bool IsIdle => false;

        /// <inheritdoc/>
        public readonly bool IsWaiting => false;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   The cycle starts an instruction when the emulator runs <c>EmuStart</c> in it, which loads MAR with the
        ///   instruction's address, and no interrupt is to be taken; a cycle it waits on the memory there is not run.
        ///   When an interrupt is to be taken, the cycle starts its response instead.
        ///  </para>
        /// </remarks>
        public bool Step()
        {
            AltoEngine<AltoMachine> engine = _machine.Engine;
            bool starting = engine.InstructionTask == AltoTasks.Emulator
                && engine.InstructionAddress == _start
                && engine.InstructionBank == AltoMicrocodeBank.Rom0;

            if (!starting)
            {
                _machine.Step();
                _mesa.Follow();
                if (_left && IsInstructionBoundary)
                {
                    _left = false;
                    _calls.Arrives();
                }

                return false;
            }

            bool interrupting = (short)engine.R[NwwRegister] > 0;
            _calls.Starts(interrupting);
            _machine.Step();
            if (engine.Suspended)
            {
                // Still at EmuStart, between instructions, where IsTakingInterrupt and InInstruction read false.
                return false;
            }

            _left = true;
            _responding = interrupting;
            return !interrupting;
        }

        /// <inheritdoc/>
        public void Run(int cycles)
        {
            if (cycles <= 0) { return; }

            AltoEngine<AltoMachine> engine = _machine.Engine;
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                if (engine.InstructionAddress == _start
                    && engine.InstructionTask == AltoTasks.Emulator
                    && engine.InstructionBank == AltoMicrocodeBank.Rom0)
                {
                    bool interrupting = (short)engine.R[NwwRegister] > 0;
                    _machine.Step();
                    if (!engine.Suspended) { _responding = interrupting; }
                }
                else
                {
                    _machine.Step();
                    if (engine.InstructionTask == AltoTasks.Emulator)
                    {
                        if (engine.InstructionBank != AltoMicrocodeBank.Rom0) { _mesa.Follow(trackCalls: false); }
                        else { _mesa.LeaveBoundary(); }
                    }
                }
            }

            _calls.Reset();
            _left = false;
            _mesa.EndUntrackedRun();
        }
    }
}
