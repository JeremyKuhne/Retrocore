// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal.Source;

/// <summary>
///  Apple Pascal's names: what the Compiler reads of them, its reserved words and its standard identifiers.
/// </summary>
public static class PascalNames
{
    /// <summary>
    ///  The letters of a name the Compiler reads.
    /// </summary>
    public const int Significant = 8;

    // Apple Pascal 1.1's reserved words, as its interpreter's IdSearch table has them (each read to 8 letters).
    private static readonly HashSet<string> s_keywords =
    [
        .. new[]
        {
            "AND", "ARRAY", "BEGIN", "CASE", "CONST", "DIV", "DO", "DOWNTO", "ELSE", "END", "EXTERNAL", "FILE", "FOR",
            "FORWARD", "FUNCTION", "GOTO", "IF", "IMPLEMENTATION", "IN", "INTERFACE", "LABEL", "MOD", "NOT", "OF", "OR",
            "PACKED", "PROCEDURE", "PROGRAM", "RECORD", "REPEAT", "SEGMENT", "SEPARATE", "SET", "THEN", "TO", "TYPE",
            "UNIT", "UNTIL", "USES", "VAR", "WHILE", "WITH"
        }.Select(Key)
    ];

    // The words a later version reserves: OTHERWISE, which 1.3's Compiler adds (its IDSCAN's table, where SEPARATE is
    // not one). A 1.1 program may use one as a name, so it reads as a name; the SDK's sources, which every version's
    // Compiler compiles, use none.
    private static readonly HashSet<string> s_laterKeywords = [.. new[] { "OTHERWISE" }.Select(Key)];

    // The standard identifiers of Apple Pascal and Apple III Pascal: the predeclared types, constants, files,
    // procedures and functions, and the words that are reserved only where they appear (INTRINSIC, CODE, DATA).
    private static readonly HashSet<string> s_standard =
    [
        .. new[]
        {
            "INTEGER", "REAL", "BOOLEAN", "CHAR", "STRING", "TEXT", "INTERACTIVE", "TRUE", "FALSE", "NIL", "MAXINT",
            "INPUT", "OUTPUT", "KEYBOARD", "READ", "READLN", "WRITE", "WRITELN", "EOF", "EOLN", "GET", "PUT", "RESET",
            "REWRITE", "CLOSE", "SEEK", "PAGE", "ORD", "CHR", "SUCC", "PRED", "ODD", "ABS", "SQR", "TRUNC", "ROUND",
            "NEW", "DISPOSE", "MARK", "RELEASE", "MEMAVAIL", "VARAVAIL", "VARNEW", "VARDISPOSE", "LENGTH", "COPY",
            "CONCAT", "POS", "INSERT", "DELETE", "STR", "MOVELEFT", "MOVERIGHT", "FILLCHAR", "SIZEOF", "SCAN",
            "UNITREAD", "UNITWRITE", "UNITCLEAR", "UNITSTATUS", "UNITBUSY", "UNITWAIT", "BLOCKREAD", "BLOCKWRITE",
            "IORESULT", "GOTOXY", "EXIT", "HALT", "TREESEARCH", "IDSEARCH", "TIME", "PWROFTEN", "LOG", "EXP", "SQRT",
            "SIN", "COS", "ATAN", "LN", "INTRINSIC", "CODE", "DATA"
        }.Select(Key)
    ];

    private static readonly HashSet<string>.AlternateLookup<ReadOnlySpan<char>> s_keywordLookup =
        s_keywords.GetAlternateLookup<ReadOnlySpan<char>>();

    private static readonly HashSet<string>.AlternateLookup<ReadOnlySpan<char>> s_laterKeywordLookup =
        s_laterKeywords.GetAlternateLookup<ReadOnlySpan<char>>();

    private static readonly HashSet<string>.AlternateLookup<ReadOnlySpan<char>> s_standardLookup =
        s_standard.GetAlternateLookup<ReadOnlySpan<char>>();

    /// <summary>
    ///  Gets what the Compiler reads of a name: its first 8 letters in upper case, underscores left out.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Its key.</returns>
    public static string Key(string name)
    {
        int rawLength = name.Length;
        Span<char> buffer = stackalloc char[Significant];
        if (!TryWriteKey(name, buffer, out int length, out bool unchanged))
        {
            string upper = name.Replace("_", "", StringComparison.Ordinal).ToUpperInvariant();
            return upper.Length > Significant ? upper[..Significant] : upper;
        }

        if (unchanged && rawLength == length) { return name; }
        return length == 0 ? "" : new string(buffer[..length]);
    }

    /// <summary>
    ///  Gets whether a word is reserved.
    /// </summary>
    /// <param name="word">The word, in any case.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsKeyword(string word)
    {
        _ = word.Length;
        Span<char> buffer = stackalloc char[Significant];
        return TryWriteKey(word, buffer, out int length, out _)
            ? s_keywordLookup.Contains(buffer[..length])
            : s_keywords.Contains(Key(word));
    }

    /// <summary>
    ///  Gets whether a word is reserved by some version of Apple Pascal, if not by 1.1: <c>OTHERWISE</c>, 1.3's.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsLaterKeyword(string word)
    {
        _ = word.Length;
        Span<char> buffer = stackalloc char[Significant];
        return TryWriteKey(word, buffer, out int length, out _)
            ? s_laterKeywordLookup.Contains(buffer[..length])
            : s_laterKeywords.Contains(Key(word));
    }

    /// <summary>
    ///  Gets whether a name is one of Pascal's standard identifiers.
    /// </summary>
    /// <param name="name">The name, in any case.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsStandard(string name)
    {
        _ = name.Length;
        Span<char> buffer = stackalloc char[Significant];
        return TryWriteKey(name, buffer, out int length, out _)
            ? s_standardLookup.Contains(buffer[..length])
            : s_standard.Contains(Key(name));
    }

    /// <summary>
    ///  Tests whether two names have the same 8-character Compiler key without allocating key strings.
    /// </summary>
    /// <param name="first">The first name.</param>
    /// <param name="second">The second name.</param>
    /// <returns>Whether their keys match.</returns>
    internal static bool KeyEquals(string first, string second)
    {
        _ = first.Length;
        _ = second.Length;
        Span<char> left = stackalloc char[Significant];
        Span<char> right = stackalloc char[Significant];
        if (TryWriteKey(first, left, out int leftLength, out _)
            && TryWriteKey(second, right, out int rightLength, out _))
        {
            return left[..leftLength].SequenceEqual(right[..rightLength]);
        }

        return Key(first) == Key(second);
    }

    /// <summary>
    ///  Writes up to <see cref="Significant"/> uppercase non-underscore key characters into a caller buffer.
    /// </summary>
    /// <param name="name">The source identifier text.</param>
    /// <param name="destination">A buffer of at least <see cref="Significant"/> characters.</param>
    /// <param name="length">Receives the number of key characters written.</param>
    /// <param name="unchanged">Receives whether every source character matched the key verbatim.</param>
    /// <returns>False when <paramref name="name"/> contains UTF-16 surrogates requiring full string casing.</returns>
    internal static bool TryWriteKey(
        ReadOnlySpan<char> name,
        Span<char> destination,
        out int length,
        out bool unchanged)
    {
        length = 0;
        unchanged = true;
        for (int index = 0; index < name.Length; index++)
        {
            char character = name[index];
            if (char.IsSurrogate(character))
            {
                return false;
            }

            if (character == '_')
            {
                unchanged = false;
                continue;
            }

            if (length == Significant)
            {
                unchanged = false;
                continue;
            }

            char upper = char.ToUpperInvariant(character);
            if (upper != character) { unchanged = false; }
            destination[length++] = upper;
        }

        return true;
    }
}
