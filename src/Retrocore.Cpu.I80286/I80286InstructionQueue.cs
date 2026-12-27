// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The ring of decoded instructions, with one more slot for the instruction being decoded.
/// </summary>
[InlineArray(Slots)]
internal struct I80286InstructionQueue
{
    private const int Slots = 4;

    /// <summary>
    ///  How many the chip holds.
    /// </summary>
    public const int Capacity = 3;

    /// <summary>
    ///  Wraps a slot index to the length of the ring.
    /// </summary>
    public const int Mask = Slots - 1;

    private I80286Instruction _first;
}
