// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a 6809 or 6309 machine, following its calls with an <see cref="M6809CallStack"/> from each instruction's registers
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
    private bool _pagePending;
    private byte _opcode;
    private byte _page;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal M6809Stepper(TCore core, IDebugMemory memory)
    {
        _core = core;
        Calls = new(memory, core.IsHD6309);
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
    public readonly bool IsWaiting => _core.IsWaiting;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary)
        {
            _before = _core.Registers;
            _instruction = true;
            _fetched = false;
            _interrupt = false;
            _pagePending = false;
            _page = 0;
        }

        _core.StepCycle();
        bool fetched = _core.FetchedOpcode;

        // What ran is the opcode the instruction fetched, and for $10 and $11 the page byte read after it, whatever
        // memory holds afterwards.
        if (fetched && !_fetched)
        {
            _opcode = (byte)_core.LastCycle.Value;
            _pagePending = _opcode is 0x10 or 0x11;
        }
        else if (_pagePending && _core.LastCycle is { Operation: BusOperation.Read } read)
        {
            _page = (byte)read.Value;
            _pagePending = false;
        }

        _fetched |= fetched;
        _interrupt |= _core.IsTakingInterrupt;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;

            // A cycle spent waiting or held between instructions fetches nothing and takes no interrupt: nothing ran.
            if (_fetched || _interrupt)
            {
                Calls.Complete(
                    CocoDebugTarget.FrameOf(_before, _core.IsHD6309),
                    CocoDebugTarget.FrameOf(_core.Registers, _core.IsHD6309),
                    _interrupt,
                    _fetched ? _opcode : null,
                    _page);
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
    ///  a reset, whose sequence the 6809 runs before its handler's first instruction.
    /// </summary>
    internal void Forget()
    {
        Calls.Reset();
        _instruction = false;
    }
}
