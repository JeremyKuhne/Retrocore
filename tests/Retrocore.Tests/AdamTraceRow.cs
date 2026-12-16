// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One instruction of an Adam 6801's trace: the E cycles before it and its registers.
/// </summary>
/// <param name="Cycles">E cycles from the first instruction.</param>
/// <param name="A">Accumulator A.</param>
/// <param name="B">Accumulator B.</param>
/// <param name="X">The index register.</param>
/// <param name="S">The stack pointer.</param>
/// <param name="CC">The condition codes, bits 6 and 7 set.</param>
/// <param name="PC">The instruction's address.</param>
internal readonly record struct AdamTraceRow(ulong Cycles, byte A, byte B, ushort X, ushort S, byte CC, ushort PC);
