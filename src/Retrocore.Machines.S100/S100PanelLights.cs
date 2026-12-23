// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.S100;

/// <summary>
///  What a front panel's lights show at one moment.
/// </summary>
/// <param name="Address">The 16 address lights.</param>
/// <param name="Data">The 8 data lights.</param>
/// <param name="Status">
///  The status lights, as the 8080's status byte: bit 0 INTA, 1 WO, 2 STACK, 3 HLTA, 4 OUT, 5 M1, 6 INP, 7 MEMR.
///  Between machine cycles it is the last one's.
/// </param>
/// <param name="InterruptsEnabled">INTE: the CPU takes interrupts.</param>
/// <param name="Run">The panel lets the CPU run.</param>
/// <param name="Wait">The CPU is in a wait state: for READY, as it is while stopped, or halted.</param>
/// <param name="Hold">HLDA: the CPU has given the bus to a card that asked for it.</param>
public readonly record struct S100PanelLights(
    ushort Address,
    byte Data,
    byte Status,
    bool InterruptsEnabled,
    bool Run,
    bool Wait,
    bool Hold);
