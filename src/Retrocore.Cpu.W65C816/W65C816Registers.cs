// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  The W65C816's programmer-visible state, including both accumulator bytes even when M is set.
/// </summary>
/// <param name="Accumulator">The complete 16-bit accumulator (C).</param>
/// <param name="X">The X index register.</param>
/// <param name="Y">The Y index register.</param>
/// <param name="StackPointer">The stack offset in bank zero.</param>
/// <param name="DirectPage">The direct-page base in bank zero.</param>
/// <param name="DataBank">The default bank for data addresses.</param>
/// <param name="ProgramBank">The bank for instruction fetches.</param>
/// <param name="ProgramCounter">The program counter within that bank.</param>
/// <param name="Status">The processor status register.</param>
/// <param name="Emulation">Whether the processor is in emulation mode.</param>
internal readonly record struct W65C816Registers(
    ushort Accumulator,
    ushort X,
    ushort Y,
    ushort StackPointer,
    ushort DirectPage,
    byte DataBank,
    byte ProgramBank,
    ushort ProgramCounter,
    byte Status,
    bool Emulation);
