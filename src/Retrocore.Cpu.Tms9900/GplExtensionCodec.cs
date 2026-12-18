// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  Reads and writes GPL's operands: the general operands GS and GD, immediates, GROM addresses and BR's and BS's
///  13-bit addresses (GPL Programmer's Guide, May 1979, Tables 3.1 and 3.2).
/// </summary>
/// <remarks>
///  <para>
///   A general operand's first byte gives its form (Table 3.2). Form I, <c>0aaaaaaa</c>, is one of the first 128 bytes
///   of CPU RAM. Otherwise the byte is <c>1XVI</c> and four address bits: X adds an index, a byte after the address
///   that names the CPU RAM byte whose value is added; V=1 addresses VDP RAM rather than CPU RAM; I=1 reads the
///   address from CPU RAM, indirectly. Address bits other than <c>1111</c> are the top of a 12-bit address whose low
///   byte follows (forms II and III); <c>1111</c> is followed by a 16-bit address (forms IV and V). CPU RAM addresses
///   are offsets in CPU RAM as the interpreter keeps it, shown as they are encoded.
///  </para>
///  <para>
///   The classes: <c>general</c>; <c>source</c> and <c>source2</c>, format 1's GS, a general operand when the opcode's
///   S bit is 0 and an immediate of one byte or two when it is 1; <c>byte</c>, a one-byte immediate; <c>label</c>, B's
///   and CALL's two-byte GROM address; <c>table</c>, COINC's GROM table address; <c>branch</c>, BR's and BS's address,
///   five opcode bits above the next byte, within the 8K that holds the opcode (§4.2.1-4.2.2); <c>count</c>, MOVE's
///   byte count, a two-byte immediate when N is 1 and a GS when it is 0; and <c>move</c>, MOVE's source, a GS when C is
///   1 and a two-byte GROM address when it is 0 (Table 3.2, format 9).
///  </para>
/// </remarks>
public sealed partial class GplExtensionCodec : ExtensionWordCodec
{
    private const byte General = 0;
    private const byte Source = 1;
    private const byte Source2 = 2;
    private const byte Byte = 3;
    private const byte Label = 4;
    private const byte Branch = 5;
    private const byte Count = 6;
    private const byte Move = 7;
    private const byte Table = 8;

    private GplExtensionCodec()
    {
    }

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static GplExtensionCodec Instance { get; } = new();

    // What a field holds once its class and opcode bits are known: a general operand, a one- or two-byte immediate,
    // a two-byte GROM target, BR's 13-bit target, MOVE's GROM source, or COINC's GROM table.
    private const byte OperandKind = 0;
    private const byte Immediate8Kind = 1;
    private const byte Immediate16Kind = 2;
    private const byte LabelKind = 3;
    private const byte BranchKind = 4;
    private const byte GromKind = 5;
    private const byte TableKind = 6;

    /// <inheritdoc/>
    public override int? RequiredAddressBits => 16;

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        ArgumentNullException.ThrowIfNull(name);
        (bool known, fieldClass) = name switch
        {
            "general" => (true, General),
            "source" => (true, Source),
            "source2" => (true, Source2),
            "byte" => (true, Byte),
            "label" => (true, Label),
            "branch" => (true, Branch),
            "count" => (true, Count),
            "move" => (true, Move),
            "table" => (true, Table),
            _ => (false, (byte)0)
        };

        return known;
    }

    /// <inheritdoc/>
    public override bool IsValid(byte fieldClass, uint bits) => true;

    private static byte KindOf(byte fieldClass, uint bits) => fieldClass switch
    {
        Source => bits == 1 ? Immediate8Kind : OperandKind,
        Source2 or Count => bits == 1 ? Immediate16Kind : OperandKind,
        Byte => Immediate8Kind,
        Label => LabelKind,
        Branch => BranchKind,
        Move => bits == 1 ? OperandKind : GromKind,
        Table => TableKind,
        _ => OperandKind
    };

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        byte kind = KindOf(fieldClass, bits);
        if (kind != OperandKind)
        {
            size = kind is Immediate8Kind or BranchKind ? 1 : 2;
            return extension.Length >= size;
        }

        if (extension.IsEmpty)
        {
            size = 1;
            return false;
        }

        size = OperandSize(extension[0]);
        return extension.Length >= size;
    }

    // A general operand's length from its first byte: form I is one byte; II two and IV three, each one more indexed.
    private static int OperandSize(byte first)
    {
        if ((first & 0x80) == 0)
        {
            return 1;
        }

        int size = (first & 0x0F) == 0x0F ? 3 : 2;
        return (first & 0x40) != 0 ? size + 1 : size;
    }

    // A general operand's address, as encoded.
    private static uint OperandAddress(ReadOnlySpan<byte> extension)
    {
        byte first = extension[0];
        if ((first & 0x80) == 0)
        {
            return first;
        }

        return (first & 0x0F) == 0x0F
            ? (uint)((extension[1] << 8) | extension[2])
            : (uint)(((first & 0x0F) << 8) | extension[1]);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A general operand gives its address as encoded, without its index; an immediate its value; the others their
    ///   GROM address.
    ///  </para>
    /// </remarks>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress) =>
        KindOf(fieldClass, bits) switch
        {
            Immediate8Kind => extension[0],
            Immediate16Kind or LabelKind or GromKind or TableKind => Word(extension),
            BranchKind => ((extensionAddress - 1) & 0xE000) | ((bits & 0x1F) << 8) | extension[0],
            _ => OperandAddress(extension)
        };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   B's, CALL's, BR's and BS's GROM addresses are targets, and MOVE's GROM source and COINC's table addresses. A
    ///   general operand addresses CPU or VDP RAM, not GROM, so it gives none.
    ///  </para>
    /// </remarks>
    public override ExtensionReference GetReference(byte fieldClass, uint bits) => KindOf(fieldClass, bits) switch
    {
        LabelKind or BranchKind => ExtensionReference.Target,
        GromKind or TableKind => ExtensionReference.Address,
        _ => ExtensionReference.None
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   General operands are <c>@$7D</c>, <c>*$07D</c>, <c>@$07D($10)</c>, <c>RAM($380)</c>, <c>RAM(@$07D)</c> and
    ///   <c>RAM($0380($10))</c>: the address has two hexadecimal digits in form I, three in forms II and III and four
    ///   in forms IV and V, so the text assembles back to the same form. A one-byte immediate is <c>$12</c>, a two-byte
    ///   one <c>#$1234</c>, a GROM address or COINC's table <c>$6000</c>, and MOVE's GROM source <c>ROM($6000)</c>.
    ///  </para>
    /// </remarks>
    public override void Format(
        byte fieldClass,
        uint bits,
        ReadOnlySpan<byte> extension,
        uint extensionAddress,
        Span<char> buffer,
        ref int length)
    {
        switch (KindOf(fieldClass, bits))
        {
            case Immediate8Kind:
                AppendHex(buffer, ref length, extension[0], 2);
                return;
            case Immediate16Kind:
                buffer[length++] = '#';
                AppendHex(buffer, ref length, Word(extension), 4);
                return;
            case LabelKind:
            case BranchKind:
            case TableKind:
                AppendHex(buffer, ref length, Decode(fieldClass, bits, extension, extensionAddress), 4);
                return;
            case GromKind:
                Append(buffer, ref length, "ROM(");
                AppendHex(buffer, ref length, Word(extension), 4);
                buffer[length++] = ')';
                return;
        }

        FormatOperand(extension, buffer, ref length);
    }

    private static void FormatOperand(ReadOnlySpan<byte> extension, Span<char> buffer, ref int length)
    {
        byte first = extension[0];
        uint address = OperandAddress(extension);
        if ((first & 0x80) == 0)
        {
            buffer[length++] = '@';
            AppendHex(buffer, ref length, address, 2);
            return;
        }

        bool vdp = (first & 0x20) != 0;
        bool indirect = (first & 0x10) != 0;
        bool indexed = (first & 0x40) != 0;
        int digits = (first & 0x0F) == 0x0F ? 4 : 3;
        if (vdp)
        {
            Append(buffer, ref length, "RAM(");
            if (indirect)
            {
                buffer[length++] = '@';
            }
        }
        else
        {
            buffer[length++] = indirect ? '*' : '@';
        }

        AppendHex(buffer, ref length, address, digits);
        if (indexed)
        {
            buffer[length++] = '(';
            AppendHex(buffer, ref length, extension[OperandSize(first) - 1], 2);
            buffer[length++] = ')';
        }

        if (vdp)
        {
            buffer[length++] = ')';
        }
    }

    private static ushort Word(ReadOnlySpan<byte> extension) => (ushort)((extension[0] << 8) | extension[1]);

    private static void Append(Span<char> buffer, ref int length, string text)
    {
        text.AsSpan().CopyTo(buffer[length..]);
        length += text.Length;
    }

    private static void AppendHex(Span<char> buffer, ref int length, uint value, int digits)
    {
        buffer[length++] = '$';
        for (int shift = (digits - 1) * 4; shift >= 0; shift -= 4)
        {
            buffer[length++] = "0123456789ABCDEF"[(int)((value >> shift) & 0xF)];
        }
    }
}
