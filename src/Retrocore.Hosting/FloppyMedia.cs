// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Hosting;

/// <summary>
///  Puts TRS-80, Color Computer, Kaypro, Coleco Adam, TI-99/4A, Atari ST and IMSAI disk images in their drives, recording where
///  each came from so it saves back.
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
    ///  Whose drive it is: a TRS-80's reads JV1, JV3, DMK, IMD, Teledisk and A2R, a Color Computer's or a Dragon's JVC,
    ///  VDK and DMK, a Kaypro's and an Adam's raw images, IMD and DMK, a TI-99/4A's sector dumps and DMK, and an Atari
    ///  ST's ST, MSA, STX, IMD and DMK.
    /// </param>
    internal static void Insert(FloppyDrive drive, string path, FloppyFamily family)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        string extension = Path.GetExtension(full);
        (FloppyDisk disk, string format) = family switch
        {
            FloppyFamily.Coco => Trs80DiskImage.ReadCoco(bytes, extension),
            FloppyFamily.Kaypro => Trs80DiskImage.ReadKaypro(bytes, extension),
            FloppyFamily.Adam => Trs80DiskImage.ReadAdam(bytes, extension),
            FloppyFamily.Ti99 => Trs80DiskImage.ReadTi99(bytes, extension),
            FloppyFamily.AtariSt => Trs80DiskImage.ReadAtariSt(bytes, extension),
            _ => Trs80DiskImage.Read(bytes, extension)
        };

        drive.Eject();
        MediaActions.Register(disk, full, FloppyImageCodec.ForImage(format, bytes), bytes);
        drive.Insert(disk, full, format);
    }

    /// <summary>
    ///  Inserts a disk image in an IMSAI's drive, as <see cref="Insert(FloppyDrive, string, FloppyFamily)"/> does: an
    ///  8-inch disk's sectors, IMD, Teledisk or DMK.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    internal static void Insert(ImsaiFloppyDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadIbm3740(bytes, Path.GetExtension(full));
        drive.Eject();
        MediaActions.Register(disk, full, FloppyImageCodec.ForImage(format, bytes), bytes);
        drive.Insert(disk, full, format);
    }
}
