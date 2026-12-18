// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

// Parses and encodes the TMS 9900's ext fields in the syntax Format writes.
public sealed partial class Tms9900ExtensionCodec
{
    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers are the workspace registers <c>R0</c>-<c>R15</c>, in any case.
    ///  </para>
    /// </remarks>
    public override bool IsRegister(ReadOnlySpan<char> text) => TryGetRegister(text, out _);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A general operand is <c>Rn</c>, <c>*Rn</c>, <c>*Rn+</c>, <c>@address</c> or <c>@address(Rn)</c> with n 1 to
    ///   15, since R0 cannot index (§3.5.1 note 2). An immediate and a jump's target are an expression alone.
    ///  </para>
    /// </remarks>
    public override bool TryParse(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        text = Trim(text);
        operand = default;
        error = null;
        if (text.IsEmpty)
        {
            error = "Expected an operand.";
            return false;
        }

        if (!IsGeneral(fieldClass))
        {
            operand = new() { FieldClass = fieldClass, Expression = text };
            return true;
        }

        ReadOnlySpan<char> span = text.Span;
        if (TryGetRegister(span, out int register))
        {
            operand = new() { FieldClass = fieldClass, Bits = (RegisterMode << 4) | (uint)register };
            return true;
        }

        if (span[0] == '*')
        {
            bool increment = span[^1] == '+';
            ReadOnlySpan<char> name = span[1..(increment ? ^1 : ^0)].Trim();
            if (!TryGetRegister(name, out register))
            {
                error = $"Expected a register after '*', as *R1 or *R1+, not '{text}'.";
                return false;
            }

            uint mode = increment ? IncrementMode : IndirectMode;
            operand = new() { FieldClass = fieldClass, Bits = (mode << 4) | (uint)register };
            return true;
        }

        if (span[0] != '@')
        {
            error = $"Expected R0-R15, *Rn, *Rn+, @address or @address(Rn), not '{text}'.";
            return false;
        }

        ReadOnlyMemory<char> expression = Trim(text[1..]);
        register = 0;
        ReadOnlySpan<char> body = expression.Span;
        int open = body.LastIndexOf('(');
        if (open > 0 && body[^1] == ')' && TryGetRegister(body[(open + 1)..^1].Trim(), out int index))
        {
            if (index == 0)
            {
                error = "R0 cannot index an address.";
                return false;
            }

            register = index;
            expression = Trim(expression[..open]);
        }

        if (expression.IsEmpty)
        {
            error = $"Expected an address after '@', not '{text}'.";
            return false;
        }

        operand = new()
        {
            FieldClass = fieldClass,
            Bits = (AddressMode << 4) | (uint)register,
            Expression = expression
        };

        return true;
    }

    /// <inheritdoc/>
    public override int GetSize(in ExtensionOperand operand) => Size(operand.FieldClass, operand.Bits);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An address or an immediate is a word, signed or not (-<c>$8000</c> to <c>$FFFF</c>). A jump's target must be
    ///   an even distance of -128 to 127 words from the next instruction.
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
        bits = operand.Bits;
        error = null;
        if (operand.FieldClass == Jump)
        {
            if (value is < short.MinValue or > ushort.MaxValue)
            {
                error = $"The jump target {value} is not a 16-bit address.";
                return false;
            }

            // The program counter wraps, so a jump near $FFFF reaches the bottom of memory.
            long distance = (short)(ushort)(value - extensionAddress);
            if ((distance & 1) != 0 || distance < -256 || distance > 254)
            {
                ushort target = (ushort)value;
                error = $"The jump to ${target:X4} is out of range: it must be an even distance of -256 to 254 bytes.";
                return false;
            }

            bits = (uint)(distance / 2) & 0xFF;
            return true;
        }

        if (Size(operand.FieldClass, operand.Bits) == 0)
        {
            return true;
        }

        if (value is < short.MinValue or > ushort.MaxValue)
        {
            error = $"The value {value} does not fit in a word.";
            return false;
        }

        destination[0] = (byte)(value >> 8);
        destination[1] = (byte)value;
        return true;
    }

    private static bool TryGetRegister(ReadOnlySpan<char> text, out int register)
    {
        register = 0;
        if (text.Length is < 2 or > 3 || (text[0] is not ('R' or 'r')))
        {
            return false;
        }

        foreach (char digit in text[1..])
        {
            if (!char.IsAsciiDigit(digit))
            {
                return false;
            }

            register = (register * 10) + (digit - '0');
        }

        // No leading zero, so R01 is a symbol.
        return register <= 15 && (text.Length == 2 || text[1] != '0');
    }

    private static ReadOnlyMemory<char> Trim(ReadOnlyMemory<char> text)
    {
        ReadOnlySpan<char> span = text.Span;
        int start = 0;
        int end = span.Length;
        while (start < end && char.IsWhiteSpace(span[start]))
        {
            start++;
        }

        while (end > start && char.IsWhiteSpace(span[end - 1]))
        {
            end--;
        }

        return text[start..end];
    }
}
