// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  A contiguous load or run range, paired with its section-relative byte offset.
/// </summary>
/// <param name="Address">The first CPU address.</param>
/// <param name="Offset">The corresponding offset in the section, not in a linked file.</param>
/// <param name="Length">The number of bytes.</param>
internal readonly record struct AssemblyAddressRange(int Address, int Offset, int Length)
{
    /// <summary>
    ///  Gets the exclusive end address of this contiguous range.
    /// </summary>
    internal int End => Address + Length;

    /// <summary>
    ///  Gets the exclusive section offset.
    /// </summary>
    internal int EndOffset => Offset + Length;

    /// <summary>
    ///  Tests the range against the bus bounds.
    /// </summary>
    /// <param name="addressSpace">The number of bus addresses.</param>
    /// <returns>Whether all the addresses are representable.</returns>
    internal bool Fits(int addressSpace) => Address >= 0 && Length <= addressSpace - Address;

    /// <summary>
    ///  Tests two ranges for intersecting addresses, ignoring file order.
    /// </summary>
    /// <param name="other">The other range.</param>
    /// <returns>Whether at least one address is shared.</returns>
    internal bool Overlaps(AssemblyAddressRange other) =>
        Length > 0 && other.Length > 0 && Address < other.End && other.Address < End;

    /// <summary>
    ///  Selects the geometry for sequential placement. Explicit origin gaps are linear.
    /// </summary>
    /// <param name="set">The selected CPU, if any.</param>
    /// <param name="operation">The operation being laid out.</param>
    /// <returns>The bank size, or zero for linear placement.</returns>
    internal static int BankSize(InstructionSet? set, LayoutOperation operation = LayoutOperation.Byte) =>
        operation != LayoutOperation.Origin && set is not null && set.PcWrapBits < set.AddressBits
            ? 1 << set.PcWrapBits
            : 0;

    /// <summary>
    ///  Advances a run or load cursor. Ending exactly at the bank boundary wraps the cursor, not the range.
    /// </summary>
    /// <param name="address">The current CPU address.</param>
    /// <param name="length">The number of bytes to advance.</param>
    /// <param name="bankSize">The program bank size, or zero for linear placement.</param>
    /// <returns>The next address.</returns>
    internal static int Advance(int address, int length, int bankSize)
    {
        if (bankSize == 0) { return checked(address + length); }

        int mask = bankSize - 1;
        return (address & ~mask) | ((address + length) & mask);
    }

    /// <summary>
    ///  Gets the maximum number of distinct bytes reachable from an address by sequential placement.
    /// </summary>
    /// <param name="address">The initial CPU address.</param>
    /// <param name="addressSpace">The number of bus addresses.</param>
    /// <param name="bankSize">The program bank size, or zero for linear placement.</param>
    /// <returns>The byte capacity.</returns>
    internal static int Capacity(int address, int addressSpace, int bankSize) =>
        bankSize != 0 && address < addressSpace ? bankSize : addressSpace - address;

    /// <summary>
    ///  Tests whether the bytes of the range extend beyond the current bank.
    /// </summary>
    /// <param name="bankSize">The program bank size, or zero for linear placement.</param>
    /// <returns>Whether a byte lands on the other side of a wrap.</returns>
    internal bool CrossesBank(int bankSize) => bankSize != 0 && Length > BytesToBankEnd(Address, bankSize);

    /// <summary>
    ///  Counts the bank's remaining bytes, including the current address.
    /// </summary>
    /// <param name="address">An address in the bank.</param>
    /// <param name="bankSize">The nonzero size of the bank.</param>
    /// <returns>The distance to the bank end.</returns>
    internal static int BytesToBankEnd(int address, int bankSize) => bankSize - (address & (bankSize - 1));

    /// <summary>
    ///  Splits a range at the bank seam, retaining section-relative offsets.
    /// </summary>
    /// <param name="bankSize">The program bank size, or zero for linear placement.</param>
    /// <returns>The first and, if it wraps, second range. The second is empty otherwise.</returns>
    internal (AssemblyAddressRange First, AssemblyAddressRange Second) Split(int bankSize)
    {
        if (!CrossesBank(bankSize)) { return (this, default); }

        int first = BytesToBankEnd(Address, bankSize);
        return (new(Address, Offset, first), new(Advance(Address, first, bankSize), Offset + first, Length - first));
    }

    /// <summary>
    ///  Enumerates a section's load ranges, with an implicit contiguous range for linear sections.
    /// </summary>
    /// <param name="origin">The section's load origin.</param>
    /// <param name="size">The section's occupied size.</param>
    /// <param name="ranges">The optional load map.</param>
    /// <returns>The occupied load ranges in section order.</returns>
    internal static IEnumerable<AssemblyAddressRange> Ranges(
        int origin,
        int size,
        IReadOnlyList<AssemblyAddressRange>? ranges)
    {
        if (ranges is not null)
        {
            foreach (AssemblyAddressRange range in ranges) { yield return range; }
        }
        else if (size != 0)
        {
            yield return new(origin, 0, size);
        }
    }
}
