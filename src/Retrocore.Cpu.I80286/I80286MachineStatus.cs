// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The machine status word's bits (80286 Programmer's Reference Manual, table 10-1). <c>SMSW</c> gives the unused bits
///  as ones.
/// </summary>
[Flags]
public enum I80286MachineStatus : ushort
{
    /// <summary>
    ///  Real mode.
    /// </summary>
    None = 0,

    /// <summary>
    ///  PE, protected mode. Only RESET clears it.
    /// </summary>
    ProtectionEnable = 1,

    /// <summary>
    ///  MP, a coprocessor is there: <c>WAIT</c> takes interrupt 7 while <see cref="TaskSwitched"/> is set.
    /// </summary>
    MonitorCoprocessor = 2,

    /// <summary>
    ///  EM, no coprocessor is there: <c>ESC</c> takes interrupt 7.
    /// </summary>
    Emulate = 4,

    /// <summary>
    ///  TS, a task switch has happened: <c>ESC</c> takes interrupt 7.
    /// </summary>
    TaskSwitched = 8
}
