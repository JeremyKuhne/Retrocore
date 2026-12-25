// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps an 8086 or 8088 machine, following its calls with an <see cref="I8086CallStack"/> from the registers before
///  and after each instruction or interrupt response.
/// </summary>
/// <remarks>
///  <para>
///   A step is a clock, but for the first after a reset or a move of the program: that one goes on until the
///   instruction there has been fetched and begins, so that there is one boundary before it.
///  </para>
///  <para>
///   An instruction is read from memory at the boundary before it, before it can change memory. The CPU runs what it
///   has in its queue, which differs only where code rewrote the instruction after that was fetched.
///  </para>
/// </remarks>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct I8086Stepper<TCore> : IStepper where TCore : struct, II8086Core
{
    // The clocks for an instruction's first bytes, with every wait and all of the DMA that can come between: far fewer.
    private const int LongestFetch = 10_000;

    private readonly TCore _core;
    private readonly IDebugMemory _memory;
    private I8086Registers _before;
    private I8086Instruction? _ran;
    private bool _running;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="memory">The machine's memory, which holds the program and the stacks.</param>
    internal I8086Stepper(TCore core, IDebugMemory memory)
    {
        _core = core;
        _memory = memory;
        Calls = new(memory);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal I8086CallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    public readonly bool InInstruction => _running && _ran is not null && !_core.IsInstructionBoundary;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _core.CycleCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _core.IsInstructionBoundary;

    /// <inheritdoc/>
    public readonly bool IsIdle => _core.IsHalted;

    /// <inheritdoc/>
    public readonly bool IsWaiting => _core.IsHalted;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The CPU takes an instruction's opcode as the one before it ends, so a step is said to start an instruction
    ///   when it is the first of one.
    ///  </para>
    /// </remarks>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        bool begins = false;
        if (_core.IsInstructionBoundary)
        {
            if (_core.IsStarting) { Fetch(); }
            _before = _core.Registers;
            _running = true;
            begins = !_core.IsTakingInterrupt;
            _ran = begins ? I8086Instruction.At(_memory, _before.CS, _before.IP) : null;
        }

        _core.StepCycle();

        // HLT ends as the wait begins, and what follows the wait begins at the boundary that an interrupt ends it with.
        if (_running && (_core.IsInstructionBoundary || _core.IsHalted))
        {
            _running = false;
            Calls.Complete(_before, _core.Registers, _ran);
        }

        return begins;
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
        _running = false;
    }

    // Runs until the CPU has the first instruction after a reset or a move of the program, unless a card holds the bus
    // for good, as the monochrome adapter does while its clock is off.
    private readonly void Fetch()
    {
        int most = LongestFetch;
        do { _core.StepCycle(); }
        while (!_core.IsInstructionBoundary && --most > 0);
    }
}
