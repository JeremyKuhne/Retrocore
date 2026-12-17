// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The values of a microinstruction's F2 field (<i>Alto Hardware Manual</i>, May 1979, sections 2.1, 3.4 and
///  appendix A). Values 0-7 mean the same in every task; 10B-17B are the task's own.
/// </summary>
public static class AltoFunction2
{
    /// <summary>
    ///  No function.
    /// </summary>
    public const int None = 0;

    /// <summary>
    ///  <c>BUS=0</c>: OR 1 into the next NEXT if the bus is 0.
    /// </summary>
    public const int BusIsZero = 1;

    /// <summary>
    ///  <c>SH&lt;0</c>: OR 1 into the next NEXT if the shifter's output is negative.
    /// </summary>
    public const int ShifterIsNegative = 2;

    /// <summary>
    ///  <c>SH=0</c>: OR 1 into the next NEXT if the shifter's output is 0.
    /// </summary>
    public const int ShifterIsZero = 3;

    /// <summary>
    ///  <c>BUS</c>: OR bus bits 6-15 into the next NEXT.
    /// </summary>
    public const int Bus = 4;

    /// <summary>
    ///  <c>ALUCY</c>: OR in the ALU's carry from the last instruction that loaded L.
    /// </summary>
    public const int AluCarry = 5;

    /// <summary>
    ///  <c>MD&lt;-</c>: store the bus into memory; with <c>MAR&lt;-</c>, make the reference extended instead.
    /// </summary>
    public const int StoreMemoryData = 6;

    /// <summary>
    ///  <c>&lt;-CONSTANT</c>: as F1 = 7.
    /// </summary>
    public const int Constant = 7;

    /// <summary>
    ///  <c>BUSODD</c> (10B, the emulator): OR bus bit 15 into the next NEXT.
    /// </summary>
    public const int BusOdd = 8;

    /// <summary>
    ///  <c>MAGIC</c> (11B, the emulator): left and right shifts take T's high or low bit, for double-length shifts.
    /// </summary>
    public const int Magic = 9;

    /// <summary>
    ///  <c>DNS&lt;-</c> (12B, the emulator): do the Nova's shift, carry and skip, storing in the destination AC.
    /// </summary>
    public const int DoNovaShift = 10;

    /// <summary>
    ///  <c>ACDEST</c> (13B, the emulator): RSELECT's low bits address the instruction's destination accumulator.
    /// </summary>
    public const int AcDestination = 11;

    /// <summary>
    ///  <c>IR&lt;-</c> (14B, the emulator): load IR from the bus, clear SKIP, and dispatch on bus bits 0 and 5-7.
    /// </summary>
    public const int LoadIr = 12;

    /// <summary>
    ///  <c>IDISP</c> (15B, the emulator): a 16-way dispatch on IR.
    /// </summary>
    public const int IrDispatch = 13;

    /// <summary>
    ///  <c>ACSOURCE</c> (16B, the emulator): RSELECT's low bits address the source accumulator, with a dispatch on IR.
    /// </summary>
    public const int AcSource = 14;
}
