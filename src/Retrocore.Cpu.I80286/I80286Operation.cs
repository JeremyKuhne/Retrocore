// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What the execution unit is doing.
/// </summary>
internal enum I80286Operation : byte
{
    /// <summary>
    ///  Nothing: the last instruction has ended and the next one has not started.
    /// </summary>
    None,

    /// <summary>
    ///  Running an instruction.
    /// </summary>
    Instruction,

    /// <summary>
    ///  Entering the handler of an exception or a hardware interrupt.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Halted, until an interrupt.
    /// </summary>
    Halted,

    /// <summary>
    ///  Shut down, until NMI or RESET.
    /// </summary>
    ShutDown
}
