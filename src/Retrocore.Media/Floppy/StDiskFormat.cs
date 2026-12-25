// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes an Atari ST disk's sectors as <c>.st</c> files have them: each cylinder's side 0, then its side 1,
///  every track's 512-byte sectors from 1 up, with no header.
/// </summary>
/// <remarks>
///  <para>
///   The file doesn't say how many sides the disk has, or sectors to a track. The disk's boot sector does, at
///   <c>$13</c> to <c>$1B</c> (<em>A Hitchhiker's Guide to the BIOS</em>, Atari, 1985, "Boot Sector"), and is believed
///   when the length agrees. Copy-protected and self-starting disks often have something else there, so otherwise the
///   length decides, among one or two sides of 80 to 86 cylinders with 8 to 11 sectors to a track, or two with a
///   high-density disk's 18.
///  </para>
///  <para>
///   An MSX's <c>.dsk</c> files have their sectors in this order too, and the same fields in the boot sector.
///  </para>
///  <para>
///   A save lists what isn't such sectors as lost, in double density with the <c>$FB</c> mark, no CRC errors and IDs
///   naming their own track and side. It also lists a boot sector that would have the image's tracks read back in other
///   places, as an 80-track single-sided disk's does if it was copied from a 40-track double-sided one.
///  </para>
/// </remarks>
public static class StDiskFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "ST";

    /// <summary>
    ///  Gets whether an image is as long as an Atari ST disk.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsImage(ReadOnlySpan<byte> image) => StGeometry.Find(image) is not null;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image's length is no Atari ST disk's.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        StGeometry geometry = StGeometry.Find(image) ?? throw new InvalidDataException(
            $"An Atari ST image holds whole tracks of 8 to 11 sectors, or 18, and {image.Length:N0} bytes are no such "
                + "disk.");

        return geometry.Read(image);
    }

    /// <summary>
    ///  Writes a disk as an image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        StGeometry geometry = StGeometry.WithoutHeader(disk);
        byte[] image = geometry.Write(disk, losses);

        // One side of 80 tracks is as long as two of 40, and the reader believes the boot sector.
        if (StGeometry.Find(image) is { } found && found != geometry)
        {
            losses.Add(
                $"The disk's shape: it has {geometry.Cylinders} tracks on {geometry.Sides} side(s), and its boot "
                    + $"sector makes this image one of {found.Cylinders} tracks on {found.Sides}.");
        }

        return new(image, losses.ToList());
    }
}
