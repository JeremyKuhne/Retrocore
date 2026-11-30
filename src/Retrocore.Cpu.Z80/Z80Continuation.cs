// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Z80;

/// <summary>
///  What a common instruction does when its current machine cycle ends: its operation and step in one value, so
///  that the end of a machine cycle dispatches once.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="None"/> continues through the operation's own dispatch on <see cref="Z80Operation"/> and its step.
///   An instruction sets another value when it schedules a machine cycle whose end a value below handles, and
///   finishing, or a reset, clears it.
///  </para>
/// </remarks>
internal enum Z80Continuation : byte
{
    /// <summary>
    ///  Continue through the operation's dispatch.
    /// </summary>
    None,

    /// <summary>
    ///  The instruction's last machine cycle ended: finish it.
    /// </summary>
    Finish,

    /// <summary>
    ///  <c>LD r,n</c>: the operand was read; load it.
    /// </summary>
    LoadImmediate,

    /// <summary>
    ///  <c>ADD A,n</c> and the other immediates: the operand was read; apply it.
    /// </summary>
    ArithmeticImmediate,

    /// <summary>
    ///  <c>LD r,[HL]</c> or <c>LD r,[IX+d]</c>: the operand was read; load it.
    /// </summary>
    LoadMemory,

    /// <summary>
    ///  <c>ADD A,[HL]</c> and the others on memory: the operand was read; apply it.
    /// </summary>
    ArithmeticMemory,

    /// <summary>
    ///  <c>LD rr,nn</c>: the low byte was read; read the high byte.
    /// </summary>
    LoadPairLow,

    /// <summary>
    ///  <c>LD rr,nn</c>: the high byte was read; load the pair.
    /// </summary>
    LoadPairHigh
}
