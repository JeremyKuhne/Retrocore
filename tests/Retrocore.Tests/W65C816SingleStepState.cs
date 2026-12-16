// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A W65C816 state in a SingleStepTests case.
/// </summary>
/// <param name="ProgramCounter">The 16-bit program counter.</param>
/// <param name="StackPointer">The 16-bit stack pointer.</param>
/// <param name="Status">The processor status register.</param>
/// <param name="Accumulator">The 16-bit accumulator value.</param>
/// <param name="X">The 16-bit X index register.</param>
/// <param name="Y">The 16-bit Y index register.</param>
/// <param name="DataBank">The data bank register.</param>
/// <param name="DirectPage">The direct-page register.</param>
/// <param name="ProgramBank">The program bank register.</param>
/// <param name="Emulation">Whether the processor is in emulation mode.</param>
/// <param name="Memory">The initialized or observed RAM bytes.</param>
internal sealed record W65C816SingleStepState(
    ushort ProgramCounter,
    ushort StackPointer,
    byte Status,
    ushort Accumulator,
    ushort X,
    ushort Y,
    byte DataBank,
    ushort DirectPage,
    byte ProgramBank,
    bool Emulation,
    List<(uint Address, byte Value)> Memory);
