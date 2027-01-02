// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model3DebugTarget
{
    private const string CharacterGeneratorDump = "8044316a.u36";
    private const string Model4PCharacterGeneratorDump = "8049007.u103";
    private const string Level1Dump = "8040032.u104";

    /// <summary>
    ///  Launches a Model III, 4 or 4P from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>.
    ///   Then they are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule:
    ///   <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_TRS80_ROMS</c> or the cache's <c>trs80-roms/extract</c>,
    ///   each holding the dumps under MAME's names in the folder or its <c>trs80m3</c>, <c>trs80m4</c> or
    ///   <c>trs80m4p</c> folder: the Model III's <c>8041364.u104</c>, <c>8040332.u105</c> and <c>8040316c.u106</c>
    ///   (or <c>8040316b.u106</c>), or one 14K <c>trs80m3.rom</c>, or with <c>rom</c> <c>level1</c> its Level I
    ///   ROM, <c>8040032.u104</c>; the Model 4's <c>trs80m4.rom</c>, or the Model III's parts in a folder
    ///   <c>romDirectory</c> or <c>RETROCORE_TRS80_ROMS</c> names (the cache's folder needs <c>trs80m4.rom</c>); the
    ///   4P's <c>8075332.u69</c>; and the character generator, <c>8044316a.u36</c> (the 4P's <c>8049007.u103</c>).
    ///   The SDK's build is from its sources (<c>sdkRoms</c>, or the copy beside the host), byte-identical to
    ///   the Model III's revision C ROM, the Model 4's and the 4P's. A cache folder without the model's ROM, or with
    ///   a part or character generator that cannot be read, gives the SDK's build under <c>auto</c>; a character
    ///   generator missing from the dumps' folder is built from its source.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid, or a ROM is missing.</exception>
    internal static Trs80Model3DebugTarget Launch(JsonObject args)
    {
        Trs80Model3Variant variant = (args.String("model") ?? DefaultModel(args)) switch
        {
            "3" or "III" or "model3" => Trs80Model3Variant.Model3,
            "4" or "model4" => Trs80Model3Variant.Model4,
            "4p" or "4P" or "model4p" => Trs80Model3Variant.Model4P,
            _ => throw new ArgumentException("model must be 3, 4 or 4p.")
        };

        bool level1 = (args.String("rom") ?? "level2") switch
        {
            "level2" => false,
            "level1" when variant == Trs80Model3Variant.Model3 => true,
            "level1" => throw new ArgumentException("Only the Model III has Level I BASIC."),
            _ => throw new ArgumentException("rom must be level2 or level1.")
        };

        string?[] disks = args.ImagePaths("disks", "trsdos.dsk");
        Trs80Model3Configuration configuration = new()
        {
            Variant = variant,
            Rom = level1 ? Trs80Rom.Level1 : Trs80Rom.Level2,
            RamKilobytes = args.Int("ramKilobytes") ?? Trs80Model3Configuration.DefaultRam(variant),

            // With a controller and no disk the ROM waits for a disk, as a real machine does until BREAK.
            DiskController = args.Bool("diskController") ?? (disks.Length != 0)
        };

        // The dumps' character generator is part of their set, so one that cannot be read fails it as a ROM does.
        string sdk = Trs80SdkModules.SourceDirectory(args.FullPath("sdkRoms"));
        LibraryRoms? library = LibraryRoms.For(args);
        ((byte[] system, byte[]? dumpedCharacters), string? directory) = library is not null
            ? (FromLibrary(args, library, variant, level1), null)
            : LaunchRoms.Choose(
                args,
                Trs80DebugTarget.RomVariable,
                Trs80DebugTarget.RomFolder,
                folder => LaunchRoms.Load(
                    () => (SystemRom(folder, variant, level1, LaunchRoms.IsNamed(args, Trs80DebugTarget.RomVariable, folder)), DumpCharacters(folder, variant)),
                    RomsNeeded),
                () => (SdkSystemRom(sdk, variant, level1), (byte[]?)null));

        byte[] characters = dumpedCharacters ?? Trs80SdkModules.AssembleModel3CharacterGenerator(
            Path.Join(sdk, "Model3CharacterGenerator.asm"),
            variant == Trs80Model3Variant.Model4P).Sections[0].Bytes.ToArray();

        Trs80Model3Machine machine = new(configuration, new(system, characters));

        // Its software ends lines with a carriage return alone.
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort, feedsAfterReturn: true);
        Trs80Model3DebugTarget target = new(machine)
        {
            Library = library,
            SystemRomImage = system,
            SdkRoms = library is null && directory is null,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        if (args.String("cassette") is { } cassette)
        {
            if (machine.Cassette is null) { throw new ArgumentException("A Model 4P has no cassette port."); }
            target.Insert(cassette);
        }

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

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * Trs80Model3Timing.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // trs80-model4 names the Model 4 without a model.
    private static string DefaultModel(JsonObject args) => args.String("machine") == DebugMachines.Trs80Model4 ? "4" : "3";

    private static (byte[] System, byte[]? Characters) FromLibrary(
        JsonObject args,
        LibraryRoms library,
        Trs80Model3Variant variant,
        bool level1)
    {
        RomSelection chosen = library.Choose(args, variant switch
        {
            Trs80Model3Variant.Model4P => "trs80-model4p",
            Trs80Model3Variant.Model4 => "trs80-model4",
            _ => level1 ? "trs80-model3-level1" : "trs80-model3"
        });

        byte[] system = level1 || variant == Trs80Model3Variant.Model4P
            ? chosen.Read("rom")
            : [.. chosen.Read("rom-a"), .. chosen.Read("rom-b"), .. chosen.Read("rom-c")];

        return (system, chosen.Read("characters"));
    }

    // The system ROM's dumps. A Model 4 takes the Model III's parts only from a folder the launch names: the cache's
    // folder, which may hold the Model III's set alone, needs the Model 4's own ROM, else auto builds it.
    private static byte[] SystemRom(string directory, Trs80Model3Variant variant, bool level1, bool named)
    {
        if (level1)
        {
            return Dump(directory, ["trs80m3"], Level1Dump, Trs80Model3Roms.BootSize);
        }

        if (variant == Trs80Model3Variant.Model4P)
        {
            return Dump(directory, ["trs80m4p"], "8075332.u69", Trs80Model3Roms.BootSize);
        }

        if (variant == Trs80Model3Variant.Model4)
        {
            if (Find(directory, ["trs80m4"], "trs80m4.rom") is { } model4)
            {
                return Sized(model4, Trs80Model3Roms.SystemSize);
            }

            if (!named) { throw Missing(directory, "trs80m4.rom"); }
        }

        string[] folders = ["trs80m3", "trs80m4"];
        if (Find(directory, folders, "trs80m3.rom") is { } whole) { return Sized(whole, Trs80Model3Roms.SystemSize); }
        string romC = Find(directory, folders, "8040316c.u106")
            ?? Find(directory, folders, "8040316b.u106")
            ?? throw Missing(directory, "8040316c.u106 (or 8040316b.u106)");

        return
        [
            .. Dump(directory, folders, "8041364.u104", 0x2000),
            .. Dump(directory, folders, "8040332.u105", 0x1000),
            .. Sized(romC, 0x800)
        ];
    }

    private static byte[] SdkSystemRom(string sdk, Trs80Model3Variant variant, bool level1) => (variant switch
    {
        _ when level1 => Trs80SdkModules.AssembleLevel1(Path.Join(sdk, "Level1.asm"), 3),
        Trs80Model3Variant.Model4P => Trs80SdkModules.AssembleModel4PBoot(Path.Join(sdk, "Model4PBoot.asm")),
        Trs80Model3Variant.Model4 => Trs80SdkModules.AssembleModel3(Path.Join(sdk, "Model3.asm"), 4),
        _ => Trs80SdkModules.AssembleModel3(Path.Join(sdk, "Model3.asm"), 3)
    }).Sections[0].Bytes.ToArray();

    // The dumps' character generator, or null when the folder does not hold it.
    private static byte[]? DumpCharacters(string directory, Trs80Model3Variant variant)
    {
        string? dump = variant == Trs80Model3Variant.Model4P
            ? Find(directory, ["trs80m4p"], Model4PCharacterGeneratorDump)
            : Find(directory, ["trs80m3", "trs80m4"], CharacterGeneratorDump);

        return dump is null ? null : Sized(dump, Trs80Model3Roms.CharacterGeneratorSize);
    }

    /// <summary>
    ///  Reads a dump from a directory or one of its folders, checking its size.
    /// </summary>
    /// <param name="directory">The ROM directory.</param>
    /// <param name="folders">The folders within it to look in too, as MAME's sets are named.</param>
    /// <param name="name">The dump's name.</param>
    /// <param name="size">Its size.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="ArgumentException">The dump is missing or the wrong size.</exception>
    internal static byte[] Dump(string directory, string[] folders, string name, int size) =>
        Sized(Find(directory, folders, name) ?? throw Missing(directory, name), size);

    /// <summary>
    ///  Finds a dump in a directory or one of its folders.
    /// </summary>
    /// <param name="directory">The ROM directory.</param>
    /// <param name="folders">The folders within it to look in too.</param>
    /// <param name="name">The dump's name.</param>
    /// <returns>Its path, or null.</returns>
    internal static string? Find(string directory, string[] folders, string name) =>
        new[] { directory }.Concat(folders.Select(folder => Path.Join(directory, folder)))
            .Select(folder => Path.Join(folder, name))
            .FirstOrDefault(File.Exists);

    private static byte[] Sized(string path, int size)
    {
        byte[] bytes = File.ReadAllBytes(path);
        return bytes.Length == size
            ? bytes
            : throw new ArgumentException($"{path} is {bytes.Length} bytes; it should be {size}.");
    }

    private static ArgumentException Missing(string directory, string name) =>
        new($"{name} is missing from {directory}; romDirectory needs {RomsNeeded}.");

    /// <summary>
    ///  What a folder of the Model III family's or the Model II family's dumps needs, for
    ///  <see cref="LaunchRoms.Load"/>'s messages.
    /// </summary>
    internal const string RomsNeeded = "the machine's ROM dumps under MAME's names";

    // retro/media: inserts, records and ejects cassettes, and inserts and ejects disks.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string device = args.String("device") ?? throw new ArgumentException("device is required.");
        int drive = args.Int("drive") ?? 0;
        IDevice target;
        if (device == "disk")
        {
            if (drive < 0 || drive >= _machine.Drives.Count)
            {
                throw new ArgumentException($"There is no drive {drive}.");
            }

            target = _machine.Drives[drive];
        }
        else if (device == "cassette" && _machine.Cassette is { } cassette)
        {
            target = cassette;
        }
        else
        {
            throw new ArgumentException("device must be cassette or disk, with action insert or eject, or record for a cassette.");
        }

        // A changed disk or recording is held back and asked about, as from retro/device. One let go
        // of is ejected or replaced by the machine through the host, which keeps it for Undo once that has gone through.
        JsonObject? answer = MediaActions.Device(target, action, args, (what, with) => DeviceAction(target, what, with));
        if (answer is null)
        {
            DeviceAction(target, action, args);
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
            case (Trs80CassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (Trs80CassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                CassetteImage blank = new();
                string full = TapeMedia.Record(path, blank, new CassetteCodec(), args.Bool("new") == true, MediaActions.Authorized(args));
                cassette.Eject();
                cassette.Record(blank, full);
                break;
            case (Trs80CassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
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

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in.
    private void Insert(string path)
    {
        if (_machine.Cassette is not { } cassette) { return; }
        (CassetteImage tape, string full) = TapeMedia.ReadCassette(path);
        cassette.Eject();
        cassette.Play(tape, full);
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
        ["cassette"] = _machine.Cassette is null ? null : new JsonObject
        {
            ["path"] = _machine.Cassette.Media?.Label,
            ["recording"] = _machine.Cassette.Transport.Mode == TapeMode.Recording,
            ["motor"] = _machine.Bus.Cassette.MotorOn,
            ["atEnd"] = _machine.Bus.Cassette.AtEnd
        },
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
