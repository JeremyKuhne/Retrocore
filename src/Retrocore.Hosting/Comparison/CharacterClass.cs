// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  What a character is, to find where a difference is best to start or end.
/// </summary>
/// <remarks>
///  <para>
///   After <c>CharBoundaryCategory</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES).
///  </para>
/// </remarks>
internal enum CharacterClass : byte
{
    /// <summary>
    ///  A small letter.
    /// </summary>
    Lower,

    /// <summary>
    ///  A capital.
    /// </summary>
    Upper,

    /// <summary>
    ///  A digit.
    /// </summary>
    Digit,

    /// <summary>
    ///  No character, before the first or after the last.
    /// </summary>
    End,

    /// <summary>
    ///  Any other character.
    /// </summary>
    Other,

    /// <summary>
    ///  A comma or a semicolon.
    /// </summary>
    Separator,

    /// <summary>
    ///  A space or a tab.
    /// </summary>
    Space,

    /// <summary>
    ///  A carriage return.
    /// </summary>
    CarriageReturn,

    /// <summary>
    ///  A line's end.
    /// </summary>
    LineFeed
}
