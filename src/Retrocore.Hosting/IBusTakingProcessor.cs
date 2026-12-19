// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor that runs by taking the bus from the machine's CPU, rather than beside it (<see cref="IBesideProcessor"/>),
///  such as the SoftCard's Z80: while it has the bus the machine's CPU is held, and the debugger steps it
///  (<see cref="IDebugTarget.ActiveProcessor"/>). The machine's CPU may finish an instruction beside it after it
///  takes the bus, and it may finish one beside the machine's CPU after it gives the bus back.
/// </summary>
internal interface IBusTakingProcessor
{
    /// <summary>
    ///  Gets the clock cycles it has run, such as the Z80's T-states, which its source lines' and calls' cycle counts
    ///  are in. They stop while the machine's CPU has the bus.
    /// </summary>
    ulong OwnCycles { get; }

    /// <summary>
    ///  Gets the cycles the instruction at its boundary has already run while it waited to read its opcode, after giving
    ///  the bus back: none when it does not wait there.
    /// </summary>
    ulong HeldCycles { get; }

    /// <summary>
    ///  Gets its own cycle count (<see cref="OwnCycles"/>) at the instruction boundary it reached after giving the bus
    ///  back, until it reads the next instruction's opcode; null while it has not reached one.
    /// </summary>
    ulong? DrainedAt { get; }

    /// <summary>
    ///  Gets how many instructions and interrupt responses it has finished, in either CPU's steps, so a data breakpoint
    ///  its instruction hit is reported once that instruction ends, even beside the machine's CPU.
    /// </summary>
    ulong Instructions { get; }

    /// <summary>
    ///  Gets how many times it has been started from zero, abandoning the instruction it was in.
    /// </summary>
    int Restarts { get; }

    /// <summary>
    ///  Gets whether it starts from zero when it next has the bus, as after the host's RESET, so a halted processor
    ///  without the bus can run again.
    /// </summary>
    bool RestartPending { get; }

    /// <summary>
    ///  Gets whether it has the bus, with the machine's CPU held.
    /// </summary>
    bool OwnsBus { get; }

    /// <summary>
    ///  Gets whether it is running: while it has the bus, and after it gives the bus back until its next access, which
    ///  the bus holds.
    /// </summary>
    bool Running { get; }

    /// <summary>
    ///  Gets whether the last <see cref="IDebugProcessor.StepCycle"/> ran one of its own cycles, rather than only the
    ///  machine's CPU finishing its instruction while it waits for the bus.
    /// </summary>
    bool Stepped { get; }

    /// <summary>
    ///  Gets its last cycle in its own addresses; <see cref="IDebugProcessor.LastCycle"/> gives the same cycle with a
    ///  memory access's address in the machine's addresses, where the access reaches the machine's memory.
    /// </summary>
    ProcessorCycle OwnLastCycle { get; }

    /// <summary>
    ///  Gets whether the next <see cref="IDebugProcessor.StepCycle"/> starts one of the machine CPU's cycles, in which
    ///  that CPU runs if the bus has been given back.
    /// </summary>
    bool StartsHostCycle { get; }

    /// <summary>
    ///  Gets the machine CPU's cycle in the last step, when it ran one beside this processor; null when it was held.
    /// </summary>
    ProcessorCycle? HostCycle { get; }

    /// <summary>
    ///  Gets the area of the machine's memory one of its own accesses reached, for a watch on a bank, where its map
    ///  differs from the machine CPU's at the access's address in the machine's addresses
    ///  (<see cref="IDebugProcessor.LastCycle"/>); null, the default, to go by the machine CPU's map there.
    /// </summary>
    /// <param name="ownCycle">The access, in its own addresses (<see cref="OwnLastCycle"/>).</param>
    /// <param name="write">Whether it wrote.</param>
    /// <returns>The area, or null.</returns>
    Enum? AreaOf(in ProcessorCycle ownCycle, bool write) => null;

    /// <summary>
    ///  Gives it the bus, as the machine's switch does, unless it has it; a debugger starting a program for it uses
    ///  this. It goes on from where it is, and a restart waiting for its next turn on the bus is spent.
    /// </summary>
    void TakeBus();

    /// <summary>
    ///  Starts tracking its calls afresh from where it is, as a launched program's entry, so a call its first
    ///  instruction makes is on the stack.
    /// </summary>
    void Begin();
}
