// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  What the Alto's processor connects to: main memory, the devices' wakeups, and the hardware half of each task.
/// </summary>
/// <remarks>
///  <para>
///   A device is the hardware half of its task: it raises and drops its wakeup and answers the task-specific
///   functions its task's microcode uses (<i>Alto Hardware Manual</i>, May 1979, sections 2.1 and 2.4). The engine
///   calls <see cref="ReadTaskBus"/>, <see cref="TaskNextModifier"/> and <see cref="ExecuteTaskFunctions"/> only for an
///   instruction with functions it hands over, in that order within the instruction. The first two come before the
///   instruction's registers load; <see cref="ExecuteTaskFunctions"/> comes after, with the bus the instruction
///   computed.
///  </para>
/// </remarks>
public interface IAltoEngineHost
{
    /// <summary>
    ///  Gets the tasks requesting wakeup, bit N for task N. The emulator's (bit 0) is always on, whatever this says.
    /// </summary>
    ushort WakeupRequests { get; }

    /// <summary>
    ///  Gets the mouse's four bits, which <c>&lt;-MOUSE</c> puts on bus bits 12-15 (section 5.2). The engine reads this
    ///  once for each instruction that puts <c>&lt;-MOUSE</c> on the bus (not one taking a constant), and reading it is
    ///  the hardware's read: it can change the mouse's state.
    /// </summary>
    int MouseBits { get; }

    /// <summary>
    ///  Reads a word of memory or of the I/O page (177000B-177777B).
    /// </summary>
    /// <param name="task">The task that started the reference, whose bank registers choose the bank.</param>
    /// <param name="address">The 16-bit address.</param>
    /// <param name="extended">Whether the reference is <c>XMAR&lt;-</c>, to the task's alternate bank.</param>
    /// <returns>The word.</returns>
    ushort ReadMemory(int task, ushort address, bool extended);

    /// <summary>
    ///  Writes a word of memory or of the I/O page.
    /// </summary>
    /// <param name="task">The task that started the reference.</param>
    /// <param name="address">The 16-bit address.</param>
    /// <param name="extended">Whether the reference is <c>XMAR&lt;-</c>.</param>
    /// <param name="value">The word.</param>
    void WriteMemory(int task, ushort address, bool extended, ushort value);

    /// <summary>
    ///  Gets the task-specific sources an instruction gates onto the bus, the AND of them, or all ones for none.
    /// </summary>
    /// <param name="functions">The instruction's task-specific functions.</param>
    /// <returns>The sources' value.</returns>
    ushort ReadTaskBus(in AltoTaskFunctions functions);

    /// <summary>
    ///  Gets the bits an instruction's task-specific functions OR into the next instruction's NEXT.
    /// </summary>
    /// <param name="functions">The instruction's task-specific functions.</param>
    /// <param name="bus">The bus.</param>
    /// <returns>The bits, 0-1777B.</returns>
    int TaskNextModifier(in AltoTaskFunctions functions, ushort bus);

    /// <summary>
    ///  Carries out an instruction's task-specific functions at its end: loads from the bus, <c>BLOCK</c>, the
    ///  emulator's <c>STARTF</c>.
    /// </summary>
    /// <param name="functions">The instruction's task-specific functions.</param>
    /// <param name="bus">The bus.</param>
    void ExecuteTaskFunctions(in AltoTaskFunctions functions, ushort bus);
}
