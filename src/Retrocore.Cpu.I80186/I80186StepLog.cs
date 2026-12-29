// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  What each step of the instruction in progress gave: a read's data, and nothing for a write or a pause.
/// </summary>
[InlineArray(Length)]
internal struct I80186StepLog
{
    /// <summary>
    ///  More steps than anything takes between two commits. The longest is a maskable interrupt with its acknowledge
    ///  cycles, with 14.
    /// </summary>
    public const int Length = 24;

    private ushort _first;
}
