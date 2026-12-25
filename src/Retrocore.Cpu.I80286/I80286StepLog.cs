// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What each step of the instruction in progress gave: a read's data, and nothing for a write, a pause or a jump.
/// </summary>
[InlineArray(Length)]
internal struct I80286StepLog
{
    /// <summary>
    ///  More steps than the longest instruction takes: a task switch, or <c>ENTER</c> with 31 levels.
    /// </summary>
    public const int Length = 192;

    private ushort _first;
}
