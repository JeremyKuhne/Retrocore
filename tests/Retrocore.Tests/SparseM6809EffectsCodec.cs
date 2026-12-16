// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Isa;
using System.Diagnostics.CodeAnalysis;

namespace Retrocore.Tests;

/// <summary>
///  Keeps native MC6809 syntax and decoding but withholds some or all postbyte effects.
/// </summary>
/// <param name="otherEffects">Whether other postbytes retain their normal effects.</param>
/// <param name="omitted">A valid postbyte whose effects are missing, if any.</param>
internal sealed class SparseM6809EffectsCodec(bool otherEffects, byte? omitted = 0xE0) : PostbyteCodec
{
    private static readonly PostbyteCodec s_codec = M6809PostbyteCodec.Instance;

    /// <inheritdoc/>
    public override int? RequiredAddressBits => s_codec.RequiredAddressBits;

    /// <inheritdoc/>
    public override bool TryGetSize(OperandFieldKind kind, ReadOnlySpan<byte> operand, out int size) =>
        s_codec.TryGetSize(kind, operand, out size);

    /// <inheritdoc/>
    public override uint Decode(OperandFieldKind kind, ReadOnlySpan<byte> operand, uint nextAddress) =>
        s_codec.Decode(kind, operand, nextAddress);

    /// <inheritdoc/>
    public override PostbyteReference GetReference(OperandFieldKind kind, ReadOnlySpan<byte> operand) =>
        s_codec.GetReference(kind, operand);

    /// <inheritdoc/>
    public override void Format(
        OperandFieldKind kind,
        ReadOnlySpan<byte> operand,
        uint nextAddress,
        Span<char> buffer,
        ref int length)
    {
        s_codec.Format(kind, operand, nextAddress, buffer, ref length);
    }

    /// <inheritdoc/>
    public override bool HasSyntax(OperandFieldKind kind, ReadOnlySpan<char> text) => s_codec.HasSyntax(kind, text);

    /// <inheritdoc/>
    public override bool IsRegisterToken(ReadOnlySpan<char> text, int start, int length) =>
        s_codec.IsRegisterToken(text, start, length);

    /// <inheritdoc/>
    public override bool TryParse(
        OperandFieldKind kind,
        ReadOnlyMemory<char> text,
        out PostbyteOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        return s_codec.TryParse(kind, text, out operand, out error);
    }

    /// <inheritdoc/>
    public override int LayoutSize(in PostbyteOperand operand, bool known, long value, int fieldAddress) =>
        s_codec.LayoutSize(in operand, known, value, fieldAddress);

    /// <inheritdoc/>
    public override bool TryEncode(
        in PostbyteOperand operand,
        long value,
        int fieldAddress,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        return s_codec.TryEncode(in operand, value, fieldAddress, destination, out error);
    }

    /// <inheritdoc/>
    public override bool TryGetEffects(OperandFieldKind kind, byte postbyte, Func<string, uint> registers, out PostbyteEffects effects)
    {
        effects = default;
        Span<byte> operand = stackalloc byte[3] { postbyte, 0, 0 };
        return otherEffects
            && postbyte != omitted
            && s_codec.TryGetSize(kind, operand, out _)
            && s_codec.TryGetEffects(kind, postbyte, registers, out effects);
    }
}
