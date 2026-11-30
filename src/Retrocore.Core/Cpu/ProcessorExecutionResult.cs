// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  The outcome of bounded CPU execution.
/// </summary>
/// <remarks>
///  <para>
///   The two helpers are the stop policy every processor's and machine's stepping loop shares; each loop stays its
///   own, as its order of chips and lines is.
///  </para>
/// </remarks>
public readonly struct ProcessorExecutionResult
{
    /// <summary>
    ///  Gets why execution returned.
    /// </summary>
    public StepStop Stop { get; init; }

    /// <summary>
    ///  Gets the number of cycles executed by this call.
    /// </summary>
    public ulong Cycles { get; init; }

    /// <summary>
    ///  Names a stop from the processor's status: a waiting or stopped processor ends a step as
    ///  <see cref="StepStop.Waiting"/> or <see cref="StepStop.Stopped"/>, and a running one as the caller says.
    /// </summary>
    /// <param name="status">The processor's status.</param>
    /// <param name="whenRunning">The stop when the processor is running.</param>
    /// <returns>The stop.</returns>
    public static StepStop StopFor(ProcessorExecutionStatus status, StepStop whenRunning) => status switch
    {
        ProcessorExecutionStatus.Waiting => StepStop.Waiting,
        ProcessorExecutionStatus.Stopped => StepStop.Stopped,
        _ => whenRunning
    };

    /// <summary>
    ///  Names the stop at the first boundary a step reaches from the sequence that reached it. A loop that stops
    ///  there runs one sequence, and notes whether the processor reports an interrupt's response or a reset in
    ///  flight: before its first cycle and after each one, or, where a later cycle of an instruction looks the same
    ///  (the 8080's RST), only after the first cycle from a boundary. A core may report it on only some of the
    ///  sequence's cycles, such as an acknowledge, after which the opcode the device gave runs as part of the
    ///  response; a step that starts after those cycles sees an instruction.
    /// </summary>
    /// <param name="tookInterrupt">Whether any cycle of the sequence was an interrupt's response.</param>
    /// <param name="reset">Whether any cycle of the sequence was a reset's.</param>
    /// <returns>The stop that sequence ends in.</returns>
    public static StepStop SequenceStop(bool tookInterrupt, bool reset) =>
        reset ? StepStop.ResetCompleted : tookInterrupt ? StepStop.InterruptEntered : StepStop.InstructionRetired;
}
