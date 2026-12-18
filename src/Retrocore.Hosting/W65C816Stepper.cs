// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Hosting;

/// <summary>
///  Steps a W65C816 through instruction and system sequences, following the actual fetched opcode and stack.
/// </summary>
/// <typeparam name="TCore">The machine's core, which holds it.</typeparam>
internal struct W65C816Stepper<TCore> : IStepper where TCore : struct, IW65C816Core
{
    private readonly TCore _core;
    private W65C816Registers _before;
    private bool _instruction;
    private bool _interrupt;
    private byte _opcode;

    /// <summary>
    ///  Creates the stepper.
    /// </summary>
    /// <param name="core">The machine's core.</param>
    /// <param name="peek">Reads stack memory without side effects.</param>
    internal W65C816Stepper(TCore core, Func<uint, byte> peek)
    {
        _core = core;
        Calls = new(peek);
    }

    /// <summary>
    ///  Gets the calls and interrupts in progress.
    /// </summary>
    internal W65C816CallStack Calls { get; }

    /// <summary>
    ///  Gets whether a hardware interrupt's entry sequence is in progress.
    /// </summary>
    internal readonly bool IsTakingInterrupt => _core.IsTakingInterrupt;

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
    public readonly bool IsWaiting => IsIdle;

    /// <inheritdoc/>
    public bool Step()
    {
        W65C816Registers before = _core.Registers;
        bool wasTakingInterrupt = _core.IsTakingInterrupt;
        _core.StepCycle();

        W65C816Sequence sequence = _core.Sequence;
        if (sequence == W65C816Sequence.Reset)
        {
            Forget();
            return false;
        }

        bool boundary = _core.IsInstructionBoundary;
        bool started = _core.StartedInstruction;
        if (started)
        {
            _before = before;
            _opcode = (byte)_core.LastCycle.Value;
            _instruction = true;
            _interrupt = false;
        }
        else if (!wasTakingInterrupt && _core.IsTakingInterrupt)
        {
            // An interrupt can take over between block move bytes, without an instruction boundary.
            _before = before;
            _instruction = false;
            _interrupt = true;
        }

        if (boundary && (_instruction || _interrupt))
        {
            Calls.Complete(_before, _core.Registers, sequence, _opcode);
            _instruction = _interrupt = false;
        }

        ThrowIfStopped();
        return started;
    }

    /// <inheritdoc/>
    public void Run(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _core.StepCycle(); }
        Forget();
        ThrowIfStopped();
    }

    /// <summary>
    ///  Forgets tracked execution, for example after restoring a machine snapshot without its debugger state.
    /// </summary>
    internal void Forget()
    {
        Calls.Reset();
        _instruction = _interrupt = false;
    }

    private readonly void ThrowIfStopped()
    {
        if (_core.Status == ProcessorExecutionStatus.Stopped)
        {
            throw new InvalidOperationException("CPU stopped: Stopped.");
        }
    }
}
