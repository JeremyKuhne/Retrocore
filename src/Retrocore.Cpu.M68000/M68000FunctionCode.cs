// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The 68000's function code, FC2-FC0: which address space a bus cycle is in.
/// </summary>
/// <remarks>
///  <para>
///   Codes 0, 3 and 4 are reserved; the 68000 never drives them. A machine can decode the function code to keep
///   user programs out of supervisor memory, as the Lisa's MMU does with its separate supervisor context.
///  </para>
/// </remarks>
public enum M68000FunctionCode : byte
{
    /// <summary>
    ///  User data: an operand access in user mode.
    /// </summary>
    UserData = 1,

    /// <summary>
    ///  User program: an instruction fetch, or a PC-relative operand, in user mode.
    /// </summary>
    UserProgram = 2,

    /// <summary>
    ///  Supervisor data: an operand access in supervisor mode, exception stacking, and every exception vector fetch
    ///  but reset's.
    /// </summary>
    SupervisorData = 5,

    /// <summary>
    ///  Supervisor program: an instruction fetch or a PC-relative operand in supervisor mode, and the reset vector's
    ///  initial stack pointer and program counter.
    /// </summary>
    SupervisorProgram = 6,

    /// <summary>
    ///  CPU space: on the 68000 only the interrupt acknowledge, a read with the level on A1-A3.
    /// </summary>
    CpuSpace = 7
}
