// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Isa;
using System.Runtime.InteropServices;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Debug;

/// <summary>
///  Finds the uses of definitions whose documentation has a <c>Deprecated:</c> section, as warnings at each use, for
///  the editor and for <c>retrocore build</c> alike.
/// </summary>
internal static class DeprecatedUses
{
    /// <summary>
    ///  Gets a warning for each line that uses a deprecated definition, other than the line that defines it.
    /// </summary>
    /// <param name="topics">The definitions that may be used, deprecated or not.</param>
    /// <param name="files">The files to look in, by full path.</param>
    /// <param name="linesOf">Each file's lines.</param>
    /// <param name="skipped">
    ///  Which lines conditional assembly left out, which are not looked at; null when not known.
    /// </param>
    /// <param name="cpuAt">The CPU at a line, to tell a mnemonic or register from a name.</param>
    /// <param name="usesMacro10">Whether a file is MACRO-10.</param>
    /// <returns>The warnings, before exclusions, with the rule <see cref="DocumentationRules.Deprecated"/>.</returns>
    internal static IEnumerable<DocumentationDiagnostic> Find(
        IEnumerable<DocumentationTopic> topics,
        IEnumerable<string> files,
        Func<string, string[]> linesOf,
        AssemblySkippedLines? skipped,
        CpuAt cpuAt,
        Func<string, bool> usesMacro10) => FindPrepared(Definitions(topics), files, linesOf, skipped, cpuAt, usesMacro10);

    /// <summary>
    ///  Collects just the deprecated topics and the names and reasons used in their diagnostics.
    /// </summary>
    /// <param name="topics">The topics to check.</param>
    /// <returns>The deprecated definitions in topic order.</returns>
    internal static IEnumerable<(DocumentationTopic Topic, string Name, string Reason)> Definitions(IEnumerable<DocumentationTopic> topics)
    {
        foreach (DocumentationTopic topic in topics)
        {
            if (topic.Section("Deprecated") is { } section)
            {
                yield return (topic, topic.Name[(topic.Name.LastIndexOf(':') + 1)..], section.Text);
            }
        }
    }

    /// <summary>
    ///  Finds warnings for uses of previously collected deprecated definitions.
    /// </summary>
    /// <param name="definitions">The deprecated definitions, in diagnostic order.</param>
    /// <param name="files">The files to look in, by full path.</param>
    /// <param name="linesOf">Each file's lines.</param>
    /// <param name="skipped">The lines conditional assembly left out, or null when not known.</param>
    /// <param name="cpuAt">The CPU at a line, to tell a mnemonic or register from a name.</param>
    /// <param name="usesMacro10">Whether a file is MACRO-10.</param>
    /// <returns>The warnings before exclusions.</returns>
    internal static IEnumerable<DocumentationDiagnostic> FindPrepared(
        IEnumerable<(DocumentationTopic Topic, string Name, string Reason)> definitions,
        IEnumerable<string> files,
        Func<string, string[]> linesOf,
        AssemblySkippedLines? skipped,
        CpuAt cpuAt,
        Func<string, bool> usesMacro10)
    {
        List<(DocumentationTopic Topic, string Name, string Reason)> deprecated = [.. definitions];
        if (deprecated.Count == 0) { yield break; }
        foreach (string member in files)
        {
            bool macro10 = usesMacro10(member);
            string[] lines = linesOf(member);
            for (int line = 0; line < lines.Length; line++)
            {
                if (skipped?.IsAssembled(member, line) == false) { continue; }
                int comment = SourceText.CommentStart(lines[line]);
                string code = comment < 0 ? lines[line] : lines[line][..comment];
                foreach ((DocumentationTopic topic, string name, string reason) in deprecated)
                {
                    bool definition = topic.Line == line && string.Equals(topic.Path, member, StringComparison.OrdinalIgnoreCase);
                    if (!definition && Mentions(cpuAt, macro10, member, lines, line, code, name))
                    {
                        yield return new(
                            $"{name} is deprecated. {reason}".Trim(),
                            member,
                            line,
                            DocumentationSeverity.Warning,
                            DocumentationRules.Deprecated)
                        {
                            Name = name
                        };
                    }
                }
            }
        }
    }

    // Whether code uses a name as a whole word outside a definition or reserved syntax.
    private static bool Mentions(CpuAt cpuAt, bool macro10, string path, string[] lines, int line, string code, string name)
    {
        int index = 0;
        while ((index = code.IndexOf(name, index, StringComparison.Ordinal)) >= 0)
        {
            int end = index + name.Length;
            bool start = index == 0
                || !SourceText.IsNameCharacter(code[index - 1])
                || ((index == 1 || !SourceText.IsNameCharacter(code[index - 2]))
                    && IsAddressingMark(cpuAt, macro10, path, lines, line, index - 1));

            bool finish = end == code.Length || !SourceText.IsNameCharacter(code[end]);
            bool label = index == 0 && end < code.Length && code[end] == ':';
            if (start
                && finish
                && !label
                && index != 0
                && !IsNonSymbolSyntax(cpuAt, macro10, path, lines, line, index, name.Length))
            {
                return true;
            }

            index = end;
        }

        return false;
    }

    /// <summary>
    ///  Gets whether a name's spelling at a place in a line is not a use of a symbol: a definition test
    ///  (<c>.ifdef</c>, <c>.defined(...)</c>), a section's name, or a mnemonic or register of the line's CPU.
    /// </summary>
    /// <param name="cpuAt">The CPU at a line of a file.</param>
    /// <param name="macro10">Whether the file is MACRO-10, whose instructions are not checked.</param>
    /// <param name="path">The file's full path.</param>
    /// <param name="lines">Its lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="start">Where the spelling starts in the line.</param>
    /// <param name="length">Its length.</param>
    /// <returns>Whether it is syntax rather than a symbol.</returns>
    internal static bool IsNonSymbolSyntax(
        CpuAt cpuAt,
        bool macro10,
        string path,
        string[] lines,
        int line,
        int start,
        int length)
    {
        ReadOnlyMemory<char> text = lines[line].AsMemory();
        AssemblyStatement? statement = NativeAssembler.ParseLine(text, line, out ReadOnlySpan<char> directive, out _);
        if (directive.Equals(".ifdef", StringComparison.OrdinalIgnoreCase)
            || directive.Equals(".ifndef", StringComparison.OrdinalIgnoreCase)
            || IsDefinitionProbe(text.Span, start, length))
        {
            return true;
        }

        if (statement is { Kind: AssemblyStatementKind.Section })
        {
            ReadOnlyMemory<char> section = statement.Operand.Memory;
            int comma = section.Span.IndexOf(',');
            return MemoryMarshal.TryGetString(section, out _, out int sectionStart, out int sectionSize)
                && start >= sectionStart
                && start + length <= sectionStart + (comma < 0 ? sectionSize : comma);
        }

        if (statement is not { Kind: AssemblyStatementKind.Instruction } || macro10)
        {
            return false;
        }

        // An 8-bit CPU's .w suffix forces absolute or extended addressing; a 68000 mnemonic's size suffix is its own.
        ReadOnlySpan<char> mnemonic = statement.OperationMemory.Span;
        bool wide = mnemonic.EndsWith(".w", StringComparison.OrdinalIgnoreCase);
        InstructionSet? cpu = cpuAt(path, line, out bool ambiguous);
        bool operation = statement.OperationMemory.Equals(text.Slice(start, length));
        if (ambiguous)
        {
            return operation && InstructionDocs.IsMnemonic((wide ? mnemonic[..^2] : mnemonic).ToString());
        }

        cpu ??= SourceText.InstructionSetOf(lines, line);
        if (!operation) { return IsOperandSyntax(statement, cpu, start, length); }
        if (wide && !cpu.HasOpcodePatterns) { mnemonic = mnemonic[..^2]; }
        return cpu.GetMnemonic(mnemonic) != InstructionSet.UnknownMnemonic;
    }

    /// <summary>
    ///  Gets whether a <c>@</c> in a line is its instruction's addressing mode, as in the TMS 9900's <c>bl @Name</c>,
    ///  so the name starts after it, rather than the start of a cheap local's name.
    /// </summary>
    /// <param name="cpuAt">The CPU at a line of a file.</param>
    /// <param name="macro10">Whether the file is MACRO-10, whose instructions are not checked.</param>
    /// <param name="path">The file's full path.</param>
    /// <param name="lines">Its lines.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="at">Where the character is in the line.</param>
    /// <returns>Whether it is an addressing mode's.</returns>
    internal static bool IsAddressingMark(CpuAt cpuAt, bool macro10, string path, string[] lines, int line, int at)
    {
        if (macro10 || lines[line][at] != '@') { return false; }
        AssemblyStatement? statement = NativeAssembler.ParseLine(lines[line].AsMemory(), line, out _, out _);
        if (statement is not { Kind: AssemblyStatementKind.Instruction }) { return false; }
        InstructionSet? cpu = cpuAt(path, line, out bool ambiguous);
        return !ambiguous && IsOperandSyntax(statement, cpu ?? SourceText.InstructionSetOf(lines, line), at, length: 1);
    }

    // Whether a part of an instruction's line is its operand's syntax, as a register is, rather than an expression's.
    private static bool IsOperandSyntax(AssemblyStatement statement, InstructionSet cpu, int start, int length)
    {
        ReadOnlySpan<char> mnemonic = statement.OperationMemory.Span;
        bool forcesAbsolute = !cpu.HasOpcodePatterns && mnemonic.EndsWith(".w", StringComparison.OrdinalIgnoreCase);
        if (forcesAbsolute) { mnemonic = mnemonic[..^2]; }
        int id = cpu.GetMnemonic(mnemonic);
        if (id == InstructionSet.UnknownMnemonic) { return false; }
        ReadOnlyMemory<char> operand = statement.Operand.Memory;
        return MemoryMarshal.TryGetString(operand, out _, out int column, out int size)
            && start >= column
            && start + length <= column + size
            && AssemblyNameResolver.IsInstructionOperandSyntax(cpu, id, operand, start - column, length, forcesAbsolute);
    }

    // Definition tests look up a spelling at this point in the source; replacing it can change the test's result.
    private static bool IsDefinitionProbe(ReadOnlySpan<char> text, int start, int length)
    {
        int end = start + length;
        while (end < text.Length && (SourceText.IsNameCharacter(text[end]) || text[end] == ':')) { end++; }
        if (!text[end..].TrimStart().StartsWith(")", StringComparison.Ordinal)) { return false; }

        while (start > 0 && (SourceText.IsNameCharacter(text[start - 1]) || text[start - 1] == ':')) { start--; }
        ReadOnlySpan<char> prefix = text[..start].TrimEnd();
        if (prefix.IsEmpty || prefix[^1] != '(') { return false; }

        prefix = prefix[..^1].TrimEnd();
        int function = prefix.Length;
        while (function > 0 && SourceText.IsNameCharacter(prefix[function - 1])) { function--; }
        ReadOnlySpan<char> name = prefix[function..];
        return name.Equals(".defined", StringComparison.OrdinalIgnoreCase)
            || name.Equals(".def", StringComparison.OrdinalIgnoreCase)
            || name.Equals(".definedmacro", StringComparison.OrdinalIgnoreCase);
    }
}
