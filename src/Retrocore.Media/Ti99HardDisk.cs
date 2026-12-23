// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media;

/// <summary>
///  The layout of a TI-99/4A hard disk's image: its 256-byte sectors in the order of their cylinders, heads and
///  numbers, with no header.
/// </summary>
/// <remarks>
///  <para>
///   From <i>Hard Disk Internal Data Structures</i> in Myarc's manual for its Hard and Floppy Disk Controller. Sector 0
///   is the volume information block: the volume's name in bytes 0-9, its allocation units in 10-11, the sectors a
///   track in 12, <c>WIN</c> or three parameters of the disk's in 13-15, and in 16-17 the sectors of an allocation unit
///   less 1 (four bits), the heads less 1 (four), buffered stepping (one) and the first cylinder with write
///   precompensation (seven). Bytes 22-23 count the root directory's files and subdirectories, and 24-25 point to its
///   file descriptor index record, by allocation unit. Sectors 1-31 are the bit map, and 64 and up hold the rest.
///  </para>
///  <para>
///   What the manual leaves out is as the card's DSR ROM has it: an allocation unit's size is a power of two, and the
///   bit map's first bit is the first byte's highest, 1 for used. It keeps the precompensation's cylinder in units of
///   16 and, as three parameters in 13-15, the allocation units kept for directories, the step rate and the cylinder
///   from which the write current is reduced, over 8.
///  </para>
/// </remarks>
public static class Ti99HardDisk
{
    /// <summary>
    ///  The sector size.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  The sectors a track of a common drive, which <see cref="CreateBlank"/> gives a disk.
    /// </summary>
    public const int SectorsPerTrack = 32;

    /// <summary>
    ///  The heads of a common drive, which <see cref="CreateBlank"/> gives a disk.
    /// </summary>
    public const int Heads = 4;

    // The bit map holds 31 sectors of bits; the manual's highest count.
    private const int MostUnits = 0xF800;

    private const int BitMapStart = SectorSize;
    private const int FirstFreeSector = 64;

    // What the volume information block's name is padded with.
    private const int NameLength = 10;

    /// <summary>
    ///  Gets a disk's cylinders, heads and sectors a track: its volume information block's, or a common drive's 4 heads
    ///  and 32 sectors when it has none.
    /// </summary>
    /// <param name="image">The disk's image.</param>
    /// <returns>The geometry, with a cylinder for each whole or part one the image has.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not whole sectors, or too long for the controller.
    /// </exception>
    public static (int Cylinders, int Heads, int Sectors) Geometry(ReadOnlySpan<byte> image)
    {
        if (image.IsEmpty || image.Length % SectorSize != 0)
        {
            throw new InvalidDataException("A TI-99/4A hard disk's image is whole 256-byte sectors.");
        }

        int sectors = image[12], heads = (image[16] & 0x0F) + 1;
        int units = BinaryPrimitives.ReadUInt16BigEndian(image[10..]);
        int unitSize = (image[16] >> 4) + 1;
        long used = (long)units * unitSize;
        if (units is 0 or > MostUnits
            || sectors is not (>= 9 and <= 64)
            || !int.IsPow2(unitSize)
            || used > image.Length / SectorSize)
        {
            (heads, sectors) = (Heads, SectorsPerTrack);
        }

        int track = heads * sectors * SectorSize;
        int cylinders = (int)(((long)image.Length + track - 1) / track);
        return cylinders <= 2048
            ? (cylinders, heads, sectors)
            : throw new InvalidDataException(
                $"A disk of {cylinders} cylinders is larger than the controller's 2048.");
    }

    /// <summary>
    ///  Creates a formatted disk with an empty root directory, as Myarc's disk manager leaves one: 4 heads, 32 sectors
    ///  a track, and the manager's own default step rate.
    /// </summary>
    /// <param name="cylinders">The cylinders, up to 1024.</param>
    /// <param name="name">The volume's name, up to 10 characters without a space or a period.</param>
    /// <returns>The image.</returns>
    /// <exception cref="ArgumentException"><paramref name="name"/> is not a volume's name.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The disk is too small or too large.</exception>
    public static byte[] CreateBlank(int cylinders, string name)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(cylinders, 2);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(cylinders, 1024);
        if (name.Length is 0 or > NameLength || name.Any(letter => letter is <= ' ' or '.' or > '~'))
        {
            throw new ArgumentException(
                $"A volume's name is 1 to {NameLength} characters without a space or a period.",
                nameof(name));
        }

        int sectors = cylinders * Heads * SectorsPerTrack;
        int unitSize = 1;
        while (sectors / unitSize > MostUnits)
        {
            unitSize *= 2;
        }

        byte[] image = new byte[sectors * SectorSize];
        Span<byte> volume = image.AsSpan(0, SectorSize);
        Encoding.ASCII.GetBytes(name.PadRight(NameLength), volume);
        BinaryPrimitives.WriteUInt16BigEndian(volume[10..], (ushort)(sectors / unitSize));
        volume[12] = SectorsPerTrack;

        // Step rate 1, the manager's default, and no reduced write current or precompensation, which an image has no
        // use for. The index record is the first free allocation unit.
        volume[14] = 1;
        volume[16] = (byte)(((unitSize - 1) << 4) | (Heads - 1));
        int index = FirstFreeSector / unitSize;
        BinaryPrimitives.WriteUInt16BigEndian(volume[24..], (ushort)index);
        for (int unit = 0; unit <= index; unit++)
        {
            image[BitMapStart + (unit / 8)] |= (byte)(0x80 >> (unit % 8));
        }

        return image;
    }
}
