// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  Reads and writes the TMS 9900's ext fields: general operands and the address words they take, immediates and
///  jump displacements (TMS 9900 Microprocessor Data Manual, May 1976, §3.2 and §3.5).
/// </summary>
/// <remarks>
///  <para>
///   A general operand's bits are its two mode bits, T, above its four register bits (§3.5.1): mode 0 is the
///   workspace register <c>Rn</c>, 1 <c>*Rn</c>, 3 <c>*Rn+</c>, and 2 an address in the word after the instruction,
///   <c>@address</c> with register 0 (symbolic) or <c>@address(Rn)</c> indexed by any other. The other classes are
///   <c>immediate</c>, a word after the instruction; <c>jump</c>, the signed count of words in an opcode's low
///   byte from the next instruction (§3.2.7); and <c>vector</c>, BLWP's general operand, which addresses the new WP
///   and PC rather than code, so it gives no code address.
///  </para>
/// </remarks>
public sealed partial class Tms9900ExtensionCodec : ExtensionWordCodec
{
    private const byte General = 0;
    private const byte Immediate = 1;
    private const byte Jump = 2;

    // A general operand that addresses BLWP's two-word vector, the new WP then the new PC: no code address.
    private const byte Vector = 3;

    private const uint RegisterMode = 0;
    private const uint IndirectMode = 1;
    private const uint AddressMode = 2;
    private const uint IncrementMode = 3;

    private Tms9900ExtensionCodec()
    {
    }

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static Tms9900ExtensionCodec Instance { get; } = new();

    /// <inheritdoc/>
    public override int? RequiredAddressBits => 16;

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        ArgumentNullException.ThrowIfNull(name);
        (bool known, fieldClass) = name switch
        {
            "general" => (true, General),
            "immediate" => (true, Immediate),
            "jump" => (true, Jump),
            "vector" => (true, Vector),
            _ => (false, (byte)0)
        };

        return known;
    }

    /// <inheritdoc/>
    public override bool IsValid(byte fieldClass, uint bits) => true;

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        size = Size(fieldClass, bits);
        return extension.Length >= size;
    }

    // Whether a class takes the general addressing modes: general operands and BLWP's vector.
    private static bool IsGeneral(byte fieldClass) => fieldClass is General or Vector;

    private static int Size(byte fieldClass, uint bits) => fieldClass switch
    {
        Immediate => 2,
        Jump => 0,
        _ => (bits >> 4) == AddressMode ? 2 : 0
    };

    /// <inheritdoc/>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress) =>
        fieldClass switch
        {
            Immediate => Word(extension),
            Jump => (extensionAddress + (uint)(2 * (sbyte)bits)) & 0xFFFF,
            _ => (bits >> 4) == AddressMode ? Word(extension) : bits
        };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A jump's target, and a symbolic operand's address; an indexed address depends on its register, so it is
    ///   no static address. BLWP's vector is none either: the code it calls is at the vector's second word.
    ///  </para>
    /// </remarks>
    public override ExtensionReference GetReference(byte fieldClass, uint bits) => fieldClass switch
    {
        Jump => ExtensionReference.Target,
        General when bits == AddressMode << 4 => ExtensionReference.Address,
        _ => ExtensionReference.None
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   General operands are <c>R5</c>, <c>*R5</c>, <c>*R5+</c>, <c>@$8300</c> and <c>@$8300(R5)</c>; an immediate
    ///   is <c>$1234</c> and a jump shows its target, as <c>$1002</c>.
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
        if (!IsGeneral(fieldClass))
        {
            AppendHex(buffer, ref length, Decode(fieldClass, bits, extension, extensionAddress));
            return;
        }

        int register = (int)(bits & 0xF);
        switch (bits >> 4)
        {
            case RegisterMode:
                AppendRegister(buffer, ref length, register);
                break;
            case IndirectMode:
                buffer[length++] = '*';
                AppendRegister(buffer, ref length, register);
                break;
            case IncrementMode:
                buffer[length++] = '*';
                AppendRegister(buffer, ref length, register);
                buffer[length++] = '+';
                break;
            default:
                buffer[length++] = '@';
                AppendHex(buffer, ref length, Word(extension));
                if (register != 0)
                {
                    buffer[length++] = '(';
                    AppendRegister(buffer, ref length, register);
                    buffer[length++] = ')';
                }

                break;
        }
    }

    private static ushort Word(ReadOnlySpan<byte> extension) => (ushort)((extension[0] << 8) | extension[1]);

    private static void AppendRegister(Span<char> buffer, ref int length, int register)
    {
        buffer[length++] = 'R';
        if (register >= 10)
        {
            buffer[length++] = '1';
            register -= 10;
        }

        buffer[length++] = (char)('0' + register);
    }

    private static void AppendHex(Span<char> buffer, ref int length, uint value)
    {
        buffer[length++] = '$';
        for (int shift = 12; shift >= 0; shift -= 4)
        {
            buffer[length++] = "0123456789ABCDEF"[(int)((value >> shift) & 0xF)];
        }
    }
}
