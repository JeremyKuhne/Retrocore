// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  An assembler for the Alto emulator's instructions, in the notation of the Alto's assembler, ASM.
/// </summary>
/// <remarks>
///  <para>
///   The instructions are section 3.1's of the <i>Alto Hardware Manual</i> (May 1979), written as its examples are and
///   as <see cref="AltoEmulatorDisassembler"/> writes them; the expressions are ASM's (<i>Alto Subsystems</i>, October
///   1979, ASM sections 8 and 9). A line holds any number of labels (<c>name:</c>), then one statement, then a comment
///   from <c>;</c>. A statement is one of these:
///  </para>
///  <list type="bullet">
///   <item>
///    An instruction: <c>LDA</c> and <c>STA</c> with an accumulator and an effective address, <c>JMP</c>,
///    <c>JSR</c>, <c>ISZ</c> and <c>DSZ</c> with an effective address, an arithmetic instruction (<c>ADCZL# 1 0
///    SZC</c>), <c>CYCLE n</c>, <c>JSRII</c> with an address, <c>JSRIS</c> and <c>CONVERT</c> with AC2's
///    displacement, or a parameterless instruction by the manual's name or ASM's (<c>RDRM</c>, <c>WTRM</c>,
///    <c>JMPRM</c>). Operands are separated by blanks, or by a comma and any blanks after it; a comma after a
///    blank, two commas together, or a comma at the end leave an operand empty, an error. As ASM's opcodes are,
///    these names are written in upper case or all in lower case.
///   </item>
///   <item>
///    An effective address (3.1) is <c>@</c> for indirection, then the displacement and either <c>,2</c> or
///    <c>,3</c> for a base register, or an address: page 0 when it is below 400B, as the manual's <c>JMP LABEL2</c>
///    says, otherwise relative to the instruction. An address written from <c>.</c>, the instruction's own address,
///    is always relative to it, so the disassembler's <c>.+n</c> reads back as written. A relative address outside
///    -200B to 177B of the instruction is an error. <c>,0</c> and <c>,1</c> give the displacement of page 0 or relative
///    addressing directly.
///   </item>
///   <item>
///    <c>name = expression</c> defines a symbol; <c>.LOC expression</c> sets the address of what follows (this
///    assembler's own directive: ASM's output is relocatable, and this one's is absolute); <c>.END</c> ends the
///    source.
///   </item>
///   <item>
///    Any other statement is an expression, assembled as a data word; a statement that starts with an instruction's
///    name is that instruction, even where a symbol has the name.
///   </item>
///  </list>
///  <para>
///   Numbers are octal. ASM's section 8 lists <c>"K</c>, <c>17.</c> and <c>3B10</c> among its primaries and gives only
///   <c>1B10</c>'s meaning, 40B: <c>nBm</c> is <c>n</c> with its low bit at bit <c>m</c>, bit 0 the most significant. For
///   the others this takes the customary meanings, which the section doesn't spell out: a number ending in <c>.</c> is
///   decimal and <c>"c</c> is a character's code (any but a blank, a tab or a comma as an operand, where they separate
///   operands, nor a blank or a tab ending a statement, which is trimmed). Of the operators, which the section calls
///   "most BCPL and customary assembler operators", this has <c>+</c>, <c>-</c>, <c>*</c>, <c>/</c>, <c>&amp;</c> (and)
///   and <c>!</c> (or), applied left to right with parentheses but no precedence, as ASM's are. Symbols are matched with
///   their letter case, ASM's default (section 1). A symbol is given once, by <c>=</c> and known from its line on, or as
///   a label, known everywhere; a <c>=</c> whose expression fails is reported there, once: its uses, and symbols given
///   from it, report nothing more, and a later <c>=</c> may give it.
///  </para>
/// </remarks>
public sealed partial class AltoEmulatorAssembler
{
    private const int Words = 0x10000;

    private static readonly string[] s_asmParameterless = ["JMPRM", "RDRM", "WTRM"];

    private readonly string _file;
    private readonly Dictionary<string, ushort> _labels = [];
    private readonly Dictionary<string, int> _labelLines = [];
    private readonly Dictionary<string, ushort> _symbols = [];
    private readonly HashSet<string> _lineLabels = [];
    private readonly HashSet<string> _failedSymbols = [];
    private readonly List<AltoEmulatorAssemblyDiagnostic> _diagnostics = [];
    private readonly ushort[] _words = new ushort[Words];
    private readonly int[] _lines = new int[Words];
    private readonly HashSet<int> _unplacedLocations = [];
    private bool _final;
    private int _location;
    private int _line;

    private AltoEmulatorAssembler(string file) => _file = file;

    /// <summary>
    ///  Assembles a source.
    /// </summary>
    /// <param name="source">The source text.</param>
    /// <param name="file">The source's name, for the errors.</param>
    /// <returns>The words, the labels and any errors.</returns>
    public static AltoEmulatorAssembly Assemble(string source, string file)
    {
        ArgumentNullException.ThrowIfNull(source);
        ArgumentNullException.ThrowIfNull(file);

        string[] lines = source.ReplaceLineEndings("\n").Split('\n');
        AltoEmulatorAssembler assembler = new(file);

        // The first pass places the labels, the second assembles with all of them known.
        assembler.Pass(lines);
        assembler._final = true;
        assembler.Pass(lines);
        return new AltoEmulatorAssembly(assembler._words, assembler._lines, assembler._labels, assembler._diagnostics);
    }

    private void Pass(string[] lines)
    {
        _location = 0;
        _symbols.Clear();
        _failedSymbols.Clear();
        for (_line = 1; _line <= lines.Length; _line++)
        {
            if (!Line(lines[_line - 1]))
            {
                break;
            }
        }
    }

    // Returns false at .END.
    private bool Line(string text)
    {
        string statement = StripComment(text).Trim();
        _lineLabels.Clear();
        while (TakeLabel(ref statement))
        {
        }

        if (statement.Length == 0)
        {
            return true;
        }

        int equals = statement.IndexOf('=');
        if (equals > 0 && IsSymbol(statement[..equals].Trim()))
        {
            Assignment(statement[..equals].Trim(), statement[(equals + 1)..].Trim());
            return true;
        }

        string[] parts = Parts(statement);
        string first = Predefined(parts[0]) ?? parts[0];

        switch (first)
        {
            case ".END":
                if (parts.Length != 1)
                {
                    Error(".END takes no operands.");
                }

                return false;
            case ".LOC":
                if (parts.Length != 2 || parts[1].Length == 0)
                {
                    Error(".LOC takes one expression.");
                }
                else if (Evaluate(parts[1]) is not { } location)
                {
                    // The first pass couldn't place what follows, so the labels after it would be wrong.
                    _unplacedLocations.Add(_line);
                }
                else if (_unplacedLocations.Contains(_line))
                {
                    Error($"'{parts[1]}' depends on a label placed after this .LOC.");
                }
                else
                {
                    _location = location.Value;
                }

                return true;
        }

        ushort? word = Statement(first, parts, statement);
        if (word is { } value)
        {
            Place(value);
        }

        _location = (_location + 1) & 0xFFFF;
        return true;
    }

    // The first word, then the operands. An operand left empty stays, as an empty string: an instruction reports it
    // rather than skipping it (JMP ,3 isn't JMP 3), and a data word, which is evaluated whole, doesn't use the parts
    // (a comma's code, written as a quote and a comma).
    private static string[] Parts(string statement)
    {
        int end = statement.AsSpan().IndexOfAny(' ', '\t', ',');
        if (end < 0)
        {
            return [statement];
        }

        // A comma right after the first word separates it, as a blank does.
        string operands = statement[(statement[end] == ',' ? end + 1 : end)..].Trim();
        return [statement[..end], .. OperandSeparators().Replace(operands, ",").Split(',')];
    }

    // A comma and the blanks or tabs after it, or blanks or tabs alone, separate operands; so a comma after a blank
    // leaves an operand empty.
    [GeneratedRegex(@",[ \t]*|[ \t]+")]
    private static partial Regex OperandSeparators();

    private bool TakeLabel(ref string statement)
    {
        int colon = statement.IndexOf(':');
        if (colon <= 0 || !IsSymbol(statement[..colon]))
        {
            return false;
        }

        string name = statement[..colon];
        statement = statement[(colon + 1)..].TrimStart();
        if (!_final)
        {
            _labelLines.TryAdd(name, _line);
            _labels.TryAdd(name, (ushort)_location);
        }
        else if (_lineLabels.Add(name) ? _labelLines[name] != _line : _labelLines[name] == _line)
        {
            // Once for a label from another line, and once for a second on its own line.
            Error($"'{name}' is already a label, on line {_labelLines[name]}.");
        }

        return true;
    }

    private void Assignment(string name, string expression)
    {
        if (_labels.ContainsKey(name))
        {
            Error($"'{name}' is a label.");
            return;
        }

        if (_symbols.ContainsKey(name))
        {
            Error($"'{name}' is already defined.");
            return;
        }

        if (Evaluate(expression) is { } value)
        {
            _symbols[name] = value.Value;
        }
        else if (_final)
        {
            // Its error is reported here, so its uses fail without reporting it again.
            _failedSymbols.Add(name);
        }
    }

    private void Place(ushort word)
    {
        if (!_final)
        {
            return;
        }

        if (_lines[_location] != 0)
        {
            Error($"{Convert.ToString(_location, 8)}B was already assembled, from line {_lines[_location]}.");
            return;
        }

        _words[_location] = word;
        _lines[_location] = _line;
    }

    private ushort? Statement(string first, string[] parts, string statement)
    {
        // An empty operand would otherwise be skipped, changing the instruction.
        if (parts.Contains("") && IsInstruction(first))
        {
            Error($"'{statement}' leaves an operand empty.");
            return null;
        }

        (string bare, bool indirect) = Indirect(first);
        int jump = Array.IndexOf(AltoEmulatorDisassembler.JumpFunctions, bare);
        if (jump >= 0)
        {
            return Memory(0, jump, indirect, parts.AsSpan(1));
        }

        if (bare is "LDA" or "STA")
        {
            if (parts.Length < 3)
            {
                Error($"{bare} takes an accumulator and an address.");
                return null;
            }

            if (Accumulator(parts[1]) is not { } accumulator)
            {
                return null;
            }

            return Memory(bare == "LDA" ? 1 : 2, accumulator, indirect, parts.AsSpan(2));
        }

        if (TryArithmetic(first, parts, out ushort? arithmetic))
        {
            return arithmetic;
        }

        if (TrySpecial(first, parts, out ushort? special))
        {
            return special;
        }

        // A data word; an unknown first word is an expression, so its errors say so.
        return Evaluate(statement) is { } data ? data.Value : null;
    }

    // Memory and jump groups: group, AC or JFunc, then [@]address or [@]displacement,index.
    private ushort? Memory(int group, int field, bool indirect, ReadOnlySpan<string> operands)
    {
        if (operands.Length is 0 or > 2)
        {
            Error("An effective address is an address, or a displacement and a base register.");
            return null;
        }

        string address = operands[0];
        if (address.StartsWith('@'))
        {
            if (indirect)
            {
                Error($"'{operands[0]}' is indirect twice: the mnemonic's @ already makes it so.");
                return null;
            }

            indirect = true;
            address = address[1..];
        }

        int word = (group << 13) | (field << 11) | (indirect ? 0x0400 : 0);
        if (operands.Length == 2)
        {
            if (Evaluate(operands[1]) is not { } index)
            {
                return null;
            }

            if (index.Value > 3)
            {
                Error($"'{operands[1]}' is not a base register: 0 to 3.");
                return null;
            }

            int? displacement = index.Value == 0
                ? Unsigned(address, 0xFF)
                : SignedByte(address);

            return displacement is { } value ? (ushort)(word | (index.Value << 8) | value) : null;
        }

        if (Evaluate(address) is not { } target)
        {
            return null;
        }

        int offset = (short)(ushort)(target.Value - _location);
        if (!target.Relative && target.Value < 0x100)
        {
            return (ushort)(word | target.Value);
        }

        if (offset is >= -0x80 and < 0x80)
        {
            return (ushort)(word | 0x0100 | (offset & 0xFF));
        }

        if (_final)
        {
            Error(target.Relative
                ? $"'{address}' is not within -200B to 177B of the instruction."
                : $"{Convert.ToString(target.Value, 8)}B is neither in page 0 nor within -200B to 177B of it.");
        }

        return null;
    }

    // A memory or jump group mnemonic with one @ after it (JMP@ 62, ASM section 3) is indirect.
    private static (string Bare, bool Indirect) Indirect(string name)
    {
        string bare = name.EndsWith('@') ? name[..^1] : name;
        return bare != name && (bare is "LDA" or "STA" || AltoEmulatorDisassembler.JumpFunctions.Contains(bare))
            ? (bare, true)
            : (name, false);
    }

    private static bool IsInstruction(string name)
    {
        string bare = Indirect(name).Bare;
        if (bare is "LDA" or "STA" or "CYCLE" or "JSRII" or "JSRIS" or "CONVERT"
            || AltoEmulatorDisassembler.JumpFunctions.Contains(bare))
        {
            return true;
        }

        if (AltoEmulatorDisassembler.Parameterless.Contains(name) || s_asmParameterless.Contains(name))
        {
            return true;
        }

        return ArithmeticMnemonic(name, out _, out _, out _, out _);
    }

    // An arithmetic mnemonic: the function, then the carry's and the shift's suffixes and # for no load.
    private static bool ArithmeticMnemonic(
        string mnemonic,
        out int function,
        out int carry,
        out int shift,
        out bool noLoad)
    {
        carry = shift = 0;
        noLoad = false;
        function = mnemonic.Length < 3
            ? -1
            : Array.IndexOf(AltoEmulatorDisassembler.ArithmeticFunctions, mnemonic[..3]);

        if (function < 0)
        {
            return false;
        }

        ReadOnlySpan<char> rest = mnemonic.AsSpan(3);
        carry = Suffix(ref rest, AltoEmulatorDisassembler.Carries);
        shift = Suffix(ref rest, AltoEmulatorDisassembler.Shifts);
        noLoad = rest.StartsWith("#");
        return rest[(noLoad ? 1 : 0)..].IsEmpty;
    }

    // Returns false when the mnemonic isn't an arithmetic one; word is null after an error.
    private bool TryArithmetic(string mnemonic, string[] parts, out ushort? word)
    {
        word = null;
        if (!ArithmeticMnemonic(mnemonic, out int function, out int carry, out int shift, out bool noLoad))
        {
            return false;
        }

        if (parts.Length is < 3 or > 4)
        {
            Error($"{mnemonic} takes a source and a destination accumulator, and a skip.");
            return true;
        }

        if (Accumulator(parts[1]) is not { } source || Accumulator(parts[2]) is not { } destination)
        {
            return true;
        }

        int skip = 0;
        if (parts.Length == 4)
        {
            skip = Array.IndexOf(AltoEmulatorDisassembler.Skips, Predefined(parts[3]) ?? "");
            if (skip <= 0)
            {
                Error($"'{parts[3]}' is not a skip.");
                return true;
            }
        }

        int accumulators = (source << 13) | (destination << 11);
        int modifiers = (shift << 6) | (carry << 4) | (noLoad ? 0x8 : 0) | skip;
        word = (ushort)(0x8000 | accumulators | (function << 8) | modifiers);
        return true;
    }

    private static int Suffix(ref ReadOnlySpan<char> rest, string[] names)
    {
        for (int i = 1; i < names.Length; i++)
        {
            if (rest.StartsWith(names[i]))
            {
                rest = rest[names[i].Length..];
                return i;
            }
        }

        return 0;
    }

    // Returns false when the name isn't an S group instruction's; word is null after an error.
    private bool TrySpecial(string name, string[] parts, out ushort? word)
    {
        word = null;
        int parameterless = Array.IndexOf(AltoEmulatorDisassembler.Parameterless, name);
        if (parameterless < 0 && Array.IndexOf(s_asmParameterless, name) is int asm and >= 0)
        {
            // ASM's JMPRM, RDRM and WTRM, 61010B-61012B.
            parameterless = 8 + asm;
        }

        if (parameterless >= 0)
        {
            if (parts.Length != 1)
            {
                Error($"{name} takes no operands.");
                return true;
            }

            word = (ushort)(0x6200 | parameterless);
            return true;
        }

        if (name is not ("CYCLE" or "JSRII" or "JSRIS" or "CONVERT"))
        {
            return false;
        }

        if (parts.Length != 2)
        {
            Error($"{name} takes one operand.");
            return true;
        }

        word = name switch
        {
            "CYCLE" => Unsigned(parts[1], 0xF) is { } count ? (ushort)(0x6000 | count) : null,
            "JSRII" => Jsrii(parts[1]),
            _ => SignedByte(parts[1]) is { } displacement
                ? (ushort)((name == "JSRIS" ? 0x6A00 : 0x6E00) | displacement)
                : null,
        };

        return true;
    }

    private ushort? Jsrii(string address)
    {
        if (Evaluate(address) is not { } target)
        {
            return null;
        }

        int offset = (short)(ushort)(target.Value - _location);
        if (offset is >= -0x80 and < 0x80)
        {
            return (ushort)(0x6900 | (offset & 0xFF));
        }

        if (_final)
        {
            Error($"{Convert.ToString(target.Value, 8)}B is not within -200B to 177B of the instruction.");
        }

        return null;
    }

    private int? Accumulator(string text)
    {
        if (Evaluate(text) is not { } value)
        {
            return null;
        }

        if (value.Value <= 3)
        {
            return value.Value;
        }

        Error($"'{text}' is not an accumulator: 0 to 3.");
        return null;
    }

    private int? Unsigned(string text, int maximum)
    {
        if (Evaluate(text) is not { } value)
        {
            return null;
        }

        if (value.Value <= maximum)
        {
            return value.Value;
        }

        Error($"'{text}' is more than {Convert.ToString(maximum, 8)}B.");
        return null;
    }

    // A signed 8-bit displacement, -200B to 177B, as the field's bits.
    private int? SignedByte(string text)
    {
        if (Evaluate(text) is not { } value)
        {
            return null;
        }

        int signed = (short)value.Value;
        if (signed is >= -0x80 and < 0x80)
        {
            return signed & 0xFF;
        }

        Error($"'{text}' is not a displacement from -200B to 177B.");
        return null;
    }

    // ASM's opcodes and directives are predefined in upper case and all in lower case (section 9).
    private static string? Predefined(string name)
    {
        string upper = name.ToUpperInvariant();
        return name == upper || name == name.ToLowerInvariant() ? upper : null;
    }

    private static bool IsSymbol(string text)
    {
        if (text.Length == 0 || !(char.IsAsciiLetter(text[0]) || text[0] == '$'))
        {
            return false;
        }

        return text.AsSpan(1).IndexOfAnyExcept(s_symbolCharacters) < 0;
    }

    private static string StripComment(string text)
    {
        for (int i = 0; i < text.Length; i++)
        {
            if (text[i] == '"')
            {
                i++;
            }
            else if (text[i] == ';')
            {
                return text[..i];
            }
        }

        return text;
    }

    private void Error(string message)
    {
        if (_final)
        {
            _diagnostics.Add(new AltoEmulatorAssemblyDiagnostic(_file, _line, message));
        }
    }
}
