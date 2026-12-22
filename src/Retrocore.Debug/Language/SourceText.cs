// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Debug.Language;

/// <summary>
///  Text helpers shared by the language features: words, comments and lines.
/// </summary>
internal static class SourceText
{
    /// <summary>
    ///  Gets the CPU in effect at a line: the nearest <c>.cpu</c> above it, otherwise the 6502.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <returns>The CPU's instruction set.</returns>
    internal static Retrocore.Isa.InstructionSet InstructionSetOf(string[] lines, int line)
    {
        for (int index = Math.Min(line, lines.Length - 1); index >= 0; index--)
        {
            string text = lines[index].Trim();
            if (!text.StartsWith(".cpu", StringComparison.OrdinalIgnoreCase)) { continue; }
            string rest = text[".cpu".Length..];
            int comment = CommentStart(rest);
            string name = (comment < 0 ? rest : rest[..comment]).Trim();
            if (Retrocore.Assembler.CpuCatalog.InstructionSets.TryGetValue(name, out Retrocore.Isa.InstructionSet? set))
            {
                return set;
            }

            return M6502Isa.Get(name.Contains("C02", StringComparison.OrdinalIgnoreCase)
                ? ProcessorVariant.Rockwell65C02
                : ProcessorVariant.Mos6502);
        }

        return M6502Isa.Get(ProcessorVariant.Mos6502);
    }

    /// <summary>
    ///  Gets the CPU to use for language help, honoring a banked CPU switch across includes or preprocessing.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="path">The file's path.</param>
    /// <param name="current">The current analysis, if available.</param>
    /// <returns>The CPU's instruction set.</returns>
    internal static InstructionSet InstructionSetOf(string[] lines, int line, string path, SourceAnalysis? current)
    {
        InstructionSet written = InstructionSetOf(lines, line);
        InstructionSet? parsed = current?.InstructionSetAt(path, line, out _);
        return parsed is not null && (parsed.PcWrapBits < parsed.AddressBits || written.PcWrapBits < written.AddressBits)
            ? parsed : written;
    }

    /// <summary>
    ///  Splits text into lines without their terminators.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The lines.</returns>
    internal static string[] Lines(string text) => Documentation.DocumentationParser.Lines(text);

    /// <summary>
    ///  Gets the lines that joining lines with line feeds and splitting the text again gives: a carriage return left
    ///  at the end of any line but the last, from a stray one before a CR LF, is taken off.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The editor's documentation parse has always read a file's lines that way: of the lines it parses, only a
    ///   file's last can end in a carriage return. Lines without one are returned as they are.
    ///  </para>
    /// </remarks>
    /// <param name="lines">The lines as <see cref="Lines(string)"/> splits them, never empty; not written to.</param>
    /// <returns>The lines, or a copy with those carriage returns taken off.</returns>
    internal static string[] Rejoined(string[] lines)
    {
        string[]? rejoined = null;
        for (int line = 0; line < lines.Length - 1; line++)
        {
            if (lines[line] is not [.., '\r'] text) { continue; }
            rejoined ??= [.. lines];
            rejoined[line] = text[..^1];
        }

        return rejoined ?? lines;
    }

    /// <summary>
    ///  Gets a file's explicitly declared dialect, or its MACRO-10 extension when it has no pragma.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <param name="lines">The file's text.</param>
    /// <returns>Whether it is MACRO-10, or null when its dialect is inherited.</returns>
    internal static bool? Macro10Dialect(string path, string[] lines)
    {
        string? dialect = lines.Length == 0 ? null : Retrocore.Assembler.AssemblyPreprocessor.PragmaValue(lines[0], "dialect");
        if (dialect is not null) { return dialect.Equals("macro10", StringComparison.OrdinalIgnoreCase); }
        return Path.GetExtension(path).Equals(".mac", StringComparison.OrdinalIgnoreCase) ? true : null;
    }

    /// <summary>
    ///  Checks the dialect before reserving immediate-width directive names.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="lines">The source's text.</param>
    /// <param name="analysis">The assembly that supplies the file's include dialect, if available.</param>
    /// <returns>Whether native width assertions are part of the source syntax.</returns>
    internal static bool SupportsWidthAssertions(string path, string[] lines, SourceAnalysis? analysis)
    {
        if (analysis?.WidthAssertionsIn(path) is bool allowed) { return allowed; }

        string? pragma = lines.Length == 0 ? null : AssemblyPreprocessor.PragmaValue(lines[0], "dialect");
        return pragma is null
            ? !(analysis?.UsesMacro10(path) ?? Macro10Dialect(path, lines) == true)
            : pragma.Equals("native", StringComparison.OrdinalIgnoreCase)
                || pragma.Equals("ca65", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Gets whether a character can be part of a name in any dialect.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it is a name character.</returns>
    internal static bool IsNameCharacter(char character) =>
        char.IsLetterOrDigit(character) || character is '_' or '@' or '.' or '$' or '%' or '?' or ']';

    /// <summary>
    ///  Gets the name under a column, including scope qualifiers such as <c>a::b</c>.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="column">The zero-based column.</param>
    /// <returns>The name and its start, or null.</returns>
    internal static (string Word, int Start)? WordAt(string line, int column)
    {
        int start = Math.Min(column, line.Length);
        while (start > 0 && (IsNameCharacter(line[start - 1]) || IsScope(line, start - 1))) { start--; }
        int end = Math.Min(column, line.Length);
        while (end < line.Length && (IsNameCharacter(line[end]) || IsScope(line, end))) { end++; }

        // Leading or trailing colons are label syntax, not scope.
        while (start < end && line[start] == ':') { start++; }
        while (end > start && line[end - 1] == ':') { end--; }
        return end > start ? (line[start..end], start) : null;
    }

    /// <summary>
    ///  Gets the name under a column of a line, as <see cref="WordAt"/> does, without the <c>@</c> of an instruction's
    ///  addressing mode before it, as in the TMS 9900's <c>bl @Name</c>.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="column">The zero-based column.</param>
    /// <param name="path">The file's full path.</param>
    /// <param name="analysis">The assembly the file is in, if available.</param>
    /// <returns>The name and its start, or null.</returns>
    internal static (string Word, int Start)? NameAt(
        string[] lines,
        int line,
        int column,
        string path,
        SourceAnalysis? analysis)
    {
        return WordAt(lines[line], column) is not { } word
            ? null
            : word.Word.Length > 1 && IsAddressingMark(lines, line, word.Start, path, analysis)
                ? Unmarked(word.Word, word.Start)
                : word;
    }

    /// <summary>
    ///  Takes an addressing mode's <c>@</c> off a word, and the root's <c>::</c> after it, as <see cref="WordAt"/> does
    ///  where a word starts with one.
    /// </summary>
    /// <param name="word">The word, which starts with the <c>@</c>.</param>
    /// <param name="start">The zero-based column of its start.</param>
    /// <returns>The name and its start.</returns>
    internal static (string Word, int Start) Unmarked(string word, int start)
    {
        int from = 1;
        while (from < word.Length - 1 && word[from] == ':') { from++; }
        return (word[from..], start + from);
    }

    /// <summary>
    ///  Gets whether a character is the <c>@</c> of an instruction's addressing mode, rather than of a cheap local.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="column">The character's zero-based column.</param>
    /// <param name="path">The file's full path.</param>
    /// <param name="analysis">The assembly the file is in, if available.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsAddressingMark(string[] lines, int line, int column, string path, SourceAnalysis? analysis)
    {
        if (lines[line][column] != '@') { return false; }
        bool macro10 = analysis?.UsesMacro10(path) ?? Macro10Dialect(path, lines) == true;
        return DeprecatedUses.IsAddressingMark(
            analysis is null ? Unknown : analysis.InstructionSetAt, macro10, path, lines, line, column);

        static InstructionSet? Unknown(string path, int line, out bool ambiguous)
        {
            ambiguous = false;
            return null;
        }
    }

    // What ends an operation, and a directive's name, which also ends at a parenthesis.
    private static readonly char[] s_operationEnds = [' ', '\t'];
    private static readonly char[] s_directiveEnds = [' ', '\t', '('];

    /// <summary>
    ///  Gets whether text ends where an operation goes: the first word after an optional label in column 0 (a
    ///  directive may start in column 0 too).
    /// </summary>
    /// <param name="before">The line up to the cursor or word.</param>
    /// <returns>Whether an instruction, directive or macro belongs there.</returns>
    internal static bool IsOperation(string before)
    {
        ReadOnlySpan<char> rest = before;
        if (!rest.IsEmpty && !char.IsWhiteSpace(rest[0]) && rest[0] != '.')
        {
            int end = rest.IndexOfAny(s_operationEnds);
            if (end < 0) { return false; }
            rest = rest[end..];
        }

        // A directive's name ends at a parenthesis too, as the assembler reads it: in ".if(", what follows is an operand.
        rest = rest.TrimStart();
        return rest.IndexOfAny(rest.StartsWith('.') ? s_directiveEnds : s_operationEnds) < 0;
    }

    /// <summary>
    ///  Gets the comment lines directly above a line, and the line's own trailing comment.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <returns>The comment text, one entry per line.</returns>
    internal static List<string> CommentFor(string[] lines, int line)
    {
        if (line < 0 || line >= lines.Length) { return []; }

        List<string> above = [];
        for (int index = line - 1; index >= 0; index--)
        {
            string text = lines[index].TrimStart();
            if (text.StartsWith(';'))
            {
                // A pragma, such as an exclusion above a ;; block, is for the tools, not the reader.
                if (!IsPragma(text)) { above.Insert(0, text.TrimStart(';').Trim()); }
                continue;
            }

            // Stacked labels share the comment above the first.
            if (text.Length != 0 && text.EndsWith(':') && !text.Contains(' ', StringComparison.Ordinal)) { continue; }
            break;
        }

        if (line < lines.Length && Trailing(lines[line]) is { Length: > 0 } trailing) { above.Add(trailing); }
        return above;
    }

    /// <summary>
    ///  Gets a line's trailing comment, ignoring semicolons in quotes.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The comment text, or empty.</returns>
    internal static string Trailing(string line)
    {
        int at = CommentStart(line);
        if (at <= 0) { return ""; }

        // An address comment alone, as the SDK's ROM sources put on each line, says nothing the hover does not, and a
        // pragma is for the tools.
        string text = line[(at + 1)..].Trim();
        return (text.Length == 5 && text[0] == '$') || IsPragma(line[at..]) ? "" : text;
    }

    // Whether a comment is a "; retrocore:" pragma.
    private static bool IsPragma(string comment) =>
        comment.TrimStart().StartsWith("; retrocore:", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets where a line's comment starts, or -1.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The semicolon's index.</returns>
    internal static int CommentStart(string line) => DocumentationParser.CommentStart(line);

    /// <summary>
    ///  Finds a local label's definition: the nearest line in a file that defines the name.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="word">The name.</param>
    /// <param name="from">The zero-based line to search out from.</param>
    /// <param name="widthAssertions">Whether the source dialect accepts native width assertions.</param>
    /// <returns>The definition, with no path, or null.</returns>
    internal static SymbolSite? LocalDefinition(string[] lines, string word, int from, bool widthAssertions = false)
    {
        static bool Defines(string line, string word)
        {
            if (!line.StartsWith(word, StringComparison.OrdinalIgnoreCase)) { return false; }
            return line.Length == word.Length || line[word.Length] is ':' or ' ' or '\t' or '=';
        }

        // A directive in column 0 is not a local label, though it looks like one.
        if (word.StartsWith('.') && DirectiveDocs.Describe(word, widthAssertions) is not null) { return null; }

        if ((uint)from < (uint)lines.Length && Defines(lines[from], word))
        {
            return new(word, "", from, 0, SymbolSiteKind.Label, Value: null);
        }

        for (int distance = 1; distance < lines.Length; distance++)
        {
            int above = from - distance;
            if ((uint)above < (uint)lines.Length && Defines(lines[above], word))
            {
                return new(word, "", above, 0, SymbolSiteKind.Label, Value: null);
            }

            int below = from + distance;
            if ((uint)below < (uint)lines.Length && Defines(lines[below], word))
            {
                return new(word, "", below, 0, SymbolSiteKind.Label, Value: null);
            }
        }

        return null;
    }

    private static bool IsScope(string line, int index)
    {
        if (line[index] != ':') { return false; }
        bool next = index + 1 < line.Length && line[index + 1] == ':';
        bool previous = index > 0 && line[index - 1] == ':';
        return next || previous;
    }

    /// <summary>
    ///  Finds the names code uses that could be historical names, with their lines and columns.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Skips a macro's body, which names its parameters; a <c>.using</c> line, which names scopes; the body of
    ///   a <c>.struct</c>, <c>.union</c> or <c>.enum</c>, whose names are the type's own members; and the name a
    ///   <c>.scope</c> or <c>.proc</c> line declares, which is a definition, not a use. Nor does it take a name before
    ///   <c>::</c> or after a scope's <c>A::</c>: the assembler resolves a historical name only as a plain name, which
    ///   a root-qualified <c>::Name</c> is.
    ///  </para>
    /// </remarks>
    /// <param name="lines">The lines of a source file.</param>
    /// <returns>Each candidate name with its zero-based line and column.</returns>
    internal static IEnumerable<(int Line, int Start, string Name)> CodeNames(string[] lines)
    {
        bool inMacro = false;
        int types = 0;
        for (int line = 0; line < lines.Length; line++)
        {
            int comment = CommentStart(lines[line]);
            string code = comment < 0 ? lines[line] : lines[line][..comment];
            string directive = code.TrimStart();
            if (directive.StartsWith(".macro", StringComparison.OrdinalIgnoreCase)) { inMacro = true; }
            if (directive.StartsWith(".endmacro", StringComparison.OrdinalIgnoreCase))
            {
                inMacro = false;
                continue;
            }

            if (inMacro || directive.StartsWith(".using", StringComparison.OrdinalIgnoreCase)) { continue; }
            string operation = TypeDirective(directive);
            if (operation is ".struct" or ".union" or ".enum")
            {
                types++;
                continue;
            }

            if (operation is ".endstruct" or ".endunion" or ".endenum")
            {
                types = Math.Max(0, types - 1);
                continue;
            }

            if (types != 0) { continue; }
            string? declared = operation is ".scope" or ".proc" ? DeclaredName(directive) : null;
            foreach ((int start, string name) in Words(code))
            {
                if (declared is not null && string.Equals(name, declared, StringComparison.Ordinal))
                {
                    // The scope's or procedure's own name, once: the declaration, not a use.
                    declared = null;
                    continue;
                }

                yield return (line, start, name);
            }
        }
    }

    // The type directive a line holds, lower-cased, after any label: ".struct" for "Point .struct" or ".struct Point".
    private static string TypeDirective(ReadOnlySpan<char> directive)
    {
        ReadOnlySpan<char> rest = directive;
        for (int wordIndex = 0; wordIndex < 2 && !rest.IsEmpty; wordIndex++)
        {
            int wordEnd = NextWhitespace(rest);
            ReadOnlySpan<char> word = rest[..wordEnd];
            if (word[0] == '.')
            {
                return MatchDirective(word);
            }

            rest = rest[wordEnd..].TrimStart();
        }

        return "";
    }

    private static string MatchDirective(ReadOnlySpan<char> word) => word.Length switch
    {
        5 when EqualsLower(word, ".enum") => ".enum",
        5 when EqualsLower(word, ".proc") => ".proc",
        6 when EqualsLower(word, ".union") => ".union",
        6 when EqualsLower(word, ".scope") => ".scope",
        7 when EqualsLower(word, ".struct") => ".struct",
        8 when EqualsLower(word, ".endenum") => ".endenum",
        9 when EqualsLower(word, ".endunion") => ".endunion",
        10 when EqualsLower(word, ".endstruct") => ".endstruct",
        _ => ""
    };

    private static bool EqualsLower(ReadOnlySpan<char> word, string lower)
    {
        for (int index = 0; index < lower.Length; index++)
        {
            if (char.ToLowerInvariant(word[index]) != lower[index]) { return false; }
        }

        return true;
    }

    private static int NextWhitespace(ReadOnlySpan<char> text)
    {
        for (int index = 0; index < text.Length; index++)
        {
            if (char.IsWhiteSpace(text[index])) { return index; }
        }

        return text.Length;
    }

    // The name a .scope or .proc line declares: the word after the directive, after any label ("Name" in
    // ".proc Name", ".scope Name continued" and ca65's "Label: .proc Name"), up to an address size ("Name: far").
    private static string? DeclaredName(ReadOnlySpan<char> directive)
    {
        ReadOnlySpan<char> rest = directive;
        while (!rest.IsEmpty)
        {
            int wordEnd = NextWhitespace(rest);
            ReadOnlySpan<char> word = rest[..wordEnd];
            rest = rest[wordEnd..].TrimStart();
            if (word[0] != '.') { continue; }
            if (rest.IsEmpty) { return null; }
            int nextEnd = NextWhitespace(rest);
            ReadOnlySpan<char> target = rest[..nextEnd];
            int end = 0;
            while (end < target.Length && IsNameCharacter(target[end])) { end++; }
            return end == 0 ? null : target[..end].ToString();
        }

        return null;
    }

    // The names in a line of code, with their columns, but not a label the line defines at its start.
    private static IEnumerable<(int Start, string Name)> Words(string code)
    {
        int index = 0;
        while (index < code.Length)
        {
            if (code[index] is '"' or '\'')
            {
                // Skip a quoted string or character.
                char quote = code[index];
                int close = code.IndexOf(quote, index + 1);
                index = close < 0 ? code.Length : close + 1;
                continue;
            }

            if (!IsNameCharacter(code[index]) || (index > 0 && IsNameCharacter(code[index - 1])))
            {
                index++;
                continue;
            }

            int end = index;
            while (end < code.Length && IsNameCharacter(code[end])) { end++; }
            // A name after a scope's :: (A::Name) is that scope's member, and a name before :: qualifies the one after
            // it: the assembler looks up a historical name only for a plain name (AssemblyPreprocessor.ConstantName),
            // so neither is one. A root-qualified ::Name is the plain name, and is taken.
            // An @ alone before the :: is an addressing mode's, as in the TMS 9900's bl @::Name.
            bool scoped = index >= 3 && code[index - 1] == ':' && code[index - 2] == ':' && IsNameCharacter(code[index - 3]);
            bool qualified = scoped && (code[index - 3] != '@' || (index >= 4 && IsNameCharacter(code[index - 4])));
            bool qualifier = end + 1 < code.Length && code[end] == ':' && code[end + 1] == ':';
            if (index != 0 && !qualified && !qualifier && !char.IsAsciiDigit(code[index]) && code[index - 1] != '$')
            {
                yield return (index, code[index..end]);
            }

            index = end;
        }
    }
}
