// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  Where a procedure's VAR sections have got to, in a listing of the p-System's version IV.0.
/// </summary>
internal sealed class PSystemWords
{
    // What the words the listing shows are short by.
    private int _short;

    /// <summary>
    ///  Gets or sets whether the last section is VAR.
    /// </summary>
    internal bool InVariables { get; set; }

    /// <summary>
    ///  Gets or sets the start of a declaration that goes on.
    /// </summary>
    internal string Pending { get; set; } = "";

    /// <summary>
    ///  Gets or sets the next variable's word, or null after one whose size the listing doesn't say.
    /// </summary>
    internal int? Next { get; set; } = 1;

    /// <summary>
    ///  Gets or sets whether the next line's word is what follows the variables so far, as it is after a line of a VAR
    ///  section that shows its own.
    /// </summary>
    internal bool Known { get; set; }

    /// <summary>
    ///  Ends a section, at a heading.
    /// </summary>
    internal void EndSection()
    {
        InVariables = false;
        Known = false;
        Pending = "";
    }

    /// <summary>
    ///  Notes the word a line of declarations shows.
    /// </summary>
    /// <param name="word">The word.</param>
    internal void At(int word)
    {
        if (Next is null)
        {
            if (Known) { Next = word + _short; }
        }
        else if (InVariables && Pending.Length == 0)
        {
            _short = Next.Value - word;
        }
    }
}
