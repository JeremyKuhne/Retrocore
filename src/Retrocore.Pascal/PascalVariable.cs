// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A variable or parameter a compiler listing declares, at a word of its procedure's data, as <c>LDL</c> and
///  <c>LDO</c> number them from 1.
/// </summary>
/// <param name="Name">Its name, as declared.</param>
/// <param name="Word">
///  Its first word, from 1; for <see cref="IsArgument"/>, from the first word past the locals, or down from 0 in them.
/// </param>
/// <param name="Words">How many words it takes, or 0 when the listing does not say.</param>
/// <param name="Type">Its type, as declared, such as <c>INTEGER</c> or <c>STRING[20]</c>.</param>
/// <param name="Reference">
///  Whether it is a <c>VAR</c> parameter, whose word holds the address of the variable the caller passed.
/// </param>
public sealed record PascalVariable(string Name, int Word, int Words, string Type, bool Reference = false)
{
    /// <summary>
    ///  Gets whether it is a parameter or a function's result in the p-System's version IV.0, which are past the
    ///  procedure's locals, or the copy of a string parameter, which is the last of them. The listing doesn't say how
    ///  many words those take, but the code does.
    /// </summary>
    public bool IsArgument { get; init; }

    /// <summary>
    ///  Gets how many words its value takes, or 0 when the listing does not say. For a <c>VAR</c> parameter it is the
    ///  value its word points to.
    /// </summary>
    public int ValueWords { get; init; } = Reference ? PascalListing.WordsOf(Type) : Words;
}
