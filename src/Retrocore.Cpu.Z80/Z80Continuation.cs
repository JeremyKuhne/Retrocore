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
///   An instruction sets another value when it schedules a machine cycle whose end one of the values below
///   handles; finishing, or a reset, clears it.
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
    LoadPairHigh,

    /// <summary>
    ///  <c>JR e</c> and <c>JR cc,e</c>: the offset was read; branch or finish.
    /// </summary>
    JumpRelativeOffset,

    /// <summary>
    ///  <c>DJNZ e</c>: the internal T-state ended; read the offset.
    /// </summary>
    DecrementJumpInternal,

    /// <summary>
    ///  <c>DJNZ e</c>: the offset was read; decrement B and branch or finish.
    /// </summary>
    DecrementJumpOffset,

    /// <summary>
    ///  <c>JP nn</c> and <c>JP cc,nn</c>: the low byte was read; read the high byte.
    /// </summary>
    JumpLow,

    /// <summary>
    ///  <c>JP nn</c> and <c>JP cc,nn</c>: the high byte was read; jump or not.
    /// </summary>
    JumpHigh,

    /// <summary>
    ///  <c>CALL nn</c> and <c>CALL cc,nn</c>: the low byte was read; read the high byte.
    /// </summary>
    CallLow,

    /// <summary>
    ///  <c>CALL nn</c> and <c>CALL cc,nn</c>: the high byte was read; call or finish.
    /// </summary>
    CallHigh,

    /// <summary>
    ///  <c>CALL</c>: the internal T-state ended; push PC's high byte.
    /// </summary>
    CallInternal,

    /// <summary>
    ///  <c>CALL</c>: PC's high byte was pushed; push its low byte.
    /// </summary>
    CallPushedHigh,

    /// <summary>
    ///  <c>CALL</c>: PC's low byte was pushed; jump.
    /// </summary>
    CallPushedLow,

    /// <summary>
    ///  <c>RET cc</c>: the internal T-state ended; pop or finish.
    /// </summary>
    ReturnCondition,

    /// <summary>
    ///  The R800's <c>RETI</c> and <c>RETN</c>: the internal clock ended; pop.
    /// </summary>
    ReturnPop,

    /// <summary>
    ///  <c>RET</c> and <c>RET cc</c>: the low byte was popped; pop the high byte.
    /// </summary>
    ReturnLow,

    /// <summary>
    ///  <c>RET</c> and <c>RET cc</c>: the high byte was popped; return.
    /// </summary>
    ReturnHigh,

    /// <summary>
    ///  <c>PUSH rr</c>: the internal T-state ended; push the high byte.
    /// </summary>
    PushInternal,

    /// <summary>
    ///  <c>PUSH rr</c>: the high byte was pushed; push the low byte.
    /// </summary>
    PushedHigh,

    /// <summary>
    ///  <c>POP rr</c>: the low byte was popped; pop the high byte.
    /// </summary>
    PopLow,

    /// <summary>
    ///  <c>POP rr</c>: the high byte was popped; load the pair.
    /// </summary>
    PopHigh
}
