// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a Z80 machine, following its calls with a <see cref="Z80CallStack"/> from each instruction's registers before
///  it and its stack pointer after it. Only a stopped Z80 ends a run; a halted one waits, idle.
/// </summary>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct Z80Stepper<TCore> : IStepper where TCore : struct, IZ80Core
{
    private readonly TCore _core;
    private Z80Registers _before;
    private bool _instruction;
    private bool _fromWait;
    private Z80Instruction _ran;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal Z80Stepper(TCore core, IDebugMemory memory)
    {
        _core = core;
        Calls = new(memory);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal Z80CallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A reset of the Z80 abandons the instruction a step began, leaving the core between instructions; the NMI
    ///   that is the Model I's and Model III's reset waits for it to finish.
    ///  </para>
    /// </remarks>
    public readonly bool InInstruction => _instruction && !_core.IsInstructionBoundary;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _core.CycleCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A halted Z80 runs a refresh fetch every four T-states without leaving the instruction after its HALT.
    ///  </para>
    /// </remarks>
    public readonly bool IsIdle => _core.IsWaiting;

    /// <inheritdoc/>
    public readonly bool IsWaiting => _core.IsWaiting;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary)
        {
            _before = _core.Registers;
            _instruction = true;
            _fromWait = _core.IsWaiting;
            _ran = default;
        }

        _core.StepCycle();
        if (_core.Status == ProcessorExecutionStatus.Stopped) { throw new InvalidOperationException("CPU stopped."); }
        bool fetched = _core.FetchedOpcode;
        _ran.Observe(_core.IsTakingInterrupt, fetched, fetched ? _core.LastCycle : default, _before.InterruptMode);
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;
            Complete(_before, _fromWait, _ran);
        }

        return fetched;
    }

    // Leaves an instruction begun for Step to finish.
    private void Begun(in Z80Registers before, bool fromWait, in Z80Instruction ran)
    {
        _before = before;
        _fromWait = fromWait;
        _ran = ran;
        _instruction = true;
    }

    // Follows what ran from one boundary to the next. A halted Z80's refresh fetches between boundaries, which read the
    // instruction after its HALT without running it, are nothing to follow.
    private readonly void Complete(in Z80Registers before, bool fromWait, in Z80Instruction ran)
    {
        if (fromWait && _core.IsWaiting) { return; }
        Calls.Complete(before, _core.Registers.SP, _core.ChangedProcessor ? ran.WithOtherStack() : ran);
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _core.StepCycle(); }
        Calls.Reset();
        _instruction = false;
        if (_core.Status == ProcessorExecutionStatus.Stopped) { throw new InvalidOperationException("CPU stopped."); }
    }

    /// <summary>
    ///  Runs a bounded slice of a project tape's load, cycle for cycle as <see cref="Step"/> runs it and keeping the
    ///  call stack a failed boot shows, checking for a new instruction only once each one ends.
    /// </summary>
    /// <param name="cycles">The cycles to run before the next boot check.</param>
    /// <exception cref="InvalidOperationException">The CPU stopped.</exception>
    internal void RunTapeBoot(int cycles)
    {
        while (cycles > 0)
        {
            // An instruction Step started finishes as it began.
            if (_instruction || !_core.IsInstructionBoundary)
            {
                cycles--;
                Step();
                continue;
            }

            Z80Registers before = _core.Registers;
            bool fromWait = _core.IsWaiting;
            Z80Instruction ran = default;
            do
            {
                cycles--;
                _core.StepCycle();
                if (_core.Status == ProcessorExecutionStatus.Stopped)
                {
                    // Leave the instruction begun, as Step would have.
                    Begun(before, fromWait, ran);
                    throw new InvalidOperationException("CPU stopped.");
                }

                bool fetched = _core.FetchedOpcode;
                ran.Observe(_core.IsTakingInterrupt, fetched, fetched ? _core.LastCycle : default, before.InterruptMode);
            }
            while (cycles > 0 && !_core.IsInstructionBoundary);

            if (_core.IsInstructionBoundary)
            {
                Complete(before, fromWait, ran);
            }
            else
            {
                // The slice ends inside the instruction, which Step then finishes.
                Begun(before, fromWait, ran);
            }
        }
    }
}
