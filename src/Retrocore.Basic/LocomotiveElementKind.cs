// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  What a part of a stored line of Locomotive BASIC is.
/// </summary>
internal enum LocomotiveElementKind
{
    /// <summary>
    ///  A reserved word or an operator: one byte, or two for a function.
    /// </summary>
    Word,

    /// <summary>
    ///  The byte between two statements, which is also before <c>ELSE</c> and <c>'</c>.
    /// </summary>
    Separator,

    /// <summary>
    ///  A variable: its type, two bytes for where it is, and its name.
    /// </summary>
    Variable,

    /// <summary>
    ///  A number.
    /// </summary>
    Number,

    /// <summary>
    ///  A line's number, as after <c>GOTO</c>.
    /// </summary>
    LineNumber,

    /// <summary>
    ///  A command of another ROM, with its bar.
    /// </summary>
    Command,

    /// <summary>
    ///  A string with its quotes; the last can be missing where the line ends.
    /// </summary>
    String,

    /// <summary>
    ///  Any other character.
    /// </summary>
    Character,

    /// <summary>
    ///  A character of the text after <c>DATA</c>, or after <c>DEFINT</c> and the others, which isn't searched for words.
    /// </summary>
    Data,

    /// <summary>
    ///  What is after <c>REM</c> or <c>'</c>, to the line's end.
    /// </summary>
    Remark
}
