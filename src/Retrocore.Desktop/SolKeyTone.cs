// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The three physical key cap colors on the Sol keyboard (<em>Sol Terminal Computer User's Manual</em>, 1978, §5.3 &amp;
///  Fig. 5-1, pp. 5-3..5-4).
/// </summary>
internal enum SolKeyTone
{
    /// <summary>
    ///  Standard grey character and shift key caps.
    /// </summary>
    Grey,

    /// <summary>
    ///  Black function, cursor, control, and operator key caps.
    /// </summary>
    Black,

    /// <summary>
    ///  White system/mode key caps (<c>BREAK</c>, <c>LOAD</c>, <c>UPPER CASE</c>, <c>MODE SELECT</c>, <c>LOCAL</c>).
    /// </summary>
    White
}
