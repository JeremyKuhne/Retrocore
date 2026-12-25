// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Makes empty disks of the TRS-80 Model II's TRSDOS 1.2 and 2.0, laid out as their <c>FORMAT</c> lays them out
///  (<see cref="Model2Disk"/>).
/// </summary>
/// <remarks>
///  <para>
///   <c>FORMAT</c> puts the machine's diagnostics on track 0, and a program that says that the disk has no system. Those
///   are Tandy's, so they are not here, nor is its notice in each track's last sector. The systems need neither.
///  </para>
/// </remarks>
internal static class Model2Formatter
{
    private const int Directory = 44;
    private const int Copy = 52;
    private const byte Empty = 0xE5;

    /// <summary>
    ///  Makes the disk.
    /// </summary>
    /// <param name="isOlder">Whether it is TRSDOS 1.2's, not 2.0's.</param>
    /// <param name="name">The disk's name, up to 8 characters.</param>
    /// <returns>The disk.</returns>
    internal static FloppyDisk Format(bool isOlder, string name)
    {
        // Every 2.0 disk has two bytes of its own in each track's last sector.
        byte[] identity = new byte[2];
        Random.Shared.NextBytes(identity);
        FloppyDisk disk = new();
        for (int track = 0; track < Model2Disk.Tracks; track++)
        {
            IEnumerable<int> numbers = Enumerable.Range(0, Model2Disk.SectorsPerTrack).Select(place => isOlder ? OlderNumber(place) : Number(place));
            disk.Format(track, 0, [.. numbers.Select(number => Sector(track, number))]);
        }

        disk.MarkSaved();
        return disk;

        FloppySector Sector(int track, int number)
        {
            bool isDirectory = track == Directory || (track == Copy && !isOlder);
            byte[] data = new byte[track == 0 ? Model2Disk.FirstTrackSectorSize : Model2Disk.SectorSize];
            if (number == Model2Disk.SectorsPerTrack && !isOlder)
            {
                data[0] = 0x7F;
                identity.CopyTo(data, 1);
                data[3] = Directory;
                data[4] = Copy;
            }
            else if (track == 0)
            {
                FirstTrack(data, number, isOlder, name);
            }
            else if (isDirectory)
            {
                DirectoryTrack(data, number, isOlder);
            }
            else
            {
                data.AsSpan().Fill(Empty);
            }

            return new((byte)track, 0, (byte)number, data, doubleDensity: track != 0);
        }
    }

    // The sectors in the order they are around a track. TRSDOS 1.2 has each of the first half before the one 13 later, and
    // the next pair 8 later; 2.0 has the last first, and then every fifth.
    private static int OlderNumber(int place) => (place / 2 * 8 % 13) + (place % 2 * 13) + 1;

    private static int Number(int place) => place == 0 ? Model2Disk.SectorsPerTrack : ((place - 1) / 5) + ((place - 1) % 5 * 5) + 1;

    private static void FirstTrack(byte[] data, int number, bool isOlder, string name)
    {
        switch (number)
        {
            case 1:
                // The hash of PASSWORD, which the systems take when none is given. The dates after it are left empty.
                data.AsSpan(0, 8).Fill((byte)' ');
                Encoding.ASCII.GetBytes(name).CopyTo(data, 0);
                data[8] = 0xE0;
                data[9] = 0x42;
                data[0x10] = isOlder ? (byte)0x10 : (byte)0x20;
                break;

            case 2:
                data[0] = Directory;
                data[1] = isOlder ? (byte)1 : (byte)2;
                "TRSDOS  "u8.CopyTo(data.AsSpan(2));
                break;

            case 4:
                // The command that a start from the disk runs: none.
                data[0] = 0x0D;
                break;

            default:
                data.AsSpan().Fill(Empty);
                break;
        }
    }

    private static void DirectoryTrack(byte[] data, int number, bool isOlder)
    {
        if (number == 1)
        {
            Tables(data, isOlder);
        }
        else if (number > 2 || !isOlder)
        {
            for (int entry = 0; entry < data.Length; entry += Model2Disk.EntrySize)
            {
                Model2Disk.ClearEntry(data.AsSpan(entry, Model2Disk.EntrySize), isOlder);
            }
        }
    }

    // The granules in use: track 0's, the directory's and its copy's.
    private static void Tables(byte[] data, bool isOlder)
    {
        if (isOlder)
        {
            data.AsSpan(0, Model2Disk.Tracks * 2).Fill(0xE0);
            data[0] = 0xFF;
            data[Directory] = 0xFF;
            data[0x9A] = Directory;
            data[0x9B] = 1;
            return;
        }

        data[0x60] = 0x1F;
        data[0x60 + Directory] = 0x5F;
        data[0x60 + Copy] = 0x3F;
        data[0xAD] = Directory;
        data[0xAE] = 2;
    }
}
