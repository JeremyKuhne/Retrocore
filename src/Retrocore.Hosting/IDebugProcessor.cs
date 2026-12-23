// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  A processor that runs code on a machine, as the debugger sees it: its registers, frame, stepping, calls and
///  breaks. The debugger shows each one as a thread.
/// </summary>
/// <remarks>
///  <para>
///   For now a processor reads memory itself; its address space becomes its own part in a later step.
///  </para>
/// </remarks>
internal interface IDebugProcessor : IDebugMemory
{
    /// <summary>
    ///  Gets the name of the processor's thread, such as "IIe CPU".
    /// </summary>
    string ThreadName { get; }

    /// <summary>
    ///  Gets the CPU's name as <c>.cpu</c> gives it, for assembling a launched source.
    /// </summary>
    string Cpu { get; }

    /// <summary>
    ///  Gets the address space the processor runs in: the machine's memory as it sees it under the memory map now.
    /// </summary>
    IAddressSpace Memory { get; }

    /// <summary>
    ///  Gets where a program built for the processor loads, for a launch; null when none can be launched on it, as on
    ///  one of the Adam's 6801s, whose code is in ROM.
    /// </summary>
    IProgramLoader? Loader { get; }

    /// <summary>
    ///  Gets the block of memory the variables view lists beside the registers, such as the 6502's zero page.
    /// </summary>
    (string Name, ushort Start, int Length) MemoryScope { get; }

    /// <summary>
    ///  Gets the CPU's instruction set, for the disassembly view.
    /// </summary>
    InstructionSet InstructionSet { get; }

    /// <summary>
    ///  Gets whether the CPU has a separate I/O space, so a data breakpoint can watch its ports.
    /// </summary>
    bool HasPorts { get; }

    /// <summary>
    ///  Gets the CPU's registers and flags by name.
    /// </summary>
    DebugRegisters Registers { get; }

    /// <summary>
    ///  Gets the bus cycle the last <see cref="StepCycle"/> ran, for data breakpoints.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the memory cycles the last <see cref="StepCycle"/> ran, in order, on a processor whose step runs several,
    ///  such as a whole instruction's or an interrupt sequence's; empty where <see cref="LastCycle"/> is the step's
    ///  only one. Good until the next step.
    /// </summary>
    ReadOnlySpan<ProcessorCycle> StepCycles => [];

    /// <summary>
    ///  Gets the CPU's registers now.
    /// </summary>
    DebugFrame Frame { get; }

    /// <summary>
    ///  Gets or sets the program counter.
    /// </summary>
    uint ProgramCounter { get; set; }

    /// <summary>
    ///  Gets the stack pointer, as <see cref="Frame"/> has it, without reading the other registers.
    /// </summary>
    int StackPointer { get; }

    /// <summary>
    ///  Gets whether the CPU is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the CPU has left an instruction boundary for an interrupt's response rather than the
    ///  instruction there, which runs once the handler returns. Read on the first cycle after the boundary.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets whether a stack that <see cref="StackPointer"/> gives the address of is held to page 1 now, as a 65C816's
    ///  is in emulation mode. False for the 6502, whose stack pointer is an offset in page 1.
    /// </summary>
    bool IsStackInPageOne { get; }

    /// <summary>
    ///  Gets the bits of <see cref="DebugFrame.StackPointer"/> the stack wraps within: $FFFF for a 16-bit stack
    ///  pointer, $FF for the 6502's page-one stack.
    /// </summary>
    int StackMask { get; }

    /// <summary>
    ///  Gets the most steps (<see cref="StepCycle"/>) an instruction, or an interrupt's response, takes: 64 covers an
    ///  8-bit CPU's longest with its waits, but not a 6309's block transfer, and a 68000's are longer. One that a processor
    ///  beside the CPU runs within takes as long as that runs (<see cref="IBesideProcessor.RunsWithinInstruction"/>).
    /// </summary>
    int InstructionSteps { get; }

    /// <summary>
    ///  Gets whether an instruction has started and not finished, as opposed to an interrupt's response.
    /// </summary>
    bool InInstruction { get; }

    /// <summary>
    ///  Gets whether the CPU idles between instructions for as long as something outside it decides, such as a 6809
    ///  held by HALT or waiting in <c>SYNC</c>; it is then not at an instruction boundary until it goes on. A halted
    ///  Z80 is at one, the instruction after its <c>HALT</c>, between the refresh fetches it runs as it waits.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the CPU idles waiting for an interrupt or for power, as in <c>HALT</c>, <c>HLT</c>, <c>WAI</c>,
    ///  <c>SYNC</c> or <c>CWAI</c>, rather than held by a device. A step that enters the wait stops there, as the wait
    ///  may never end, and stepping and continuing check no breakpoint at the PC while the CPU waits, even a halted
    ///  Z80's at its boundary.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets whether a device holds the CPU part way through an instruction or at its opcode fetch, as a Z80's WAIT
    ///  line or the VIC-II's RDY does, for as long as the device decides. The instruction goes on once the device lets
    ///  go.
    /// </summary>
    bool IsHeld { get; }

    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    IDebugCallStack CallStack { get; }

    /// <summary>
    ///  Gets the registers a routine's <c>Uses:</c> section accounts for.
    /// </summary>
    IReadOnlyList<string> UsedRegisters { get; }

    /// <summary>
    ///  Gets the address a register's value points at, for the memory view the Variables view opens from it.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="value">Its value.</param>
    /// <returns>The address, or null when the register does not hold one.</returns>
    int? PointsTo(IsaRegister register, long value);

    /// <summary>
    ///  Runs one cycle and tracks the calls it makes and returns from.
    /// </summary>
    /// <returns>Whether the cycle fetched an opcode, which starts an instruction.</returns>
    /// <exception cref="InvalidOperationException">The CPU stopped.</exception>
    bool StepCycle();

    /// <summary>
    ///  Gets the call an instruction makes, for call cycle counts and contract checks.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The routine it calls and the instruction's length, or null when it is not a call.</returns>
    (uint Target, int Length)? CallAt(uint address);

    /// <summary>
    ///  Describes the trap an instruction would take, such as the 6502's BRK, for the BRK filter to stop at.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The stop's description, or null when it does not trap.</returns>
    string? Trap(uint address);

    /// <summary>
    ///  Gets the operating systems whose calls it can name, such as the Apple III's SOS.
    /// </summary>
    IReadOnlyList<SystemCallSet> SystemCallSets { get; }

    /// <summary>
    ///  Finds the operating system call an instruction makes with the registers as they are, such as an Apple III
    ///  program's BRK into SOS.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The call, or null when it makes none.</returns>
    SystemCall? SystemCall(uint address);

    /// <summary>
    ///  Describes the operating system call an instruction makes with its main parameters, for a log message's
    ///  <c>{sos}</c>, <c>{tool}</c>, <c>{gsos}</c>, <c>{trap}</c>, or a part of TOS, such as <c>{gemdos}</c>.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <returns>The description, or null when it makes none.</returns>
    string? DescribeSystemCall(uint address);

    /// <summary>
    ///  Names the operating system call a caller made, such as a CP/M program's <c>CALL $0005</c>, for the call stack to
    ///  show with the routine it reached.
    /// </summary>
    /// <param name="caller">The caller's registers at its call.</param>
    /// <returns>The call's name, or null when it was not one.</returns>
    string? SystemCallMade(in DebugFrame caller);

    /// <summary>
    ///  Writes the operating system call a word makes that the CPU has no instruction for, such as the Macintosh's
    ///  <c>_GetNextEvent</c>, for the disassembly.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>The call, or null when the word makes none.</returns>
    string? SystemCallWord(ushort word);

    /// <summary>
    ///  Names the call that an instruction makes of the machine's system as the code reads, whatever the registers are
    ///  now: for a listing, where the function's number is in an instruction before it.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <param name="peek">Reads a byte of the memory listed.</param>
    /// <returns>The name, or null when the instruction makes no call, or the code doesn't tell which.</returns>
    string? SystemCallAt(uint address, Func<uint, byte> peek);

    /// <summary>
    ///  Sets the beam positions scanline breakpoints stop at, replacing any before.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The break stops this processor's stepping, so it is set on the processor; the beam itself is the
    ///   machine's, which its display's <see cref="IDisplay.HasBeam"/> reports, so the SoftCard's Z80 stops on the
    ///   Apple's.
    ///  </para>
    /// </remarks>
    /// <param name="positions">Each a scanline times 65, plus the column.</param>
    void SetBeamBreaks(IReadOnlyCollection<int> positions);

    /// <summary>
    ///  Gets the beam position a scanline breakpoint stops at before the next cycle.
    /// </summary>
    /// <returns>The position, the scanline times 65 plus the column, or null.</returns>
    int? CycleBreak();

    /// <summary>
    ///  Gets what the processor reads at an address now: the video's own memory, or its kind. The machine's CPU
    ///  answers as the machine's <see cref="IDebugTarget.MemoryInspection"/> says; another answers from its own
    ///  memory, or, on a card such as the SoftCard, as its host's CPU does at the address the card translates to.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c>, <c>video</c> or <c>none</c>.</returns>
    string KindAt(uint address);

    /// <summary>
    ///  Writes memory for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    void Poke(uint address, byte value);

    /// <summary>
    ///  Gets whether <see cref="Poke"/> can write an address now: whether it reads RAM rather than ROM, I/O or
    ///  nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether a write would succeed.</returns>
    bool CanPoke(uint address);
}
