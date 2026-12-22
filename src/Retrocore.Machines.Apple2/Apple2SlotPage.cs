// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  What a card has in its slot's <c>$Cn00</c> page.
/// </summary>
internal enum Apple2SlotPage
{
    /// <summary>
    ///  Memory the processor reads and cannot write, such as the card's ROM.
    /// </summary>
    Memory,

    /// <summary>
    ///  Registers, which are written too.
    /// </summary>
    Registers,

    /// <summary>
    ///  Nothing to read.
    /// </summary>
    None
}
