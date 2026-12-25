// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Fat;

/// <summary>
///  Makes an IBM PC's formatted floppy disks with no files.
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
        Span<byte> boot = image.AsSpan(0, StGeometry.SectorSize);
        ReadOnlySpan<byte> jump = [0xEB, Program - 2, 0x90];
        jump.CopyTo(boot);

        // MS-DOS's own disks have the name and version of the system that formatted them here.
        "RETROCOR"u8.CopyTo(boot[3..]);
        Word(boot, 0x0B, StGeometry.SectorSize);
        boot[0x0D] = (byte)shape.ClusterSectors;
        Word(boot, 0x0E, 1);
        boot[0x10] = 2;
        Word(boot, 0x11, shape.RootEntries);
        Word(boot, 0x13, shape.Disk.Length / StGeometry.SectorSize);
        boot[0x15] = shape.Media;
        Word(boot, 0x16, shape.TableSectors);
        Word(boot, 0x18, shape.Disk.SectorsPerTrack);
        Word(boot, 0x1A, shape.Disk.Sides);

        Code.CopyTo(boot[Program..]);
        Word(boot, Program + MessageOperand, LoadAddress + Program + Code.Length);
        Message.CopyTo(boot[(Program + Code.Length)..]);
        boot[510] = 0x55;
        boot[511] = 0xAA;

        // Each table starts with the kind of disk and ones.
        for (int table = 0; table < 2; table++)
        {
            Span<byte> entries = image.AsSpan((1 + (table * shape.TableSectors)) * StGeometry.SectorSize);
            entries[0] = shape.Media;
            entries[1..3].Fill(0xFF);
        }

        return image;
    }

    private static void Word(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
