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
    private byte _opcode;
    private byte _postbyte;
    private bool _postbytePending;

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
            _opcode = 0;
            _postbyte = 0;
            _postbytePending = false;
        }

        _core.StepCycle();
        bool fetched = _core.FetchedOpcode;
        if (fetched)
        {
            _opcode = _core.LastCycle.Value;
            _postbytePending = _opcode is 0x10 or 0x11 or 0x1E or 0x1F or 0x30 or 0x31 or 0x32 or 0x33 or 0x34 or 0x35 or 0x36 or 0x37;
        }
        else if (_postbytePending)
        {
            ProcessorCycle cycle = _core.LastCycle;
            if (cycle.Operation == BusOperation.Read && cycle.Address == (ushort)(_before.PC + 1))
            {
                _postbyte = cycle.Value;
                _postbytePending = false;
            }
        }

        _fetched |= fetched;
        _interrupt |= _core.IsTakingInterrupt;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;
            if (_fetched || _interrupt)
            {
                ProcessorCycle? memoryCycle = !_interrupt && M6809CallStack.MemoryRegister(_opcode, _postbyte) != 0
                    ? _core.LastCycle
                    : null;

                Calls.Complete(
                    CocoDebugTarget.FrameOf(_before),
                    CocoDebugTarget.FrameOf(_core.Registers),
                    _opcode,
                    _postbyte,
                    _interrupt,
                    _waiting,
                    memoryCycle);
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
