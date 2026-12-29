// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The cursor display mode selected by DIP switches <c>S1-5</c> (BLINK) and <c>S1-6</c> (SOLID)
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §7.5.5 p. VII-13 and §8.5.4 p. VIII-32;
///  schematic <c>102002</c>).
/// </summary>
public enum SolCursorMode
{
    /// <summary>
    ///  Solid reverse-video cursor (<c>S1-6</c> closed).
    /// </summary>
    Solid,

    /// <summary>
    ///  Blinking reverse-video cursor (<c>S1-5</c> closed).
    /// </summary>
    Blinking,

    /// <summary>
    ///  No cursor displayed (both <c>S1-5</c> and <c>S1-6</c> open).
    /// </summary>
    None,
}
