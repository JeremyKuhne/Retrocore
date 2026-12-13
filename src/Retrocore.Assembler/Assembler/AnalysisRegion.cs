// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  An immutable, non-wrapping address range used for classifications and caller overrides.
/// </summary>
public sealed class AnalysisRegion
{
    /// <summary>
    ///  Creates a region in an address space of up to 24 bits; analysis checks it against the image.
    /// </summary>
    /// <param name="address">The first address.</param>
    /// <param name="length">The number of bytes.</param>
    /// <param name="kind">The classification.</param>
    public AnalysisRegion(int address, int length, AnalysisRegionKind kind)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(address);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(address, InstructionEncoding.MaximumAddressSpaceSize);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(length);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(length, InstructionEncoding.MaximumAddressSpaceSize - address);
        if (!Enum.IsDefined(kind)) { throw new ArgumentOutOfRangeException(nameof(kind)); }
        Address = (uint)address;
        Length = length;
        Kind = kind;
    }

    /// <summary>
    ///  Gets the first address.
    /// </summary>
    public uint Address { get; }

    /// <summary>
    ///  Gets the byte count.
    /// </summary>
    public int Length { get; }

    /// <summary>
    ///  Gets the classification.
    /// </summary>
    public AnalysisRegionKind Kind { get; }
}
