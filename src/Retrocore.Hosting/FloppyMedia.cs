// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Hosting;

/// <summary>
///  Puts TRS-80, Color Computer, Kaypro, Coleco Adam, TI-99/4A, Atari ST, MSX, IBM PC, Spectrum +3, Amstrad CPC,
///  Commodore 1581 and IMSAI disk images in their drives, recording where each came from so it saves back.
/// </summary>
internal static class FloppyMedia
{
    /// <summary>
    ///  Inserts a disk image in a drive, in place of any disk there: the image is read and checked first, so a bad
    ///  one leaves that disk.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    /// <param name="family">
    ///  Whose drive it is. Each reads HFE and the flux formats (<see cref="FluxImage"/>); a TRS-80's also reads JV1, JV3,
    ///  DMK, IMD and Teledisk, a Color Computer's or a Dragon's JVC, VDK and DMK, a Kaypro's and an Adam's raw images, IMD
    ///  and DMK, a TI-99/4A's sector dumps and DMK, an Atari ST's ST, MSA, STX, IPF, IMD and DMK, an MSX's sectors, IMD
    ///  and DMK, an IBM PC's raw images, DMK, IMD and Teledisk, a Spectrum +3's or an Amstrad CPC's EDSK,
    ///  IPF, IMD and DMK, and a Commodore 1581's D81, IMD and DMK.
    /// </param>
    internal static void Insert(FloppyDrive drive, string path, FloppyFamily family)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        string extension = Path.GetExtension(full);
        (FloppyDisk disk, string format) = Read(bytes, extension, family);
        drive.Eject();
        MediaActions.Register(disk, full, FloppyImageCodec.ForImage(format, bytes), own);
        drive.Insert(disk, full, format);
    }

    /// <summary>
    ///  Gets the cylinders a disk image has, to choose a drive that reads it.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="family">Whose drive it is.</param>
    /// <returns>The cylinders.</returns>
    internal static int Cylinders(string path, FloppyFamily family)
    {
        string full = Path.GetFullPath(path);
        return Read(KryoFluxImage.ReadFile(full, out _), Path.GetExtension(full), family).Disk.Cylinders;
    }

    /// <summary>
    ///  Reads an MFM disk's image for a Commodore 1571: IMD, Teledisk, DMK, HFE, or an IBM PC's or a Kaypro's sectors.
    /// </summary>
    /// <param name="bytes">The image.</param>
    /// <param name="extension">The file's extension, with its dot.</param>
    /// <returns>
    ///  The disk and its format, or null for another image: a GCR disk's, or a flux capture, which can be of either kind.
    /// </returns>
    /// <exception cref="InvalidDataException">
    ///  The image is damaged, or its disk has more tracks than the 1571's head reaches.
    /// </exception>
    internal static (FloppyDisk Disk, string Format)? Read1571(byte[] bytes, string extension)
    {
        (FloppyDisk Disk, string Format)? read = FluxImage.Find(bytes, extension) switch
        {
            null => ReadSectors(bytes, extension),
            HfeFormat.Name => FluxImage.Read(bytes, extension),
            _ => null
        };

        if (read is { } found) { CheckReach1571(found.Disk); }
        return read;

        static (FloppyDisk Disk, string Format)? ReadSectors(byte[] bytes, string extension) =>
            extension.ToLowerInvariant() switch
            {
                ".d64" or ".d67" or ".d71" or ".g64" or ".g71" or ".nib" or ".nbz" => null,
                ".dmk" => (DmkFormat.Read(bytes), "DMK"),
                ".imd" => (ImdFormat.Read(bytes), "IMD"),
                _ when ImdFormat.IsImd(bytes) => (ImdFormat.Read(bytes), "IMD"),
                ".td0" => (TelediskFormat.Read(bytes), "TD0"),
                ".img" or ".ima" when PcDiskFormat.IsImage(bytes) => (PcDiskFormat.Read(bytes), PcDiskFormat.Name),
                ".img" or ".ima" when KayproFormat.IsImage(bytes.Length) => (KayproFormat.Read(bytes), "IMG"),
                _ => null
            };
    }

    /// <summary>
    ///  Refuses a disk with more tracks than a Commodore 1571's head reaches.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <exception cref="InvalidDataException">It has more.</exception>
    internal static void CheckReach1571(FloppyDisk disk)
    {
        const int Reached = 42;
        if (disk.Cylinders > Reached)
        {
            throw new InvalidDataException($"The disk has {disk.Cylinders} tracks on a side, and a 1571's head reaches {Reached}.");
        }
    }

    /// <summary>
    ///  Gets whether a disk image is of a 3½-inch diskette of 720 KB or 1.44 MB: of 80 tracks, and not of the 15 sectors
    ///  that a 5¼-inch one of 1.2 MB has on each.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="family">Whose drive it is.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsInch35(string path, FloppyFamily family)
    {
        const int PastFortyTracks = 43;
        string full = Path.GetFullPath(path);
        FloppyDisk disk = Read(KryoFluxImage.ReadFile(full, out _), Path.GetExtension(full), family).Disk;
        return disk.Cylinders >= PastFortyTracks && disk.Track(0, 0).Count is not (0 or 15);
    }

    private static (FloppyDisk Disk, string Format) Read(byte[] bytes, string extension, FloppyFamily family) =>
        FluxImage.Read(bytes, extension) ?? family switch
        {
            FloppyFamily.Coco => Trs80DiskImage.ReadCoco(bytes, extension),
            FloppyFamily.Kaypro => Trs80DiskImage.ReadKaypro(bytes, extension),
            FloppyFamily.Adam => Trs80DiskImage.ReadAdam(bytes, extension),
            FloppyFamily.Ti99 => Trs80DiskImage.ReadTi99(bytes, extension),
            FloppyFamily.AtariSt => Trs80DiskImage.ReadAtariSt(bytes, extension),
            FloppyFamily.Msx => Trs80DiskImage.ReadMsx(bytes, extension),
            FloppyFamily.Pc => Trs80DiskImage.ReadPc(bytes, extension),
            FloppyFamily.Commodore1581 => Trs80DiskImage.Read1581(bytes, extension),
            FloppyFamily.Spectrum => Trs80DiskImage.ReadSpectrum(bytes, extension),
            _ => Trs80DiskImage.Read(bytes, extension)
        };

    /// <summary>
    ///  Inserts a disk image in an IMSAI's drive, as <see cref="Insert(FloppyDrive, string, FloppyFamily)"/> does: an
    ///  8-inch disk's sectors, IMD, Teledisk, DMK or flux.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    internal static void Insert(ImsaiFloppyDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        string extension = Path.GetExtension(full);
        (FloppyDisk disk, string format) = FluxImage.Read(bytes, extension) ?? Trs80DiskImage.ReadIbm3740(bytes, extension);
        drive.Eject();
        MediaActions.Register(disk, full, FloppyImageCodec.ForImage(format, bytes), own);
        drive.Insert(disk, full, format);
    }
}
