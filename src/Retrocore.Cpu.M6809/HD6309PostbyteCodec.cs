// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The Hitachi HD6309's postbyte fields: the MC6809's with <c>W</c> as an index register, <c>E</c>, <c>F</c> and
///  <c>W</c> as offsets, and more registers in a pair, and the operands of <c>TFM</c> and the bit instructions.
/// </summary>
/// <remarks>
///  <para>
///   The encodings follow The 6309 Book (Burke &amp; Burke), and for the register of zeros and <c>STBT</c>'s bit
///   numbers the HD63B09EP Technical Reference Guide (Simpson and DeKok). A bit instruction's postbyte has the
///   register in bits 6-7, the source's bit number in bits 3-5 and the destination's in bits 0-2, so <c>STBT</c> has
///   the register's bit where the others have memory's.
///  </para>
/// </remarks>
internal sealed class HD6309PostbyteCodec : M6809PostbyteCodec
{
    // PostbyteOperand.Detail of an offset from W, beside the MC6809's bits.
    private const int OffsetFromW = 0x80;

    private const byte NoRegister = 0xFF;

    private HD6309PostbyteCodec()
    {
    }

    /// <summary>
    ///  Gets the one instance; the codec holds no state.
    /// </summary>
    internal static new HD6309PostbyteCodec Instance { get; } = new();

    /// <inheritdoc/>
    private protected override string IndexRegisters => "X, Y, U, S, W or PCR";

    /// <inheritdoc/>
    public override bool TryGetSize(OperandFieldKind kind, ReadOnlySpan<byte> operand, out int size)
    {
        size = 0;
        if (operand.IsEmpty) { return false; }
        byte postbyte = operand[0];
        switch (kind)
        {
            case OperandFieldKind.IndexedPostbyte when WMode(postbyte) is not HD6309WMode.None and var mode:
                size = mode == HD6309WMode.Offset ? 3 : 1;
                return true;
            case OperandFieldKind.IndexedPostbyte when OffsetRegister(postbyte) is not null:
                size = 1;
                return true;
            case OperandFieldKind.RegisterPair or OperandFieldKind.RegisterOperands:
                size = 1;
                return PairRegister(postbyte >> 4) is not null && PairRegister(postbyte & 0x0F) is not null;
            case OperandFieldKind.BlockUp or OperandFieldKind.BlockDown or OperandFieldKind.BlockOut or OperandFieldKind.BlockIn:
                size = 1;
                return (postbyte >> 4) <= 4 && (postbyte & 0x0F) <= 4;
            case OperandFieldKind.BitLoad or OperandFieldKind.BitStore:
                size = 2;
                return postbyte < 0xC0;
            default:
                return base.TryGetSize(kind, operand, out size);
        }
    }

    /// <inheritdoc/>
    public override uint Decode(OperandFieldKind kind, ReadOnlySpan<byte> operand, uint nextAddress) => kind switch
    {
        OperandFieldKind.IndexedPostbyte when WMode(operand[0]) == HD6309WMode.Offset => Word(operand),
        OperandFieldKind.BitLoad or OperandFieldKind.BitStore => ByteAt(operand, 1),
        _ => base.Decode(kind, operand, nextAddress)
    };

    /// <inheritdoc/>
    public override PostbyteReference GetReference(OperandFieldKind kind, ReadOnlySpan<byte> operand) =>
        kind is OperandFieldKind.BitLoad or OperandFieldKind.BitStore
            ? PostbyteReference.Target
            : base.GetReference(kind, operand);

    /// <inheritdoc/>
    public override void Format(
        OperandFieldKind kind,
        ReadOnlySpan<byte> operand,
        uint nextAddress,
        Span<char> buffer,
        ref int length)
    {
        byte postbyte = operand[0];
        switch (kind)
        {
            case OperandFieldKind.IndexedPostbyte when WMode(postbyte) is not HD6309WMode.None and var mode:
                FormatIndexedW(mode, IsIndirect(postbyte), Word(operand), buffer, ref length);
                return;
            case OperandFieldKind.IndexedPostbyte when OffsetRegister(postbyte) is { } offset:
                bool indirect = IsIndirect(postbyte);
                if (indirect) { buffer[length++] = '['; }
                buffer[length++] = offset;
                buffer[length++] = ',';
                buffer[length++] = "XYUS"[(postbyte >> 5) & 3];
                if (indirect) { buffer[length++] = ']'; }
                return;
            case OperandFieldKind.RegisterPair or OperandFieldKind.RegisterOperands:
                M6809Postbyte.AppendLiteral(buffer, ref length, PairRegister(postbyte >> 4) ?? "?");
                buffer[length++] = ',';
                M6809Postbyte.AppendLiteral(buffer, ref length, PairRegister(postbyte & 0x0F) ?? "?");
                return;
            case OperandFieldKind.BlockUp or OperandFieldKind.BlockDown or OperandFieldKind.BlockOut or OperandFieldKind.BlockIn:
                (string first, string second) = Steps(kind);
                M6809Postbyte.AppendLiteral(buffer, ref length, PairRegister(postbyte >> 4) ?? "?");
                M6809Postbyte.AppendLiteral(buffer, ref length, first);
                buffer[length++] = ',';
                M6809Postbyte.AppendLiteral(buffer, ref length, PairRegister(postbyte & 0x0F) ?? "?");
                M6809Postbyte.AppendLiteral(buffer, ref length, second);
                return;
            case OperandFieldKind.BitLoad or OperandFieldKind.BitStore:
                int source = (postbyte >> 3) & 7;
                int destination = postbyte & 7;
                (int registerBit, int memoryBit) = kind == OperandFieldKind.BitLoad
                    ? (destination, source)
                    : (source, destination);

                M6809Postbyte.AppendLiteral(buffer, ref length, BitRegister(postbyte >> 6) ?? "?");
                buffer[length++] = ',';
                buffer[length++] = (char)('0' + registerBit);
                buffer[length++] = ',';
                M6809Postbyte.AppendHex(buffer, ref length, ByteAt(operand, 1), 2);
                buffer[length++] = ',';
                buffer[length++] = (char)('0' + memoryBit);
                return;
            default:
                base.Format(kind, operand, nextAddress, buffer, ref length);
                return;
        }
    }

    /// <inheritdoc/>
    public override bool HasSyntax(OperandFieldKind kind, ReadOnlySpan<char> text) =>
        kind is OperandFieldKind.BlockUp or OperandFieldKind.BlockDown or OperandFieldKind.BlockOut or OperandFieldKind.BlockIn
            ? HasBlockSyntax(kind, text)
            : base.HasSyntax(kind, text);

    /// <inheritdoc/>
    public override bool IsRegisterToken(ReadOnlySpan<char> text, int start, int length)
    {
        if (base.IsRegisterToken(text, start, length)) { return true; }
        ReadOnlySpan<char> token = text.Slice(start, length).Trim();
        ReadOnlySpan<char> before = text[..start].Trim();
        ReadOnlySpan<char> after = text[(start + length)..].Trim();

        // CC,0,FLAGS,3 and E,X or [W,Y].
        bool first = before.IsEmpty || before.Equals("[".AsSpan(), StringComparison.Ordinal);
        if (first && !after.IsEmpty && after[0] == ',')
        {
            return Is(token, "CC") || (length == 1 && OffsetMode(token[0]) != 0);
        }

        // ,W and n,W and [,--W].
        if (!Is(token, "W")) { return false; }
        before = before.TrimEnd('-').TrimEnd();
        after = after.TrimStart('+').TrimStart();
        return !before.IsEmpty && before[^1] == ',' && (after.IsEmpty || after.Equals("]".AsSpan(), StringComparison.Ordinal));
    }

    /// <inheritdoc/>
    public override bool TryParse(
        OperandFieldKind kind,
        ReadOnlyMemory<char> text,
        out PostbyteOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        switch (kind)
        {
            case OperandFieldKind.IndexedPostbyte when TryParseIndexedExtension(text, out operand, out error):
                return error is null;
            case OperandFieldKind.RegisterPair or OperandFieldKind.RegisterOperands:
                return TryParsePair(kind, text.Span, out operand, out error);
            case OperandFieldKind.BlockUp or OperandFieldKind.BlockDown or OperandFieldKind.BlockOut or OperandFieldKind.BlockIn:
                return TryParseBlock(kind, text.Span, out operand, out error);
            case OperandFieldKind.BitLoad or OperandFieldKind.BitStore:
                return TryParseBit(kind, text, out operand, out error);
            default:
                return base.TryParse(kind, text, out operand, out error);
        }
    }

    /// <inheritdoc/>
    public override int LayoutSize(in PostbyteOperand operand, bool known, long value, int fieldAddress)
    {
        if (operand.Kind is OperandFieldKind.BitLoad or OperandFieldKind.BitStore) { return 2; }
        if ((operand.Detail & OffsetFromW) == 0) { return base.LayoutSize(in operand, known, value, fieldAddress); }

        // As with the other index registers, a zero offset that is not forced is no offset.
        return known && value == 0 && !IsForced(in operand) ? 1 : 3;
    }

    /// <inheritdoc/>
    public override bool TryEncode(
        in PostbyteOperand operand,
        long value,
        int fieldAddress,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = null;
        if (operand.Kind is OperandFieldKind.BitLoad or OperandFieldKind.BitStore)
        {
            if (value is < 0 or > byte.MaxValue)
            {
                error = ByteRange;
                return false;
            }

            destination[0] = operand.Code;
            destination[1] = (byte)value;
            return true;
        }

        if ((operand.Detail & OffsetFromW) == 0)
        {
            return base.TryEncode(in operand, value, fieldAddress, destination, out error);
        }

        bool indirect = IsIndirect(in operand);
        if (destination.Length == 1)
        {
            if (value != 0)
            {
                error = "Indexed offset is no longer zero.";
                return false;
            }

            destination[0] = indirect ? (byte)0x90 : (byte)0x8F;
            return true;
        }

        if (value is < short.MinValue or > ushort.MaxValue)
        {
            error = "Indexed offset is outside the 16-bit range.";
            return false;
        }

        destination[0] = indirect ? (byte)0xB0 : (byte)0xAF;
        destination[1] = (byte)(value >> 8);
        destination[2] = (byte)value;
        return true;
    }

    /// <inheritdoc/>
    public override bool TryGetEffects(
        OperandFieldKind kind,
        byte postbyte,
        Func<string, uint> registers,
        out PostbyteEffects effects)
    {
        ArgumentNullException.ThrowIfNull(registers);
        switch (kind)
        {
            case OperandFieldKind.IndexedPostbyte when WMode(postbyte) is not HD6309WMode.None and var mode:
                uint w = registers("W");
                effects = mode is HD6309WMode.Increment or HD6309WMode.Decrement
                    ? new() { AddressRead = w, AddressWritten = w }
                    : new() { AddressRead = w };

                return true;
            case OperandFieldKind.IndexedPostbyte when OffsetRegister(postbyte) is { } offset:
                uint index = registers("XYUS"[(postbyte >> 5) & 3].ToString());
                effects = new() { AddressRead = index | registers(offset.ToString()) };
                return true;
            case OperandFieldKind.RegisterPair
                or OperandFieldKind.BlockUp
                or OperandFieldKind.BlockDown
                or OperandFieldKind.BlockOut
                or OperandFieldKind.BlockIn:
                effects = new() { First = Named(postbyte >> 4), Second = Named(postbyte & 0x0F) };
                return true;
            case OperandFieldKind.RegisterOperands:
                int source = postbyte >> 4;
                int destination = postbyte & 0x0F;
                uint first = Named(source);
                if (destination < 8 && source is 8 or 9) { first = registers("D"); }
                else if (destination < 8 && source is 14 or 15) { first = registers("W"); }
                effects = new() { First = first, Second = Named(destination) };
                return true;
            case OperandFieldKind.BitLoad or OperandFieldKind.BitStore:
                effects = new() { First = BitRegister(postbyte >> 6) is { } register ? registers(register) : 0 };
                return true;
            default:
                return base.TryGetEffects(kind, postbyte, registers, out effects);
        }

        uint Named(int code) => PairRegister(code) is { } name && name != "0" ? registers(name) : 0;
    }

    // W's modes are in the postbytes the other index registers leave: %1xx01111 and, indirect, %1xx10000.
    private static HD6309WMode WMode(byte postbyte) => postbyte switch
    {
        0x8F or 0x90 => HD6309WMode.Plain,
        0xAF or 0xB0 => HD6309WMode.Offset,
        0xCF or 0xD0 => HD6309WMode.Increment,
        0xEF or 0xF0 => HD6309WMode.Decrement,
        _ => HD6309WMode.None
    };

    // E, F or W for the postbytes that add one to X, Y, U or S; null for the others.
    private static char? OffsetRegister(byte postbyte) => (postbyte & 0x80) == 0 ? null : (postbyte & 0x0F) switch
    {
        7 => 'E',
        10 => 'F',
        14 => 'W',
        _ => null
    };

    private static int OffsetMode(char register) => register switch
    {
        'e' or 'E' => 7,
        'f' or 'F' => 10,
        'w' or 'W' => 14,
        _ => 0
    };

    private static bool IsIndirect(byte postbyte) => (postbyte & 0x10) != 0;

    private static bool IsForced(in PostbyteOperand operand) => operand.Detail >> WidthShift != OffsetFromW >> WidthShift;

    private static ushort Word(ReadOnlySpan<byte> operand) => (ushort)((ByteAt(operand, 1) << 8) | ByteAt(operand, 2));

    // Codes 12 and 13 are both a register of zeros, which 0 assembles as 12; 13 is left as data, so it keeps its byte.
    private static string? PairRegister(int code) => code switch
    {
        6 => "W",
        7 => "V",
        12 => "0",
        14 => "E",
        15 => "F",
        13 => null,
        _ => M6809Postbyte.TransferRegisterName(code)
    };

    private static byte PairCode(ReadOnlySpan<char> name)
    {
        if (name.Length == 1)
        {
            switch (name[0])
            {
                case 'w' or 'W': return 6;
                case 'v' or 'V': return 7;
                case '0': return 12;
                case 'e' or 'E': return 14;
                case 'f' or 'F': return 15;
            }
        }

        return M6809Postbyte.TryTransferRegisterCode(name, out byte code) ? code : NoRegister;
    }

    private static string? BitRegister(int code) => code switch
    {
        0 => "CC",
        1 => "A",
        2 => "B",
        _ => null
    };

    private static bool Is(ReadOnlySpan<char> text, string name) =>
        text.Equals(name.AsSpan(), StringComparison.OrdinalIgnoreCase);

    // The + or - after each of TFM's registers.
    private static (string First, string Second) Steps(OperandFieldKind kind) => kind switch
    {
        OperandFieldKind.BlockUp => ("+", "+"),
        OperandFieldKind.BlockDown => ("-", "-"),
        OperandFieldKind.BlockOut => ("+", ""),
        _ => ("", "+")
    };

    private static void FormatIndexedW(HD6309WMode mode, bool indirect, ushort offset, Span<char> buffer, ref int length)
    {
        if (indirect) { buffer[length++] = '['; }
        if (mode == HD6309WMode.Offset)
        {
            // A zero offset would assemble as ,W; > keeps its word.
            if (offset == 0) { buffer[length++] = '>'; }
            M6809Postbyte.AppendHex(buffer, ref length, offset, 4);
        }

        string register = mode switch
        {
            HD6309WMode.Increment => ",W++",
            HD6309WMode.Decrement => ",--W",
            _ => ",W"
        };

        M6809Postbyte.AppendLiteral(buffer, ref length, register);
        if (indirect) { buffer[length++] = ']'; }
    }

    // Whether the operand is one of the modes the HD6309 adds, with a null error when it is well formed; the MC6809's
    // parser takes the rest.
    private static bool TryParseIndexedExtension(ReadOnlyMemory<char> text, out PostbyteOperand operand, out string? error)
    {
        operand = default;
        error = null;
        ReadOnlyMemory<char> inner = text.Trim();
        bool indirect = M6809Postbyte.IsBracketed(inner.Span);
        if (indirect) { inner = inner[1..^1].Trim(); }
        int comma = M6809Postbyte.LastTopLevelComma(inner.Span);
        if (comma < 0) { return false; }

        ReadOnlyMemory<char> left = inner[..comma].Trim();
        ReadOnlySpan<char> right = inner.Span[(comma + 1)..].Trim();
        ReadOnlySpan<char> register = right.Trim("+-".AsSpan()).Trim();
        int offset = left.Length == 1 ? OffsetMode(left.Span[0]) : 0;
        if (!Is(register, "W"))
        {
            if (offset == 0 || !M6809Postbyte.TryIndexRegisterCode(right, out byte index)) { return false; }
            operand = Fixed(0x80 | (index << 5) | (indirect ? 0x10 : 0) | offset);
            return true;
        }

        if (right.Length != 1)
        {
            bool increment = Is(right, "W++");
            if (!left.IsEmpty)
            {
                error = "Auto-increment and auto-decrement indexed modes take no offset.";
            }
            else if (!increment && !Is(right, "--W"))
            {
                error = "W steps by two: use ,W++ or ,--W.";
            }

            operand = Fixed((increment ? 0xCF : 0xEF) + (indirect ? 1 : 0));
            return true;
        }

        if (left.IsEmpty)
        {
            operand = Fixed(indirect ? 0x90 : 0x8F);
            return true;
        }

        if (offset != 0 || left.Span is ['a' or 'A' or 'b' or 'B' or 'd' or 'D'])
        {
            error = "W takes a constant offset, not a register's.";
            return true;
        }

        if (left.Span[0] == '<')
        {
            error = "An offset from W is always 16 bits.";
            return true;
        }

        int detail = OffsetFromW | (indirect ? IndirectDetail : 0);
        if (left.Span[0] == '>')
        {
            left = left[1..].TrimStart();
            detail |= (int)M6809OffsetWidth.SixteenBit << WidthShift;
            if (left.IsEmpty)
            {
                error = "Expected an indexed offset expression.";
                return true;
            }
        }

        operand = new() { Kind = OperandFieldKind.IndexedPostbyte, Detail = (byte)detail, Expression = left };
        return true;
    }

    private static PostbyteOperand Fixed(int postbyte) =>
        new() { Kind = OperandFieldKind.IndexedPostbyte, Code = (byte)postbyte };

    private static bool TryParsePair(
        OperandFieldKind kind,
        ReadOnlySpan<char> text,
        out PostbyteOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        int comma = text.IndexOf(',');
        if (comma < 0 || text[(comma + 1)..].IndexOf(',') >= 0)
        {
            error = "Expected two registers separated by a comma, such as D,X or E,F.";
            return false;
        }

        byte first = PairCode(text[..comma].Trim());
        byte second = PairCode(text[(comma + 1)..].Trim());
        if (first == NoRegister || second == NoRegister)
        {
            error = "Unknown HD6309 register in register-pair operand.";
            return false;
        }

        operand = new() { Kind = kind, Code = (byte)((first << 4) | second) };
        error = null;
        return true;
    }

    private static bool HasBlockSyntax(OperandFieldKind kind, ReadOnlySpan<char> text)
    {
        int comma = text.IndexOf(',');
        if (comma <= 0) { return false; }
        (string first, string second) = Steps(kind);
        return HasStep(text[..comma].Trim(), first) && HasStep(text[(comma + 1)..].Trim(), second);
    }

    private static bool HasStep(ReadOnlySpan<char> text, string step)
    {
        if (!text.EndsWith(step.AsSpan(), StringComparison.Ordinal)) { return false; }
        text = text[..^step.Length];
        return text.IsEmpty || text[^1] is not ('+' or '-');
    }

    private static bool TryParseBlock(
        OperandFieldKind kind,
        ReadOnlySpan<char> text,
        out PostbyteOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        int comma = text.IndexOf(',');
        (string firstStep, string secondStep) = Steps(kind);
        byte first = comma < 0 ? NoRegister : PairCode(text[..comma].TrimEnd("+-".AsSpan()).Trim());
        byte second = comma < 0 ? NoRegister : PairCode(text[(comma + 1)..].TrimEnd("+-".AsSpan()).Trim());
        if (comma < 0 || !HasBlockSyntax(kind, text) || first > 4 || second > 4)
        {
            error = $"Expected two of D, X, Y, U and S, such as X{firstStep},Y{secondStep}.";
            return false;
        }

        operand = new() { Kind = kind, Code = (byte)((first << 4) | second) };
        error = null;
        return true;
    }

    private static bool TryParseBit(
        OperandFieldKind kind,
        ReadOnlyMemory<char> text,
        out PostbyteOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        error = "Expected a register, its bit, a direct-page address and its bit, such as A,7,FLAGS,2.";
        int last = M6809Postbyte.LastTopLevelComma(text.Span);
        if (last < 0) { return false; }
        ReadOnlySpan<char> head = text.Span[..last];
        int first = head.IndexOf(',');
        int second = first < 0 ? -1 : head[(first + 1)..].IndexOf(',') + first + 1;
        if (second <= first) { return false; }

        ReadOnlySpan<char> register = head[..first].Trim();
        int code = Is(register, "CC") ? 0 : Is(register, "A") ? 1 : Is(register, "B") ? 2 : -1;
        if (code < 0)
        {
            error = "A bit instruction's register is CC, A or B.";
            return false;
        }

        int registerBit = BitNumber(head[(first + 1)..second]);
        int memoryBit = BitNumber(text.Span[(last + 1)..]);
        if (registerBit < 0 || memoryBit < 0)
        {
            error = "A bit number is a digit from 0 to 7.";
            return false;
        }

        // The address is always in the direct page, so < says nothing more.
        ReadOnlyMemory<char> address = text[(second + 1)..last].Trim();
        if (!address.IsEmpty && address.Span[0] == '<') { address = address[1..].TrimStart(); }
        if (address.IsEmpty) { return false; }
        (int source, int destination) = kind == OperandFieldKind.BitLoad
            ? (memoryBit, registerBit)
            : (registerBit, memoryBit);

        operand = new() { Kind = kind, Code = (byte)((code << 6) | (source << 3) | destination), Expression = address };
        error = null;
        return true;
    }

    private static int BitNumber(ReadOnlySpan<char> text)
    {
        text = text.Trim();
        return text.Length == 1 && text[0] is >= '0' and <= '7' ? text[0] - '0' : -1;
    }
}
