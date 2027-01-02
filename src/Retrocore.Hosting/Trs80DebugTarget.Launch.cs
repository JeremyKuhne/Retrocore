// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Trs80DebugTarget
{
    private const string CharacterGeneratorDump = "mcm6670p.z29";
    private const string Level1Dump = "level1.rom";

    /// <summary>
    ///  Launches a Model I from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>.
    ///   Then they are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule:
    ///   <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_TRS80_ROMS</c> or the cache's <c>trs80-roms/extract</c>,
    ///   each holding the dumps under MAME's names, the 1.3 parts named with <c>_alt</c>. A cache folder without the
    ///   ROM the launch asks for, Level I or Level II's revision, or with a part or character generator of the wrong
    ///   size, gives the SDK's build under <c>auto</c>. The character generator is the dumps' when they hold it, else
    ///   the SDK's build.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static Trs80DebugTarget Launch(JsonObject args)
    {
        bool level1 = (args.String("rom") ?? "level2") switch
        {
            "level2" => false,
            "level1" => true,
            _ => throw new ArgumentException("rom must be level2 or level1.")
        };

        int revision = (args.String("revision") ?? "1.3") switch
        {
            "1.2" => 12,
            "1.3" => 13,
            _ => throw new ArgumentException("revision must be 1.2 or 1.3.")
        };

        Trs80Doubler doubler = (args.String("doubler") ?? "none") switch
        {
            "none" => Trs80Doubler.None,
            "percom" => Trs80Doubler.Percom,
            "tandy" => Trs80Doubler.Tandy,
            "both" => Trs80Doubler.Both,
            _ => throw new ArgumentException("doubler must be none, percom, tandy or both.")
        };

        bool expansion = args.Bool("expansionInterface") ?? !level1;
        string?[] disks = args.ImagePaths("disks", "ldos.dsk");
        Trs80Configuration configuration = new()
        {
            Rom = level1 ? Trs80Rom.Level1 : Trs80Rom.Level2,
            RamKilobytes = args.Int("ramKilobytes") ?? (expansion ? 48 : level1 ? 4 : 16),
            ExpansionInterface = expansion,
            // With a controller and no disk the ROM waits for a disk to boot, as a real Model I does until BREAK.
            DiskController = expansion && (args.Bool("diskController") ?? disks.Length != 0),
            LowercaseModification = args.Bool("lowercase") ?? false,
            VideoSnow = args.Bool("snow") ?? false,
            Doubler = doubler
        };

        // Radio Shack's lowercase kit replaced the character generator, so a lowercase machine has the kit's font
        // unless the launch asks for the stock one. No dump of the kit's chip is known, so it comes from the SDK.
        bool kit = (args.String("characterGenerator") ?? (configuration.LowercaseModification ? "kit" : "stock")) switch
        {
            "stock" => false,
            "kit" => true,
            _ => throw new ArgumentException("characterGenerator must be stock or kit.")
        };

        // The dumps' character generator is part of their set, so one that cannot be read fails it as a ROM does.
        string sdk = Trs80SdkModules.SourceDirectory(args.FullPath("sdkRoms"));
        LibraryRoms? library = LibraryRoms.For(args);
        ((byte[] system, byte[]? dumpedCharacters), string? dumps) = library is not null
            ? (FromLibrary(args, library, level1, kit), null)
            : LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                folder => LaunchRoms.Load(
                    () => (DumpSystem(folder, level1, revision), kit ? null : DumpCharacters(folder)),
                    "the Model I ROM dumps"),
                () => (SdkSystem(sdk, level1, revision), (byte[]?)null));

        byte[] characters = dumpedCharacters ?? Image(Trs80SdkModules.AssembleCharacterGenerator(
            Path.Join(sdk, kit ? "CharacterGeneratorKit.asm" : "CharacterGenerator.asm")));

        if (!expansion && LaunchPrinter.IsWanted(args))
        {
            throw new ArgumentException("A printer needs the Expansion Interface, whose port it is on.");
        }

        Trs80Machine machine = new(configuration, new(system, characters));

        // Its software ends lines with a carriage return alone.
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort, feedsAfterReturn: true);
        Trs80DebugTarget target = new(machine, level1 ? null : Trs80SdkModules.RevisionOf(system))
        {
            Library = library,
            FastCassette = args.Bool("fastCassette") ?? true,
            SystemRomImage = system,
            SdkRoms = library is null && dumps is null
        };

        if (args.String("cassette") is { } cassette) { target.Insert(cassette); }
        if (disks.Length > WesternDigitalFloppyDiskController.DriveCount)
        {
            throw new ArgumentException("A Model I has four drives.");
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } disk) { target.Insert(drive, disk); }
        }

        return target;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the ROM sets up its RAM vectors.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * Trs80Timing.ClockHertz));

        // A program loads between instructions.
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  The variable that names the folder of the TRS-80s' ROM dumps: the Model I's, the Model III family's and the
    ///  Model II family's.
    /// </summary>
    internal const string RomVariable = "RETROCORE_TRS80_ROMS";

    /// <summary>
    ///  The TRS-80s' folder in the cache, where their tests find the dumps too.
    /// </summary>
    internal const string RomFolder = "trs80-roms/extract";

    // The character generator is a piece of hardware of its own, as the lowercase kit changes it and no ROM.
    private static (byte[] System, byte[]? Characters) FromLibrary(JsonObject args, LibraryRoms library, bool level1, bool kit)
    {
        string? usual = args.String("revision") switch
        {
            _ when level1 => null,
            "1.2" => "trs80-level2-12",
            "1.3" => "trs80-level2-13",
            _ => null
        };

        RomSelection system = library.Choose(args, level1 ? "trs80-model1-level1" : "trs80-model1", usual: usual);
        string? font = kit ? "trs80-characters-kit" : args.String("characterGenerator") is null ? null : "trs80-characters-stock";
        byte[] characters = library.Choose(args, "trs80-characters", usual: font).Read("characters");
        return (level1 ? system.Read("rom") : [.. system.Read("rom-a"), .. system.Read("rom-b"), .. system.Read("rom-c")], characters);
    }

    // MAME's dumps of the ROM the launch asks for. A part that is missing, or parts too short to fill the ROM, fail as
    // LaunchRoms.Load says, so auto falls back from a folder that holds another revision or Level only.
    private static byte[] DumpSystem(string directory, bool level1, int revision)
    {
        string suffix = revision == 13 ? "_alt" : "";
        (string Name, int Size)[] chips = level1
            ? [(Level1Dump, Trs80SdkModules.Level1Size)]
            : [($"rom-a{suffix}.z1", 0x1000), ($"rom-b{suffix}.z2", 0x1000), ($"rom-c{suffix}.z3", 0x1000)];

        // Each chip is checked on its own, so one chip's extra bytes cannot make up for another's missing ones.
        return [.. chips.SelectMany(chip => Chip(directory, chip.Name, chip.Size))];
    }

    private static byte[] Chip(string directory, string name, int size)
    {
        byte[] chip = File.ReadAllBytes(Path.Join(directory, name));
        return chip.Length == size ? chip : throw new InvalidDataException($"{name} is {chip.Length} bytes; it should be {size}.");
    }

    // The dumps' character generator, or null when the folder does not hold it.
    private static byte[]? DumpCharacters(string directory)
    {
        string path = Path.Join(directory, CharacterGeneratorDump);
        if (!File.Exists(path)) { return null; }
        byte[] characters = File.ReadAllBytes(path);
        return characters.Length == Trs80SdkModules.CharacterGeneratorSize
            ? characters
            : throw new InvalidDataException(
                $"{CharacterGeneratorDump} is {characters.Length} bytes; it should be {Trs80SdkModules.CharacterGeneratorSize}.");
    }

    private static byte[] SdkSystem(string directory, bool level1, int revision) => Image(level1
        ? Trs80SdkModules.AssembleLevel1(Path.Join(directory, "Level1.asm"))
        : Trs80SdkModules.AssembleLevel2(Path.Join(directory, "Level2.asm"), revision));

    private static byte[] Image(Assembler.AssemblyResult result) => result.Sections[0].Bytes.ToArray();

    // retro/media: inserts, records and ejects cassettes, and inserts and ejects disks.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string device = args.String("device") ?? throw new ArgumentException("device is required.");
        int drive = args.Int("drive") ?? 0;
        Machines.Devices.IDevice target;
        if (device == "disk")
        {
            if (drive < 0 || drive >= _machine.Drives.Count)
            {
                throw new ArgumentException($"There is no drive {drive}.");
            }

            target = _machine.Drives[drive];
        }
        else if (device == "cassette")
        {
            target = _machine.Cassette;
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
    public override IReadOnlyList<Machines.Devices.IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(Machines.Devices.IDevice device, string action, JsonObject args)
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
        (CassetteImage tape, string full) = TapeMedia.ReadCassette(path);
        _machine.Cassette.Eject();
        _machine.Cassette.Play(tape, full);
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
        ["cassette"] = new JsonObject
{
            ["path"] = _machine.Cassette.Media?.Label,
            ["recording"] = _machine.Cassette.Transport.Mode == Machines.Devices.TapeMode.Recording,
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
