// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug;

/// <summary>
///  Steps a 6809 machine, following its calls with an <see cref="M6809CallStack"/> from each instruction's registers
///  before and after it.
/// </summary>
/// <remarks>
///  <para>
///   A 6809 has nothing that stops it; one held by HALT, or waiting in SYNC or CWAI, idles.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct M6809Stepper<TCore> : IStepper where TCore : struct, IM6809Core
{
    private readonly TCore _core;
    private M6809Registers _before;
    private bool _instruction;
    private bool _fetched;
    private bool _interrupt;
    private bool _waiting;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal M6809Stepper(TCore core, IDebugMemory memory)
    {
        _core = core;
        Calls = new(memory);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal M6809CallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    public readonly bool InInstruction => _instruction;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _core.CycleCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary && !_core.IsIdle;

    /// <inheritdoc/>
    public readonly bool IsIdle => _core.IsIdle;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary && !_instruction)
        {
            _before = _core.Registers;
            _instruction = true;
            _fetched = false;
            _interrupt = false;
            _waiting = _core.IsWaiting;
        }

        _core.StepCycle();
        bool fetched = _core.FetchedOpcode;
        _fetched |= fetched;
        _interrupt |= _core.IsTakingInterrupt;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;
            if (_fetched || _interrupt)
            {
                Calls.Complete(CocoDebugTarget.FrameOf(_before), CocoDebugTarget.FrameOf(_core.Registers), _interrupt, _waiting);
            }
        }

        return fetched;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _core.StepCycle(); }
        Calls.Reset();
        _instruction = false;
    }
}
