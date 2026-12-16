// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Debug.Language;

internal static partial class InstructionInstance
{
    private const int MostAddressesListed = 8;

    /// <summary>
    ///  Gets the link to every form of a mnemonic, which runs <see cref="ModesCommand"/>.
    /// </summary>
    /// <param name="mnemonic">The mnemonic.</param>
    /// <param name="set">The CPU.</param>
    /// <returns>The Markdown link.</returns>
    internal static string ModesLink(string mnemonic, InstructionSet set)
    {
        string arguments = new JsonArray(mnemonic.ToUpperInvariant(), set.Name).ToJsonString();
        return $"[All {mnemonic.ToUpperInvariant()} modes](command:{ModesCommand}?{Uri.EscapeDataString(arguments)})";
    }

    // The statements written at the line itself, not through a macro it invokes: one, or one per expansion of the
    // macro whose body the line is in.
    private static List<AssemblySourceMapEntry> Statements(SourceAnalysis analysis, string path, int line) =>
        [.. analysis.Result.SourceMap.Where(entry => entry.Size != 0
            && entry.Location is { } location
            && location.Line == line
            && string.Equals(Path.GetFullPath(location.Path), path, StringComparison.OrdinalIgnoreCase))];

    private static ReadOnlySpan<byte> Bytes(SourceAnalysis analysis, AssemblySourceMapEntry entry) =>
        analysis.Result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);

    // Whether a statement was written as the instruction it assembled to, including mnemonic aliases and width suffixes.
    private static bool WrittenAs(AssemblySourceMapEntry entry, in DisassembledInstruction instruction)
    {
        string operation = entry.Operation;
        int suffix = operation.IndexOf('.', 1);
        if (suffix > 0) { operation = operation[..suffix]; }
        return instruction.InstructionSet.GetMnemonic(operation) == instruction.Encoding.Mnemonic;
    }

    // Splits operands at top-level commas without splitting an indexed or parenthesized expression.
    private static List<string> OperandParts(string text)
    {
        List<string> parts = [];
        int round = 0, square = 0, start = 0;
        char quote = '\0';
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (character is '\'' or '"'
                && (quote != '\0' ? character == quote : character == '"' || index == 0 || !char.IsAsciiLetter(text[index - 1])))
            {
                quote = quote == '\0' ? character : '\0';
                continue;
            }

            if (quote != '\0') { continue; }
            switch (character)
            {
                case '(': round++; break;
                case ')': round--; break;
                case '[': square++; break;
                case ']': square--; break;
                case ',' when round == 0 && square == 0:
                    parts.Add(text[start..index].Trim());
                    start = index + 1;
                    break;
            }
        }

        parts.Add(text[start..].Trim());
        return parts;
    }

    private static string FirstOperandField(OperandForm form, string operand)
    {
        if (form.Patterns.Count == 0) { return ""; }
        List<string> pattern = OperandParts(form.Patterns[0]);
        List<string> parts = OperandParts(operand);
        if (pattern.Count != parts.Count) { return ""; }
        int index = pattern.FindIndex(part => part.Contains("{}", StringComparison.Ordinal));
        return index < 0 ? "" : parts[index];
    }

    // The bytes, size and cycles, and where the line assembled: each expansion's address in this target, and how
    // many other builds also assemble it.
    private static string Encoding(
        SourceAnalysis analysis,
        List<AssemblySourceMapEntry> entries,
        in DisassembledInstruction instruction,
        string target,
        Func<int> otherBuilds)
    {
        string bytes = Hexes(Bytes(analysis, entries[0]));
        List<string> parts = [Code(bytes), instruction.Size == 1 ? "1 byte" : $"{instruction.Size} bytes"];
        if (InstructionCycles.Of(instruction) is { } cycles)
        {
            string text = cycles.Cycles == cycles.Taken
                ? $"{cycles.Cycles} cycles"
                : $"{cycles.Cycles} cycles, {cycles.Taken} taken";

            if (InstructionCycles.AcrossPage(instruction) is { } across) { text += $", {across} across a page"; }
            parts.Add(text);
        }

        string encoding = string.Join(" · ", parts);
        List<AssemblySourceMapEntry> placed = [.. entries.DistinctBy(entry => entry.Address)];
        bool same = placed.All(entry => Hexes(Bytes(analysis, entry)) == bytes);
        IEnumerable<string> addresses = placed.Take(MostAddressesListed).Select(entry => same
            ? Code(Hex(entry.Address, 4))
            : $"{Code(Hex(entry.Address, 4))} ({Code(Hexes(Bytes(analysis, entry)))})");

        string more = placed.Count > MostAddressesListed ? $" and {placed.Count - MostAddressesListed} more" : "";
        string expansions = placed.Count > 1 ? $", {placed.Count} expansions" : "";
        int others = otherBuilds();
        string elsewhere = others == 0 ? "" : $"; also in {others} other build{(others == 1 ? "" : "s")}";
        return $"{encoding}\n\nAt {string.Join(", ", addresses)}{more} in {target}{expansions}{elsewhere}";
    }

    // An operand's value or address: without #, a width prefix, parentheses or an index register.
    private static string Expression(string operand)
    {
        string text = operand.Trim().TrimStart('#').Trim();
        text = WidthPrefix().Replace(text, "");
        text = IndexSuffix().Replace(text, "");
        if (text.StartsWith('(') && Closing(text) == text.Length - 1) { text = text[1..^1].Trim(); }
        return IndexSuffix().Replace(text, "");
    }

    // The index of the parenthesis that closes the one a text starts with, or -1.
    private static int Closing(string text)
    {
        int depth = 0;
        for (int index = 0; index < text.Length; index++)
        {
            if (text[index] == '(') { depth++; }
            else if (text[index] == ')' && --depth == 0) { return index; }
        }

        return -1;
    }

    private static bool IsLiteral(string expression) => Literal().IsMatch(expression);

    // A printable character, or one with bit 7 set as the Apple II's text has them.
    private static string Character(byte value)
    {
        int character = value & 0x7F;
        if (character < 0x20 || character == 0x7F) { return ""; }
        string text = Code($"'{(char)character}'");
        return value >= 0x80 ? $" = {text} with bit 7 set" : $" = {text}";
    }

    private static string Hex(int value, int digits) => "$" + value.ToString($"X{digits}", CultureInfo.InvariantCulture);

    private static string Hexes(ReadOnlySpan<byte> bytes) =>
        string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2", CultureInfo.InvariantCulture)));

    // Inline code, fenced past any backticks the text has.
    private static string Code(string text)
    {
        string fence = text.Contains('`', StringComparison.Ordinal) ? "``" : "`";
        string pad = text.StartsWith('`') || text.EndsWith('`') ? " " : "";
        return $"{fence}{pad}{text}{pad}{fence}";
    }

    [GeneratedRegex(@"^[aAzZ]:(?!:)")]
    private static partial Regex WidthPrefix();

    [GeneratedRegex(@"\s*,\s*[xXyY]\s*$")]
    private static partial Regex IndexSuffix();

    [GeneratedRegex(@"^(?:\$[0-9A-Fa-f]+|0[xX][0-9A-Fa-f]+|%[01]+|[0-9]+)$")]
    private static partial Regex Literal();
}