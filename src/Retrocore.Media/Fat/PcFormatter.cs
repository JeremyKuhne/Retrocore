// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Fat;

/// <summary>
///  Makes an IBM PC's formatted floppy disks, and volumes of its fixed disks' partitions, with no files.
/// </summary>
internal static class PcFormatter
{
    // Where the ROM's bootstrap loads the first sector, and the program's place in it.
    private const int LoadAddress = 0x7C00;
    private const int Program = 0x3E;

    // The program: it writes its message through the ROM, waits for a key and starts the machine again.
    private static ReadOnlySpan<byte> Code =>
    [
        0xFC,             // cld
        0x31, 0xC0,       // xor ax, ax
        0x8E, 0xD8,       // mov ds, ax
        0xBE, 0x00, 0x00, // mov si, message
        0xAC,             // next: lodsb
        0x08, 0xC0,       // or al, al
        0x74, 0x09,       // jz key
        0xB4, 0x0E,       // mov ah, 0Eh
        0xBB, 0x07, 0x00, // mov bx, 7
        0xCD, 0x10,       // int 10h
        0xEB, 0xF2,       // jmp next
        0x30, 0xE4,       // key: xor ah, ah
        0xCD, 0x16,       // int 16h
        0xCD, 0x19        // int 19h
    ];

    private const int MessageOperand = 6;

    private static ReadOnlySpan<byte> Message => "\r\nThis disk has no system.\r\nInsert one that does and press a key.\r\n\0"u8;

    /// <summary>
    ///  Makes a disk.
    /// </summary>
    /// <param name="shape">The kind of disk.</param>
    /// <returns>The disk's sectors in order.</returns>
    internal static byte[] Floppy(PcDiskShape shape)
    {
        byte[] image = new byte[shape.Disk.Length];
        Volume(
            image,
            shape.ClusterSectors,
            shape.RootEntries,
            shape.Media,
            shape.TableSectors,
            shape.Disk.SectorsPerTrack,
            shape.Disk.Sides,
            isWide: false);

        return image;
    }

    /// <summary>
    ///  The most sectors in a volume that DOS 3.30 takes on a fixed disk, whose count has 16 bits.
    /// </summary>
    internal const int MostPartition = ushort.MaxValue;

    /// <summary>
    ///  The fewest sectors in a volume on a fixed disk, which has room for a few clusters.
    /// </summary>
    internal const int LeastPartition = 128;

    /// <summary>
    ///  Makes a volume of a fixed disk's partition with no files, as DOS 3.30's <c>FORMAT</c> does.
    /// </summary>
    /// <param name="blocks">Its 512-byte sectors.</param>
    /// <param name="hidden">The sectors before it, from its partition table's record.</param>
    /// <param name="heads">The disk's heads.</param>
    /// <param name="sectorsPerTrack">The disk's sectors on a track.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">No volume has the size.</exception>
    /// <remarks>
    ///  <para>
    ///   The <em>IBM DOS 3.30 Technical Reference</em>, chapter 5, gives a 12-bit table to a partition of fewer than 20,740
    ///   sectors, whose clusters have 8, and a 16-bit table to a larger one. A partition of 32 MB that <c>FORMAT</c> from
    ///   MS-DOS 3.30 made has clusters of 4 sectors, 512 entries in its root directory, and <c>F8H</c>, a fixed disk's
    ///   descriptor, as do these.
    ///  </para>
    /// </remarks>
    internal static byte[] Partition(int blocks, long hidden, int heads, int sectorsPerTrack)
    {
        const int RootEntries = 512;
        const int WidePartition = 20740;
        if (blocks is < LeastPartition or > MostPartition)
        {
            throw new ArgumentException(
                $"A DOS volume on a fixed disk has {LeastPartition / 2}K to {MostPartition / 2:N0}K.", nameof(blocks));
        }

        bool isWide = blocks >= WidePartition;
        int clusterSectors = isWide ? 4 : 8;
        int rootSectors = RootEntries * FatShape.EntrySize / StGeometry.SectorSize;
        int tableSectors = 1;
        while (true)
        {
            int clusters = (blocks - 1 - (2 * tableSectors) - rootSectors) / clusterSectors;
            int bytes = isWide ? (clusters + 2) * 2 : (((clusters + 2) * 3) + 1) / 2;
            if ((bytes + StGeometry.SectorSize - 1) / StGeometry.SectorSize <= tableSectors) { break; }
            tableSectors++;
        }

        byte[] image = new byte[blocks * StGeometry.SectorSize];
        Volume(image, clusterSectors, RootEntries, FixedDisk, tableSectors, sectorsPerTrack, heads, isWide);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(0x1C), (uint)hidden);
        return image;
    }

    // A fixed disk's descriptor, the first byte of its table.
    private const byte FixedDisk = 0xF8;

    // The boot sector, with its program, and the tables' first entries. Everything after them is zeros.
    private static void Volume(
        Span<byte> image,
        int clusterSectors,
        int rootEntries,
        byte media,
        int tableSectors,
        int sectorsPerTrack,
        int heads,
        bool isWide)
    {
        Span<byte> boot = image[..StGeometry.SectorSize];
        ReadOnlySpan<byte> jump = [0xEB, Program - 2, 0x90];
        jump.CopyTo(boot);

        // MS-DOS's own disks have the name and version of the system that formatted them here.
        "RETROCOR"u8.CopyTo(boot[3..]);
        Word(boot, 0x0B, StGeometry.SectorSize);
        boot[0x0D] = (byte)clusterSectors;
        Word(boot, 0x0E, 1);
        boot[0x10] = 2;
        Word(boot, 0x11, rootEntries);
        Word(boot, 0x13, image.Length / StGeometry.SectorSize);
        boot[0x15] = media;
        Word(boot, 0x16, tableSectors);
        Word(boot, 0x18, sectorsPerTrack);
        Word(boot, 0x1A, heads);

        Code.CopyTo(boot[Program..]);
        Word(boot, Program + MessageOperand, LoadAddress + Program + Code.Length);
        Message.CopyTo(boot[(Program + Code.Length)..]);
        boot[510] = 0x55;
        boot[511] = 0xAA;

        // Each table starts with the kind of disk and ones: two bytes of them for 12-bit entries, three for 16-bit.
        for (int table = 0; table < 2; table++)
        {
            Span<byte> entries = image[((1 + (table * tableSectors)) * StGeometry.SectorSize)..];
            entries[0] = media;
            entries[1..(isWide ? 4 : 3)].Fill(0xFF);
        }
    }

    private static void Word(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
