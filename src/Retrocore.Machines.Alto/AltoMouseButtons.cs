// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The mouse's buttons, as their bits in UTILIN (177030B, the <i>Alto Hardware Manual</i>, May 1979, section 5.2).
/// </summary>
[Flags]
public enum AltoMouseButtons
{
    /// <summary>
    ///  No button.
    /// </summary>
    None = 0,

    /// <summary>
    ///  The middle button, yellow: UTILIN[15].
    /// </summary>
    Yellow = 0x1,

    /// <summary>
    ///  The bottom or right button, blue: UTILIN[14].
    /// </summary>
    Blue = 0x2,

    /// <summary>
    ///  The top or left button, red: UTILIN[13].
    /// </summary>
    Red = 0x4,
}
