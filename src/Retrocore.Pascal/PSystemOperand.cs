// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  How one of the parameters after a IV.0 p-code is written.
/// </summary>
public enum PSystemOperand
{
    /// <summary>
    ///  An unsigned byte, <c>UB</c>, or one whose high bit is always clear, <c>DB</c>.
    /// </summary>
    Byte,

    /// <summary>
    ///  A big number, <c>B</c>: a byte below 128, or two bytes, the high one first with its high bit set.
    /// </summary>
    Big,

    /// <summary>
    ///  A word, <c>W</c>, its least significant byte first whatever the processor's order.
    /// </summary>
    Word,

    /// <summary>
    ///  A jump by a signed byte, <c>SB</c>, from the next p-code.
    /// </summary>
    ShortJump,

    /// <summary>
    ///  A jump by a word from the next p-code.
    /// </summary>
    LongJump,

    /// <summary>
    ///  An unsigned byte and that many bytes, which the p-machine skips.
    /// </summary>
    Skipped
}
