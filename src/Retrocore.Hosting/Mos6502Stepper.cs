// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a 6502 machine, following its calls with a <see cref="DebugCallStack"/> from each cycle's bus activity and
///  registers.
/// </summary>
/// <remarks>
///  <para>
///   A 6502 that has stopped, by STP or an NMOS JAM, ends a run: only a reset takes it on. One waiting in WAI does not:
///   it idles, between instructions but not at a boundary the debugger stops at, until an interrupt takes it on.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct Mos6502Stepper<TCore> : IStepper where TCore : struct, IMos6502Core
{
    private readonly TCore _core;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="peek">Reads the machine's memory, which holds the stack.</param>
    internal Mos6502Stepper(TCore core, Func<ushort, byte> peek)
    {
        _core = core;
        Calls = new(peek);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal DebugCallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    public readonly bool InInstruction => _core.InInstruction;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _core.CycleCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary && !IsIdle;

    /// <inheritdoc/>
    public readonly bool IsIdle => _core.Status == ProcessorExecutionStatus.Waiting;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A 6502 idles only in WAI, which waits for an interrupt.
    ///  </para>
    /// </remarks>
    public readonly bool IsWaiting => IsIdle;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It can be inlined into the target's <see cref="MachineDebugTarget{TStepper}.StepCycle"/>, as the debugger
    ///   steps every cycle, and reads the status once after the cycle.
    ///  </para>
    /// </remarks>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public readonly bool Step()
    {
        ProcessorRegisters before = _core.Registers;
        bool wasBoundary = _core.IsInstructionBoundary;
        bool wasIdle = _core.Status == ProcessorExecutionStatus.Waiting;
        _core.StepCycle();
        ProcessorCycle cycle = _core.LastCycle;
        _core.Stepped(before, cycle);
        ProcessorExecutionStatus status = _core.Status;

        // A cycle spent waiting in WAI does nothing to follow; observed, it would read as a boundary with nothing
        // begun, which forgets the calls.
        if (!wasIdle || status != ProcessorExecutionStatus.Waiting)
        {
            Calls.Observe(cycle, before, _core.Registers, wasBoundary, _core.IsInstructionBoundary);
        }

        IMos6502Core.ThrowIfStopped(status, _core.IsJammed);

        // The cycle is the 6502's own last one, as IMos6502Core.LastCycle requires, so this is its FetchedOpcode.
        return cycle.IsOpcodeFetch && !cycle.IsStalled;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It runs all the cycles, as a stopped 6502 runs no more instructions, and then throws if it has stopped.
    ///  </para>
    /// </remarks>
    public readonly void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++)
        {
            _core.StepCycle();
            _core.RanCycle();
        }

        Calls.Reset();
        _core.Forget();
        IMos6502Core.ThrowIfStopped(_core.Status, _core.IsJammed);
    }
}
