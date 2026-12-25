// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Debug;

/// <summary>
///  Reads a 140K disk image file's sectors: a <c>.dsk</c> image as it is, or a <c>.woz</c>, <c>.nib</c>,
///  <c>.a2r</c> or <c>.scp</c> image's track data read back into sectors in DOS order, as the Apple Pascal disks preserved as WOZ images are.
/// </summary>
internal static class DiskImageFile
{
    /// <summary>
    ///  Reads an image's sectors.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>The 143,360 bytes of its sectors, in DOS order.</returns>
    public static byte[] Sectors(string path)
    {
        byte[] image = File.ReadAllBytes(path);
        return Recorded(path, image) is { } disk ? SectorDiskReader.Read(disk, proDosOrder: false) : image;
    }

    /// <summary>
    ///  Reads an image that has a disk's tracks as they are recorded, rather than its sectors.
    /// </summary>
    /// <param name="path">The image's path, whose extension says its format.</param>
    /// <param name="image">Its bytes.</param>
    /// <returns>The disk, or null for an image of sectors.</returns>
    /// <exception cref="InvalidDataException">The image does not read as its format.</exception>
    internal static WozDisk? Recorded(string path, byte[] image) => Path.GetExtension(path).ToLowerInvariant() switch
    {
        ".woz" => WozDisk.Load(image),
        ".nib" => NibImage.Read(image),
        ".a2r" or ".scp" => DiskIIImage.Load(image, Path.GetExtension(path)).Disk,
        _ => null
    };
}
