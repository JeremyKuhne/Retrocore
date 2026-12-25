// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Makes an empty LDOS, TRSDOS 6 or LS-DOS data disk.
/// </summary>
/// <remarks>
///  <para>
///   The disk is as the three systems' own <c>FORMAT</c> leaves one, on the emulated machines, and as <i>The
///   Programmer's Guide to TRSDOS Version 6</i> (chapter 5) describes its directory: 40 tracks of 18 double-density
///   sectors, three granules of six to a track, the directory on cylinder 20 with <c>BOOT/SYS</c> and <c>DIR/SYS</c> in
///   it, a copy of the GAT on track 0, and <c>$6D $B6</c> where nothing is written. With two sides a cylinder has six
///   granules, and the directory has the second side of its own too; with 80 tracks the directory is on cylinder 40. The boot sector
///   is our own: it says that the disk has no system.
///  </para>
/// </remarks>
internal static class LdosFormatter
{
    private const int Sectors = 18;
    private const int SideGranules = 3;
    private const byte DirectoryMark = 0xF8;

    /// <summary>
    ///  Makes the disk.
    /// </summary>
    /// <param name="version">The system's version, in hex: <c>$51</c>, <c>$62</c> or <c>$63</c>.</param>
    /// <param name="name">The disk's name, up to 8 characters.</param>
    /// <param name="cylinders">Its cylinders, 40 or 80.</param>
    /// <param name="sides">Its sides.</param>
    /// <returns>The disk.</returns>
    internal static FloppyDisk Format(byte version, string name, int cylinders = 40, int sides = 1)
    {
        int directory = cylinders / 2;
        byte[] gat = Gat(version, name, cylinders, sides);
        byte[] boot = Boot((byte)directory);
        FloppyDisk disk = new();
        for (int track = 0; track < cylinders * sides; track++)
        {
            // Sectors 0 to 8 are in every other place around the track, and 9 to 17 in those between, as FORMAT has them.
            (int cylinder, int side) = Math.DivRem(track, sides);
            IEnumerable<int> numbers = Enumerable.Range(0, Sectors).Select(place => (place / 2) + (place % 2 * (Sectors / 2)));
            disk.Format(cylinder, side, [.. numbers.Select(number => Sector(cylinder, side, number))]);
        }

        disk.MarkSaved();
        return disk;

        FloppySector Sector(int cylinder, int side, int number)
        {
            bool isDirectory = cylinder == directory;
            byte[] data = (cylinder, (side * Sectors) + number) switch
            {
                (_, 0) when isDirectory => gat,
                (_, 1) when isDirectory => Hit(),
                (_, 2) when isDirectory => Entry("BOOT", attributes: 0x5E, sectors: 5, cylinder: 0, granules: 1, version),
                (_, 3) when isDirectory => Entry("DIR", attributes: 0x5D, sides * Sectors, directory, sides * SideGranules, version),
                _ when isDirectory => new byte[LdosDisk.SectorSize],
                (0, 0 or 1) => boot,
                (0, 2) => [version, .. new byte[LdosDisk.SectorSize - 1]],
                (0, 3) => gat,
                _ => [.. Enumerable.Range(0, LdosDisk.SectorSize).Select(index => (byte)(index % 2 == 0 ? 0x6D : 0xB6))]
            };

            byte mark = isDirectory ? DirectoryMark : (byte)0xFB;
            return new((byte)cylinder, (byte)side, (byte)number, data, doubleDensity: true, mark);
        }
    }

    // The granules in use, then those that are locked out, then the disk's version, shape, password, name and date.
    private static byte[] Gat(byte version, string name, int cylinders, int sides)
    {
        byte noSuchGranules = (byte)(0xFF << (sides * SideGranules));
        int directory = cylinders / 2;
        byte[] gat = new byte[LdosDisk.SectorSize];
        gat.AsSpan(0, 0xCB).Fill(0xFF);
        gat.AsSpan(0, cylinders).Fill(noSuchGranules);
        gat.AsSpan(0x60, cylinders).Fill(noSuchGranules);
        gat[0] |= 1;
        gat[directory] = 0xFF;
        gat[0xCB] = version;
        gat[0xCC] = (byte)(cylinders - 35);

        // Double density, and from TRSDOS 6 a data disk, whose directory keeps no places for the system's files. LS-DOS
        // 6.3's entries have their files' times.
        byte twoSides = sides == 2 ? (byte)0x20 : (byte)0;
        gat[0xCD] = (byte)((version >= 0x63 ? 0xC8 : version >= 0x60 ? 0xC0 : 0x40) | twoSides | (SideGranules - 1));

        // The master password is the hash of PASSWORD, which the systems take when none is given.
        gat[0xCE] = 0xE0;
        gat[0xCF] = 0x42;
        gat.AsSpan(0xD0, 16).Fill((byte)' ');
        Encoding.ASCII.GetBytes(name).CopyTo(gat, 0xD0);
        if (version < 0x60)
        {
            // The command that a start from the disk runs: none.
            gat[0xE0] = 0x0D;
            gat.AsSpan(0xE1, 0x1F).Fill((byte)' ');
        }
        else
        {
            // The drive's table: a 5-inch double-density drive, its sides, its last cylinder and sector, three granules of
            // six sectors, and the directory's cylinder.
            byte[] drive =
            [
                0x03, .. "LSI"u8, 0x44, (byte)(0x42 | twoSides), 0x00, (byte)(cylinders - 1), Sectors - 1, 0x45, (byte)directory
            ];

            drive.CopyTo(gat, gat.Length - drive.Length);
        }

        return gat;
    }

    private static byte[] Hit()
    {
        byte[] hit = new byte[LdosDisk.SectorSize];
        hit[0] = LdosDisk.Hash(LdosDisk.Key("BOOT", "SYS"));
        hit[1] = LdosDisk.Hash(LdosDisk.Key("DIR", "SYS"));
        return hit;
    }

    // The first entry of a directory sector.
    private static byte[] Entry(string name, byte attributes, int sectors, int cylinder, int granules, byte version)
    {
        byte[] sector = new byte[LdosDisk.SectorSize];
        sector[0] = attributes;
        LdosDisk.Key(name, "SYS").CopyTo(sector, 5);

        // The owner's password, as each system's FORMAT gives it, so that no one removes the file.
        (sector[16], sector[17]) = version < 0x60 ? ((byte)0xAE, (byte)0x01) : ((byte)0xF6, (byte)0x37);
        if (version < 0x63)
        {
            sector[18] = LdosDisk.BlankPassword & 0xFF;
            sector[19] = LdosDisk.BlankPassword >> 8;
        }

        sector[20] = (byte)sectors;
        sector[22] = (byte)cylinder;
        sector[23] = (byte)(granules - 1);
        sector.AsSpan(24, 8).Fill(0xFF);
        return sector;
    }

    // Loaded at $4300 on the Model III and the Model 4, whose video memory is at $3C00.
    private static byte[] Boot(byte directory)
    {
        const int Load = 0x4300;
        byte[] message = [.. "THIS DISK HAS NO SYSTEM"u8];
        byte[] code =
        [
            0x00, 0xFE, directory,                  // The directory's cylinder, in what runs as cp directory
            0xF3,                                   // di
            0x21, 0x11, Load >> 8,                  // ld hl,message
            0x11, 0x00, 0x3C,                       // ld de,$3C00
            0x01, (byte)message.Length, 0x00,       // ld bc,the message's length
            0xED, 0xB0,                             // ldir
            0x18, 0xFE,                             // jr $
            .. message
        ];

        return [.. code, .. new byte[LdosDisk.SectorSize - code.Length]];
    }
}
