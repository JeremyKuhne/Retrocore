// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  What an <see cref="AtariTurboSignal"/>'s data is.
/// </summary>
public enum AtariTurboKind
{
    /// <summary>
    ///  Runs of equal pulses, as before a block's bytes (<c>pwmc</c>): three bytes each, a pulse's length and a 16-bit
    ///  count.
    /// </summary>
    Signals,

    /// <summary>
    ///  Bytes, a pulse to a bit (<c>pwmd</c>).
    /// </summary>
    Bytes,

    /// <summary>
    ///  The 16-bit lengths of alternating rising and falling states (<c>pwml</c>).
    /// </summary>
    States
}
