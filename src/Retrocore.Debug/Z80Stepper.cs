// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug;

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
    private bool _startedWaiting;
    private bool _interrupt;
    private byte? _suppliedOpcode;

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
    public readonly bool InInstruction => _instruction;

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
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary)
        {
            _before = _core.Registers;
            _instruction = true;
            _startedWaiting = _core.IsWaiting;
            _interrupt = false;
            _suppliedOpcode = null;
        }

        _core.StepCycle();
        ObserveInterrupt(ref _interrupt, ref _suppliedOpcode, _before.InterruptMode);
        if (_core.Status == ProcessorExecutionStatus.Stopped) { throw new InvalidOperationException("CPU stopped."); }
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;
            if (!_startedWaiting || !_core.IsWaiting)
            {
                Calls.Complete(_before, _core.Registers.SP, _interrupt, _suppliedOpcode);
            }
        }

        return _core.FetchedOpcode;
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
            bool startedWaiting = _core.IsWaiting;
            bool interrupt = false;
            byte? suppliedOpcode = null;
            do
            {
                cycles--;
                _core.StepCycle();
                ObserveInterrupt(ref interrupt, ref suppliedOpcode, before.InterruptMode);
                if (_core.Status == ProcessorExecutionStatus.Stopped)
                {
                    // Leave the instruction begun, as Step would have.
                    _before = before;
                    _instruction = true;
                    _startedWaiting = startedWaiting;
                    _interrupt = interrupt;
                    _suppliedOpcode = suppliedOpcode;
                    throw new InvalidOperationException("CPU stopped.");
                }
            }
            while (cycles > 0 && !_core.IsInstructionBoundary);

            if (_core.IsInstructionBoundary)
            {
                if (!startedWaiting || !_core.IsWaiting)
                {
                    Calls.Complete(before, _core.Registers.SP, interrupt, suppliedOpcode);
                }
            }
            else
            {
                // The slice ends inside the instruction, which Step then finishes.
                _before = before;
                _instruction = true;
                _startedWaiting = startedWaiting;
                _interrupt = interrupt;
                _suppliedOpcode = suppliedOpcode;
            }
        }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private readonly void ObserveInterrupt(ref bool interrupt, ref byte? suppliedOpcode, byte mode)
    {
        interrupt |= _core.IsTakingInterrupt;
        if (interrupt && mode == 0 && _core.FetchedOpcode)
        {
            ProcessorCycle cycle = _core.LastCycle;
            if (cycle.Operation == BusOperation.InterruptAcknowledge) { suppliedOpcode = cycle.Value; }
        }
    }
}
