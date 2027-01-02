// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Isa;
using System.Buffers;

namespace Retrocore.Assembler;

/// <summary>
///  Decodes canonical CPU opcode spans and analyzes images without a second instruction table.
/// </summary>
public static partial class Disassembler
{
    /// <summary>
    ///  Bounded scratch storage for the longest supported mnemonic and formatted operands.
    /// </summary>
    internal const int InstructionTextBufferSize = 128;

    /// <summary>
    ///  Decodes one complete instruction without copying or allocating an input buffer.
    /// </summary>
    /// <param name="bytes">Bytes starting at the instruction.</param>
    /// <param name="address">
    ///  The instruction address, masked to the set's address width; relative targets wrap at the set's PC width.
    /// </param>
    /// <param name="variant">The CPU encoding set.</param>
    /// <param name="instruction">The decoded value, or default when more bytes are required.</param>
    /// <returns>Whether a complete instruction can be decoded without mode state.</returns>
    public static bool TryDecode(
        ReadOnlySpan<byte> bytes,
        uint address,
        ProcessorVariant variant,
        out DisassembledInstruction instruction) =>
            TryDecode(bytes, address, M6502Isa.Get(variant), out instruction);

    /// <summary>
    ///  Decodes one complete instruction of any instruction set without copying or allocating an input buffer.
    /// </summary>
    /// <param name="bytes">Bytes starting at the instruction.</param>
    /// <param name="address">
    ///  The instruction address, masked to the set's address width; relative targets wrap at the set's PC width.
    /// </param>
    /// <param name="set">The instruction set.</param>
    /// <param name="instruction">The decoded value, or default when more bytes are required.</param>
    /// <returns>Whether enough bytes were supplied for a complete instruction.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The instruction is longer than <see cref="DisassembledInstruction.MaximumSize"/> bytes.
    /// </exception>
    public static bool TryDecode(
        ReadOnlySpan<byte> bytes,
        uint address,
        InstructionSet set,
        out DisassembledInstruction instruction) =>
            TryDecode(bytes, address, set, state: default, out instruction);

    /// <summary>
    ///  Decodes one complete instruction using the known CPU mode bits.
    /// </summary>
    /// <param name="bytes">Bytes starting at the instruction.</param>
    /// <param name="address">The instruction address, masked to the set's address width.</param>
    /// <param name="set">The instruction set.</param>
    /// <param name="state">The known CPU mode bits at this instruction boundary.</param>
    /// <param name="instruction">The decoded value, or default when more bytes are required.</param>
    /// <returns>Whether the bytes and state supplied suffice to decode a complete instruction.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The instruction is longer than <see cref="DisassembledInstruction.MaximumSize"/> bytes.
    /// </exception>
    public static bool TryDecode(
        ReadOnlySpan<byte> bytes,
        uint address,
        InstructionSet set,
        IsaDecodeState state,
        out DisassembledInstruction instruction)
    {
        instruction = default;
        if (!set.TryDecode(bytes, state, out int encoding, out int size) || bytes.Length < size) { return false; }
        if (size > DisassembledInstruction.MaximumSize) { ThrowTooLong(set, size); }

        // The value copies the original bytes, so it never borrows the caller's span.
        instruction = new(address & set.AddressMask, set.Handle, (ushort)encoding, bytes, size);
        return true;
    }

    /// <summary>
    ///  Decodes complete instructions into caller storage, reporting truncation and capacity explicitly.
    /// </summary>
    /// <param name="bytes">The encoded stream.</param>
    /// <param name="address">
    ///  The first address, masked to the set's address width; subsequent addresses wrap at that width.
    /// </param>
    /// <param name="variant">The CPU encoding set.</param>
    /// <param name="destination">Storage for decoded values.</param>
    /// <param name="bytesRead">Bytes consumed by complete instructions.</param>
    /// <param name="instructionsWritten">The number of destination entries written.</param>
    /// <returns>Done, NeedMoreData for a truncated tail, or DestinationTooSmall.</returns>
    public static OperationStatus Decode(
        ReadOnlySpan<byte> bytes,
        uint address,
        ProcessorVariant variant,
        Span<DisassembledInstruction> destination,
        out int bytesRead,
        out int instructionsWritten) =>
            Decode(bytes, address, M6502Isa.Get(variant), destination, out bytesRead, out instructionsWritten);

    /// <summary>
    ///  Decodes consecutive instructions of any CPU until the input or destination ends.
    /// </summary>
    /// <param name="bytes">The input bytes.</param>
    /// <param name="address">
    ///  The first address, masked to the set's address width; subsequent addresses wrap at the PC width.
    /// </param>
    /// <param name="set">The CPU's instruction set.</param>
    /// <param name="destination">Receives the instructions.</param>
    /// <param name="bytesRead">The bytes consumed.</param>
    /// <param name="instructionsWritten">The instructions written.</param>
    /// <returns>
    ///  <see cref="OperationStatus.Done"/>, <see cref="OperationStatus.DestinationTooSmall"/>, or
    ///  <see cref="OperationStatus.NeedMoreData"/> at an undecodable or truncated instruction.
    /// </returns>
    /// <exception cref="InvalidOperationException">
    ///  An instruction is longer than <see cref="DisassembledInstruction.MaximumSize"/> bytes.
    /// </exception>
    public static OperationStatus Decode(
        ReadOnlySpan<byte> bytes,
        uint address,
        InstructionSet set,
        Span<DisassembledInstruction> destination,
        out int bytesRead,
        out int instructionsWritten) =>
            Decode(bytes, address, set, state: default, destination, out bytesRead, out instructionsWritten);

    /// <summary>
    ///  Decodes consecutive instructions using the supplied CPU mode bits for each instruction in this slice.
    /// </summary>
    /// <param name="bytes">The input bytes.</param>
    /// <param name="address">
    ///  The first address, masked to the set's address width; subsequent addresses wrap at the PC width.
    /// </param>
    /// <param name="set">The CPU's instruction set.</param>
    /// <param name="state">
    ///  The known CPU mode bits at each instruction boundary. Split the input when those bits change and call
    ///  again with the updated state.
    /// </param>
    /// <param name="destination">Receives the instructions.</param>
    /// <param name="bytesRead">The bytes consumed.</param>
    /// <param name="instructionsWritten">The instructions written.</param>
    /// <returns>
    ///  <see cref="OperationStatus.Done"/>, <see cref="OperationStatus.DestinationTooSmall"/>, or
    ///  <see cref="OperationStatus.NeedMoreData"/> at an undecodable or truncated instruction.
    /// </returns>
    /// <exception cref="InvalidOperationException">
    ///  An instruction is longer than <see cref="DisassembledInstruction.MaximumSize"/> bytes.
    /// </exception>
    public static OperationStatus Decode(
        ReadOnlySpan<byte> bytes,
        uint address,
        InstructionSet set,
        IsaDecodeState state,
        Span<DisassembledInstruction> destination,
        out int bytesRead,
        out int instructionsWritten)
    {
        ArgumentNullException.ThrowIfNull(set);

        // The handle and first-byte map are fixed for the whole stream, so they are read once.
        ushort handle = set.Handle;
        uint pcMask = uint.MaxValue >> (32 - set.PcWrapBits);
        uint bank = address & set.AddressMask & ~pcMask;
        ReadOnlySpan<uint> map = set.FirstByteMap;
        bytesRead = 0;
        instructionsWritten = 0;
        while (bytesRead < bytes.Length)
        {
            if (instructionsWritten == destination.Length) { return OperationStatus.DestinationTooSmall; }
            ReadOnlySpan<byte> rest = bytes[bytesRead..];
            uint entry = map[rest[0]];
            int encoding;
            int size;
            if (entry != InstructionSet.NoSingleByteOpcode)
            {
                encoding = (int)(entry & ushort.MaxValue);
                size = (int)(entry >> 16);
            }
            else if (!set.TryDecode(rest, state, out encoding, out size))
            {
                return OperationStatus.NeedMoreData;
            }

            if (rest.Length < size) { return OperationStatus.NeedMoreData; }
            if (size > DisassembledInstruction.MaximumSize) { ThrowTooLong(set, size); }
            destination[instructionsWritten++] = new(
                bank | (unchecked(address + (uint)bytesRead) & pcMask),
                handle,
                (ushort)encoding,
                rest,
                size);

            bytesRead += size;
        }

        return OperationStatus.Done;
    }

    /// <summary>
    ///  Distinguishes missing mode bits from an instruction incomplete even in the shortest mode.
    /// </summary>
    /// <param name="bytes">The bytes at the undecoded instruction.</param>
    /// <param name="set">The CPU's instruction set.</param>
    /// <returns>Whether mode state is needed to decode these bytes.</returns>
    internal static bool NeedsDecodeMode(ReadOnlySpan<byte> bytes, InstructionSet set) =>
        set.TryDecode(bytes, new(E: true, M: null, X: null), out int encoding, out int minimumSize)
            && bytes.Length >= minimumSize
            && set.Forms[set.Encodings[encoding].Form].StateWidth != IsaStateWidth.Fixed;

    /// <summary>
    ///  Formats a complete instruction without modifying a short destination.
    /// </summary>
    /// <param name="instruction">The decoded value.</param>
    /// <param name="destination">The text destination.</param>
    /// <param name="charsWritten">The complete length, or zero.</param>
    /// <param name="fields">Optional storage for each formatted field's text range.</param>
    /// <returns>Whether the complete text fit.</returns>
    internal static bool TryFormat(
        in DisassembledInstruction instruction,
        Span<char> destination,
        out int charsWritten,
        Span<Range> fields = default)
    {
        if (instruction.Size == 0) { throw new InvalidOperationException("The instruction has not been decoded."); }
        // Scratch output keeps a short destination untouched; no partial instruction text escapes.
        Span<char> buffer = stackalloc char[InstructionTextBufferSize];
        string mnemonic = instruction.Mnemonic;
        mnemonic.CopyTo(buffer);
        int length = mnemonic.Length;
        // The form's first pattern is its canonical syntax. Each hole shows the next field, except that a single
        // hole shows all of a form's fields, comma-separated.
        OperandForm form = instruction.Form;
        string pattern = form.Patterns[0];
        if (pattern.Length != 0)
        {
            buffer[length++] = ' ';
            ReadOnlySpan<int> holes = form.CanonicalHoles;
            bool list = holes.Length == 1;
            int field = 0;
            int start = 0;
            foreach (int hole in holes)
            {
                pattern.AsSpan(start, hole - start).CopyTo(buffer[length..]);
                length += hole - start;
                do
                {
                    if (list && field != 0)
                    {
                        buffer[length++] = ',';
                        buffer[length++] = ' ';
                    }

                    int fieldStart = length;
                    AppendField(in instruction, buffer, ref length, form.Field(field), field);
                    if (field < fields.Length) { fields[field] = fieldStart..length; }
                    field++;
                }
                while (list && field < form.FieldCount);

                start = hole + 2;
            }

            pattern.AsSpan(start).CopyTo(buffer[length..]);
            length += pattern.Length - start;
        }

        charsWritten = destination.Length >= length ? length : 0;
        if (charsWritten == 0) { return false; }
        buffer[..length].CopyTo(destination);
        return true;
    }

    // Relative fields show their target address, a displacement its sign and a bit number one digit; opcode-bit
    // fields show in decimal, and ext fields as their codec formats them.
    private static void AppendField(
        in DisassembledInstruction instruction,
        Span<char> buffer,
        ref int length,
        OperandFieldKind kind,
        int fieldIndex)
    {
        if (OperandForm.IsPostbyte(kind))
        {
            // The instruction set's codec formats its postbyte fields, such as the MC6809's [5,X] or D,X.
            Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumPostbyteField];
            instruction.Postbytes.Format(
                kind,
                instruction.PostbyteBytes(bytes),
                (instruction.Address + (uint)instruction.Size) & instruction.InstructionSet.AddressMask,
                buffer,
                ref length);

            return;
        }

        if (kind == OperandFieldKind.Extended && instruction.InstructionSet.Extensions is { } codec)
        {
            // The instruction set's codec formats its ext fields, such as the 68000's [$0008,A0] or D0-D3/A6.
            Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
            ReadOnlySpan<byte> extension = instruction.ExtensionBytes(
                fieldIndex,
                bytes,
                out uint extensionAddress,
                out byte fieldClass,
                out uint bits);

            codec.Format(fieldClass, bits, extension, extensionAddress, buffer, ref length);
            return;
        }

        uint value = instruction.Field(fieldIndex);
        switch (kind)
        {
            case OperandFieldKind.OpcodeBits or OperandFieldKind.QuickOpcodeBits:
                // Register numbers, quick counts and trap vectors, in decimal.
                AppendDecimal(buffer, ref length, value);
                break;
            case OperandFieldKind.SignedOpcodeBits:
                int number = (int)value;
                if (number < 0) { buffer[length++] = '-'; }
                AppendHex(buffer, ref length, (uint)Math.Abs(number), 2);
                break;
            case OperandFieldKind.Byte or OperandFieldKind.Signature or OperandFieldKind.Restart:
                AppendHex(buffer, ref length, value, 2);
                break;
            case OperandFieldKind.ImmediateM or OperandFieldKind.ImmediateX:
                AppendHex(
                    buffer,
                    ref length,
                    value,
                    instruction.Size - instruction.Encoding.OpcodeBytesBeforeOperands == 1 ? 2 : 4);

                break;
            case OperandFieldKind.DoubleWord:
                AppendHex(buffer, ref length, value, 8);
                break;
            case OperandFieldKind.Long:
                AppendHex(buffer, ref length, value, 6);
                break;
            case OperandFieldKind.Displacement8:
                int signed = (short)value;
                buffer[length++] = signed < 0 ? '-' : '+';
                AppendHex(buffer, ref length, (uint)Math.Abs(signed), 2);
                break;
            case OperandFieldKind.BitNumber or OperandFieldKind.HighBitNumber:
                buffer[length++] = (char)('0' + value);
                break;
            case OperandFieldKind.RestartNumber:
                // Intel's RST names the restart by number; the field's value is its address.
                buffer[length++] = (char)('0' + (value >> 3));
                break;
            case OperandFieldKind.Relative8 or OperandFieldKind.Relative16:
                // A target is an address, as wide as the set's.
                AppendHex(buffer, ref length, value, instruction.InstructionSet.AddressDigits);
                break;
            default:
                AppendHex(buffer, ref length, value, 4);
                break;
        }
    }

    /// <summary>
    ///  Reports an encoding longer than a decoded instruction can hold, rather than losing its bytes.
    /// </summary>
    /// <param name="set">The instruction set that decoded it.</param>
    /// <param name="size">The encoding's length in bytes.</param>
    [DoesNotReturn]
    private static void ThrowTooLong(InstructionSet set, int size) =>
        throw new InvalidOperationException(
            $"{set.Name} decoded a {size}-byte instruction; at most {DisassembledInstruction.MaximumSize} bytes are held.");

    // A small unsigned number without leading zeros.
    private static void AppendDecimal(Span<char> buffer, ref int length, uint value)
    {
        if (value >= 10) { AppendDecimal(buffer, ref length, value / 10); }
        buffer[length++] = (char)('0' + (value % 10));
    }

    /// <summary>
    ///  Appends a fixed-width native hexadecimal operand to an already bounded formatting buffer.
    /// </summary>
    /// <param name="buffer">The instruction scratch buffer.</param>
    /// <param name="length">The next write position, advanced past the complete number.</param>
    /// <param name="value">The address or byte value.</param>
    /// <param name="digits">Two for byte operands, four for words, the set's address digits for targets.</param>
    private static void AppendHex(Span<char> buffer, ref int length, uint value, int digits)
    {
        const string HexDigits = "0123456789ABCDEF";
        buffer[length++] = '$';
        for (int shift = (digits - 1) * 4; shift >= 0; shift -= 4)
        {
            buffer[length++] = HexDigits[(int)((value >> shift) & 15)];
        }
    }
}
