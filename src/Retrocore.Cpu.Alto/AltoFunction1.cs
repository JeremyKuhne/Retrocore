// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The values of a microinstruction's F1 field (<i>Alto Hardware Manual</i>, May 1979, section 2.1, 3.4, 8 and
///  appendix A). Values 0-7 mean the same in every task (BLOCK aside); 10B-17B are the task's own.
/// </summary>
public static class AltoFunction1
{
    /// <summary>
    ///  No function.
    /// </summary>
    public const int None = 0;

    /// <summary>
    ///  <c>MAR&lt;-</c>: load MAR from the ALU's output and start a memory reference; with F2 = <c>MD&lt;-</c> it is
    ///  <c>XMAR&lt;-</c>, a reference to the task's alternate bank.
    /// </summary>
    public const int LoadMar = 1;

    /// <summary>
    ///  <c>TASK</c>: switch to the highest-priority task requesting wakeup, after one more instruction.
    /// </summary>
    public const int Task = 2;

    /// <summary>
    ///  <c>BLOCK</c>: by convention, tells the running task's device to drop its wakeup. The processor does nothing.
    /// </summary>
    public const int Block = 3;

    /// <summary>
    ///  <c>&lt;-L LSH 1</c>: the shifter shifts L left one place.
    /// </summary>
    public const int LeftShift1 = 4;

    /// <summary>
    ///  <c>&lt;-L RSH 1</c>: the shifter shifts L right one place.
    /// </summary>
    public const int RightShift1 = 5;

    /// <summary>
    ///  <c>&lt;-L LCY 8</c>: the shifter rotates L left 8 places.
    /// </summary>
    public const int LeftCycle8 = 6;

    /// <summary>
    ///  <c>&lt;-CONSTANT</c>: the constant ROM's word at RSELECT and BS onto the bus; BS is not decoded.
    /// </summary>
    public const int Constant = 7;

    /// <summary>
    ///  <c>SWMODE</c> (10B, RAM-related tasks): switch the task's microcode bank after the next instruction. Only the
    ///  emulator switches; the bank switch PROM keeps any other task in its bank (section 8.4).
    /// </summary>
    public const int SwitchMode = 8;

    /// <summary>
    ///  <c>WRTRAM</c> (11B, RAM-related tasks): write M and the next instruction's ALU output to the control RAM.
    /// </summary>
    public const int WriteRam = 9;

    /// <summary>
    ///  <c>RDRAM</c> (12B, RAM-related tasks): AND half a control RAM or ROM word onto the next instruction's bus.
    /// </summary>
    public const int ReadRam = 10;

    /// <summary>
    ///  <c>RMR&lt;-</c> (13B): load the reset mode register from the bus. In a RAM-related task other than the emulator
    ///  with the 3K RAM, <c>SRB&lt;-</c> instead.
    /// </summary>
    public const int LoadResetMode = 11;

    /// <summary>
    ///  <c>ESRB&lt;-</c> (15B, the emulator): load the emulator's S register bank from bus bits 12-14 (3K RAM).
    /// </summary>
    public const int LoadEmulatorSBank = 13;

    /// <summary>
    ///  <c>RSNF</c> (16B, the emulator): the Ethernet puts the host address on bus bits 8-15.
    /// </summary>
    public const int ReadHostNumber = 14;

    /// <summary>
    ///  <c>STARTF</c> (17B, the emulator): a command to the I/O devices from the bus; bit 0 boots the machine.
    /// </summary>
    public const int StartFunction = 15;
}
