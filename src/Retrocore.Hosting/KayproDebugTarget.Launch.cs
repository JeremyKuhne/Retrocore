// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Kaypro;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class KayproDebugTarget
{
    // The names a dump of each chip may have: MAME's first.
    private static readonly string[] s_monitorDumps = ["81-149c.u47", "81-149c.rom"];
    private static readonly string[] s_kaypro4MonitorDumps = ["81-232.u47", "81-232.rom"];
    private static readonly string[] s_characterDumps = ["81-146.u43", "81-146a.bin"];
    private static readonly string[] s_folders = ["kayproii", "kayproiv"];

    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_KAYPRO_ROMS";
    private const string RomFolder = "kaypro";

    /// <summary>
    ///  Builds a Kaypro II, or with <c>model</c> 4 a Kaypro 4, from a launch's arguments: its ROMs, and the disks in
    ///  <c>disks</c>, drive A first.
    /// </summary>
    /// <remarks>
    ///  The ROMs come from the ROM library, unless <c>roms</c> is text, there is a <c>romDirectory</c> or <c>rom</c> names one.
    ///  Then they are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule: <c>roms</c>,
    ///  then <c>romDirectory</c>, <c>RETROCORE_KAYPRO_ROMS</c> or the cache's <c>kaypro</c> folder (where the tests'
    ///  dumps are), each holding the monitor ROM (<c>81-149c.u47</c> or <c>81-149c.rom</c>, a Kaypro 4's
    ///  <c>81-232.u47</c> or <c>81-232.rom</c>, or the file <c>rom</c> names) in the folder or its <c>kayproii</c> or
    ///  <c>kayproiv</c> folder. The character generator is its dump (<c>81-146.u43</c> or
    ///  <c>81-146a.bin</c>) when it is beside the monitor's, and otherwise built from its source; a dump of it that is
    ///  the wrong size or cannot be read fails the set as the monitor's would.
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, reset and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static KayproDebugTarget Launch(JsonObject args)
    {
        KayproModel model = args.String("model") switch
        {
            null or "2" or "kaypro2" => KayproModel.KayproII,
            "4" or "kaypro4" => KayproModel.Kaypro4,
            _ => throw new ArgumentException("model must be 2 or 4.")
        };

        string name = NameOf(model);
        string sdk = KayproSdkModules.SourceDirectory(args.FullPath("sdkRoms"));
        string[] defaults = model == KayproModel.Kaypro4 ? s_kaypro4MonitorDumps : s_monitorDumps;
        string[] monitors = args.String("rom") is { } named ? [named] : defaults;
        // The character generator loads with the monitor, so a dump of it that is the wrong size or cannot be read
        // fails the set as a bad monitor does: auto falls back to the SDK's build of both.
        if (args["rom"] is not null) { args = LaunchRoms.WithoutSets(args); }
        LibraryRoms? library = args["rom"] is null ? LibraryRoms.For(args) : null;
        ((byte[] monitor, byte[]? characterDump), string? directory) = library is not null
            ? (FromLibrary(library.Choose(args, model == KayproModel.Kaypro4 ? "kaypro4" : "kaypro2")), null)
            : LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                dumps => LaunchRoms.Load(
                    () => (
                        Dump(dumps, monitors, KayproRoms.MonitorSizeOf(model)),
                        Find(dumps, s_characterDumps) is null
                            ? null
                            : Dump(dumps, s_characterDumps, KayproRoms.CharacterGeneratorSize)),
                    $"the {name}'s monitor ROM"),
                () => (
                    KayproSdkModules.AssembleMonitor(Path.Join(sdk, KayproSdkModules.MonitorSource), model)
                        .Sections[0].Bytes.ToArray(),
                    (byte[]?)null));

        byte[] characters = characterDump
            ?? KayproSdkModules.AssembleCharacterGenerator(Path.Join(sdk, KayproSdkModules.CharacterGeneratorSource))
                .Sections[0].Bytes.ToArray();

        KayproMachine machine = new(new(monitor, characters, model));
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort);
        KayproDebugTarget target = new(machine)
        {
            Library = library,
            MonitorImage = monitor,
            SdkRoms = library is null && directory is null,
            FastDisk = args.Bool("fastDisk") ?? true
        };

        string?[] disks = args.ImagePaths("disks", "cpm.img");
        if (disks.Length > machine.Drives.Count)
        {
            throw new ArgumentException($"The {name} has {KayproMachine.DriveCount} drives.");
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } disk) { target.Insert(drive, disk); }
        }

        target.SetSound(args.String("sound") ?? "speaker");
        machine.Reset();
        return target;
    }

    private static (byte[] Monitor, byte[]? Characters) FromLibrary(RomSelection chosen) =>
        (chosen.Read("monitor"), chosen.Read("characters"));

    /// <summary>
    ///  Runs the machine for a while from power-up, ending at an instruction boundary.
    /// </summary>
    /// <param name="seconds">The machine time to run.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * KayproTiming.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Runs the machine until CP/M shows its prompt, such as <c>A&gt;</c>, and types a command at it.
    /// </summary>
    /// <param name="command">The command, such as <c>MBASIC</c> or <c>B:MBASIC</c>.</param>
    /// <param name="seconds">The most machine time to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each fiftieth of a second of machine time with the cycles run so far, so a caller can hold the
    ///  run to a speed, or null.
    /// </param>
    /// <exception cref="InvalidOperationException">CP/M does not show its prompt in time.</exception>
    internal void TypeAtPrompt(string command, double seconds, Action<long>? pace = null)
    {
        ulong begin = _machine.Processor.CycleCount;
        ulong end = begin + (ulong)(seconds * KayproTiming.ClockHertz);
        while (!AtPrompt())
        {
            if (_machine.Processor.CycleCount >= end)
            {
                throw new InvalidOperationException(
                    $"CP/M did not show its prompt within {seconds} seconds to type {command}; is a system disk in drive A?");
            }

            _machine.Run(KayproTiming.ClockHertz / 50);
            pace?.Invoke((long)(_machine.Processor.CycleCount - begin));
        }

        foreach (char character in command) { _machine.Bus.Keyboard.Type((byte)character); }
        _machine.Bus.Keyboard.Type(13);
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // Whether the cursor follows CP/M's prompt: a drive letter and >, at the start of a line.
    private bool AtPrompt()
    {
        KayproVideo video = _machine.Bus.Video;
        for (int row = 0; row < KayproVideo.Rows; row++)
        {
            byte cursor = video.Displayed(row, 2);
            if ((cursor & 0x80) == 0) { continue; }
            char drive = video.Character(video.Displayed(row, 0));
            return drive is >= 'A' and <= 'P' && video.Character(video.Displayed(row, 1)) == '>';
        }

        return false;
    }

    private static string? Find(string directory, string[] names) =>
        names.Select(name => Trs80Model3DebugTarget.Find(directory, s_folders, name)).FirstOrDefault(path => path is not null);

    private static byte[] Dump(string directory, string[] names, int size)
    {
        string path = Find(directory, names)
            ?? throw new ArgumentException($"{names[0]} is missing; romDirectory {directory} needs one of {string.Join(", ", names)}.");

        byte[] bytes = File.ReadAllBytes(path);
        return bytes.Length == size
            ? bytes
            : throw new ArgumentException($"{Path.GetFileName(path)} is {bytes.Length} bytes; it should be {size}.");
    }

    // retro/media: inserts, ejects, saves, reverts and undoes disks, as retro/device does.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if (args.String("device") != "disk")
        {
            throw new ArgumentException("device must be disk; actions include insert, eject, writeProtect, save, revert and undo.");
        }

        int drive = args.Int("drive") ?? 0;
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = _machine.Drives[drive];
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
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

        FloppyMedia.Insert(_machine.Drives[drive], path, FloppyFamily.Kaypro);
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
