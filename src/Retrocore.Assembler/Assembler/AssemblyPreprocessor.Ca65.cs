// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

internal sealed partial class AssemblyPreprocessor
{
    private const int Ca65Cpu65816 = 82;
    private Ca65State? _ca65State;
    private bool _stringEscapes;
    private Action<string>? _declareCa65ZeroPageImport;

    private void DeclareCa65ZeroPageImport(string name) =>
        (_project.Ca65ZeroPageImports ??= [with(StringComparer.Ordinal)]).Add(name);

    private Ca65State Ca65 => _ca65State ??= new() { Cpu = Ca65CpuNumber(_cpu ?? _options.Cpu) };

    /// <summary>
    ///  Gets ca65's <c>.cpu</c> value for a CPU name: the instruction-set bits its <c>.ifp*</c> tests compare.
    /// </summary>
    /// <param name="name">A native <c>.cpu</c> name, in any case.</param>
    /// <returns>The value, which is 0 for a CPU outside the 6502 family, such as the Z80 or the 8080.</returns>
    private static int Ca65CpuNumber(string? name) =>
        name switch
        {
            _ when string.Equals(name, "65SC02", StringComparison.OrdinalIgnoreCase) => 18,
            _ when string.Equals(name, "Ncr65C02", StringComparison.OrdinalIgnoreCase) => 18,
            _ when string.Equals(name, "Rockwell65C02", StringComparison.OrdinalIgnoreCase) => 50,
            _ when string.Equals(name, "Wdc65C02", StringComparison.OrdinalIgnoreCase) => 4146,
            _ when string.Equals(name, "W65C816", StringComparison.OrdinalIgnoreCase) => Ca65Cpu65816,
            _ when string.Equals(name, "M50740", StringComparison.OrdinalIgnoreCase) => 514,
            _ when string.Equals(name, "Z80", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "R800", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "M6800", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "M6801", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "HD6301", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "M6809", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "HD6309", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "I8080", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "I8085", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "M68000", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "M68030", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "TMS9900", StringComparison.OrdinalIgnoreCase) => 0,
            _ when string.Equals(name, "GPL", StringComparison.OrdinalIgnoreCase) => 0,
            _ => 2
        };

    private bool PrepareCa65(
        ref Line original,
        ref ReadOnlyMemory<char> text,
        ref ReadOnlySpan<char> label,
        ref ReadOnlySpan<char> op,
        ref ReadOnlySpan<char> operand)
    {
        if (!NeedsCa65Expansion(text.Span, label, op, operand)) { return false; }
        bool active = _conditions.Count == 0 || _conditions[^1].Active;
        original = new(text, original.Location, original.Dialect);
        if (Ca65Definition(op, operand, active)) { return true; }
        if (!active)
        {
            InactiveDefinedConditional(ref original, ref text, ref label, ref op, ref operand);
            return false;
        }

        _nameAmbiguity = null;
        ReadOnlyMemory<char> defined = _ca65State is { Defines.Count: > 0 }
            ? ExpandCa65Definitions(AssemblySyntax.AsString(text)).AsMemory()
            : text;

        ReadOnlyMemory<char> expanded = ExpandCa65Functions(defined);
        if (!expanded.Equals(text))
        {
            original = new(expanded, original.Location, original.Dialect);
            text = expanded;

            // A label before a conditional directive that a definition spells belongs to the label, as on the
            // directive written out.
            Split(text.Span, out label, out op, out operand);
            if (IsConditionalDirective(op))
            {
                DirectiveLabel(ref original, ref text, ref label, ref op, ref operand);
            }
        }

        if ((op.IsEmpty || op[0] != '.') && _ca65State?.Types.Count is not > 0)
        {
            ThrowNameAmbiguity();
            return false;
        }

        string operation = op.ToString().ToUpperInvariant();

        // A function such as .defined or .sizeof of a name two used scopes define has no one answer: an error on
        // the line, or for a condition, where it is tested, so that the condition still opens.
        if (operation is ".IF" or ".ELSEIF" || IsCa65Condition(operation))
        {
            _conditionAmbiguity = _nameAmbiguity;
            _nameAmbiguity = null;
        }

        ThrowNameAmbiguity();
        if (operation == ".CHARMAP")
        {
            List<string> args = Ca65Frontend.Split(operand.ToString());
            if (args.Count != 2) { throw new AssemblyError(0, ".charmap requires source and destination bytes."); }
            long from = Ca65Value(args[0]);
            long to = Ca65Value(args[1]);
            if (from is < 0 or > 255 || to is < 0 or > 255)
            {
                throw new AssemblyError(0, "Character-map values must fit in a byte.");
            }

            Ca65.Characters[(int)from] = (byte)to;
            Ca65.CharactersChanged = true;
            return true;
        }

        if (operation is ".ERROR" or ".FATAL") { throw new AssemblyError(0, Ca65String(operand.ToString())); }
        if (operation == ".WARNING")
        {
            _project.Warnings.Add(new(Ca65String(operand.ToString()), original.Location, Retrocore.Documentation.DocumentationRules.UserWarning));
            return true;
        }

        if (operation is ".OUT" or ".DEBUGINFO" or ".LIST") { return true; }
        if (operation == ".SMART")
        {
            if (!_nativeSyntax)
            {
                Ca65.Smart = operand.ToString().ToUpperInvariant() switch
                {
                    "" or "+" or "ON" => true,
                    "-" or "OFF" => false,
                    _ => throw new AssemblyError(0, ".smart expects ON or OFF.")
                };
            }

            return true;
        }

        if (operation == ".FEATURE")
        {
            if (operand.Equals("string_escapes", StringComparison.OrdinalIgnoreCase))
            {
                _stringEscapes = true;
                return true;
            }

            return operand.Equals("ubiquitous_idents", StringComparison.OrdinalIgnoreCase)
                ? true
                : throw new AssemblyError(0, $"Unsupported {(_nativeSyntax ? "native" : "ca65")} feature '{operand}'.");
        }

        if (operation is ".IFREF" or ".IFNREF")
        {
            throw new AssemblyError(0, "Reference-dependent conditionals are unsupported.");
        }

        if (IsDirective(op)) { return false; }
        bool typeOpening = operation is ".STRUCT" or ".UNION" or ".ENUM";
        if ((typeOpening || _ca65State?.Types.Count > 0) && Ca65TypeLine(original)) { return true; }
        if (operation == ".PROC" && !label.IsEmpty)
        {
            Emit(original, WithColon(label));
            text = WithPrefix(".proc ", operand).AsMemory();
            Split(text.Span, out label, out op, out operand);
        }

        if (operation == ".TAG")
        {
            List<string> args = Ca65Frontend.Split(operand.ToString());
            long? knownSize = args.Count is 1 or 2 ? Ca65Size(args[0]) : null;
            if (knownSize is not { } size)
            {
                ThrowNameAmbiguity();
                throw new AssemblyError(0, ".tag requires a known type.");
            }

            long count = args.Count == 1 ? 1 : Ca65Value(args[1]);
            if (count < 0) { throw new AssemblyError(0, ".tag count must be nonnegative."); }
            long total = checked(size * count);
            if (!label.IsEmpty)
            {
                string labelName = label.ToString();
                Ca65.Sizes[ConstantQualified(_constantScope, labelName)] = total;
                text = $"{labelName}: .res {total}".AsMemory();
            }
            else
            {
                text = $".res {total}".AsMemory();
            }

            Split(text.Span, out label, out op, out operand);
        }
        else if (operation is ".BYTE" or ".BYT" or ".ASCIIZ" or ".LOBYTES" or ".HIBYTES"
            || (_nativeSyntax && operation == ".ASCII"))
        {
            text = MapCa65Data(AssemblySyntax.AsString(text)).AsMemory();
            Split(text.Span, out label, out op, out operand);
        }

        return false;
    }

    /// <summary>
    ///  Reads a conditional directive that a text definition spells, on a line in an inactive block, so that the
    ///  block's nesting is kept.
    /// </summary>
    /// <param name="original">The line, replaced by its definitions' text when that is a conditional directive.</param>
    /// <param name="text">The line's text, replaced with <paramref name="original"/>.</param>
    /// <param name="label">The line's label as written, updated if replaced.</param>
    /// <param name="operation">The line's operation as written, updated if replaced.</param>
    /// <param name="operand">The line's operand as written, updated if replaced.</param>
    /// <remarks>
    ///  <para>
    ///   An inactive line is otherwise not expanded. ca65 expands text definitions everywhere, so with
    ///   <c>.define If .if</c>, an <c>If</c> in a skipped block opens a conditional there, and an <c>.elseif</c> a
    ///   definition spells can choose its branch. Only definitions are expanded, not functions, and only a line that
    ///   then is a conditional directive changes; a definition that cannot be expanded leaves the line as written.
    ///  </para>
    /// </remarks>
    private void InactiveDefinedConditional(
        ref Line original,
        ref ReadOnlyMemory<char> text,
        ref ReadOnlySpan<char> label,
        ref ReadOnlySpan<char> operation,
        ref ReadOnlySpan<char> operand)
    {
        // Only a definition in the operation's place can make the line a conditional directive.
        // A definition with parameters may be called with its arguments in parentheses, as IFX(1).
        ReadOnlySpan<char> name = operation[..AssemblySyntax.IdentifierLength(operation)];
        if (_ca65State is not { Defines.Count: > 0 } state || name.IsEmpty) { return; }
        if ((state.DefineLengths & LengthBit(name.Length)) == 0) { return; }
        if (!ContainsByText(state.Defines, name)) { return; }
        string expanded;
        try
        {
            expanded = ExpandCa65Definitions(AssemblySyntax.AsString(text));
        }
        catch (Exception exception) when (exception is AssemblyError or OverflowException)
        {
            return;
        }

        Split(expanded.AsSpan(), out ReadOnlySpan<char> expandedLabel, out ReadOnlySpan<char> directive, out ReadOnlySpan<char> expandedOperand);
        if (!IsConditionalDirective(directive)) { return; }
        original = new(expanded, original.Location, original.Dialect);
        text = original.Text;
        label = expandedLabel;
        operation = directive;
        operand = expandedOperand;

        // A label before it is read as on the directive written out: split off, and not defined in a skipped block.
        DirectiveLabel(ref original, ref text, ref label, ref operation, ref operand);
    }

    private static bool IsConditionalDirective(ReadOnlySpan<char> operation) =>
        operation.Equals(".if", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".elseif", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".else", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".endif", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ifdef", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ifndef", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ifblank", StringComparison.OrdinalIgnoreCase)
            || IsCa65Condition(operation);

    private bool NeedsCa65Expansion(
        ReadOnlySpan<char> text,
        ReadOnlySpan<char> label,
        ReadOnlySpan<char> operation,
        ReadOnlySpan<char> operand)
    {
        if (_ca65State is { } state)
        {
            // Only a line that names a definition or contains a quoted string needs the definition or character map.
            if (state.Types.Count != 0
                || (state.Defines.Count != 0 && MentionsDefinition(text, state))
                || (state.CharactersChanged && text.IndexOfAny('"', '\'') >= 0))
            {
                return true;
            }
        }

        if (operand.IndexOfAny('.', '\'') >= 0
            || operand.IndexOf("CPU_", StringComparison.Ordinal) >= 0
            || (_stringEscapes
                && operand.IndexOf('\\') >= 0
                && (operation.Equals(".byte", StringComparison.OrdinalIgnoreCase)
                    || operation.Equals(".byt", StringComparison.OrdinalIgnoreCase))))
        {
            return true;
        }

        if (operation.IsEmpty || operation[0] != '.') { return false; }
        bool labelOnProcedure = !label.IsEmpty && operation.Equals(".proc", StringComparison.OrdinalIgnoreCase);
        return labelOnProcedure || IsCa65Condition(operation) || IsCa65Metadata(operation);
    }

    private static bool IsCa65Metadata(ReadOnlySpan<char> operation) =>
        operation.Equals(".struct", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".union", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".enum", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".define", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".undefine", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".charmap", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ascii", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".asciiz", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".byt", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".lobytes", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".hibytes", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".tag", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".out", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".warning", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".error", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".fatal", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".feature", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".debuginfo", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".list", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".smart", StringComparison.OrdinalIgnoreCase)
            || operation.StartsWith(".ident", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ifref", StringComparison.OrdinalIgnoreCase)
            || operation.Equals(".ifnref", StringComparison.OrdinalIgnoreCase);
}
