// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model2DebugTarget
{
    private const string CharacterGeneratorDump = "8043316.u9";

    // MAME's names for the boot ROM's versions, newest first: the newest boots from a hard disk too.
    private static readonly string[] s_bootDumps =
        ["u54.u11", "cpu_fc86.u11", "cpu_2119.u11", "cpu_11be.u11", "8047316.u11", "8043216.u11"];

    private static readonly string[] s_folders = ["trs80m2", "trs80m16"];

    /// <summary>
    ///  Launches a Model II, 12 or 16 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text, there is a <c>romDirectory</c> or <c>bootRom</c> names a dump.
    ///   Then they are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule:
    ///   <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_TRS80_ROMS</c> or the cache's <c>trs80-roms/extract</c>,
    ///   each holding the dumps under MAME's names in the folder or its <c>trs80m2</c> or <c>trs80m16</c> folder:
    ///   the boot ROM, the newest of <c>u54.u11</c>, <c>cpu_fc86.u11</c>, <c>cpu_2119.u11</c>, <c>cpu_11be.u11</c>,
    ///   <c>8047316.u11</c> and <c>8043216.u11</c> found (or the one <c>bootRom</c> names, which only the dumps
    ///   have), and the character generator, <c>8043316.u9</c>. The SDK's build is from its sources
    ///   (<c>sdkRoms</c>, or the copy beside the host), byte-identical to <c>u54.u11</c> and the character
    ///   generator. A cache folder without a boot ROM, or with a boot ROM or character generator of the wrong size,
    ///   gives it under <c>auto</c>; a character generator missing from the dumps' folder is built from its source.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid, or a ROM is missing.</exception>
    internal static Trs80Model2DebugTarget Launch(JsonObject args)
    {
        Trs80Model2Variant variant = (args.String("model") ?? "2") switch
        {
            "2" or "II" or "model2" => Trs80Model2Variant.Model2,
            "12" or "model12" => Trs80Model2Variant.Model12,
            "16" or "16b" or "6000" or "model16" => Trs80Model2Variant.Model16,
            _ => throw new ArgumentException("model must be 2, 12 or 16.")
        };

        Trs80Model2Configuration configuration = new()
        {
            Variant = variant,
            RamKilobytes = args.Int("ramKilobytes") ?? 64
        };

        string sdk = Trs80SdkModules.SourceDirectory(args.FullPath("sdkRoms"));
        // The dumps' character generator is part of their set, so one that cannot be read fails it as a ROM does.
        string? named = args.String("bootRom");
        if (named is not null) { args = LaunchRoms.WithoutSets(args); }
        LibraryRoms? library = named is null ? LibraryRoms.For(args) : null;
        ((byte[] bootRom, byte[]? dumpedCharacters), string? directory) = library is not null
            ? (FromLibrary(library.Choose(args, "trs80-model2")), null)
            : LaunchRoms.Choose(
                args,
                Trs80DebugTarget.RomVariable,
                Trs80DebugTarget.RomFolder,
                folder => LaunchRoms.Load(
                    () => (DumpBoot(folder, named), DumpCharacters(folder)),
                    Trs80Model3DebugTarget.RomsNeeded),
                () => (named is null
                    ? Trs80SdkModules.AssembleModel2Boot(Path.Join(sdk, "Model2Boot.asm"), 5).Sections[0].Bytes.ToArray()
                    : throw NoBootDump(args, named), (byte[]?)null));

        byte[] characters = dumpedCharacters ?? Trs80SdkModules.AssembleModel2CharacterGenerator(
            Path.Join(sdk, "Model2CharacterGenerator.asm")).Sections[0].Bytes.ToArray();

        Trs80Model2Machine machine = new(configuration, new(bootRom, characters));

        // Its software ends lines with a carriage return alone.
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort, feedsAfterReturn: true);
        Trs80Model2DebugTarget target = new(machine)
        {
            Library = library,
            BootRomImage = bootRom,
            SdkRoms = library is null && directory is null,
            FastDisk = args.Bool("fastDisk") ?? true
        };

        string?[] disks = args.ImagePaths("disks", "trsdos.dsk");
        if (disks.Length > machine.Drives.Count)
        {
            throw new ArgumentException($"The {target.ModelName} has {WesternDigitalFloppyDiskController.DriveCount} drives.");
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } disk) { target.Insert(drive, disk); }
        }

        return target;
    }

    private static (byte[] Boot, byte[]? Characters) FromLibrary(RomSelection chosen) => (chosen.Read("boot"), chosen.Read("characters"));

    // The dumps' character generator, or null when the folder does not hold it.
    private static byte[]? DumpCharacters(string directory) =>
        Trs80Model3DebugTarget.Find(directory, s_folders, CharacterGeneratorDump) is null
            ? null
            : Trs80Model3DebugTarget.Dump(directory, s_folders, CharacterGeneratorDump, Trs80Model2Roms.CharacterGeneratorSize);

    // bootRom names a dump, but the ROMs are the SDK's build: roms says so, or there is no folder of dumps that holds
    // it (a named folder without it refuses the launch before this).
    private static ArgumentException NoBootDump(JsonObject args, string named) => args.String("roms") == "sdk"
        ? new($"bootRom names a dump, {named}, but roms is sdk.")
        : new($"bootRom names a dump, {named}, that no folder of dumps holds: set romDirectory or "
            + $"{Trs80DebugTarget.RomVariable}, or put it in the cache's {Trs80DebugTarget.RomFolder}.");

    private static byte[] DumpBoot(string directory, string? named)
    {
        string[] boots = named is not null ? [named] : s_bootDumps;
        string boot = boots.Select(name => Trs80Model3DebugTarget.Find(directory, s_folders, name)).FirstOrDefault(path => path is not null)
            ?? throw new ArgumentException(
                $"The boot ROM is missing from {directory}; romDirectory needs one of {string.Join(", ", boots)}.");

        byte[] bytes = File.ReadAllBytes(boot);
        return bytes.Length == Trs80Model2Roms.BootSize
            ? bytes
            : throw new ArgumentException($"{boot} is {bytes.Length} bytes; it should be {Trs80Model2Roms.BootSize}.");
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * Trs80Model2Timing.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // retro/media: inserts and ejects disks.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if (args.String("device") != "disk")
        {
            throw new ArgumentException("device must be disk, with action insert or eject.");
        }

        int drive = args.Int("drive") ?? 0;
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive}.");
        }

        // A changed disk is held back and asked about, as from retro/device.
        // A disk let go of is ejected or replaced by the machine through the host, which keeps it for Undo once that
        // has gone through.
        JsonObject? answer = MediaActions.Device(_machine.Drives[drive], action, args, (what, with) => DeviceAction(_machine.Drives[drive], what, with));
        if (answer is null)
        {
            DeviceAction(_machine.Drives[drive], action, args);
        }
        else if (answer.String("outcome") != "discarded")
        {
            return answer;
        }

        return MediaState();
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (FloppyDrive drive, "insert"):
                Insert(drive.Drive, path ?? throw new ArgumentException("path is required."));
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private void Insert(int drive, string path)
    {
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive}.");
        }

        FloppyMedia.Insert(_machine.Drives[drive], path, FloppyFamily.Trs80);
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["disks"] = _machine.Drives.Select(drive => new JsonObject
        {
            ["drive"] = drive.Drive,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
