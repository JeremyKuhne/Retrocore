// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a 6800 machine, following its calls with an <see cref="M6800CallStack"/> from each instruction's registers
///  before and after it.
/// </summary>
/// <remarks>
///  <para>
///   A 6800 has nothing that stops it; one held by HALT, or waiting in <c>WAI</c>, idles. <c>WAI</c> stacks the
///   registers before it waits, so the interrupt that ends the wait pushes nothing: the call stack takes it from the
///   frame <c>WAI</c> left.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct M6800Stepper<TCore> : IStepper where TCore : struct, IM6800Core
{
    private readonly TCore _core;
    private M6800Registers _before;
    private bool _instruction;
    private bool _fromWait;
    private bool _fromIdle;
    private bool _fetched;
    private bool _interrupt;
    private byte _opcode;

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
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary && !_core.IsIdle;

    /// <inheritdoc/>
    public readonly bool IsIdle => _core.IsIdle;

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
            _fromIdle = _core.IsIdle;
            _fetched = false;
            _interrupt = false;
        }

        _core.StepCycle();
        bool fetched = _core.FetchedOpcode;

        // The opcode the instruction fetched is what ran, whatever memory holds after it.
        if (fetched && !_fetched) { _opcode = (byte)_core.LastCycle.Value; }
        _fetched |= fetched;
        _interrupt |= _core.IsTakingInterrupt;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;

            // A cycle spent waiting does nothing to follow, nor does a step that only entered a HALT hold, which
            // neither fetches nor takes an interrupt.
            if (!(_fromIdle && _core.IsIdle) && (_fetched || _interrupt || _fromWait))
            {
                Calls.Complete(
                    M6800Frames.Of(_before),
                    M6800Frames.Of(_core.Registers),
                    _fromWait,
                    _interrupt,
                    _fetched ? _opcode : null);
            }
        }

        return fetched;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _core.StepCycle(); }
        Forget();
    }

    /// <summary>
    ///  Forgets the calls in progress and an instruction <see cref="Step"/> began, as after a run that follows none, or
    ///  a reset.
    /// </summary>
    internal void Forget()
    {
        Calls.Reset();
        _instruction = false;
    }
}
