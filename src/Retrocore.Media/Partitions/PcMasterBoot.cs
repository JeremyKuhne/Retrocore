// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  The master boot record that Retrocore puts on an IBM PC's fixed disk with a new partition table.
/// </summary>
/// <remarks>
///  <para>
///   It does what the <em>IBM DOS 3.30 Technical Reference</em> (80X0945), "System Initialization", says the master
///   boot record does. The BIOS loads it at <c>0:7C00H</c>; it moves itself to <c>0:0600H</c> and looks at the four
///   entries. With one marked to start from, it reads that partition's first sector to <c>0:7C00H</c> with
///   <c>INT 13H</c>, from the head, sector and cylinder in the entry, and gives it control with <c>DS:SI</c> at the
///   entry. With none, it starts ROM BASIC (<c>INT 18H</c>). An entry that is neither <c>00H</c> nor <c>80H</c>, or two
///   marked, gives <c>Invalid partition table</c>; five failed reads <c>Error loading operating system</c>; and a
///   sector without the signature <c>Missing operating system</c>; each then waits with interrupts on.
///  </para>
///  <para>
///   Five bytes after its messages say the disk's heads and sectors to a track and the table of drives that they are
///   from, as one that Retrocore has just made has no entry to say them.
///  </para>
/// </remarks>
internal static class PcMasterBoot
{
    private const int Relocated = 0x0600;
    private const int TagAt = 0x1A8;

    // Where the code puts each message's address, and the messages.
    private const int InvalidAt = 0x71;
    private const int ErrorAt = 0x5F;
    private const int MissingAt = 0x76;

    private static ReadOnlySpan<byte> Tag => "RC"u8;

    private static ReadOnlySpan<byte> Code =>
    [
        0xFA,                               // 00 cli
        0x33, 0xC0,                         // 01 xor ax, ax
        0x8E, 0xD0,                         // 03 mov ss, ax
        0xBC, 0x00, 0x7C,                   // 05 mov sp, 7C00h
        0x8E, 0xD8,                         // 08 mov ds, ax
        0x8E, 0xC0,                         // 0A mov es, ax
        0xFB,                               // 0C sti
        0xFC,                               // 0D cld
        0xBE, 0x00, 0x7C,                   // 0E mov si, 7C00h
        0xBF, 0x00, 0x06,                   // 11 mov di, 0600h
        0xB9, 0x00, 0x01,                   // 14 mov cx, 100h
        0xF3, 0xA5,                         // 17 rep movsw
        0xEA, 0x1E, 0x06, 0x00, 0x00,       // 19 jmp 0:061Eh
        0xBE, 0xBE, 0x07,                   // 1E mov si, 07BEh, the first entry
        0xB9, 0x04, 0x00,                   // 21 mov cx, 4
        0x33, 0xDB,                         // 24 xor bx, bx
        0x8A, 0x04,                         // 26 find: mov al, [si]
        0x3C, 0x80,                         // 28 cmp al, 80h
        0x74, 0x06,                         // 2A je marked
        0x0A, 0xC0,                         // 2C or al, al
        0x75, 0x40,                         // 2E jnz invalid
        0xEB, 0x06,                         // 30 jmp next
        0x0B, 0xDB,                         // 32 marked: or bx, bx
        0x75, 0x3A,                         // 34 jnz invalid
        0x8B, 0xDE,                         // 36 mov bx, si
        0x83, 0xC6, 0x10,                   // 38 next: add si, 16
        0xE2, 0xE9,                         // 3B loop find
        0x0B, 0xDB,                         // 3D or bx, bx
        0x75, 0x02,                         // 3F jnz load
        0xCD, 0x18,                         // 41 int 18h
        0x8B, 0xF3,                         // 43 load: mov si, bx
        0xBF, 0x05, 0x00,                   // 45 mov di, 5
        0x8B, 0x14,                         // 48 read: mov dx, [si]
        0x8B, 0x4C, 0x02,                   // 4A mov cx, [si+2]
        0xBB, 0x00, 0x7C,                   // 4D mov bx, 7C00h
        0xB8, 0x01, 0x02,                   // 50 mov ax, 0201h
        0xCD, 0x13,                         // 53 int 13h
        0x73, 0x0C,                         // 55 jnc loaded
        0x33, 0xC0,                         // 57 xor ax, ax
        0xCD, 0x13,                         // 59 int 13h
        0x4F,                               // 5B dec di
        0x75, 0xEA,                         // 5C jnz read
        0xBE, 0x00, 0x00,                   // 5E mov si, error
        0xEB, 0x15,                         // 61 jmp show
        0x81, 0x3E, 0xFE, 0x7D, 0x55, 0xAA, // 63 loaded: cmp word [7DFEh], 0AA55h
        0x75, 0x0A,                         // 69 jne missing
        0xEA, 0x00, 0x7C, 0x00, 0x00,       // 6B jmp 0:7C00h
        0xBE, 0x00, 0x00,                   // 70 invalid: mov si, invalid
        0xEB, 0x03,                         // 73 jmp show
        0xBE, 0x00, 0x00,                   // 75 missing: mov si, missing
        0xAC,                               // 78 show: lodsb
        0x0A, 0xC0,                         // 79 or al, al
        0x74, 0x09,                         // 7B jz wait
        0xB4, 0x0E,                         // 7D mov ah, 0Eh
        0xBB, 0x07, 0x00,                   // 7F mov bx, 7
        0xCD, 0x10,                         // 82 int 10h
        0xEB, 0xF2,                         // 84 jmp show
        0xFB,                               // 86 wait: sti
        0xEB, 0xFE                          // 87 jmp wait
    ];

    private static ReadOnlySpan<byte> Invalid => "Invalid partition table\0"u8;

    private static ReadOnlySpan<byte> Error => "Error loading operating system\0"u8;

    private static ReadOnlySpan<byte> Missing => "Missing operating system\0"u8;

    /// <summary>
    ///  Writes the code, its messages and the disk's geometry over the start of the first sector, which keeps its table.
    /// </summary>
    /// <param name="sector">The first sector.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="drives">The table of drives that the geometry is from.</param>
    internal static void Write(Span<byte> sector, PcDiskGeometry geometry, PcDriveTable drives)
    {
        sector[..TagAt].Clear();
        Code.CopyTo(sector);
        int at = Code.Length;
        at = Message(sector, at, InvalidAt, Invalid);
        at = Message(sector, at, ErrorAt, Error);
        Message(sector, at, MissingAt, Missing);
        Tag.CopyTo(sector[TagAt..]);
        sector[TagAt + 2] = (byte)geometry.Heads;
        sector[TagAt + 3] = (byte)geometry.SectorsPerTrack;
        sector[TagAt + 4] = (byte)drives;
        sector[0x1FE] = 0x55;
        sector[0x1FF] = 0xAA;
    }

    // Puts a message where the code is to find it, and gives where the next goes.
    private static int Message(Span<byte> sector, int at, int operand, ReadOnlySpan<byte> text)
    {
        int address = Relocated + at;
        sector[operand] = (byte)address;
        sector[operand + 1] = (byte)(address >> 8);
        text.CopyTo(sector[at..]);
        return at + text.Length;
    }

    /// <summary>
    ///  Gets the table of drives that Retrocore's master boot record says the disk is of, when the sector has it.
    /// </summary>
    /// <param name="sector">The first sector.</param>
    /// <returns>The table, or null.</returns>
    internal static PcDriveTable? DrivesOf(ReadOnlySpan<byte> sector) =>
        !sector[..ErrorAt].SequenceEqual(Code[..ErrorAt]) || !sector[TagAt..].StartsWith(Tag) || sector[TagAt + 4] > (byte)PcDriveTable.Any
            ? null
            : (PcDriveTable)sector[TagAt + 4];

    /// <summary>
    ///  Gets whether a first sector has code to start a partition: not zeros before the table.
    /// </summary>
    /// <param name="sector">The first sector.</param>
    /// <returns>Whether it has.</returns>
    internal static bool HasCode(ReadOnlySpan<byte> sector) => sector[..0x1BE].ContainsAnyExcept((byte)0);
}
