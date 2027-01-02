// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Coleco;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AdamDebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's coleco-roms assets go.
    private const string RomVariable = "RETROCORE_COLECO_ROMS";
    private const string RomFolder = "coleco-roms/extract";

    private const string RomsNeeded = "MAME's adam and adam_kb sets unzipped, in their folders or together";

    /// <summary>
    ///  Builds an Adam from a launch's arguments: its ROMs, the cartridge in <c>cartridge</c> (a file, or a list of
    ///  files put together in order, as MAME's software list splits them), which starts the machine as the cartridge
    ///  reset switch does, <c>dataPack1</c> and <c>dataPack2</c> (<c>.ddp</c> images in the Data Pack drives),
    ///  <c>disks</c> (<c>.dsk</c>, IMD, DMK, HFE or flux images for the two disk drives, in order), <c>memoryExpander</c> false
    ///  to leave the 64K memory expander out of the right expansion slot (MAME's Adam has it), <c>sound</c>
    ///  <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game controllers out.
    ///  Without a cartridge it starts as the computer reset switch does: EOS boots a disk in a disk drive or a pack in
    ///  the first Data Pack drive, or without either starts SmartWriter.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then they are MAME's dumps, in <c>romDirectory</c>, <c>RETROCORE_COLECO_ROMS</c> or the cache's
    ///   <c>coleco-roms/extract</c> folder (see <see cref="AdamRoms.Load"/>), with SmartWriter's revision 57. With
    ///   MAME's <c>adam_ddp</c> set too, the Adam has its Digital Data Pack drive; without it a pack is refused. With
    ///   <c>adam_fdc</c>, it has both disk drives (as MAME's Adam does); without it a disk is refused. With
    ///   <c>adam_prn</c>, it has its printer; one of the user's folders (<see cref="LaunchRoms.WithFolders"/>) needs all
    ///   three, as the SDK's build has them. When neither <c>romDirectory</c> nor the variable names a folder and
    ///   the cache's has no whole set (and <c>roms</c> is not <c>dumps</c>), or with <c>roms: sdk</c>, the Adam runs
    ///   the SDK's build of every chip from its source (in <c>sdkRoms</c>, else beside the host), byte-identical to
    ///   the dumps, with the Data Pack drive, both disk drives and the printer.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static AdamDebugTarget Launch(JsonObject args)
    {
        LibraryRoms? library = LibraryRoms.For(args);
        (AdamRoms roms, string? directory) = library is not null
            ? (FromLibrary(args, library), null)
            : LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                directory => LaunchRoms.Load(() => AdamRoms.Load(directory), RomsNeeded),
                () => ColecoSdkModules.BuildAdamRoms(args.FullPath("sdkRoms")),
                holds: dumps => !dumps.DataPack.IsEmpty && !dumps.Disk.IsEmpty && !dumps.Printer.IsEmpty);

        for (int number = 1; number <= 2; number++)
        {
            if (roms.DataPack.IsEmpty && args.String($"dataPack{number}") is not null)
            {
                throw new ArgumentException($"dataPack{number} needs MAME's adam_ddp set, the Data Pack drive's ROM.");
            }
        }

        string?[] disks = args.ImagePaths("disks", "cpm.dsk");
        if (disks.Length > 2)
        {
            throw new ArgumentException("The Adam has two disk drives: disks takes at most two images.");
        }

        if (roms.Disk.IsEmpty && disks.Any(disk => disk is not null))
        {
            throw new ArgumentException("disks needs MAME's adam_fdc set, the disk drives' firmware.");
        }

        AdamMachine machine = new(roms, args.Bool("memoryExpander") ?? true);
        AdamDebugTarget target = new(machine) { Library = library, SdkRoms = directory is null };
        if (ColecoDebugTarget.LoadCartridge(args) is { } cartridge)
        {
            machine.Bus.Cartridge = cartridge.Cartridge;
            target.CartridgeName = cartridge.Name;
            machine.ResetToCartridge();
        }

        try
        {
            for (int number = 1; number <= 2; number++)
            {
                if (args.String($"dataPack{number}") is { } pack && machine.Bus.DataPack is { } drives)
                {
                    InsertDataPack(drives.Drives[number - 1], pack);
                }
            }

            AdamDiskController?[] diskDrives = [machine.Bus.Disk, machine.Bus.Disk2];
            for (int number = 0; number < disks.Length; number++)
            {
                if (disks[number] is { } disk && diskDrives[number] is { } drive)
                {
                    FloppyMedia.Insert(drive.Drive, disk, FloppyFamily.Adam);
                }
            }
        }
        catch
        {
            target.Dispose();
            throw;
        }

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        target._input.Start(args);
        return target;
    }

    private static AdamRoms FromLibrary(JsonObject args, LibraryRoms library)
    {
        RomSelection chosen = library.Choose(args, "adam");
        return new(
            chosen.Read("os7"),
            [.. chosen.Read("smartwriter-1"), .. chosen.Read("smartwriter-2"), .. chosen.Read("smartwriter-3")],
            chosen.Read("eos"),
            chosen.Read("master"),
            chosen.Read("keyboard"),
            chosen.Read("data-pack"),
            chosen.Read("disk"),
            chosen.Read("printer"));
    }
}
