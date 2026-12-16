// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines;

/// <summary>
///  What the debugger and front ends need from any emulated machine.
/// </summary>
/// <remarks>
///  <para>
///   Machines keep their concrete, specialized API for speed; this interface is the boundary the debugger
///   and the machine-neutral tools cross.
///  </para>
/// </remarks>
public interface IMachine
{
    /// <summary>
    ///  Gets the machine's identifier, as a launch configuration's <c>machine</c> names it, such as <c>apple2</c>.
    /// </summary>
    string Id { get; }

    /// <summary>
    ///  Gets the CPU.
    /// </summary>
    ICpuDebugView Cpu { get; }

    /// <summary>
    ///  Gets the video output, or null for a machine without one.
    /// </summary>
    IVideoSource? Video { get; }

    /// <summary>
    ///  Gets the names of the memory areas <see cref="MemoryArea"/> reports, indexed by area: the names of the
    ///  machine's own memory-area enumeration, in order.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Area 0 is whatever the enumeration's first value is, which is not always nothing: the Atari's is RAM, and the
    ///   Kaypro's and the TRS-80 Model I's, II's and III's are ROM. <see cref="AreaKind"/> says what each is.
    ///  </para>
    /// </remarks>
    IReadOnlyList<string> MemoryAreas { get; }

    /// <summary>
    ///  Gets the devices installed in the machine, such as its floppy and tape drives, in the order the machine's
    ///  documentation lists them.
    /// </summary>
    IReadOnlyList<Devices.IDevice> Devices { get; }

    /// <summary>
    ///  Gets the CPU's bus activity in the last cycle, built on request.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Advances the machine by one step; <see cref="LastCycle"/> then describes the CPU's part of it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A step is one CPU cycle on most machines; the Atari's includes the DMA cycles before its CPU cycle, a Z80
    ///   machine's is one T-state, and an 8080 or 8085 machine's one state. docs/MachineTiming.md lists what each
    ///   machine's step advances.
    ///  </para>
    /// </remarks>
    void StepCycle();

    /// <summary>
    ///  Runs a number of the machine's cycles: on most machines its steps, as that many calls to
    ///  <see cref="StepCycle"/> run, and on the Atari its machine cycles, DMA's included, of which one step can take
    ///  several.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    /// <remarks>
    ///  <para>
    ///   To run for a span of emulated time, use
    ///   <see cref="MachineClockExtensions.RunFor{TMachine}(TMachine, TimeSpan)"/>.
    ///  </para>
    /// </remarks>
    void Run(ulong cycles);

    /// <summary>
    ///  Runs until the current or next instruction, or interrupt's or reset's sequence, reaches a boundary, within
    ///  a budget.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>
    ///  Why it returned, a <see cref="StepStop"/>, and the cycles run. A 6502 machine runs on through an
    ///  interrupt's or reset's sequence to the instruction after it, so it reports only instructions; a Z80, 8080,
    ///  6800 or 6809 machine stops at the first boundary and names what reached it. docs/MachineTiming.md gives each
    ///  machine's rules.
    /// </returns>
    ProcessorExecutionResult StepInstruction(int maximumCycles);

    /// <summary>
    ///  Reads what the CPU would see at an address, without side effects.
    /// </summary>
    /// <param name="address">
    ///  The CPU address. A machine whose address bus is narrower uses only the bits its CPU drives, so a 16-bit
    ///  machine reads <c>$10000</c> as <c>$0000</c>.
    /// </param>
    /// <returns>The value.</returns>
    byte Peek(uint address);

    /// <summary>
    ///  Gets which memory area currently backs a CPU address, such as main RAM or a bank of ROM.
    /// </summary>
    /// <param name="address">
    ///  The CPU address, of which the machine uses the bits its CPU drives, as <see cref="Peek"/> does.
    /// </param>
    /// <returns>An index into <see cref="MemoryAreas"/>.</returns>
    int MemoryArea(uint address);

    /// <summary>
    ///  Gets what kind of memory an area of <see cref="MemoryAreas"/> is: RAM, ROM, devices or nothing.
    /// </summary>
    /// <param name="area">An index into <see cref="MemoryAreas"/>.</param>
    /// <returns>The kind.</returns>
    MemoryKind AreaKind(int area);

    /// <summary>
    ///  Presses a key, in the machine's own character code.
    /// </summary>
    /// <param name="code">The code.</param>
    void QueueKey(byte code);
}
