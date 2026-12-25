// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The decoded instructions that wait for the execution unit, oldest first.
/// </summary>
[InlineArray(Length)]
internal struct I80286InstructionQueue
{
    /// <summary>
    ///  How many the chip holds.
    /// </summary>
    public const int Length = 3;

    private I80286Instruction _first;
}
