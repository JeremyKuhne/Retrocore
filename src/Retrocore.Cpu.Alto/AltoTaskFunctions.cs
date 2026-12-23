// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The functions of one microinstruction that the engine hands to its host: those of the task's device.
/// </summary>
/// <param name="Task">The task the instruction belongs to.</param>
/// <param name="BusSource">
///  BS 3 or 4 when the instruction's task is not RAM-related and BS is decoded; BS 2, nothing, when <c>MD&lt;-</c> stores
///  what is on the bus, which is how the Trident controller's input reaches it; else 0.
/// </param>
/// <param name="Function1">
///  F1 when it is <c>BLOCK</c> (3) or a task-specific value (10B-17B) the engine does not implement, else 0.
/// </param>
/// <param name="Function2">
///  F2 when it is a task-specific value (10B-17B) outside the emulator, or <c>MD&lt;-</c> (6) with BS 2, else 0.
/// </param>
public readonly record struct AltoTaskFunctions(int Task, int BusSource, int Function1, int Function2)
{
    /// <summary>
    ///  Gets whether there is anything for the host to do.
    /// </summary>
    public bool Any => (BusSource | Function1 | Function2) != 0;
}
