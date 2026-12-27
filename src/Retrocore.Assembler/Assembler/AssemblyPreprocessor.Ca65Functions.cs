// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
#if !NET
using System.Runtime.InteropServices;
#endif

namespace Retrocore.Assembler;

internal sealed partial class AssemblyPreprocessor
{
    private ReadOnlyMemory<char> ExpandCa65Functions(ReadOnlyMemory<char> text, int depth = 0, bool expression = false)
    {
        ReadOnlySpan<char> source = text.Span;
        if (depth >= _options.MaximumMacroDepth)
        {
            throw new AssemblyError(0, "Maximum ca65 function nesting exceeded.");
        }

        if (source.IndexOf('.') < 0 && (_nativeSyntax || !source.Contains("CPU_", StringComparison.Ordinal)))
        {
            return text;
        }

        StringBuilder? result = null;
        int copied = 0;
        AssemblyNameReferences cursor = new(text, stringEscapes: _stringEscapes);
        while (cursor.MoveNext())
        {
            int start = cursor.Start;
            if (start < copied) { continue; }
            ReadOnlySpan<char> word = cursor.Current.Span;
            // ca65 predefines its CPU symbols; native sources may define their own names.
            bool cpu = !_nativeSyntax
                && (word.StartsWith("CPU_", StringComparison.Ordinal) || word.StartsWith("::CPU_", StringComparison.Ordinal));

            if (word[0] != '.' && !cpu) { continue; }

            string? replacement = null;
            int end = start + word.Length;
            int opening = end;
            while (opening < source.Length && char.IsWhiteSpace(source[opening])) { opening++; }
            if (word[0] == '.' && opening < source.Length && source[opening] == '(')
            {
                end = Ca65FunctionEnd(source, opening);
                ReadOnlyMemory<char> argumentText = text[(opening + 1)..(end - 1)];
                ReadOnlyMemory<char> expanded = ExpandCa65Functions(argumentText, depth + 1, expression: true);
                string args = AssemblySyntax.AsString(expanded);
                replacement = Ca65Function(word.ToString().ToLowerInvariant(), args);
                if (replacement is null && !argumentText.Span.SequenceEqual(expanded.Span))
                {
#if NET
                    replacement = $"{source.Slice(start, opening + 1 - start)}{args})";
#else
                    replacement = source[start..(opening + 1)].ToString() + args + ")";
#endif
                }
            }
            else if (!_nativeSyntax
                && word.Equals(".cpu", StringComparison.OrdinalIgnoreCase)
                && (expression || !source[..start].Trim().IsEmpty))
            {
                replacement = Ca65.Cpu.ToString();
            }
            else if (cpu)
            {
                replacement = CpuConstant(word[0] == ':' ? word[2..] : word);
            }

            if (replacement is null) { continue; }
            result ??= new(text.Length);
            AppendRange(result, text, copied, start - copied);
            result.Append(replacement);
            copied = end;
        }

        if (result is null) { return text; }
        AppendRange(result, text, copied, text.Length - copied);
        return result.ToString().AsMemory();
    }

    private static void AppendRange(StringBuilder builder, ReadOnlyMemory<char> text, int start, int length)
    {
#if NET
        builder.Append(text.Span.Slice(start, length));
#else
        if (MemoryMarshal.TryGetString(text, out string? owner, out int offset, out _))
        {
            builder.Append(owner, offset + start, length);
        }
        else
        {
            builder.Append(text.Span.Slice(start, length).ToString());
        }
#endif
    }

    // ca65 predefines these symbols; the values were read from ca65 itself, so a new CPU only needs a new row.
    private static string? CpuConstant(ReadOnlySpan<char> name) => name switch
    {
        "CPU_ISET_NONE" or "CPU_NONE" => "1",
        "CPU_ISET_6502" or "CPU_6502" => "2",
        "CPU_ISET_6502X" => "4",
        "CPU_ISET_6502DTV" => "8",
        "CPU_ISET_65SC02" => "16",
        "CPU_ISET_65C02" => "32",
        "CPU_ISET_65816" => "64",
        "CPU_ISET_SWEET16" or "CPU_SWEET16" => "128",
        "CPU_ISET_HUC6280" => "256",
        "CPU_ISET_M740" => "512",
        "CPU_ISET_4510" => "1024",
        "CPU_ISET_45GS02" => "2048",
        "CPU_ISET_W65C02" => "4096",
        "CPU_ISET_65CE02" => "8192",
        "CPU_6502X" => "6",
        "CPU_6502DTV" => "10",
        "CPU_65SC02" => "18",
        "CPU_65C02" => "50",
        "CPU_65816" => "82",
        "CPU_HUC6280" => "306",
        "CPU_M740" => "514",
        "CPU_4510" => "9250",
        "CPU_45GS02" => "11298",
        "CPU_W65C02" => "4146",
        "CPU_65CE02" => "8226",
        _ => null
    };

    private string? Ca65Function(string name, string args)
    {
        switch (name)
        {
            case ".defined":
            case ".def":
                if (!AssemblySyntax.IsIdentifier(args.Trim()))
                {
                    throw new AssemblyError(0, ".defined requires one identifier.");
                }

                // As in ca65, only symbols count; .definedmacro tests macros.
                return _defined.Contains(ConstantName(args.Trim())) ? "1" : "0";
            case ".definedmacro":
                return AssemblySyntax.IsPlainIdentifier(args.Trim())
                    ? _macros.ContainsKey(args.Trim()) ? "1" : "0"
                    : throw new AssemblyError(0, ".definedmacro requires one macro name.");

            case ".sizeof":
                return Ca65Size(args.Trim()) is { } size ? size.ToString() : null;
            case ".sprintf":
                return Sprintf(args);
            case ".max":
            case ".min":
                return MinMax(name, args);
            case ".loword":
                return $"(({args}) & $FFFF)";
            case ".hiword":
                return $"((({args}) >> 16) & $FFFF)";
            case ".referenced":
            case ".ref":
                throw new AssemblyError(0, "Reference-dependent functions are unsupported.");
            case ".concat":
            case ".ident":
            case ".strlen":
            case ".string":
                Ca65.NumberLookup ??= Ca65TryValue;
                return Ca65Expression.StringFunction(name, args, Ca65.NumberLookup);
        }

        return Ca65TokenFunction(name, args);
    }

    private static string Ca65String(string value) =>
        value.Length >= 2 && value[0] is '"' or '\'' && value[^1] == value[0]
            ? value[1..^1] : throw new AssemblyError(0, "Expected a ca65 string.");


    private int Ca65FunctionEnd(ReadOnlySpan<char> text, int opening)
    {
        int depth = 1;
        int end = opening + 1;
        while (end < text.Length && depth != 0)
        {
            char character = text[end++];
            if (character is '\'' or '"')
            {
                int close = AssemblySyntax.ClosingQuote(text, end, character, _stringEscapes);
                end = close < 0 ? text.Length : close + 1;
            }
            else if (character == '(')
            {
                depth++;
            }
            else if (character == ')')
            {
                depth--;
            }
        }

        return depth == 0 ? end : throw new AssemblyError(0, "Unterminated ca65 function or definition argument.");
    }

    private string MapCa65Data(string text)
    {
        Split(text, out ReadOnlySpan<char> label, out ReadOnlySpan<char> op, out ReadOnlySpan<char> operand);
        string operation = op.ToString().ToUpperInvariant();
        bool stringsOnly = operation is ".ASCII" or ".ASCIIZ";
        bool escapes = _stringEscapes && (stringsOnly || operation is ".BYTE" or ".BYT");
        List<string> bytes = [];
        List<string> items = Ca65Frontend.Split(operand.ToString(), escapes);
        if (stringsOnly && items.Count == 0) { throw new AssemblyError(0, $"{op} requires strings."); }
        foreach (string item in items)
        {
            if (_nativeSyntax && item.Length is 2 or > 3 && item[0] == '\'' && item[^1] == '\'')
            {
                // A native character literal is one character, as on the unpreprocessed path.
                throw new AssemblyError(0, ExpressionEvaluator.CharacterLiteralMessage);
            }

            if (item.Length != 0 && item[0] == '"' && (escapes || operation == ".ASCII"))
            {
                int close = AssemblySyntax.ClosingQuote(item, 1, '"', escapes);
                if (close < 0) { throw new AssemblyError(0, "Unterminated string literal."); }
                if (close != item.Length - 1)
                {
                    throw new AssemblyError(0, "Expected one string literal per operand.");
                }

                AddStringBytes(bytes, item.AsSpan(1, close - 1), escapes);
            }
            else if (operation != ".ASCII" && item.Length >= 2 && item[0] is '"' or '\'' && item[^1] == item[0])
            {
                AddStringBytes(bytes, item.AsSpan(1, item.Length - 2), escapes: false);
            }
            else if (stringsOnly)
            {
                throw new AssemblyError(0, $"{op} requires strings.");
            }
            else if (operation is ".LOBYTES" or ".HIBYTES")
            {
                string expression = _nativeSyntax ? item : Ca65Expression.Translate(item, _options.BuildTime) ?? item;
                bytes.Add(operation == ".LOBYTES" ? $"<({expression})" : $">({expression})");
            }
            else
            {
                bytes.Add(item);
            }
        }

        if (operation == ".ASCIIZ") { bytes.Add("0"); }
        if (bytes.Count == 0) { return label.IsEmpty ? "" : $"{label}:"; }
        string data = string.Join(", ", bytes);
        return label.IsEmpty ? $" .byte {data}" : $"{label}: .byte {data}";
    }

    private void AddStringBytes(List<string> bytes, ReadOnlySpan<char> characters, bool escapes)
    {
        for (int index = 0; index < characters.Length; index++)
        {
            char character = characters[index];
            if (escapes && character == '\\') { character = ReadStringEscape(characters, ref index); }
            if (character > 255) { throw new AssemblyError(0, "Strings require byte characters."); }
            bytes.Add(Ca65.Characters[character].ToString());
        }
    }

    private static char ReadStringEscape(ReadOnlySpan<char> text, ref int index)
    {
        if (++index >= text.Length) { throw new AssemblyError(0, "Incomplete string escape."); }
        char escape = text[index];
        if (escape == 'x')
        {
            if (index + 2 >= text.Length || HexValue(text[index + 1]) is < 0 || HexValue(text[index + 2]) is < 0)
            {
                throw new AssemblyError(0, "A \\x string escape requires two hexadecimal digits.");
            }

            int value = HexValue(text[index + 1]) * 16 + HexValue(text[index + 2]);
            index += 2;
            return (char)value;
        }

        return escape switch
        {
            '\\' or '"' or '\'' => escape,
            '0' => '\0',
            'a' => '\a',
            'b' => '\b',
            'f' => '\f',
            'n' => '\n',
            'r' => '\r',
            't' => '\t',
            'v' => '\v',
            _ => throw new AssemblyError(0, $"Unknown string escape '\\{escape}'.")
        };
    }

    private static int HexValue(char digit) => digit switch
    {
        >= '0' and <= '9' => digit - '0',
        >= 'A' and <= 'F' => digit - 'A' + 10,
        >= 'a' and <= 'f' => digit - 'a' + 10,
        _ => -1
    };
}
