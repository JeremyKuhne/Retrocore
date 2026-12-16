// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  A 68000-like codec for <see cref="IsaPatternTests"/>: effective addresses as mode (bits 3-5) and register
///  (bits 0-2), where modes 5 and 6 and mode 7's short address take a word and its long address two; alterable
///  leaves out mode 7's registers 2 and up, and data-alterable address registers too. A branch's zero
///  displacement takes a word, and a counted field's first word counts its words.
/// </summary>
internal sealed class PatternTestCodec : ExtensionWordCodec
{
    /// <summary>
    ///  The alterable class.
    /// </summary>
    public const byte Alterable = 1;

    /// <summary>
    ///  The data-alterable class.
    /// </summary>
    public const byte DataAlterable = 2;

    /// <summary>
    ///  The branch displacement class.
    /// </summary>
    public const byte Branch = 3;

    /// <summary>
    ///  A class with no opcode bits whose first extension word counts its words.
    /// </summary>
    public const byte Counted = 4;

    /// <summary>
    ///  Gets the codec.
    /// </summary>
    public static PatternTestCodec Instance { get; } = new();

    /// <inheritdoc/>
    public override bool TryGetClass(string name, out byte fieldClass)
    {
        fieldClass = name switch
        {
            "alterable" => Alterable,
            "data-alterable" => DataAlterable,
            "branch" => Branch,
            "counted" => Counted,
            _ => 0
        };

        return fieldClass != 0;
    }

    /// <inheritdoc/>
    public override bool IsValid(byte fieldClass, uint bits) => fieldClass switch
    {
        Alterable => bits < 0b111_010,
        DataAlterable => bits < 0b111_010 && bits >> 3 != 1,
        _ => true
    };

    /// <inheritdoc/>
    public override bool TryGetSize(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, out int size)
    {
        if (fieldClass == Counted)
        {
            size = extension.Length >= 2 ? Math.Max((extension[0] << 8) | extension[1], 1) * 2 : 2;
            return extension.Length >= size;
        }

        size = fieldClass == Branch
            ? bits == 0 ? 2 : 0
            : (bits >> 3) switch
            {
                5 or 6 => 2,
                7 => bits == 0b111_001 ? 4 : 2,
                _ => 0
            };

        return extension.Length >= size;
    }

    /// <inheritdoc/>
    public override uint Decode(byte fieldClass, uint bits, ReadOnlySpan<byte> extension, uint extensionAddress) =>
        fieldClass == Branch
            ? unchecked(extensionAddress + (bits == 0 ? (uint)(short)((extension[0] << 8) | extension[1]) : (uint)(sbyte)bits))
            : bits;

    /// <inheritdoc/>
    public override ExtensionReference GetReference(byte fieldClass, uint bits) =>
        fieldClass == Branch ? ExtensionReference.Target : ExtensionReference.None;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A field shows as <c>m</c> and its bits in octal, then its extension bytes in hexadecimal, as <c>m51:0008</c>.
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
        string text = $"m{Convert.ToString(bits, 8)}:{Convert.ToHexString(extension)}";
        text.CopyTo(buffer[length..]);
        length += text.Length;
    }
}
