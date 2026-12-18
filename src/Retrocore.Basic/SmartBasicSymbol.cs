// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  An entry in SmartBASIC's symbol table: a variable, an array, a user function or one of the built-in functions.
/// </summary>
/// <remarks>
///  <para>
///   A variable keeps only the first two characters of its name, in lower case, in its entry; the rest are in each
///   line that names it, and a user function's entry is flagged <see cref="Callable"/> and <see cref="UserFunction"/>
///   with its short name. A built-in function is <see cref="Callable"/> without a short name: it keeps its whole name,
///   in upper case, outside the table.
///  </para>
/// </remarks>
/// <param name="Flags">
///  The entry's first byte: <see cref="Callable"/>, <see cref="UserFunction"/>, <see cref="String"/>,
///  <see cref="Integer"/>, <see cref="Array"/> and, for a short name, its length in the low two bits.
/// </param>
/// <param name="Name">The name the entry keeps.</param>
internal readonly record struct SmartBasicSymbol(byte Flags, string Name)
{
    /// <summary>
    ///  A function: a built-in one, or with <see cref="UserFunction"/> a user's.
    /// </summary>
    internal const byte Callable = 0x80;

    /// <summary>
    ///  A user function, <c>FN</c> and its name.
    /// </summary>
    internal const byte UserFunction = 0x40;

    /// <summary>
    ///  A string, its name ending in <c>$</c>.
    /// </summary>
    internal const byte String = 0x20;

    /// <summary>
    ///  An integer, its name ending in <c>%</c>.
    /// </summary>
    internal const byte Integer = 0x10;

    /// <summary>
    ///  An array, or a function: its name followed by <c>(</c>.
    /// </summary>
    internal const byte Array = 0x08;

    /// <summary>
    ///  The bits FIND_SYMBOL matches a name's kind by.
    /// </summary>
    internal const byte Kind = UserFunction | String | Integer | Array;

    /// <summary>
    ///  The bits that hold a short name's length.
    /// </summary>
    internal const byte NameLength = 0x03;

    /// <summary>
    ///  Gets whether the entry keeps its name in the table, rather than outside it as a built-in function's.
    /// </summary>
    internal bool HasShortName => (Flags & NameLength) != 0;
}
