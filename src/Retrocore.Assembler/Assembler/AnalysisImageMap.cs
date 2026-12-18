// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  Maps file-order image bytes to the linear CPU ranges used by the assembler's layout.
/// </summary>
internal readonly struct AnalysisImageMap
{
    private readonly AssemblyAddressRange _first;
    private readonly AssemblyAddressRange _second;

    /// <summary>
    ///  Creates the lookup for an image already checked against its CPU's geometry.
    /// </summary>
    /// <param name="origin">The first CPU address.</param>
    /// <param name="length">The number of image bytes.</param>
    /// <param name="bankSize">The PC window size, or zero for a linear image.</param>
    internal AnalysisImageMap(int origin, int length, int bankSize)
    {
        (_first, _second) = new AssemblyAddressRange(origin, 0, length).Split(bankSize);
        BankSize = bankSize;
        Length = length;
    }

    /// <summary>
    ///  Gets the bank size, or zero for a linear image.
    /// </summary>
    internal int BankSize { get; }

    /// <summary>
    ///  Gets the image size in bytes.
    /// </summary>
    internal int Length { get; }

    /// <summary>
    ///  Gets the byte count before the first CPU address discontinuity.
    /// </summary>
    internal int FirstSpanLength => _first.Length;

    /// <summary>
    ///  Gets whether sequential traversal can return to the start of storage without a gap.
    /// </summary>
    internal bool IsCompleteBank => BankSize != 0 && Length == BankSize;

    /// <summary>
    ///  Maps a file-order offset to a CPU address, including a sequential address just past the image.
    /// </summary>
    /// <param name="offset">The position in image order.</param>
    /// <returns>The CPU address.</returns>
    internal uint AddressAtOffset(int offset) =>
        (uint)AssemblyAddressRange.Advance(_first.Address, offset, BankSize);

    /// <summary>
    ///  Wraps a sequential cursor back into storage only if the entire bank is mapped.
    /// </summary>
    /// <param name="offset">The position in image order, advanced by no more than one bank.</param>
    /// <returns>The corresponding offset.</returns>
    internal int StorageOffset(int offset) => IsCompleteBank && offset >= Length ? offset - Length : offset;

    /// <summary>
    ///  Looks up a CPU address in the represented image.
    /// </summary>
    /// <param name="address">The candidate address.</param>
    /// <param name="offset">The storage offset, or -1.</param>
    /// <returns>Whether the address is mapped.</returns>
    internal bool TryOffset(uint address, out int offset)
    {
        if (address - (uint)_first.Address < (uint)_first.Length)
        {
            offset = (int)address - _first.Address;
            return true;
        }

        if (address - (uint)_second.Address < (uint)_second.Length)
        {
            offset = _second.Offset + (int)address - _second.Address;
            return true;
        }

        offset = -1;
        return false;
    }

    /// <summary>
    ///  Locates a linear CPU address range without crossing any unmapped byte.
    /// </summary>
    /// <param name="address">The first CPU address.</param>
    /// <param name="count">The positive byte count.</param>
    /// <param name="offset">The storage offset of the first address, if found.</param>
    /// <returns>Whether the whole range is mapped.</returns>
    internal bool TryRange(uint address, int count, out int offset)
    {
        // Only a complete bank can join both ends of storage without a gap in CPU addresses.
        return TryOffset(address, out offset)
            && TryOffset(address + (uint)count - 1, out _)
            && (count <= Length - offset || IsCompleteBank);
    }

    /// <summary>
    ///  Decodes within a bounded interval, optionally wrapping at a complete bank's storage seam.
    /// </summary>
    /// <param name="image">The file-order image bytes.</param>
    /// <param name="offset">The instruction's storage offset.</param>
    /// <param name="maximum">The traversal limit in bytes remaining.</param>
    /// <param name="circular">Whether the interval can continue at the start of storage.</param>
    /// <param name="set">The decoding instruction set.</param>
    /// <param name="state">The known CPU mode at this instruction, if any.</param>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="needsMode">Whether a failed decode requires CPU mode information.</param>
    /// <returns>Whether the instruction decoded.</returns>
    internal bool TryDecode(
        ReadOnlySpan<byte> image,
        int offset,
        int maximum,
        bool circular,
        InstructionSet set,
        IsaDecodeState state,
        out DisassembledInstruction instruction,
        out bool needsMode)
    {
        int count = Math.Min(maximum, Length - offset);
        ReadOnlySpan<byte> tail = image.Slice(offset, count);
        uint address = AddressAtOffset(offset);
        if (circular && IsCompleteBank && count < maximum && count < DisassembledInstruction.MaximumSize)
        {
            Span<byte> wrapped = stackalloc byte[DisassembledInstruction.MaximumSize];
            int total = Math.Min(wrapped.Length, maximum);
            tail.CopyTo(wrapped);
            image[..(total - count)].CopyTo(wrapped[count..]);
            return Decode(wrapped[..total], address, set, state, out instruction, out needsMode);
        }

        return Decode(tail, address, set, state, out instruction, out needsMode);
    }

    private static bool Decode(
        ReadOnlySpan<byte> bytes,
        uint address,
        InstructionSet set,
        IsaDecodeState state,
        out DisassembledInstruction instruction,
        out bool needsMode)
    {
        bool decoded = Disassembler.TryDecode(bytes, address, set, state, out instruction);
        needsMode = !decoded && Disassembler.NeedsDecodeMode(bytes, set) && !set.TryDecode(bytes, state, out _, out _);
        return decoded;
    }
}
