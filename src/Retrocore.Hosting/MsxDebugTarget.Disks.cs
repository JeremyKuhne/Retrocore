// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    // The disk interface's ROM by MAME's name, and the set it is in.
    private const string DiskRomName = "fs_cf351.rom";
    private const string DiskSetName = "fscf351";

    // The disk interface for an MSX without one, in the ROM library.
    private const string DiskHardware = "msx-fscf351";

    /// <summary>
    ///  Gets the emulated seconds the ROMs take to be ready for a program: to BASIC's prompt, or with the disk interface
    ///  to its question for the date. An MSX2's clock has the date, so BASIC doesn't ask.
    /// </summary>
    internal double StartupSeconds => _machine.Bus.Model switch
    {
        MsxModel.Nms8250 => 12,
        MsxModel.FsA1wx or MsxModel.FsA1st => 20,
        MsxModel.Cx5m => _machine.Bus.DiskInterface is null ? 7 : 11,
        _ => _machine.Bus.DiskInterface is null ? 6 : 10
    };

    // The disk interface that the launch's diskController or disks ask for, or null, as on the FS-A1ST, whose other ROMs
    // have its own. Without the library it runs the dump of its ROM where there is one, or else the SDK's build.
    private static IMsxDiskInterface? DiskInterface(JsonObject args, LibraryRoms? library, MsxModel model, string?[] disks)
    {
        if (!HasDiskInterface(args, model, disks) || model == MsxModel.FsA1st) { return null; }
        if (library is not null)
        {
            return Fit(
                HasOwnDrives(model) ? library.Selections[0].Read("disk") : library.Choose(args, DiskHardware).Read("rom"),
                model);
        }

        string? roms = args.String("roms");
        if (roms != "sdk")
        {
            foreach (string folder in LaunchRoms.Folders(args, RomVariable, RomFolder))
            {
                bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
                if (LaunchRoms.LoadFrom(folder, named, directory => LoadDiskInterface(directory, model)) is { } found)
                {
                    return found;
                }
            }
        }

        if (roms != "dumps") { return Fit(MsxSdkModules.BuildDiskRom(args.FullPath("sdkRoms"), model), model); }

        (string rom, string set) = model switch
        {
            MsxModel.Nms8250 => (NmsDiskRomName, NmsSetName),
            MsxModel.FsA1wx => (WxDiskRomName, WxSetName),
            _ => (DiskRomName, DiskSetName)
        };

        throw new MissingRomsException(
            $"roms is dumps, but there is none of the disk interface's ROM: put {rom} of MAME's {set} set, or a folder {set} "
                + $"that has it, in romDirectory's folder or {RomVariable}'s.");
    }

    private static IMsxDiskInterface Fit(byte[] rom, MsxModel model) =>
        model == MsxModel.FsA1wx ? new MsxTc8566DiskInterface(rom) : new MsxDiskInterface(rom, model);

    // Whether the machine comes with its drives, rather than takes an interface for them.
    private static bool HasOwnDrives(MsxModel model) => model is not (MsxModel.Svi728 or MsxModel.Cx5m);

    private static bool HasDiskInterface(JsonObject args, MsxModel model, string?[] disks)
    {
        bool fitted;
        try
        {
            // A place with no disk in it, as a disk that is gone leaves, still has its drive.
            fitted = args.Bool("diskController") ?? (HasOwnDrives(model) || disks.Length != 0);
        }
        catch (ArgumentException)
        {
            throw new ArgumentException("diskController is true or false on the MSX.");
        }

        return fitted || !disks.Any(disk => disk is not null)
            ? fitted
            : throw new ArgumentException("disks go in the disk interface's drives: leave diskController out or true.");
    }

    private static IMsxDiskInterface? LoadDiskInterface(string folder, MsxModel model)
    {
        string path = model switch
        {
            MsxModel.Nms8250 => Chip(folder, NmsSetName, NmsDiskRomName),
            MsxModel.FsA1wx => Chip(folder, WxSetName, WxDiskRomName),
            _ => Chip(folder, DiskSetName, DiskRomName)
        };

        if (!File.Exists(path)) { return null; }
        try
        {
            return Fit(File.ReadAllBytes(path), model);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
        {
            throw new ArgumentException($"The disk interface's ROM {path} cannot be read: {exception.Message}", exception);
        }
    }

    private void InsertLaunchDisks(string?[] disks)
    {
        if (_machine.Bus.DiskInterface is not { } controller) { return; }
        if (disks.Length > controller.Drives.Count)
        {
            throw new ArgumentException(
                $"The disk interface has {controller.Drives.Count} drive{(controller.Drives.Count == 1 ? "" : "s")}.");
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is not { } disk) { continue; }
            if (!File.Exists(disk)) { throw new ArgumentException($"The disk {disk} doesn't exist."); }
            try
            {
                FloppyMedia.Insert(controller.Drives[drive], disk, FloppyFamily.Msx);
            }
            catch (Exception exception)
                when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                throw new ArgumentException($"The disk {disk} cannot be loaded: {exception.Message}", exception);
            }
        }
    }

    // The disks row: none without the interface, else each drive's disk.
    private string DisksText() => _machine.Bus.DiskInterface is not { } controller
        ? "none"
        : string.Join(
            ", ",
            controller.Drives.Select(drive => $"{drive.Info.ShortName}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}"));
}
