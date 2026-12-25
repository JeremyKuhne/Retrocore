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

    /// <summary>
    ///  Gets the emulated seconds the ROMs take to be ready for a program: to BASIC's prompt, or with the disk interface
    ///  to its question for the date. The NMS 8250's clock has the date, so BASIC doesn't ask.
    /// </summary>
    internal double StartupSeconds => IsNms ? 12 : _machine.Bus.DiskInterface is null ? 6 : 10;

    // The disk interface that the launch's diskController or disks ask for, or null.
    private static MsxDiskInterface? DiskInterface(JsonObject args, MsxModel model, string?[] disks)
    {
        bool given = disks.Any(disk => disk is not null);
        bool fitted;
        try
        {
            // A place with no disk in it, as a disk that is gone leaves, still has its drive.
            fitted = args.Bool("diskController") ?? (model == MsxModel.Nms8250 || disks.Length != 0);
        }
        catch (ArgumentException)
        {
            throw new ArgumentException("diskController is true or false on the MSX.");
        }

        if (!fitted)
        {
            return given
                ? throw new ArgumentException("disks go in the disk interface's drives: leave diskController out or true.")
                : null;
        }

        foreach (string folder in LaunchRoms.Folders(args, RomVariable, RomFolder))
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            if (LaunchRoms.LoadFrom(folder, named, directory => LoadDiskInterface(directory, model)) is { } found)
            {
                return found;
            }
        }

        if (model == MsxModel.Nms8250)
        {
            throw new MissingRomsException(
                $"The NMS 8250's disk drives need their ROM, {NmsDiskRomName} of MAME's {NmsSetName} set, with its other "
                    + "ROMs; diskController false leaves the drives out.");
        }

        throw new MissingRomsException(
            $"The MSX's disk drives need a disk interface's ROM, MAME's {DiskSetName} set, as the SDK has no build of it: "
                + $"put {DiskRomName}, or a folder {DiskSetName} that has it, in romDirectory's folder or {RomVariable}'s.");
    }

    private static MsxDiskInterface? LoadDiskInterface(string folder, MsxModel model)
    {
        string path = model == MsxModel.Nms8250
            ? Chip(folder, NmsSetName, NmsDiskRomName)
            : Chip(folder, DiskSetName, DiskRomName);

        if (!File.Exists(path)) { return null; }
        try
        {
            return new(File.ReadAllBytes(path), model);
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
            throw new ArgumentException($"The disk interface has {controller.Drives.Count} drives.");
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
