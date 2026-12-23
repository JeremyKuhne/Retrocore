// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A sector's ID field as an <see cref="Hdc9234"/> reads or writes it.
/// </summary>
/// <param name="Cylinder">The cylinder byte.</param>
/// <param name="Head">
///  The head byte; on a hard disk bit 7 marks a bad sector and bits 4-6 are the cylinder's high bits.
/// </param>
/// <param name="Sector">The sector byte.</param>
/// <param name="SizeCode">The sector size byte.</param>
/// <param name="Length">The data field's length in bytes, or 0 for an ID field with none after it.</param>
public readonly record struct Hdc9234Sector(byte Cylinder, byte Head, byte Sector, byte SizeCode, int Length)
{
    /// <summary>
    ///  Gets the ident byte, which MFM and hard disk ID fields start with: <c>$FE</c> for cylinders 0-255.
    /// </summary>
    public byte Ident { get; init; } = 0xFE;

    /// <summary>
    ///  Gets the sector's place in its drive's own list, for the drive to find it again.
    /// </summary>
    public int Index { get; init; }

    /// <summary>
    ///  Gets whether the ID field's CRC is wrong.
    /// </summary>
    public bool HasIdError { get; init; }

    /// <summary>
    ///  Gets whether the data field's CRC is wrong.
    /// </summary>
    public bool HasDataError { get; init; }

    /// <summary>
    ///  Gets whether the data field has the deleted data mark.
    /// </summary>
    public bool IsDeleted { get; init; }
}
