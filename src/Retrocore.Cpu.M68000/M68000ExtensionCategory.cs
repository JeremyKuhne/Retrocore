// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  What a 68000 ext field holds, by its class.
/// </summary>
internal enum M68000ExtensionCategory : byte
{
    /// <summary>
    ///  An effective address, its mode and register in the opcode word, with the extension words they select.
    /// </summary>
    Address,

    /// <summary>
    ///  An immediate: a word for a byte or word operation, two for a long one.
    /// </summary>
    Immediate,

    /// <summary>
    ///  A short branch's 8-bit displacement in the opcode word, which is never zero: zero is the word branch's opcode,
    ///  whose displacement is a <see cref="BranchWord"/>.
    /// </summary>
    Branch,

    /// <summary>
    ///  A 16-bit displacement word, as <c>DBcc</c>'s and a word branch's, as <c>BRA.W</c>.
    /// </summary>
    BranchWord,

    /// <summary>
    ///  A signed 16-bit displacement word, as <c>LINK</c>'s and <c>MOVEP</c>'s.
    /// </summary>
    Displacement,

    /// <summary>
    ///  <c>MOVEM</c>'s register list word, D0 in bit 0 to A7 in bit 15.
    /// </summary>
    List,

    /// <summary>
    ///  <c>MOVEM</c>'s register list word to a predecrement address, A7 in bit 0 to D0 in bit 15.
    /// </summary>
    ReversedList
}
