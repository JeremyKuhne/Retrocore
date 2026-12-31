// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a character of a BASIC program's listing is part of, which says its colour.
/// </summary>
internal enum SourceColour : byte
{
    /// <summary>
    ///  A name, an operator or a space.
    /// </summary>
    Plain,

    /// <summary>
    ///  The line's number.
    /// </summary>
    LineNumber,

    /// <summary>
    ///  One of the BASIC's words.
    /// </summary>
    Keyword,

    /// <summary>
    ///  A string, with its quotation marks.
    /// </summary>
    String,

    /// <summary>
    ///  A number.
    /// </summary>
    Number,

    /// <summary>
    ///  A remark, with its word.
    /// </summary>
    Remark
}
