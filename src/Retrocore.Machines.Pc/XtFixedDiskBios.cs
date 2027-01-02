// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A BIOS that an <see cref="XtFixedDiskAdapter"/> can have, with what it expects of its adapter.
/// </summary>
/// <remarks>
///  <para>
///   A BIOS knows four drives by a table, whose entries of 16 bytes begin with the cylinders and the heads, and two
///   switches for each of the two drives choose an entry. The table tells which BIOS it is, wherever the ROM has it, so
///   that a changed build of one is still known.
///  </para>
/// </remarks>
/// <param name="Controller">The adapter's name.</param>
/// <param name="Table">The cylinders and heads of its drives.</param>
/// <param name="Blanks">The megabytes of the blank disks to offer, and their entries.</param>
/// <param name="IsFirstDriveHigh">
///  Whether drive 0's switches are bits 2 and 3 of port <c>322h</c> and drive 1's bits 0 and 1, and not the other way
///  around.
/// </param>
/// <param name="Retries">The times that the controller tries a sector again.</param>
internal sealed record XtFixedDiskBios(
    string Controller,
    (int Cylinders, int Heads)[] Table,
    (int Megabytes, int Entry)[] Blanks,
    bool IsFirstDriveHigh,
    int Retries)
{
    private const int TableEntrySize = 16;
    private const string IbmAdapter = "IBM Fixed Disk Adapter";

    /// <summary>
    ///  Western Digital's "Superbios" of June 1989, for its WD1002S-WX2.
    /// </summary>
    public static XtFixedDiskBios WesternDigital { get; } = new(
        "Western Digital WD1002S-WX2",
        [(612, 4), (615, 6), (977, 5), (615, 4)],
        [(20, 3), (32, 1), (42, 2)],
        IsFirstDriveHigh: false,
        Retries: 9);

    /// <summary>
    ///  IBM's of August 1982, for the XT's 10 MB drive, which an adapter without switches has.
    /// </summary>
    public static XtFixedDiskBios Ibm1982 { get; } = new(
        IbmAdapter,
        [(306, 2), (375, 8), (306, 6), (306, 4)],
        [(10, 3), (5, 0), (16, 2), (26, 1)],
        IsFirstDriveHigh: true,
        Retries: 4);

    /// <summary>
    ///  IBM's of October 1985, for drives of 10 and 20 MB.
    /// </summary>
    public static XtFixedDiskBios Ibm1985 { get; } = new(
        IbmAdapter,
        [(306, 4), (612, 4), (615, 4), (306, 8)],
        [(20, 2), (10, 0)],
        IsFirstDriveHigh: true,
        Retries: 4);

    /// <summary>
    ///  Finds which BIOS a ROM has.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    /// <returns>
    ///  The BIOS. For bytes that are all <c>$FF</c>, as an empty socket reads, it is the one of IBM's first adapter, whose
    ///  drives an XT of 1986 has too until its own is found.
    /// </returns>
    /// <exception cref="ArgumentException">It has none of them.</exception>
    public static XtFixedDiskBios Of(ReadOnlySpan<byte> rom)
    {
        if (rom.Length == XtFixedDiskAdapter.RomSize && rom[0] == 0x55 && rom[1] == 0xAA)
        {
            foreach (XtFixedDiskBios bios in (XtFixedDiskBios[])[WesternDigital, Ibm1982, Ibm1985])
            {
                if (bios.HasTable(rom)) { return bios; }
            }
        }

        // A machine without the chip is still built, to show what is missing. It has the adapter's drives, and no BIOS for them.
        if (rom.Length == XtFixedDiskAdapter.RomSize && !rom.ContainsAnyExcept((byte)0xFF)) { return Ibm1982; }
        throw new ArgumentException(
            "The fixed disk adapter takes Western Digital's 8K BIOS of 06/28/89 or IBM's of 08/16/82 or 10/28/85, which "
                + "it knows by their drives' tables.",
            nameof(rom));
    }

    private bool HasTable(ReadOnlySpan<byte> rom)
    {
        for (int start = 0; start <= rom.Length - (Table.Length * TableEntrySize); start++)
        {
            bool isTable = true;
            for (int entry = 0; isTable && entry < Table.Length; entry++)
            {
                ReadOnlySpan<byte> bytes = rom[(start + (entry * TableEntrySize))..];
                isTable = (BinaryPrimitives.ReadUInt16LittleEndian(bytes), (int)bytes[2]) == Table[entry];
            }

            if (isTable) { return true; }
        }

        return false;
    }
}
