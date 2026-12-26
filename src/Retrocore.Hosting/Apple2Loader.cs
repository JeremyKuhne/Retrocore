// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  Builds a IIe from its ROMs, dumped or assembled from the SDK, and its disk images.
/// </summary>
internal static class Apple2Loader
{
    /// <summary>
    ///  Constructs a machine from explicit ROMs and disk paths.
    /// </summary>
    /// <param name="model">The IIe model.</param>
    /// <param name="roms">The system and video ROMs.</param>
    /// <param name="diskPath">
    ///  An optional ProDOS-order image for the Retrocore Block Controller (<c>.po</c>, <c>.hdv</c>, <c>.2mg</c> or
    ///  <c>.chd</c>), or a Disk II image with <paramref name="diskFirmware"/>.
    /// </param>
    /// <param name="diskFirmware">
    ///  External P5/P6 firmware to select native Disk II rather than the Retrocore Block Controller.
    /// </param>
    /// <param name="blockController">
    ///  Whether slot 7 holds the Retrocore Block Controller with no <paramref name="diskPath"/>, its slot empty;
    ///  ignored with <paramref name="diskFirmware"/>.
    /// </param>
    /// <returns>The initialized machine.</returns>
    internal static Apple2Machine Load(
        Apple2Model model,
        Apple2Roms roms,
        string? diskPath,
        DiskIIFirmware? diskFirmware = null,
        bool blockController = false)
    {
        if (diskPath is not null && diskFirmware is null && !ProFileMedia.IsBlockImage(diskPath))
        {
            throw new ArgumentException("Native floppy images require externally supplied Disk II boot and sequencer ROMs.");
        }

        string? blockPath = diskPath is null || diskFirmware is not null ? null : Path.GetFullPath(diskPath);
        (MemoryBlockDevice Disk, BlockImageCodec? Codec, byte[] Bytes)? block = blockPath is null ? null : ProFileMedia.Read(blockPath);
        Apple2Machine machine = new(model, roms, blockController: block is not null || (blockController && diskFirmware is null));

        if (diskFirmware is not null)
        {
            machine.Bus.InstallDiskII(slot: 6, diskFirmware);
            if (diskPath is not null) { Insert(machine.Drives[0], Path.GetFullPath(diskPath)); }
        }
        else if (machine.BlockController is { } storage && blockPath is not null && block is { } image)
        {
            // The launch's disk goes in as any other would, so it has its source and its default lock.
            Mount(storage, blockPath, image);
        }

        return machine;
    }

    /// <summary>
    ///  Inserts a WOZ image, or a flux image or a DOS- or ProDOS-order or 13-sector (<c>.d13</c>) sector image converted to a
    ///  WOZ disk, in a Disk II drive, in place of any disk there.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The image is read and checked before the disk in the drive comes out, so one that cannot be read leaves that
    ///   disk where it was.
    ///  </para>
    /// </remarks>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's full path.</param>
    internal static void Insert(Apple2FloppyDrive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        LoadedDisk loaded = DiskIIImage.Load(bytes, Path.GetExtension(path), writable: true);
        drive.Eject();
        MediaActions.Register(loaded.Disk, path, loaded.Codec, own);
        drive.Insert(loaded.Disk, path, loaded.Format);
    }

    /// <summary>
    ///  Inserts an image of a 5.25-inch disk in one of a disk port's drives, as in a Disk II's.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's full path.</param>
    internal static void Insert(DiskPort525Drive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        LoadedDisk loaded = DiskIIImage.Load(bytes, Path.GetExtension(path), writable: true);
        drive.Eject();
        MediaActions.Register(loaded.Disk, path, loaded.Codec, own);
        drive.Insert(loaded.Disk, path, loaded.Format);
    }

    /// <summary>
    ///  Inserts a 3.5-inch disk image (<c>.po</c>, <c>.2mg</c>, <c>.hdv</c>, <c>.img</c> or <c>.dsk</c>) in a 3.5
    ///  controller's drive or a UniDisk 3.5, in place of any disk there; as for a Disk II, the image is read and checked before that disk comes out.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's full path.</param>
    internal static void Insert(Apple2Disk35Drive drive, string path)
    {
        byte[] bytes = File.ReadAllBytes(path);
        Disk35Disk disk = Disk35Disk.Load(bytes);
        if (disk.IsMfm && drive is UniDisk35Drive)
        {
            throw new ArgumentException($"{drive.Info.Name} reads Apple's 400K and 800K disks; {path} is an MFM one.");
        }

        drive.Eject();
        BlockImageCodec? codec = BlockImageCodec.ForImage(bytes, Path.GetExtension(path));
        MediaActions.Register(disk, path, codec, bytes);
        drive.Insert(disk, path, codec?.Format ?? "PO");
    }

    /// <summary>
    ///  Inserts an image of a 400K or 800K disk, of its blocks, tracks or flux, in one of a disk port's 3.5-inch drives. The
    ///  image is read before the disk in the drive comes out, so a file that cannot be read leaves it in.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's full path.</param>
    internal static void Insert(DiskPort35Drive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        if (AppleFlux.LoadDisk35(bytes, Path.GetExtension(path)) is { } flux)
        {
            MediaActions.Register(flux.Disk, path, codec: null, own);
            drive.Insert(flux.Disk, path, flux.Format);
            return;
        }

        if (RecordedDisk35.IsImage(bytes))
        {
            RecordedDisk35 recorded = RecordedDisk35.Load(bytes, writable: true);
            if (recorded.IsMfm)
            {
                throw new ArgumentException($"{drive.Info.Name} reads Apple's 400K and 800K disks; {path} is an MFM one.");
            }

            RecordedDisk35Codec tracks = new(recorded.IsMoof);
            MediaActions.Register(recorded, path, tracks, bytes);
            drive.Insert(recorded, path, tracks.Format);
            return;
        }

        Disk35Disk disk = Disk35Disk.Load(bytes);
        if (disk.IsMfm)
        {
            throw new ArgumentException($"{drive.Info.Name} reads Apple's 400K and 800K disks; {path} is an MFM one.");
        }

        BlockImageCodec? codec = BlockImageCodec.ForImage(bytes, Path.GetExtension(path));
        MediaActions.Register(disk, path, codec, bytes);
        drive.Insert(disk, path, codec?.Format ?? "PO");
    }

    /// <summary>
    ///  Inserts a ProDOS-order image (<c>.po</c>, <c>.hdv</c>, or a <c>.2mg</c> or <c>.chd</c> of them) in the Retrocore Block
    ///  Controller, in place of any disk there, while the machine runs or before it starts; as for a Disk II, the image
    ///  is read and checked before that disk comes out. It loads with its default lock: locked from a read-only image,
    ///  else with a 2MG's locked flag, else unlocked.
    /// </summary>
    /// <param name="storage">The Retrocore Block Controller.</param>
    /// <param name="path">The image's path.</param>
    /// <exception cref="InvalidDataException">The file is not a whole number of blocks, or holds too many.</exception>
    internal static void Insert(RetrocoreBlockController storage, string path)
    {
        path = Path.GetFullPath(path);
        (MemoryBlockDevice, BlockImageCodec?, byte[]) image = ProFileMedia.Read(path);
        storage.Eject();
        Mount(storage, path, image);
    }

    private static void Mount(RetrocoreBlockController storage, string path, (MemoryBlockDevice Disk, BlockImageCodec? Codec, byte[] Bytes) image)
    {
        MediaActions.Register(image.Disk, path, image.Codec, image.Bytes);
        storage.Insert(image.Disk, path, image.Codec?.Format ?? Path.GetExtension(path).TrimStart('.').ToUpperInvariant());
    }
}