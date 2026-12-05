// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug;

/// <summary>
///  Steps an MC6800 machine, following its calls from the stack each instruction leaves.
/// </summary>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct M6800Stepper<TCore> : IStepper where TCore : struct, IM6800Core
{
    private readonly TCore _core;
    private M6800Registers _before;
    private byte? _opcode;
    private bool _instruction;
    private bool _started;
    private bool _interrupt;
    private bool _waiting;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal M6800Stepper(TCore core, IDebugMemory memory)
    {
        _core = core;
        Calls = new(memory);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal M6800CallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    public readonly bool InInstruction => _instruction;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _core.CycleCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary && !_core.IsWaiting;

    /// <inheritdoc/>
    public readonly bool IsIdle => _core.IsWaiting;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary && !_instruction)
        {
            _before = _core.Registers;
            _instruction = true;
            _waiting = _core.IsWaiting;
            _opcode = null;
        }

        _core.StepCycle();
        ProcessorCycle cycle = _core.LastCycle;
        if (cycle.IsOpcodeFetch) { _opcode = cycle.Value; }
        _interrupt |= _core.IsTakingInterrupt;
        _started |= !_core.IsInstructionBoundary
            || cycle.IsOpcodeFetch
            || cycle.Operation != BusOperation.None;

        if (_core.IsInstructionBoundary && _instruction)
        {
            if (_started)
            {
                Calls.Complete(M6800Frames.Of(_before), M6800Frames.Of(_core.Registers), _opcode, _interrupt, _waiting, cycle);
            }

            _instruction = false;
            _started = false;
            _interrupt = false;
            _waiting = false;
        }

        return cycle.IsOpcodeFetch;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _core.StepCycle(); }
        Calls.Reset();
        _instruction = false;
        _started = false;
        _interrupt = false;
        _waiting = false;
    }
}
