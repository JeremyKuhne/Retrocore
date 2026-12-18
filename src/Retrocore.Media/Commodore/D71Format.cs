// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads and writes D71 images: a double-sided 1571 disk's 1,366 sectors of 256 bytes in order, tracks 1-35 on the
///  first side and 36-70 on the second, and optionally a byte of error code for each sector after them (the VICE
///  manual, 17.7).
/// </summary>
/// <remarks>
///  <para>
///   Each side is laid out as a <see cref="D64Format"/> image's tracks are, the second side's headers naming tracks
///   36-70 (the 1571 User's Guide's appendix C), both with the disk ID from track 18 sector 0. An error table is
///   handled as a D64's: codes that all say a sector is good are dropped, and one that marks a sector damaged is
///   refused.
///  </para>
/// </remarks>
public static class D71Format
{
    /// <summary>
    ///  The size of an image without error codes.
    /// </summary>
    public const int Size = D64Format.Size * 2;

    /// <summary>
    ///  The size of an image with an error code for each sector.
    /// </summary>
    public const int SizeWithErrors = Size + (GcrLayout.Sectors * 2);

    /// <summary>
    ///  Gets whether bytes are the size of a D71 image.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they are.</returns>
    public static bool IsD71(ReadOnlySpan<byte> image) => image.Length is Size or SizeWithErrors;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk, with its second side.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not a D71 image's size, or its error table marks a sector damaged.
    /// </exception>
    public static CommodoreDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsD71(image))
        {
            throw new InvalidDataException($"A D71 image is {Size} bytes, or {SizeWithErrors} with error codes.");
        }

        if (image.Length == SizeWithErrors)
        {
            ReadOnlySpan<byte> errors = image[Size..];
            int damaged = errors.IndexOfAnyExcept((byte)0x00, (byte)0x01);
            if (damaged >= 0)
            {
                int side = damaged / GcrLayout.Sectors;
                int index = damaged % GcrLayout.Sectors;
                int track = 1;
                while (track < GcrLayout.Tracks && GcrLayout.FirstSector(track + 1) <= index) { track++; }
                throw new InvalidDataException(
                    $"The D71 image's error table marks track {track + (GcrLayout.Tracks * side)}, sector "
                        + $"{index - GcrLayout.FirstSector(track)} damaged (code ${errors[damaged]:X2}). Retrocore cannot "
                        + "reproduce the damage; a G71 image of the disk keeps it.");
            }
        }

        CommodoreDisk disk = D64Format.ReadSectors(image[..D64Format.Size], CommodoreDos.Dos2);
        (byte, byte) id = (image[D64Format.IdOffset], image[D64Format.IdOffset + 1]);
        D64Format.LayOut(disk.TakeBack(), image[D64Format.Size..Size], id, CommodoreDos.Dos2, side: 1);
        disk.MarkSaved();
        return disk;
    }

    /// <summary>
    ///  Writes a disk's sectors as an image, without error codes; a disk with nothing written on a second side has that
    ///  side's sectors written as zeros, listed as one unreadable entry.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image, and the sectors that could not be read, as "track 53, sector 0".</returns>
    public static (byte[] Image, IReadOnlyList<string> Unreadable) Write(CommodoreDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        (byte[] front, IReadOnlyList<string> frontUnreadable) = D64Format.WriteSectors(disk, CommodoreDos.Dos2, side: 0, out _);
        if (disk.Back is not { HasWriting: true } surface)
        {
            return ([.. front, .. new byte[D64Format.Size]], [.. frontUnreadable, "every sector of side 1 (tracks 36-70)"]);
        }

        (byte[] back, IReadOnlyList<string> backUnreadable) = D64Format.WriteSectors(surface, CommodoreDos.Dos2, side: 1, out _);
        return ([.. front, .. back], [.. frontUnreadable, .. backUnreadable]);
    }
}
