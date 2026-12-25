// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Machines.Pc;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Steps an IBM PC AT clock by clock and follows the calls its 80286 makes and returns from.
/// </summary>
/// <remarks>
///  <para>
///   The 80286 decodes instructions ahead, and between two it can wait for the next. The debugger's boundary is the last
///   of those clocks, right before the instruction starts, so that every instruction has one.
///  </para>
/// </remarks>
internal struct AtStepper : IStepper
{
    private readonly AtMachine _machine;
    private readonly IDebugMemory _memory;
    private I80286Context _before;
    private I8086Instruction? _ran;
    private bool _running;
    private bool _ended;
    private bool _faulted;
    private bool _starting;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="memory">Its memory, for the return addresses the calls push.</param>
    internal AtStepper(AtMachine machine, IDebugMemory memory)
    {
        _machine = machine;
        _memory = memory;
        _starting = true;
        Calls = new(memory);
    }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    internal I80286CallStack Calls { get; }

    /// <inheritdoc/>
    public readonly IDebugCallStack CallStack => Calls;

    /// <inheritdoc/>
    public readonly bool InInstruction => _running && !_ended && _ran is not null;

    /// <inheritdoc/>
    public readonly ulong CycleCount => _machine.Processor.ClockCount;

    /// <inheritdoc/>
    public readonly bool IsInstructionBoundary => _starting || _machine.Processor.IsInstructionNext;

    /// <inheritdoc/>
    public readonly bool IsIdle => _machine.Processor.IsWaiting;

    /// <inheritdoc/>
    public readonly bool IsWaiting => _machine.Processor.IsWaiting;

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public bool Step()
    {
        if (_starting) { Fetch(); }
        I80286Processor<AtBus> processor = _machine.Processor;
        bool begins = false;
        if (processor.IsInstructionNext)
        {
            _before = I80286Context.Of(processor);
            _running = true;
            _ended = false;
            _faulted = false;
            begins = !processor.IsTakingInterrupt;
            _ran = begins
                ? I8086Instruction.At(_memory, _before.CodeBase, I80286Context.AddressMask, _before.Registers.IP)
                : null;
        }

        _machine.StepCycle();
        if ((processor.Signals & I80286Signals.Reset) != 0)
        {
            Forget();
        }
        else if (_running)
        {
            End(processor);
        }

        return begins;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _machine.StepCycle(); }
        if (cycles > 0) { _starting = false; }
        Forget();
    }

    /// <summary>
    ///  Forgets the calls in progress, after clocks that were run without following them.
    /// </summary>
    internal void Forget()
    {
        Calls.Reset();
        _running = false;
    }

    /// <summary>
    ///  Takes a move of the program: the debugger is at the new place's boundary, though its first instruction is still
    ///  to be fetched.
    /// </summary>
    internal void Move() => _starting = true;

    // The writes of a call or an interrupt can still be to come when it ends. The stack is looked at when the instruction
    // it goes to is next. By then the processor has at least their data, which the target's memory shows.
    private void End(I80286Processor<AtBus> processor)
    {
        _ended |= processor.IsInstructionEnd;

        // An exception's response comes before the end, and what is chosen after it is the next one.
        _faulted |= !_ended && processor.IsTakingInterrupt;
        if (!processor.IsWaiting && !(_ended && processor.IsInstructionNext)) { return; }
        if (_ended)
        {
            _running = false;
            Calls.Complete(_before, I80286Context.Of(processor), _ran, _faulted);
        }
        else
        {
            // A shutdown, which the board answers with RESET.
            Forget();
        }
    }

    // Runs until the processor has the first instruction after the power comes on or a move of the program, unless a
    // card holds the bus for good, as the monochrome adapter does while its clock is off.
    private void Fetch()
    {
        // Far more clocks than the waits and the DMA that can come between.
        int most = 10_000;
        _starting = false;
        while (!_machine.Processor.IsInstructionNext && !_machine.Processor.IsWaiting && most-- > 0)
        {
            _machine.StepCycle();
        }
    }
}
