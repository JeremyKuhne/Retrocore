// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using static Retrocore.Cpu.I8086.I8086OperandClass;

namespace Retrocore.Cpu.I8086;

/// <summary>
///  Reads the operands of the 8086, the 80286 and the V30: registers, the r/m operand and its displacement, immediates, jump
///  targets and far pointers (The 8086 Family User's Manual, October 1979, Tables 4-8 to 4-12).
/// </summary>
/// <remarks>
///  <para>
///   An r/m operand's bits are mod, then r/m. A mod of 3 is a register; otherwise r/m picks the base and index
///   registers, and mod the displacement after the opcode: none, a signed byte or a word. With a mod of 0 the r/m that
///   would be <c>[BP]</c> is instead a word's offset alone. <c>I8086Isa.txt</c> names each class, as
///   <see cref="I8086OperandClass"/> lists them.
///  </para>
///  <para>
///   The set's addresses are the ones on the bus, of 20 bits, or of 24 for the 80286. A jump within the segment adds
///   its displacement to the address after it, so its target is right unless IP wraps around the segment's 64K, where
///   the processor stays in the segment and the target shown is 64K away. A far target is its segment's paragraph and
///   its offset, which isn't so in the 80286's protected mode, where the first word selects a descriptor.
///  </para>
/// </remarks>
public sealed partial class I8086ExtensionCodec : ExtensionWordCodec
{
    private const uint ByteDisplacementMode = 1;
    private const uint WordDisplacementMode = 2;
    private const uint RegisterMode = 3;

    // Mod 0's r/m for an offset alone, in place of [BP].
    private const uint DirectAddress = 6;

    // CS's number, which the 80286 can't load.
    private const uint CodeSegment = 1;

    // The class names, in I8086OperandClass's order.
    private static readonly string[] s_classes =
    [
        "reg8", "reg16", "segment", "rm8", "rm16", "byte-rm", "word-rm", "memory", "address8", "address16", "imm8",
        "signed8", "imm16", "short", "near", "far", "other16", "load-segment"
    ];

    private static readonly string[] s_byteRegisters = ["AL", "CL", "DL", "BL", "AH", "CH", "DH", "BH"];
    private static readonly string[] s_wordRegisters = ["AX", "CX", "DX", "BX", "SP", "BP", "SI", "DI"];
    private static readonly string[] s_segments = ["ES", "CS", "SS", "DS"];

    // The base and index registers by r/m.
    private static readonly string[] s_bases = ["BX+SI", "BX+DI", "BP+SI", "BP+DI", "SI", "DI", "BP", "BX"];

    private readonly int _addressBits;
    private readonly uint _addressMask;

    private I8086ExtensionCodec(int addressBits)
    {
        _addressBits = addressBits;
        _addressMask = (1u << addressBits) - 1;
    }

    /// <summary>
    ///  Gets the codec of the 8086 and 8088, whose addresses have 20 bits.
    /// </summary>
    public static I8086ExtensionCodec Instance { get; } = new(20);

    /// <summary>
    ///  Gets the codec of the 80286, whose addresses have 24 bits.
    /// </summary>
    public static I8086ExtensionCodec I80286 { get; } = new(24);

    /// <inheritdoc/>
    public override int? RequiredAddressBits => _addressBits;

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Array.IndexOf(s_classes, name);
        fieldClass = (byte)Math.Max(index, 0);
        return index >= 0;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory alone rejects a mod of 3, a register, and a register other than <c>AX</c> and a segment register
    ///   that is loaded reject <c>AX</c> and <c>CS</c>.
    ///  </para>
    /// </remarks>
    public override bool IsValid(byte fieldClass, uint bits) => (I8086OperandClass)fieldClass switch
    {
        Memory => Mode(bits) != RegisterMode,
        OtherWordRegister => bits != 0,
        LoadedSegment => bits != CodeSegment,
        _ => true
    };

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        size = (I8086OperandClass)fieldClass switch
        {
            ByteOperand or WordOperand or SizedByteOperand or SizedWordOperand or Memory => DisplacementSize(bits),
            Immediate8 or SignedImmediate8 or Short => 1,
            ByteAddress or WordAddress or Immediate16 or Near => 2,
            Far => 4,
            _ => 0
        };

        return extension.Length >= size;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A jump's or call's target is its address, an immediate its value, with its sign extended where the
    ///   processor extends it, and memory its displacement or offset. A register, or memory without a displacement, is
    ///   its bits.
    ///  </para>
    /// </remarks>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress) =>
        unchecked((I8086OperandClass)fieldClass switch
        {
            Immediate8 => extension[0],
            SignedImmediate8 => (ushort)(sbyte)extension[0],
            ByteAddress or WordAddress or Immediate16 => Word(extension),
            Short => (extensionAddress + 1 + (uint)(sbyte)extension[0]) & _addressMask,
            Near => (extensionAddress + 2 + (uint)(short)Word(extension)) & _addressMask,
            Far => (((uint)Word(extension[2..]) << 4) + Word(extension)) & _addressMask,
            ByteOperand or WordOperand or SizedByteOperand or SizedWordOperand or Memory => DisplacementSize(bits) switch
            {
                1 => (ushort)(sbyte)extension[0],
                2 => Word(extension),
                _ => bits
            },
            _ => bits
        });

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory gives an offset only, in the segment that a register holds, so it is no static address.
    ///  </para>
    /// </remarks>
    public override ExtensionReference GetReference(byte fieldClass, uint bits) => (I8086OperandClass)fieldClass switch
    {
        Short or Near => ExtensionReference.Target,
        Far => ExtensionReference.Address,
        _ => ExtensionReference.None
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory is in brackets, as <c>[BX+SI]</c>, <c>[BP-$04]</c>, <c>[DI+$1234]</c> and <c>[$1234]</c>, after
    ///   <c>BYTE</c> or <c>WORD</c> where nothing else gives its size. A displacement byte has a sign and two digits and
    ///   a displacement word four digits, so the text says which one it is; so do <c>$05</c> or <c>-$05</c> for an
    ///   immediate byte that is extended to a word, and <c>$0005</c> for the word.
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
        I8086OperandClass operand = (I8086OperandClass)fieldClass;
        switch (operand)
        {
            case ByteRegister:
                Append(buffer, ref length, s_byteRegisters[bits]);
                break;
            case WordRegister or OtherWordRegister:
                Append(buffer, ref length, s_wordRegisters[bits]);
                break;
            case Segment or LoadedSegment:
                Append(buffer, ref length, s_segments[bits]);
                break;
            case ByteAddress or WordAddress:
                buffer[length++] = '[';
                AppendHex(buffer, ref length, Word(extension), 4);
                buffer[length++] = ']';
                break;
            case Immediate8:
                AppendHex(buffer, ref length, extension[0], 2);
                break;
            case SignedImmediate8:
                int number = (sbyte)extension[0];
                if (number < 0) { buffer[length++] = '-'; }
                AppendHex(buffer, ref length, (uint)Math.Abs(number), 2);
                break;
            case Immediate16:
                AppendHex(buffer, ref length, Word(extension), 4);
                break;
            case Short or Near:
                AppendHex(buffer, ref length, Decode(fieldClass, bits, extension, extensionAddress), _addressBits / 4);
                break;
            case Far:
                AppendHex(buffer, ref length, Word(extension[2..]), 4);
                buffer[length++] = ':';
                AppendHex(buffer, ref length, Word(extension), 4);
                break;
            default:
                AppendOperand(buffer, ref length, operand, bits, extension);
                break;
        }
    }

    // A register, or memory in brackets.
    private static void AppendOperand(
        Span<char> buffer,
        ref int length,
        I8086OperandClass operand,
        uint bits,
        ReadOnlySpan<byte> extension)
    {
        uint selection = bits & 7;
        if (Mode(bits) == RegisterMode)
        {
            bool isByte = operand is ByteOperand or SizedByteOperand;
            Append(buffer, ref length, (isByte ? s_byteRegisters : s_wordRegisters)[selection]);
            return;
        }

        if (operand is SizedByteOperand or SizedWordOperand)
        {
            Append(buffer, ref length, operand == SizedByteOperand ? "BYTE " : "WORD ");
        }

        buffer[length++] = '[';
        if (Mode(bits) == 0 && selection == DirectAddress)
        {
            AppendHex(buffer, ref length, Word(extension), 4);
        }
        else
        {
            Append(buffer, ref length, s_bases[selection]);
            switch (DisplacementSize(bits))
            {
                case 1:
                    int displacement = (sbyte)extension[0];
                    buffer[length++] = displacement < 0 ? '-' : '+';
                    AppendHex(buffer, ref length, (uint)Math.Abs(displacement), 2);
                    break;
                case 2:
                    buffer[length++] = '+';
                    AppendHex(buffer, ref length, Word(extension), 4);
                    break;
            }
        }

        buffer[length++] = ']';
    }

    private static uint Mode(uint bits) => bits >> 3;

    // The bytes of an r/m operand's displacement.
    private static int DisplacementSize(uint bits) => Mode(bits) switch
    {
        0 => (bits & 7) == DirectAddress ? 2 : 0,
        ByteDisplacementMode => 1,
        WordDisplacementMode => 2,
        _ => 0
    };

    private static ushort Word(ReadOnlySpan<byte> extension) => (ushort)(extension[0] | (extension[1] << 8));

    private static void Append(Span<char> buffer, ref int length, string text)
    {
        text.CopyTo(buffer[length..]);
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
