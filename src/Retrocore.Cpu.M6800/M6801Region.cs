// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  What answers an MC6801 address in its operating mode.
/// </summary>
internal enum M6801Region
{
    /// <summary>
    ///  Nothing: the mode leaves the address unusable. Reads return $FF and writes are lost.
    /// </summary>
    Unusable,

    /// <summary>
    ///  The internal registers, $00-$1F.
    /// </summary>
    Register,

    /// <summary>
    ///  The internal RAM, $80-$FF ($XX80-$XXFF in the MC6801's mode 4).
    /// </summary>
    Ram,

    /// <summary>
    ///  The internal ROM: $F800-$FFFF, or $F000-$FFFF on an HD6301V1.
    /// </summary>
    Rom,

    /// <summary>
    ///  The external bus.
    /// </summary>
    External
}
