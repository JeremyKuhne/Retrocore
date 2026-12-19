// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 6502, as a <see cref="Mos6502Stepper{TCore}"/> reaches it: a struct that holds the machine and reads
///  its CPU by direct calls, with the target's own work for each cycle.
/// </summary>
/// <remarks>
///  <para>
///   An implementation is a readonly struct holding only references, to the machine and, where it needs it, the
///   target: the stepper holds it in a readonly field, so a core with state of its own would lose it.
///  </para>
/// </remarks>
internal interface IMos6502Core
{
    /// <summary>
    ///  Gets the 6502's registers.
    /// </summary>
    ProcessorRegisters Registers { get; }

    /// <summary>
    ///  Gets whether the 6502 is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether an instruction has started and not finished.
    /// </summary>
    bool InInstruction { get; }

    /// <summary>
    ///  Gets the 6502's status.
    /// </summary>
    ProcessorExecutionStatus Status { get; }

    /// <summary>
    ///  Gets whether a JAM stopped the 6502.
    /// </summary>
    bool IsJammed { get; }

    /// <summary>
    ///  Gets the cycles since power-up, as the target counts them.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Gets the bus activity of the 6502's last cycle, as its <c>Processor.LastCycle</c> gives it, from which the
    ///  stepper reads whether it fetched an opcode; not a machine's view of it, such as the Apple II's, which marks a
    ///  cycle the 6502 is held in stalled. A step in which the 6502 runs no cycle at all, as the 128's 8502 while its
    ///  Z80 has the bus, gives its last cycle marked stalled, so the stepper does not take it for a new one.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Advances the machine by one CPU cycle.
    /// </summary>
    void StepCycle();

    /// <summary>
    ///  Does the target's own work after each traced cycle, before the stepper follows its calls: lets go of a key held
    ///  long enough, or notes a BASIC call.
    /// </summary>
    /// <param name="before">The registers before the cycle.</param>
    /// <param name="cycle">The cycle.</param>
    void Stepped(in ProcessorRegisters before, ProcessorCycle cycle);

    /// <summary>
    ///  Does the target's own work after each cycle of a run that follows no calls.
    /// </summary>
    void RanCycle();

    /// <summary>
    ///  Forgets what the target follows of the calls in progress, after a run that followed none.
    /// </summary>
    void Forget();

    /// <summary>
    ///  Throws if a 6502 has stopped, by STP or an NMOS JAM, which only a reset ends; one waiting in WAI has not.
    /// </summary>
    /// <param name="status">Its status.</param>
    /// <param name="jammed">Whether a JAM stopped it, which the message says.</param>
    /// <exception cref="InvalidOperationException">It has stopped.</exception>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static void ThrowIfStopped(ProcessorExecutionStatus status, bool jammed)
    {
        if (status == ProcessorExecutionStatus.Stopped) { ThrowStopped(jammed); }
    }

    // Throws for a stopped 6502, out of line so the check inlines.
    [DoesNotReturn]
    [MethodImpl(MethodImplOptions.NoInlining)]
    private static void ThrowStopped(bool jammed) =>
        throw new InvalidOperationException(jammed ? "CPU stopped: Jammed." : "CPU stopped: Stopped.");
}
