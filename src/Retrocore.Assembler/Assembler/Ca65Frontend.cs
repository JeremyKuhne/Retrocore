// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  Translates ca65 spelling without evaluating expressions or parsing inactive source.
/// </summary>
/// <remarks>
///  <para>
///   Expressions are rewritten only where ca65 expects them, using ca65 precedence (see
///   <see cref="Ca65Expression"/>). Macro invocations keep their arguments as written: ca65 substitutes tokens,
///   so grouping an argument before substitution could change the expanded expression.
///  </para>
/// </remarks>
internal static class Ca65Frontend
{
    /// <summary>
    ///  Normalizes one line while preserving its physical location and quoted text.
    /// </summary>
    /// <param name="text">The original line.</param>
    /// <param name="time">The reproducible build timestamp.</param>
    /// <param name="isMacro">Whether an operation names a macro defined so far.</param>
    /// <param name="declareZeroPage">Records a zero-page linker import in an active source line.</param>
    /// <param name="sectionAddressSize">A section's explicit address size in bytes, or zero when absent.</param>
    /// <returns>Native syntax for the shared preprocessor and compiler.</returns>
    internal static string Translate(
        ReadOnlySpan<char> text,
        DateTimeOffset time,
        Func<string, bool> isMacro,
        Action<string>? declareZeroPage,
        out byte sectionAddressSize)
    {
        sectionAddressSize = 0;
        ReadOnlySpan<char> source = AssemblySyntax.WithoutComment(text).Trim();
        if (source.IsEmpty) { return ""; }
        int labelLength = AssemblySyntax.IdentifierLength(source);
        if (labelLength != 0)
        {
            ReadOnlySpan<char> name = source[..labelLength];
            ReadOnlySpan<char> rest = source[labelLength..].TrimStart();
            if (rest.StartsWith(":=", StringComparison.Ordinal))
            {
                return $"{name} = {Expression(rest[2..].ToString(), time)}";
            }

            if (rest.Length != 0 && rest[0] == '=' && (rest.Length == 1 || rest[1] != '='))
            {
                return $"{name} = {Expression(rest[1..].ToString(), time)}";
            }

            // As anywhere a directive's name is read, a parenthesis right after it starts the operand.
            if (rest.StartsWith(".set", StringComparison.OrdinalIgnoreCase)
                && (rest.Length == 4 || char.IsWhiteSpace(rest[4]) || rest[4] == '('))
            {
                return $"{name} .set {Expression(rest[4..].ToString(), time)}";
            }
        }

        string prefix = "";
        if (source[0] == ':' && (source.Length == 1 || source[1] != ':'))
        {
            prefix = ": ";
            source = source[1..].TrimStart();
        }
        else if (labelLength != 0 && labelLength < source.Length && source[labelLength] == ':')
        {
            prefix = $"{source[..(labelLength + 1)]} ";
            source = source[(labelLength + 1)..].TrimStart();
        }

        int end = AssemblySyntax.OperationLength(source);
        string operation = source[..end].ToString();
        string operand = source[end..].Trim().ToString();
        if (operation.Length == 0) { return prefix; }
        if (isMacro(operation)) { return $"{prefix}{operation} {operand}"; }

        // Only directives are matched by name, so instructions skip the uppercase copy.
        string directive = operation[0] == '.' ? operation.ToUpperInvariant() : "";
        switch (directive)
        {
            case ".SETCPU":
                string cpu = operand switch
                {
                    "\"6502\"" => "Mos6502",

                    // ca65 2.19's 65C02 is the Rockwell set: bit instructions without WAI and STP.
                    "\"65C02\"" => "Rockwell65C02",
                    "\"65SC02\"" => "65SC02",
                    "\"65816\"" => "W65C816",
                    _ => operand
                };

                return $"{prefix}.cpu {cpu}";
            case ".P02":
                return $"{prefix}.cpu {RequireEmpty(operand, "Mos6502")}";
            case ".PC02":
                return $"{prefix}.cpu {RequireEmpty(operand, "Rockwell65C02")}";
            case ".PSC02":
                return $"{prefix}.cpu {RequireEmpty(operand, "65SC02")}";
            case ".P816":
                return $"{prefix}.cpu {RequireEmpty(operand, "W65C816")}";
            case ".CODE":
                return $"{prefix}.section {RequireEmpty(operand, "CODE")}";
            case ".RODATA":
                return $"{prefix}.section {RequireEmpty(operand, "RODATA")}";
            case ".DATA":
                return $"{prefix}.section {RequireEmpty(operand, "DATA")}";
            case ".BSS":
                return $"{prefix}.section {RequireEmpty(operand, "BSS")}";
            case ".ZEROPAGE":
                return $"{prefix}.section {RequireEmpty(operand, "ZEROPAGE")}";
            case ".SEGMENT":
                return $"{prefix}.section {Segment(operand, out sectionAddressSize)}";
            case ".ORG":
                return $"{prefix}.logicalorg {Expression(operand, time)}";
            case ".RELOC":
                // An empty .logicalorg returns to the section's own address, ending a .org region.
                return operand.Length == 0 ? $"{prefix}.logicalorg" : $"{prefix}.logicalorg \"{operand}\"";
            case ".MAC":
                return $"{prefix}.macro {operand}";
            case ".ENDMAC":
                return $"{prefix}.endmacro {operand}";
            case ".ENDREP":
                return $"{prefix}.endrepeat {operand}";
            case ".IMPORT":
            case ".IMPORTZP":
                // A single-object link resolves imports only from linker-defined symbols, which are always declared.
                foreach (string name in Split(SymbolNames(operand, declareZeroPage, directive == ".IMPORTZP")))
                {
                    if (!AssemblySyntax.IsPlainIdentifier(name))
                    {
                        throw new AssemblyError(0, $"Invalid imported symbol '{name}'.");
                    }
                }

                return prefix;
            case ".EXPORT":
            case ".EXPORTZP":
                return $"{prefix}.export {SymbolNames(operand)}";
            case ".GLOBAL":
            case ".GLOBALZP":
                // A .global name exports a source definition or describes a linker import.
                return $"{prefix}.global {SymbolNames(operand, declareZeroPage, directive == ".GLOBALZP")}";
            case ".MACPACK":
                // ca65 builds its macro packages in; here they are the cc65 asminc files on the include path.
                return AssemblySyntax.IsPlainIdentifier(operand)
                    ? $"{prefix}.include \"{operand.ToLowerInvariant()}.mac\""
                    : throw new AssemblyError(0, ".macpack requires a package name.");

            case ".ADDR":
            case ".BYTE":
            case ".WORD":
            case ".DWORD":
            case ".DBYT":
            case ".FARADDR":
            case ".RES":
            case ".ALIGN":
            case ".IF":
            case ".ELSEIF":
                return $"{prefix}{operation} {Expressions(operand, time, first: 0)}";
            case ".REPEAT":
                return $"{prefix}{operation} {Expressions(operand, time, first: 0, last: 0)}";
            case ".INCBIN":
                return $"{prefix}{operation} {Expressions(operand, time, first: 1)}";
            case ".ASSERT":
                return $"{prefix}.assert {Assertion(operand, time)}";
        }

        if (operation[0] == '.') { return $"{prefix}{operation} {operand}"; }
        string normalized = operation.ToUpperInvariant();
        if (normalized is "MVN" or "MVP")
        {
            List<string> banks = Split(operand);
            if (banks.Count == 2)
            {
                return $"{prefix}{operation} {MoveBank(banks[0], time)},{MoveBank(banks[1], time)}";
            }
        }

        string instruction = Instruction(operand, time);
        if (normalized == "JMP" && instruction.StartsWith('[')) { operation = "JML"; }
        return $"{prefix}{operation} {instruction}";
    }

    private static string MoveBank(string operand, DateTimeOffset time) =>
        operand.StartsWith('#') ? Expression(operand[1..], time) : $".bankbyte({Expression(operand, time)})";

    private static string RequireEmpty(string operand, string replacement) =>
        operand.Length == 0 ? replacement : $"\"{operand}\"";

    private static string SymbolNames(string operand, Action<string>? declareZeroPage = null, bool zeroPage = false)
    {
        List<string> names = Split(operand);
        for (int index = 0; index < names.Count; index++)
        {
            int colon = names[index].IndexOf(':');
            bool direct = zeroPage;
            if (colon >= 0)
            {
                string size = names[index][(colon + 1)..].Trim().ToLowerInvariant();
                if (size is not ("zp" or "zeropage" or "absolute" or "abs" or "direct"))
                {
                    throw new AssemblyError(0, "Unsupported symbol address size.");
                }

                direct = size is "zp" or "zeropage" or "direct";
                names[index] = names[index][..colon].Trim();
            }

            if (direct && AssemblySyntax.IsPlainIdentifier(names[index])) { declareZeroPage?.Invoke(names[index]); }
        }

        return string.Join(", ", names);
    }

    private static string Segment(string operand, out byte size)
    {
        size = 0;
        if (!AssemblySyntax.IsStringLiteral(operand))
        {
            // An address-size suffix only describes how ca65 sizes symbols; the linker type still governs placement.
            int close = operand.Length > 1 && operand[0] == '"' ? operand.IndexOf('"', 1) : -1;
            string suffix = close < 0 ? "" : operand[(close + 1)..].Trim();
            if (suffix.Length < 2 || suffix[0] != ':') { return operand; }
            string name = suffix[1..].Trim();
            size = name.ToUpperInvariant() switch
            {
                "ZEROPAGE" or "DIRECT" => 1,
                "ABSOLUTE" => 2,
                _ => throw new AssemblyError(0, $"Unsupported segment address size '{name}'.")
            };

            operand = operand[..(close + 1)];
        }

        return operand[1..^1];
    }

    private static string Assertion(string operand, DateTimeOffset time)
    {
        List<string> parts = Split(operand);
        if (parts.Count is < 1 or > 3)
        {
            throw new AssemblyError(0, ".assert requires an expression, severity and message.");
        }

        string expression = Expression(parts[0], time);
        if (parts.Count == 1) { return expression; }

        // ca65's warning severities are not yet mapped to the assembler's warnings, so they fail like errors when the
        // condition is false.
        string severity = parts[1].ToLowerInvariant();
        return severity is not ("error" or "warning" or "lderror" or "ldwarning")
            ? throw new AssemblyError(0, $"Unknown .assert severity '{parts[1]}'.")
            : parts.Count == 3 ? $"{expression}, {parts[2]}" : expression;
    }

    private static string Instruction(string operand, DateTimeOffset time)
    {
        string text = operand;
        if (text.Length == 0 || text.Equals("a", StringComparison.OrdinalIgnoreCase)) { return text; }
        if (text[0] == '#') { return $"#{Expression(text[1..], time)}"; }
        string width = "";
        if (text.Length > 2 && text[1] == ':' && text[2] != ':' && text[0] is 'a' or 'A' or 'z' or 'Z' or 'f' or 'F')
        {
            width = text[0] is 'f' or 'F' ? "l:" : text[..2];
            text = text[2..].TrimStart();
        }

        if (text.Length != 0 && text[0] is '(' or '[')
        {
            char opening = text[0];
            char closing = opening == '(' ? ')' : ']';
            int close = Close(text, opening, closing);
            string inner = text[1..close];
            string after = text[(close + 1)..].Trim();
            List<string> parts = Split(inner);
            bool indexedY = after.Length > 1 && after[0] == ',' && after.AsSpan(1).Trim().Equals("y", StringComparison.OrdinalIgnoreCase);
            if (parts.Count == 1 && (after.Length == 0 || indexedY))
            {
                return $"{width}{opening}{Expression(inner, time)}{closing}{(indexedY ? ",y" : "")}";
            }

            if (opening == '('
                && parts.Count == 2
                && ((after.Length == 0 && parts[1].Equals("x", StringComparison.OrdinalIgnoreCase))
                    || (indexedY && parts[1].Equals("s", StringComparison.OrdinalIgnoreCase))))
            {
                return $"{width}({Expression(parts[0], time)},{parts[1]}){(indexedY ? ",y" : "")}";
            }

            // A leading group is indirect addressing, not expression grouping.
            throw new AssemblyError(0, "Illegal addressing mode.");
        }

        List<string> items = Split(text);
        for (int index = 0; index < items.Count; index++)
        {
            bool register = index != 0 && index == items.Count - 1 && items[index] is "x" or "X" or "y" or "Y";
            if (!register) { items[index] = Expression(items[index], time); }
        }

        return width + string.Join(", ", items);
    }

    private static string Expressions(string operand, DateTimeOffset time, int first, int last = int.MaxValue)
    {
        if (operand.Length == 0) { return operand; }
        List<string> items = Split(operand);
        for (int index = first; index < items.Count && index <= last; index++)
        {
            if (!AssemblySyntax.IsStringLiteral(items[index]))
            {
                items[index] = Expression(items[index], time);
            }
        }

        return string.Join(", ", items);
    }

    private static string Expression(string text, DateTimeOffset time)
    {
        string trimmed = text.Trim();

        // Text this translator cannot read is left for the native evaluator to diagnose.
        return trimmed.Length == 0 ? trimmed : Ca65Expression.Translate(trimmed, time) ?? trimmed;
    }

    private static int Close(string text, char opening, char closing)
    {
        int depth = 0;
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (character is '"' or '\'')
            {
                int close = text.IndexOf(character, index + 1);
                if (close < 0) { break; }
                index = close;
            }
            else if (character == opening)
            {
                depth++;
            }
            else if (character == closing && --depth == 0)
            {
                return index;
            }
        }

        throw new AssemblyError(0, opening == '(' ? "Unbalanced parentheses." : "Unbalanced brackets.");
    }

    /// <summary>
    ///  Splits comma-delimited ca65 operands without splitting quoted or grouped text.
    /// </summary>
    /// <param name="text">The operand list.</param>
    /// <param name="stringEscapes">Whether double-quoted strings can contain escaped characters.</param>
    /// <returns>Trimmed operand strings.</returns>
    internal static List<string> Split(string text, bool stringEscapes = false)
    {
        List<string> items = [];
        if (string.IsNullOrWhiteSpace(text)) { return items; }
        int depth = 0;
        int start = 0;
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (character is '"' or '\'')
            {
                int close = AssemblySyntax.ClosingQuote(text, index + 1, character, stringEscapes);
                if (close < 0) { break; }
                index = close;
            }
            else if (character is '(' or '[')
            {
                depth++;
            }
            else if (character is ')' or ']')
            {
                depth--;
            }
            else if (character == ',' && depth == 0)
            {
                items.Add(Trimmed(text, start, index));
                start = index + 1;
            }
        }

        items.Add(Trimmed(text, start, text.Length));
        return items;
    }

    /// <summary>
    ///  Gets part of a string without its surrounding whitespace, allocating only when that differs from the string.
    /// </summary>
    /// <param name="text">The whole string.</param>
    /// <param name="start">The first character of the part.</param>
    /// <param name="end">The end of the part, exclusive.</param>
    /// <returns>The trimmed part.</returns>
    private static string Trimmed(string text, int start, int end)
    {
        while (start < end && char.IsWhiteSpace(text[start])) { start++; }
        while (end > start && char.IsWhiteSpace(text[end - 1])) { end--; }
        return start == 0 && end == text.Length ? text : text[start..end];
    }
}
