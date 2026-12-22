// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a 68000 machine, following its calls with an <see cref="M68000CallStack"/> from the registers before and
///  after each instruction or exception sequence.
/// </summary>
/// <remarks>
///  <para>
///   A step is one of the 68000's bus cycles, internal slots or waits for the bus. The instruction's first word is read
///   from memory at the boundary before it, in the 68000's mode then, before the instruction can change memory. The
///   68000 runs the word it prefetched, which differs only where code rewrote that word after the prefetch.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct M68000Stepper<TCore> : IStepper where TCore : struct, IM68000Core
{
    private const ushort SupervisorBit = 0x2000;

    private readonly TCore _core;
    private M68000Registers _before;
    private bool _instruction;
    private bool _fromIdle;
    private ushort _opcode;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="peek">Reads a byte without side effects: the address, then whether in supervisor mode.</param>
    internal M68000Stepper(TCore core, Func<uint, bool, byte> peek)
    {
        _core = core;
        Calls = new(peek);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal M68000CallStack Calls { get; }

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
    /// <remarks>
    ///  <para>
    ///   Every instruction reads the program, as do the exceptions' sequences for their handlers' first words and
    ///   reset's for its vectors too, so a step is said to start an instruction when it reads the program within an
    ///   instruction's sequence.
    ///  </para>
    /// </remarks>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsInstructionBoundary)
        {
            _before = _core.Registers;
            _instruction = true;
            _fromIdle = _core.IsIdle;
            uint pc = _before.ProgramCounter & M68000Frames.AddressMask;
            bool supervisor = (_before.StatusRegister & SupervisorBit) != 0;
            byte high = _core.Peek(pc, supervisor), low = _core.Peek((pc + 1) & M68000Frames.AddressMask, supervisor);
            _opcode = (ushort)((high << 8) | low);
        }

        _core.StepCycle();
        bool fetched = _core.FetchedOpcode && _core.Sequence == M68000Sequence.Instruction;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;

            // A step spent stopped or held does nothing to follow.
            if (!(_fromIdle && _core.IsIdle)) { Calls.Complete(_before, _core.Registers, _core.Sequence, _opcode); }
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
