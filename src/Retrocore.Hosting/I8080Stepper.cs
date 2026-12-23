// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps an 8080 or 8085 machine, following its calls with an <see cref="I8080CallStack"/> from each instruction's
///  registers before and after it: one that fetched an opcode, an interrupt's acknowledge among them, or, on a CPU whose
///  interrupts push without a fetch, one that moved the stack pointer.
/// </summary>
/// <remarks>
///  <para>
///   An 8080 has nothing that stops it; a halted one, or one in a machine switched off, idles.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct I8080Stepper<TCore> : IStepper where TCore : struct, II8080Core
{
    private readonly TCore _core;
    private I8080Registers _before;
    private bool _instruction;
    private bool _fetched;
    private bool _acknowledged;
    private byte _opcode;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    /// <param name="is8085">Whether the CPU is the 8085, whose undocumented opcodes differ from the 8080's.</param>
    internal I8080Stepper(TCore core, IDebugMemory memory, bool is8085)
    {
        _core = core;
        Calls = new(memory, is8085);
    }

    /// <summary>
    ///  Gets the registers as the instruction in progress, or the last, started.
    /// </summary>
    internal readonly I8080Registers Before => _before;

    /// <summary>
    ///  Gets whether the instruction in progress, or the last, was a device's in an INTR's acknowledge.
    /// </summary>
    internal readonly bool Acknowledged => _acknowledged;

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal I8080CallStack Calls { get; }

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
    /// <remarks>
    ///  <para>
    ///   An 8080 or 8085 idles only halted, waiting for an interrupt, or switched off, waiting for power.
    ///  </para>
    /// </remarks>
    public readonly bool IsWaiting => _core.IsIdle;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_core.IsPoweredOff)
        {
            // Losing power abandons any instruction in flight; power-on resets the CPU to a fresh boundary.
            _instruction = false;
            _core.StepCycle();
            return false;
        }

        Begin();
        _core.StepCycle();
        return End();
    }

    /// <summary>
    ///  Notes the registers before a cycle that starts an instruction. For a CPU that its machine steps, whoever follows
    ///  it calls this and then <see cref="End"/> around each cycle in place of <see cref="Step"/>.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal void Begin()
    {
        if (!_core.IsInstructionBoundary || _instruction) { return; }
        _before = _core.Registers;
        _instruction = true;
        _fetched = false;
        _acknowledged = false;
    }

    /// <summary>
    ///  Notes the registers again at a boundary where they were set after <see cref="Begin"/>.
    /// </summary>
    internal void BeginAgain()
    {
        _instruction = false;
        Begin();
    }

    /// <summary>
    ///  Follows the cycle just run, and at an instruction's end what it did to the calls.
    /// </summary>
    /// <returns>Whether the cycle fetched an opcode.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal bool End()
    {
        bool fetched = _core.FetchedOpcode;

        // The first opcode fetched is what runs: the instruction's, or the device's in an INTR's acknowledge.
        if (fetched && !_fetched) { _opcode = (byte)_core.LastCycle.Value; }
        _fetched |= fetched;
        _acknowledged |= _core.Acknowledged;
        if (_core.IsInstructionBoundary && _instruction)
        {
            _instruction = false;
            _core.Completed();

            // An INTR's acknowledge fetches the device's opcode; the 8085's TRAP and RST 5.5-7.5 fetch nothing, but push
            // the program counter, which the call stack checks. A halted CPU's idle states do neither.
            I8080Registers after = _core.Registers;
            if (_fetched)
            {
                Calls.Complete(AltairDebugTarget.FrameOf(_before), AltairDebugTarget.FrameOf(after), _acknowledged, _opcode);
            }
            else if (_core.PushesWithoutFetch && after.SP != _before.SP)
            {
                Calls.Complete(AltairDebugTarget.FrameOf(_before), AltairDebugTarget.FrameOf(after), interrupt: true);
            }
        }

        return fetched;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++)
        {
            _core.StepCycle();
            _core.RanCycle();
        }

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
