// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Numerics;
using Retrocore.Isa;
using Text = Retrocore.Cpu.M68000.M68000OperandText;

namespace Retrocore.Cpu.M68030;

// Parses and encodes the 68030's ext fields in the syntax Format writes.
public sealed partial class M68030ExtensionCodec
{
    private const int IndexRegisterShift = 12;
    private const uint LongIndex = 1 << 11;
    private const int ScaleShift = 9;

    private const uint DisplacementMode = 0b101_000;
    private const uint IndexedMode = 0b110_000;
    private const uint ImmediateMode = 0b111_100;
    private const uint AbsoluteShortMode = 0b111_000;
    private const uint AbsoluteLongMode = 0b111_001;
    private const uint ProgramDisplacementMode = 0b111_010;
    private const uint ProgramIndexedMode = 0b111_011;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers are the 68000's, those with a <c>Z</c> before them that an address leaves out, and the control
    ///   registers that <c>MOVEC</c> and <c>PMOVE</c> name, in any case, and the floating-point coprocessor's.
    ///  </para>
    /// </remarks>
    public override bool IsRegister(ReadOnlySpan<char> text) =>
        IsRegisterName(text)
            || TryGetBits(s_controlRegisters, text, out _)
            || TryGetBits(s_mmuRegisters, text, out _)
            || TryGetBits(s_floatControlRegisters, text, out _)
            || TryGetFloatRegister(text, out _)
            || (text is ['Z' or 'z', .. var suppressed] && IsRegisterName(suppressed));

    private static bool IsRegisterName(ReadOnlySpan<char> text) => Text.TryGetRegister(text, out _) || IsProgramCounter(text);

    private static bool IsProgramCounter(ReadOnlySpan<char> text) => text.Equals("PC", StringComparison.OrdinalIgnoreCase);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 68000's syntax is the 68030's. An index can also have a scale, as <c>D1.L*4</c>, and in brackets a
    ///   displacement with a size, <c>.W</c> or <c>.L</c>, no displacement, no base register, or a second pair of
    ///   brackets makes an address with a full extension word. A displacement with no base register is long unless it
    ///   says <c>.W</c>, and an outer displacement is a word unless it says <c>.L</c>. <c>[d.W,An]</c> and
    ///   <c>[d.W,PC]</c> are the addresses without the size, which have no extension word of this kind.
    ///  </para>
    ///  <para>
    ///   An outer displacement, a bit field's offset and width, a k-factor and the constants for several control
    ///   registers are numbers and constants defined earlier, since an operand has one expression that the assembler
    ///   evaluates.
    ///  </para>
    ///  <para>
    ///   An immediate operand of a real format is a number, as <c>#1.5</c> or <c>#-2E10</c>, or the format's bits in
    ///   hexadecimal, as <c>#$3FC00000</c>. It isn't an expression.
    ///  </para>
    /// </remarks>
    public override bool TryParse(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        text = Text.Trim(text);
        operand = default;
        if (text.IsEmpty)
        {
            error = "Expected an operand.";
            return false;
        }

        switch (kind)
        {
            case M68030OperandKind.Address or M68030OperandKind.BitField or M68030OperandKind.Packed:
                return TryParseAddress(fieldClass, text, out operand, out error);
            case M68030OperandKind.List or M68030OperandKind.ReversedList when text.Span[0] != '#':
                bool isList = Text.TryParseList(text.Span, out uint mask);
                operand = new() { FieldClass = fieldClass, Detail = mask };
                error = isList ? null : $"Expected a register list such as D0-D3/A6, not '{text}'.";
                return isList;
            case M68030OperandKind.FloatControlConstants:
                return TryParseControlConstants(fieldClass, text, out operand, out error);
            case M68030OperandKind.FunctionCode when text.Span[0] == '#':
            case M68030OperandKind.List or M68030OperandKind.ReversedList:
                operand = new() { FieldClass = fieldClass, Expression = Text.Trim(text[1..]) };
                error = operand.Expression.IsEmpty ? "Expected an expression after '#'." : null;
                return error is null;
            case M68030OperandKind.Immediate
                or M68030OperandKind.Branch
                or M68030OperandKind.BranchWord
                or M68030OperandKind.BranchLong
                or M68030OperandKind.Displacement
                or M68030OperandKind.DisplacementLong
                or M68030OperandKind.TableLevel:
                operand = new() { FieldClass = fieldClass, Expression = text };
                error = null;
                return true;
        }

        uint detail = 0;
        if (!TryParseRegisters(kind, text.Span, out uint bits, ref detail) || !IsValid(fieldClass, bits))
        {
            error = $"Expected {Describe(kind)}, not '{text}'.";
            return false;
        }

        operand = new() { FieldClass = fieldClass, Bits = bits, Detail = detail };
        error = null;
        return true;
    }

    private static string Describe(M68030OperandKind kind) => kind switch
    {
        M68030OperandKind.Register => "a data or address register",
        M68030OperandKind.RegisterPair => "two data registers, such as D0:D1",
        M68030OperandKind.TwoRegisters => "two different data registers, such as D0:D1",
        M68030OperandKind.ControlRegister => "a control register, such as VBR",
        M68030OperandKind.MmuRegister => "a register of the memory management unit, such as TC",
        M68030OperandKind.MmuTranslationRegister => "TC, TT0, TT1, SRP or CRP",
        M68030OperandKind.FunctionCode => "a function code: a number such as #5, a data register, SFC or DFC",
        M68030OperandKind.FloatRegisters => "a floating-point register or two, such as FP0,FP1",
        M68030OperandKind.FloatControlRegister => "FPCR, FPSR or FPIAR",
        M68030OperandKind.FloatControlList => "a list of control registers, such as FPCR/FPSR",
        M68030OperandKind.FloatList
            or M68030OperandKind.ReversedFloatList => "a list of floating-point registers, such as FP0-FP3/FP7",
        M68030OperandKind.CompareAndSwapPair => "two sets of registers, such as D0:D1,D2:D3,[A0]:[A1]",
        _ => "a data register"
    };

    // Operands of registers alone, whose bits are in the opcode's words; detail is CAS2's third word.
    private static bool TryParseRegisters(M68030OperandKind kind, ReadOnlySpan<char> text, out uint bits, ref uint detail)
    {
        bits = 0;
        int first;
        switch (kind)
        {
            case M68030OperandKind.Register:
                bool isRegister = Text.TryGetRegister(text, out first);
                bits = (uint)first;
                return isRegister;
            case M68030OperandKind.LowRegister or M68030OperandKind.OneRegister:
                if (!TryGetDataRegister(text, out bits)) { return false; }
                if (kind == M68030OperandKind.OneRegister) { bits |= bits << 3; }
                return true;
            case M68030OperandKind.RegisterPair or M68030OperandKind.TwoRegisters:
                if (!TryParsePair(text, out uint high, out uint low)) { return false; }
                bits = (high << 3) | low;
                return true;
            case M68030OperandKind.FloatRegisters:
                int comma = text.IndexOf(',');
                ReadOnlySpan<char> source = comma < 0 ? text : text[..comma].Trim();
                ReadOnlySpan<char> target = comma < 0 ? text : text[(comma + 1)..].Trim();
                if (!TryGetFloatRegister(source, out first) || !TryGetFloatRegister(target, out int second))
                {
                    return false;
                }

                bits = (uint)(first << 3 | second);
                return true;
            case M68030OperandKind.FloatControlRegister or M68030OperandKind.FloatControlList:
                foreach (Range part in text.Split('/'))
                {
                    if (!TryGetBits(s_floatControlRegisters, text[part].Trim(), out uint bit) || (bits & bit) != 0)
                    {
                        return false;
                    }

                    bits |= bit;
                }

                return true;
            case M68030OperandKind.FloatList or M68030OperandKind.ReversedFloatList:
                if (!TryParseFloatList(text, out bits)) { return false; }
                if (kind == M68030OperandKind.FloatList) { bits = ReverseByte(bits); }
                return true;
            case M68030OperandKind.ControlRegister:
                return TryGetBits(s_controlRegisters, text, out bits);
            case M68030OperandKind.MmuRegister or M68030OperandKind.MmuTranslationRegister:
                return TryGetBits(s_mmuRegisters, text, out bits);
            case M68030OperandKind.FunctionCode:
                if (TryGetBits(s_functionCodeRegisters, text, out bits)) { return true; }
                if (!TryGetDataRegister(text, out bits)) { return false; }
                bits |= FunctionCodeRegister;
                return true;
            case M68030OperandKind.CompareAndSwapPair:
                Span<Range> parts = stackalloc Range[3];
                if (Text.SplitTopLevel(text, parts) != parts.Length
                    || !TryParsePair(text[parts[0]], out uint compare1, out uint compare2)
                    || !TryParsePair(text[parts[1]], out uint update1, out uint update2))
                {
                    return false;
                }

                ReadOnlySpan<char> addresses = text[parts[2]].Trim();
                int colon = addresses.IndexOf(':');
                if (colon < 0
                    || !TryGetIndirect(addresses[..colon], out uint address1)
                    || !TryGetIndirect(addresses[(colon + 1)..], out uint address2))
                {
                    return false;
                }

                bits = (address1 << PairAddressShift) | (update1 << 3) | compare1;
                detail = (address2 << 12) | (update2 << 6) | compare2;
                return true;
            default:
                return false;
        }
    }

    // #1,#2,FPCR/FPSR: a constant for each register of the list, in the order of memory.
    private bool TryParseControlConstants(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        int comma = text.Span.LastIndexOf(',');
        uint unused = 0;
        uint bits = 0;
        bool isList = comma > 0
            && TryParseRegisters(M68030OperandKind.FloatControlList, text.Span[(comma + 1)..], out bits, ref unused)
            && IsValid(fieldClass, bits);

        operand = new() { FieldClass = fieldClass, Bits = bits, Qualifier = isList ? text[..comma] : default };
        error = isList && ControlConstants(operand.Qualifier).Length == BitOperations.PopCount(bits)
            ? null
            : "Expected a list of control registers, such as FPCR/FPSR, and an address, "
                + $"or a constant for each and the list, such as #1,#2,FPCR/FPSR, not '{text}'.";

        return error is null;
    }

    // The constants after each '#', or none where one is malformed.
    private static ReadOnlyMemory<char>[] ControlConstants(ReadOnlyMemory<char> text)
    {
        Span<Range> parts = stackalloc Range[3];
        int count = Text.SplitTopLevel(text.Span, parts);
        if (count > parts.Length) { return []; }
        ReadOnlyMemory<char>[] constants = new ReadOnlyMemory<char>[count];
        for (int index = 0; index < count; index++)
        {
            ReadOnlyMemory<char> part = Text.Trim(text[parts[index]]);
            if (part.Span is not ['#', _, ..]) { return []; }
            constants[index] = Text.Trim(part[1..]);
        }

        return constants;
    }

    private static bool TryGetFloatRegister(ReadOnlySpan<char> text, out int register)
    {
        bool found = text is ['F' or 'f', 'P' or 'p', >= '0' and <= '7'];
        register = found ? text[2] - '0' : 0;
        return found;
    }

    // FP0-FP3/FP7, as a mask with FP0 in bit 0.
    private static bool TryParseFloatList(ReadOnlySpan<char> text, out uint mask)
    {
        mask = 0;
        foreach (Range part in text.Split('/'))
        {
            ReadOnlySpan<char> registers = text[part];
            int dash = registers.IndexOf('-');
            ReadOnlySpan<char> from = (dash < 0 ? registers : registers[..dash]).Trim();
            if (!TryGetFloatRegister(from, out int first)) { return false; }
            int last = first;
            if (dash >= 0 && (!TryGetFloatRegister(registers[(dash + 1)..].Trim(), out last) || last < first))
            {
                return false;
            }

            mask |= (2u << last) - (1u << first);
        }

        return true;
    }

    private static bool TryGetIndirect(ReadOnlySpan<char> text, out uint register)
    {
        register = 0;
        text = text.Trim();
        if (text is not ['[', .., ']'] || !Text.TryGetRegister(text[1..^1].Trim(), out int found)) { return false; }
        register = (uint)found;
        return true;
    }

    private static bool TryGetDataRegister(ReadOnlySpan<char> text, out uint register)
    {
        bool found = Text.TryGetRegister(text.Trim(), out int number) && number < 8;
        register = found ? (uint)number : 0;
        return found;
    }

    private static bool TryParsePair(ReadOnlySpan<char> text, out uint first, out uint second)
    {
        first = 0;
        second = 0;
        int colon = text.IndexOf(':');
        return colon >= 0
            && TryGetDataRegister(text[..colon], out first)
            && TryGetDataRegister(text[(colon + 1)..], out second);
    }

    private static bool TryGetBits((string Name, uint Bits)[] registers, ReadOnlySpan<char> text, out uint bits)
    {
        foreach ((string name, uint known) in registers)
        {
            if (text.Equals(name, StringComparison.OrdinalIgnoreCase))
            {
                bits = known;
                return true;
            }
        }

        bits = 0;
        return false;
    }

    // An effective address, with a bit field's offset and width or a k-factor after it where the class has one.
    private bool TryParseAddress(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        ReadOnlyMemory<char> address = text;
        ReadOnlyMemory<char> qualifier = default;
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        uint factor = 0;
        if (kind == M68030OperandKind.Packed)
        {
            int open = text.Span.LastIndexOf('{');
            if (open <= 0 || text.Span[^1] != '}' || Text.Trim(text[(open + 1)..^1]) is not { IsEmpty: false } inner)
            {
                error = $"Expected an address and a k-factor, such as [A0]{{17}}, not '{text}'.";
                return false;
            }

            address = Text.Trim(text[..open]);
            if (TryGetDataRegister(inner.Span, out factor))
            {
                factor = FactorRegister | (factor << FactorRegisterShift);
            }
            else
            {
                qualifier = inner;
            }
        }
        else if (kind == M68030OperandKind.BitField)
        {
            int open = text.Span.LastIndexOf('{');
            if (open <= 0 || text.Span[^1] != '}' || WidthSeparator(text.Span[(open + 1)..^1]) < 0)
            {
                error = $"Expected an address and a bit field's offset and width, such as [A0]{{4:8}}, not '{text}'.";
                return false;
            }

            address = Text.Trim(text[..open]);
            qualifier = Text.Trim(text[(open + 1)..^1]);
        }

        if (address.IsEmpty || !TryParseMode(address, out M68030ParsedAddress parsed))
        {
            return Malformed(text, out error);
        }

        uint bits = parsed.Bits << QualifierBits(kind) | factor;
        if (!IsValid(fieldClass, bits))
        {
            error = $"The instruction cannot take '{text}' here.";
            return false;
        }

        if (bits == ImmediateMode && OperandSize(fieldClass) >= RealSize)
        {
            // A real number isn't an expression that the assembler evaluates.
            qualifier = parsed.Expression;
            parsed.Expression = default;
        }

        operand = new()
        {
            FieldClass = fieldClass,
            Bits = bits,
            Detail = parsed.Word,
            Expression = parsed.Expression,
            Index = parsed.Outer,
            Qualifier = qualifier
        };

        error = null;
        return true;
    }

    private static bool TryParseMode(ReadOnlyMemory<char> text, out M68030ParsedAddress address)
    {
        address = default;
        ReadOnlySpan<char> span = text.Span;
        if (span[0] == '#')
        {
            address.Bits = ImmediateMode;
            address.Expression = Text.Trim(text[1..]);
            return !address.Expression.IsEmpty;
        }

        if (Text.TryGetRegister(span, out int register))
        {
            address.Bits = (uint)register;
            return true;
        }

        bool predecrement = span[0] == '-' && Text.Trim(text[1..]).Span is ['[', ..];
        ReadOnlyMemory<char> rest = predecrement ? Text.Trim(text[1..]) : text;
        int close = rest.Span.LastIndexOf(']');
        if (rest.Span[0] != '[' || close < 0) { return false; }
        ReadOnlySpan<char> suffix = rest.Span[(close + 1)..].Trim();
        ReadOnlyMemory<char> inner = Text.Trim(rest[1..close]);

        // [An], [An]+ and -[An].
        if (Text.TryGetRegister(inner.Span, out register))
        {
            uint mode = predecrement
                ? (suffix.IsEmpty ? 4u : 0u)
                : (suffix.IsEmpty ? 2u : suffix is "+" ? 3u : 0u);

            address.Bits = (mode << 3) | (uint)(register & 7);
            return mode != 0 && register >= 8;
        }

        if (predecrement || inner.IsEmpty) { return false; }
        if (inner.Span[0] == '[') { return suffix.IsEmpty && TryParseMemoryIndirect(inner, ref address); }
        Span<Range> parts = stackalloc Range[3];
        int count = Text.SplitTopLevel(inner.Span, parts);

        // [address] and [address].W.
        if (count == 1 && !IsAddressPart(inner.Span))
        {
            bool shortAddress = suffix.Equals(".W", StringComparison.OrdinalIgnoreCase);
            address.Bits = shortAddress ? AbsoluteShortMode : AbsoluteLongMode;
            address.Expression = inner;
            return shortAddress || suffix.IsEmpty || suffix.Equals(".L", StringComparison.OrdinalIgnoreCase);
        }

        if (!suffix.IsEmpty
            || count > parts.Length
            || !TryParseParts(inner, parts[..count], ref address, out int size, out M68030AddressParts found))
        {
            return false;
        }

        bool based = (found & (M68030AddressParts.Base | M68030AddressParts.NoBase)) == M68030AddressParts.Base;
        bool indexed = (found & M68030AddressParts.Index) != 0;
        if (based && !indexed && size != LongDisplacement && !address.Expression.IsEmpty)
        {
            address.Bits = address.Bits == ProgramIndexedMode
                ? ProgramDisplacementMode
                : address.Bits - IndexedMode + DisplacementMode;

            address.Word = 0;
            return true;
        }

        // With a displacement of no size, a base and an index, the word is a brief one.
        bool brief = based
            && (found & (M68030AddressParts.Index | M68030AddressParts.NoIndex)) == M68030AddressParts.Index
            && size == 0
            && !address.Expression.IsEmpty;

        if (!brief) { Complete(ref address, size, found); }
        return true;
    }

    // [[bd,An,Xn],od] and [[bd,An],Xn,od], in which everything but one part of the inner brackets can be left out.
    private static bool TryParseMemoryIndirect(ReadOnlyMemory<char> inner, ref M68030ParsedAddress address)
    {
        int close = inner.Span.LastIndexOf(']');
        if (close < 0) { return false; }
        ReadOnlyMemory<char> before = Text.Trim(inner[1..close]);
        ReadOnlyMemory<char> after = Text.Trim(inner[(close + 1)..]);
        Span<Range> parts = stackalloc Range[3];
        int count = Text.SplitTopLevel(before.Span, parts);
        if (before.IsEmpty
            || count > parts.Length
            || !TryParseParts(before, parts[..count], ref address, out int size, out M68030AddressParts found))
        {
            return false;
        }

        uint indirection = NoDisplacement;
        if (!after.IsEmpty)
        {
            if (after.Span[0] != ',') { return false; }
            after = after[1..];
            count = Text.SplitTopLevel(after.Span, parts);
            if (count > 2) { return false; }
            int next = 0;
            if (TryParseIndex(after.Span[parts[0]].Trim(), out uint index, out bool noIndex))
            {
                if (noIndex || (found & M68030AddressParts.Index) != 0) { return false; }
                address.Word |= index;
                found |= M68030AddressParts.Index;
                indirection |= Postindexed;
                next = 1;
            }

            if (next == count - 1)
            {
                ReadOnlyMemory<char> outer = Text.Trim(after[parts[next]]);
                int outerSize = TakeSize(ref outer);
                if (outer.IsEmpty || IsAddressPart(outer.Span)) { return false; }
                indirection = (indirection & Postindexed) | (uint)(outerSize == 0 ? WordDisplacement : outerSize);
                address.Outer = outer;
            }
            else if (next != count)
            {
                return false;
            }
        }

        Complete(ref address, size, found);
        address.Word |= indirection;
        return true;
    }

    // Gives a full extension word its bits beside the index register's and the memory indirection's.
    private static void Complete(ref M68030ParsedAddress address, int size, M68030AddressParts found)
    {
        bool noBase = (found & M68030AddressParts.Base) == 0 || (found & M68030AddressParts.NoBase) != 0;
        bool noIndex = (found & M68030AddressParts.Index) == 0 || (found & M68030AddressParts.NoIndex) != 0;
        int baseSize = address.Expression.IsEmpty ? NoDisplacement : size == 0 ? LongDisplacement : size;
        address.Word |= FullFormat
            | (noBase ? (uint)SuppressBase : 0)
            | (noIndex ? (uint)SuppressIndex : 0)
            | ((uint)baseSize << BaseSizeShift);
    }

    // A displacement with its size, a base register and an index, in that order, each of which can be left out.
    private static bool TryParseParts(
        ReadOnlyMemory<char> text,
        ReadOnlySpan<Range> parts,
        ref M68030ParsedAddress address,
        out int size,
        out M68030AddressParts found)
    {
        size = 0;
        found = M68030AddressParts.None;
        address.Bits = IndexedMode;
        int next = 0;
        ReadOnlyMemory<char> first = Text.Trim(text[parts[0]]);
        if (!IsAddressPart(first.Span))
        {
            size = TakeSize(ref first);
            if (first.IsEmpty) { return false; }
            address.Expression = first;
            next++;
        }

        if (next < parts.Length && TryParseBase(text.Span[parts[next]].Trim(), out uint mode, out bool noBase))
        {
            address.Bits = mode;
            found = noBase ? M68030AddressParts.Base | M68030AddressParts.NoBase : M68030AddressParts.Base;
            next++;
        }

        if (next < parts.Length && TryParseIndex(text.Span[parts[next]].Trim(), out uint index, out bool noIndex))
        {
            address.Word = index;
            found |= noIndex ? M68030AddressParts.Index | M68030AddressParts.NoIndex : M68030AddressParts.Index;
            next++;
        }

        // A data register alone, as [D0], is a mistake for [A0] more often than it is an index without a base.
        return next == parts.Length && (parts.Length > 1 || !Text.TryGetRegister(first.Span, out int only) || only >= 8);
    }

    // Takes .W or .L from the end of a displacement.
    private static int TakeSize(ref ReadOnlyMemory<char> text)
    {
        if (text.Span is not [.., '.', var letter]) { return 0; }
        int size = letter switch
        {
            'W' or 'w' => WordDisplacement,
            'L' or 'l' => LongDisplacement,
            _ => 0
        };

        if (size != 0) { text = Text.Trim(text[..^2]); }
        return size;
    }

    // Whether a part of an address is a base or an index register, rather than a displacement.
    private static bool IsAddressPart(ReadOnlySpan<char> text) =>
        TryParseBase(text, out _, out _) || TryParseIndex(text, out _, out _);

    // An address register or the PC, or with a Z, one left out, as the mode of an indexed address.
    private static bool TryParseBase(ReadOnlySpan<char> text, out uint mode, out bool suppressed)
    {
        mode = 0;
        suppressed = text is ['Z' or 'z', ..];
        if (suppressed) { text = text[1..]; }
        if (IsProgramCounter(text))
        {
            mode = ProgramIndexedMode;
            return true;
        }

        if (!Text.TryGetRegister(text, out int register) || register < 8) { return false; }
        mode = IndexedMode | (uint)(register & 7);
        return true;
    }

    // An index register with a size, word unless it says .L, and a scale, or with a Z, one left out.
    private static bool TryParseIndex(ReadOnlySpan<char> text, out uint word, out bool suppressed)
    {
        word = 0;
        suppressed = text is ['Z' or 'z', ..];
        if (suppressed) { text = text[1..]; }
        int star = text.IndexOf('*');
        if (star >= 0)
        {
            int scale = text[(star + 1)..].Trim() switch
            {
                "1" => 0,
                "2" => 1,
                "4" => 2,
                "8" => 3,
                _ => -1
            };

            if (scale < 0) { return false; }
            word = (uint)scale << ScaleShift;
            text = text[..star].Trim();
        }

        if (text is [.., '.', var size])
        {
            if (size is 'L' or 'l') { word |= LongIndex; }
            else if (size is not ('W' or 'w')) { return false; }
            text = text[..^2];
        }

        if (!Text.TryGetRegister(text, out int register)) { return false; }
        word |= (uint)register << IndexRegisterShift;
        return true;
    }

    private static bool Malformed(ReadOnlyMemory<char> text, [NotNullWhen(returnValue: false)] out string? error)
    {
        error = $"Malformed address '{text}'.";
        return false;
    }

    /// <inheritdoc/>
    public override bool SizesByConstants => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An outer displacement, a bit field's offset and width, a k-factor and the constants for several control
    ///   registers become numbers, since the assembler evaluates one expression for an operand, an address or its base
    ///   displacement.
    ///  </para>
    /// </remarks>
    public override bool TryResolve(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        ExtensionConstants constants,
        out ReadOnlyMemory<char> resolved,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        resolved = text;
        error = null;
        if (!TryParse(fieldClass, text, out ExtensionOperand operand, out _)) { return true; }
        M68030OperandKind kind = s_classes[fieldClass & ClassMask].Kind;
        if (kind == M68030OperandKind.Packed && !operand.Qualifier.IsEmpty)
        {
            // It comes after any outer displacement, so it goes first.
            if (!TryResolvePart(text, operand.Qualifier, constants, ref resolved, out error)) { return false; }
        }
        else if (kind == M68030OperandKind.BitField)
        {
            int colon = WidthSeparator(operand.Qualifier.Span);
            if (!TryResolvePart(text, operand.Qualifier[(colon + 1)..], constants, ref resolved, out error)
                || !TryResolvePart(text, operand.Qualifier[..colon], constants, ref resolved, out error))
            {
                return false;
            }
        }
        else if (kind == M68030OperandKind.FloatControlConstants)
        {
            ReadOnlyMemory<char>[] parts = ControlConstants(operand.Qualifier);
            Array.Reverse(parts);
            foreach (ReadOnlyMemory<char> part in parts)
            {
                if (!TryResolvePart(text, part, constants, ref resolved, out error)) { return false; }
            }
        }

        return operand.Index.IsEmpty || TryResolvePart(text, operand.Index, constants, ref resolved, out error);
    }

    // The colon between a bit field's offset and width, either of which may name a constant in a
    // scope, as Field::Offset.
    private static int WidthSeparator(ReadOnlySpan<char> text)
    {
        for (int index = 0; index < text.Length; index++)
        {
            if (text[index] != ':') { continue; }
            int length = text[index..].IndexOfAnyExcept(':');
            if (length != 2) { return index; }
            index++;
        }

        return -1;
    }

    // Writes the value of a part of the original text over it. The last part is first, so that the others stay in
    // place.
    private static bool TryResolvePart(
        ReadOnlyMemory<char> original,
        ReadOnlyMemory<char> part,
        ExtensionConstants constants,
        ref ReadOnlyMemory<char> resolved,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        part = Text.Trim(part);
        error = null;
        if (TryParseNumber(part.Span, out _) || Text.TryGetRegister(part.Span, out _)) { return true; }
        if (part.IsEmpty || !constants(part, out long value))
        {
            error = $"'{part}' must be made of numbers and constants defined earlier.";
            return false;
        }

        original.Span.Overlaps(part.Span, out int start);
        string number = value.ToString(CultureInfo.InvariantCulture);
        resolved = $"{resolved[..start]}{number}{resolved[(start + part.Length)..]}".AsMemory();
        return true;
    }

    // A decimal number or a hexadecimal one after $, with a sign before it or none.
    private static bool TryParseNumber(ReadOnlySpan<char> text, out long value)
    {
        bool negative = text is ['-', ..];
        if (negative) { text = text[1..]; }
        bool parsed = text is ['$', .. var digits]
            ? long.TryParse(digits, NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out value)
            : long.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out value);

        if (negative) { value = -value; }
        return parsed;
    }

    /// <inheritdoc/>
    public override int GetSize(in ExtensionOperand operand)
    {
        M68030OperandKind kind = s_classes[operand.FieldClass & ClassMask].Kind;
        ushort mode = AddressMode(kind, operand.Bits);
        if (mode is Indexed or ProgramIndexed)
        {
            TryGetIndexSize((int)operand.Detail, out int size);
            return size;
        }

        return FixedSize(kind, operand.Bits, mode, OperandSize(operand.FieldClass));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Displacements are signed and reach as far as their bits do, measured within the 32-bit address space. A short
    ///   absolute address, and the displacement of an address without a base, may be given as its word, signed or not,
    ///   or as the address the processor extends it to. Immediates are as the 68000's.
    ///  </para>
    /// </remarks>
    public override bool TryEncode(
        in ExtensionOperand operand,
        long value,
        uint extensionAddress,
        out uint bits,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        M68030OperandKind kind = s_classes[operand.FieldClass & ClassMask].Kind;
        int operandSize = OperandSize(operand.FieldClass);
        bits = operand.Bits;
        error = null;
        if (kind is M68030OperandKind.Branch or M68030OperandKind.BranchWord or M68030OperandKind.BranchLong
            && !IsAddress(value, out error))
        {
            return false;
        }

        switch (kind)
        {
            case M68030OperandKind.Immediate:
                return Text.TryImmediate(operandSize, value, destination, out error);
            case M68030OperandKind.Branch:
                long offset = Relative(value, extensionAddress);
                if (offset is < sbyte.MinValue or > sbyte.MaxValue or 0 or -1)
                {
                    error = offset switch
                    {
                        0 => "A short branch cannot go to the next instruction; write the word branch, as BRA.W.",
                        -1 => "A short branch cannot go back one byte; write the word branch, as BRA.W.",
                        _ => $"The branch target is {offset} bytes away; a short branch reaches -128 to 127."
                    };

                    return false;
                }

                bits = (uint)offset & 0xFF;
                return true;
            case M68030OperandKind.BranchWord:
                return Text.TrySigned(Relative(value, extensionAddress), 16, "branch target", destination, out error);
            case M68030OperandKind.BranchLong:
                Text.PutLong(destination, (uint)Relative(value, extensionAddress));
                return true;
            case M68030OperandKind.Displacement:
                return Text.TrySigned(value, 16, "displacement", destination, out error);
            case M68030OperandKind.DisplacementLong:
                return Text.TrySigned(value, 32, "displacement", destination, out error);
            case M68030OperandKind.List or M68030OperandKind.ReversedList:
                uint mask = operand.Detail;
                if (!operand.Expression.IsEmpty)
                {
                    if (value is < 0 or > ushort.MaxValue)
                    {
                        error = "A register list's mask must fit 16 bits.";
                        return false;
                    }

                    mask = (uint)value;
                }

                Text.PutWord(destination, kind == M68030OperandKind.ReversedList ? Text.Reverse(mask) : mask);
                return true;
            case M68030OperandKind.FunctionCode when !operand.Expression.IsEmpty:
                if (value is < 0 or > 7)
                {
                    error = "A function code is 0 to 7.";
                    return false;
                }

                bits = FunctionCodeNumber | (uint)value;
                return true;
            case M68030OperandKind.TableLevel:
                if (value is < 1 or > 7)
                {
                    error = "The level of a test that gives a descriptor's address is 1 to 7.";
                    return false;
                }

                bits = (uint)value;
                return true;
            case M68030OperandKind.CompareAndSwapPair:
                Text.PutWord(destination, operand.Detail);
                return true;
            case M68030OperandKind.BitField:
                int colon = WidthSeparator(operand.Qualifier.Span);
                if (!TryGetFieldPart(operand.Qualifier.Span[..colon], width: false, out uint fieldOffset, out error)
                    || !TryGetFieldPart(operand.Qualifier.Span[(colon + 1)..], width: true, out uint width, out error))
                {
                    return false;
                }

                bits |= (fieldOffset << FieldBits) | width;
                break;
            case M68030OperandKind.Packed when !operand.Qualifier.IsEmpty:
                if (!TryParseNumber(operand.Qualifier.Span, out long factor) || factor is < -64 or > 63)
                {
                    error = $"A k-factor is -64 to 63 or a data register, not '{operand.Qualifier}'.";
                    return false;
                }

                bits |= (uint)factor & (FactorRegister - 1);
                break;
            case M68030OperandKind.FloatControlConstants:
                int position = 0;
                foreach (ReadOnlyMemory<char> constant in ControlConstants(operand.Qualifier))
                {
                    if (!TryParseNumber(constant.Span, out long number) || number is < int.MinValue or > uint.MaxValue)
                    {
                        error = $"A control register's constant is a number of 32 bits, not '{constant}'.";
                        return false;
                    }

                    Text.PutLong(destination[position..], unchecked((uint)number));
                    position += 4;
                }

                return true;
            case not (M68030OperandKind.Address or M68030OperandKind.Packed):
                return true;
        }

        switch (AddressMode(kind, operand.Bits))
        {
            case Displacement:
                return Text.TrySigned(value, 16, "displacement", destination, out error);
            case ProgramDisplacement:
                if (!IsAddress(value, out error)) { return false; }
                return Text.TrySigned(Relative(value, extensionAddress), 16, "target", destination, out error);
            case AbsoluteShort:
                return TryShortAddress(value, destination, out error);
            case AbsoluteLong:
                return TryLongAddress(value, destination, out error);
            case Immediate when operandSize >= RealSize:
                var format = (M68030RealFormat)(operandSize - RealSize);
                return M68030RealLiteral.TryWrite(operand.Qualifier.Span, format, destination, out error);
            case Immediate:
                return Text.TryImmediate(operandSize, value, destination, out error);
            case Indexed:
                return TryEncodeIndexed(operand, value, destination, out error);
            case ProgramIndexed:
                if ((operand.Detail & FullFormat) != 0 && (operand.Detail & SuppressBase) != 0)
                {
                    return TryEncodeIndexed(operand, value, destination, out error);
                }

                if (!operand.Expression.IsEmpty && !IsAddress(value, out error)) { return false; }
                return TryEncodeIndexed(operand, Relative(value, extensionAddress), destination, out error);
            default:
                return true;
        }
    }

    // An index word and its displacements; value is the base displacement.
    private static bool TryEncodeIndexed(
        in ExtensionOperand operand,
        long value,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        uint word = operand.Detail;
        Text.PutWord(destination, word);
        if ((word & FullFormat) == 0) { return Text.TrySigned(value, 8, "displacement", destination[1..], out error); }
        int baseSize = (int)(word >> BaseSizeShift) & 3;
        bool noBase = (word & SuppressBase) != 0;
        error = null;
        if (baseSize != NoDisplacement
            && !(baseSize == WordDisplacement
                ? noBase
                    ? TryShortAddress(value, destination[2..], out error)
                    : Text.TrySigned(value, 16, "displacement", destination[2..], out error)
                : noBase
                    ? TryLongAddress(value, destination[2..], out error)
                    : Text.TrySigned(value, 32, "displacement", destination[2..], out error)))
        {
            return false;
        }

        int outerSize = (int)word & 3;
        if (outerSize <= NoDisplacement) { return true; }
        if (!TryParseNumber(operand.Index.Span, out long outer))
        {
            error = $"'{operand.Index}' must be made of numbers and constants defined earlier.";
            return false;
        }

        return Text.TrySigned(
            outer,
            outerSize == WordDisplacement ? 16 : 32,
            "outer displacement",
            destination[(2 + DisplacementBytes(baseSize))..],
            out error);
    }

    private static bool TryShortAddress(long value, Span<byte> destination, [NotNullWhen(returnValue: false)] out string? error)
    {
        bool fits = value is >= short.MinValue and <= ushort.MaxValue or >= 0xFFFF_8000 and <= uint.MaxValue;
        if (fits) { Text.PutWord(destination, (uint)value); }
        error = fits
            ? null
            : "A short absolute address is a word (-$8000 to $FFFF) or its sign-extended address "
                + $"($FFFF8000-$FFFFFFFF), not {value}.";

        return fits;
    }

    private static bool TryLongAddress(long value, Span<byte> destination, [NotNullWhen(returnValue: false)] out string? error)
    {
        bool fits = value is >= int.MinValue and <= uint.MaxValue;
        if (fits) { Text.PutLong(destination, (uint)value); }
        error = fits ? null : "An absolute address must fit 32 bits.";
        return fits;
    }

    // A bit field's offset, 0 to 31, or width, 1 to 32, or a data register that holds it.
    private static bool TryGetFieldPart(
        ReadOnlySpan<char> text,
        bool width,
        out uint part,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = null;
        text = text.Trim();
        if (TryGetDataRegister(text, out part))
        {
            part |= FieldRegister;
            return true;
        }

        bool parsed = TryParseNumber(text, out long number);
        if (parsed && number >= (width ? 1 : 0) && number <= (width ? 32 : 31))
        {
            part = (uint)number & 31;
            return true;
        }

        error = width
            ? $"A bit field's width is 1 to 32 or a data register, not '{text}'."
            : $"A bit field's offset is 0 to 31 or a data register, not '{text}'.";

        return false;
    }

    private static bool IsAddress(long value, [NotNullWhen(returnValue: false)] out string? error)
    {
        error = value is < 0 or > uint.MaxValue ? $"The target {value} is outside the 32-bit address space." : null;
        return error is null;
    }

    // A target's distance from the extension word, which the processor adds the displacement to, within 32 bits.
    private static long Relative(long target, uint extensionAddress) => unchecked((int)((uint)target - extensionAddress));
}
