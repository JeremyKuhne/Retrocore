// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where NEWSTT leaves SAVTXT for a statement in Microsoft's 8080 family BASICs (Altair 8K BASIC, Level II, MBASIC
///  and the Model 100's), so that moving to a statement leaves RESUME and CONT where the ROM would.
/// </summary>
/// <remarks>
///  <para>
///   NEWSTT stores the text pointer on the statement's terminator before going on: the colon before a later
///   statement, or the zero that ends the line before a line's first, which RUN's start keeps before the first line.
///   GONE reaches a line's first statement with the text pointer on the line number's high byte, three bytes into the
///   line, past its link.
///  </para>
/// </remarks>
internal static class MicrosoftSavedText
{
    private const int LineNumberHigh = 3;
    private const int MaximumLines = 0x10000;

    /// <summary>
    ///  Gets SAVTXT for the statement GONE would run with the text pointer given.
    /// </summary>
    /// <param name="word">Reads a word of BASIC's memory.</param>
    /// <param name="programStart">The program's first line, which TXTTAB holds.</param>
    /// <param name="textPointer">The text pointer, as at GONE.</param>
    /// <returns>The address NEWSTT would have stored.</returns>
    internal static int For(Func<int, int> word, int programStart, int textPointer) =>
        IsLineStart(word, programStart, textPointer - LineNumberHigh) ? textPointer - LineNumberHigh - 1 : textPointer;

    // Whether a line starts at the address, along the lines' links from the first; the last line's link is to the
    // zero link that ends the program.
    private static bool IsLineStart(Func<int, int> word, int programStart, int address)
    {
        int at = programStart;
        for (int count = 0; count < MaximumLines && at is > 0 and < 0xFFFF && word(at) != 0; count++)
        {
            if (at == address) { return true; }
            int next = word(at);
            if (next <= at) { return false; }
            at = next;
        }

        return false;
    }
}
