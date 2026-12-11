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
    ///  A branch's 8-bit displacement in the opcode word; zero takes a 16-bit displacement word instead.
    /// </summary>
    Branch,

    /// <summary>
    ///  A 16-bit displacement word, as <c>DBcc</c>'s.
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
