// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The Dragons: their launch, and what their hardware rows say in place of the Color Computer's.
internal sealed partial class CocoDebugTarget
{
    private const string DragonRomVariable = "RETROCORE_DRAGON_ROMS";
    private const string DragonRomFolder = "dragon-roms/extract";

    // The launch options that fit the Color Computer alone, but for "artifacts", which an NTSC Dragon takes too.
    private static readonly string[] s_cocoOptions =
    [
        "colorBasic", "extendedBasic", "diskBasic", "lowercase", "artifacts", "monitor", "gime", "rs232Pak",
        "multiPak", "serialCable", "serialBaud"
    ];

    /// <summary>
    ///  Launches a Dragon from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Its BASIC is MAME's dump, in <c>romDirectory</c>, <c>RETROCORE_DRAGON_ROMS</c> or the cache's
    ///   <c>dragon-roms/extract</c>, or the folder named as the model's set in one of them, or the SDK's build, by
    ///   <see cref="LaunchRoms"/>' rule. The DOS of the disk controller that <c>disks</c> or <c>diskController</c> fits is
    ///   <c>dosRom</c>'s, or the dump of the one <c>dragonDos</c> names, from the same folders whatever <c>roms</c> says.
    ///   Without its dump DragonDOS is built from its source; SuperDOS has none.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is invalid, or a ROM is missing.</exception>
    private static CocoDebugTarget LaunchDragon(JsonObject args)
    {
        CocoModel model = DragonModel(args);

        // A setting at false is one left out.
        if (s_cocoOptions.FirstOrDefault(option => args[option] is { } value
            && !(option == "artifacts" && model == CocoModel.Tano64)
            && !(value is JsonValue given && given.TryGetValue(out bool fitted) && !fitted)) is { } coco)
        {
            throw new ArgumentException($"{coco} is a Color Computer option; the Dragon has none.");
        }

        CocoConfiguration configuration = new()
        {
            Model = model,
            RamKilobytes = args.Int("ramKilobytes"),
            ArtifactColors = model == CocoModel.Tano64 ? ArtifactColors(args) : CocoArtifactColors.None,
            Cpu = CpuVariant(args)
        };

        string?[] disks = args.ImagePaths("disks", "game.vdk");
        CocoDiskPak? disk = DragonDisk(args, model, disks);
        (CocoRoms roms, string? directory) = DragonRoms(args, model);
        CocoDebugTarget target = Finish(args, configuration, roms, disk, disks, rs232Rom: null, layout: null);
        target.SdkRoms = directory is null;
        return target;
    }

    // The disk controller a launch fits, in the one cartridge port: Dragon Data's with DragonDOS, or the Color Computer's
    // with SuperDOS, which is what the Tano's DOS ROM is for.
    private static CocoDiskPak? DragonDisk(JsonObject args, CocoModel model, string?[] disks)
    {
        bool superDos = (args.String("dragonDos") ?? (model == CocoModel.Tano64 ? "superdos" : "dragondos")) switch
        {
            "dragondos" => false,
            "superdos" => true,
            { } dos => throw new ArgumentException($"dragonDos must be dragondos or superdos, not {dos}.")
        };

        bool named = args.String("dragonDos") is not null || args.String("dosRom") is not null;
        if (!(args.Bool("diskController") ?? (named || disks.Any(path => path is not null)))) { return null; }
        if (args.String("cartridge") is not null)
        {
            throw new ArgumentException("The Dragon's cartridge port takes a cartridge or the disk controller, not both.");
        }

        byte[] rom = args.FullPath("dosRom") is { } path ? DosRom(path) : DragonDos(args, superDos);
        ReadOnlySpan<byte> image = rom.Length == CocoDiskPak.RomSize + DragonCartridgeFile.HeaderSize ? DragonCartridgeFile.Rom(rom) : rom;
        if (image.Length != CocoDiskPak.RomSize)
        {
            throw new ArgumentException($"The disk controller's ROM is 8 KB, not {image.Length} bytes.");
        }

        return superDos ? new CocoDiskController(image, model) : new DragonDiskController(image, model);
    }

    private static byte[] DosRom(string path)
    {
        try
        {
            return File.ReadAllBytes(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"dosRom cannot be read: {exception.Message}", exception);
        }
    }

    // The DOS a launch names: its dump, or DragonDOS's build. A dump that is the wrong size or cannot be read refuses the
    // launch from a folder it names, and is passed over in the cache's, as a Color Computer's cartridges' are.
    private static byte[] DragonDos(JsonObject args, bool superDos)
    {
        byte[]? dump = CartridgeDump(
            LaunchRoms.Folder(args, DragonRomVariable, DragonRomFolder),
            Named(args, DragonRomVariable),
            Dump,
            CocoDiskPak.RomSize,
            superDos ? "sdtandy.rom" : "ddos10.rom",
            "the Dragon's ROM dumps");

        if (dump is not null) { return dump; }
        if (superDos)
        {
            throw new MissingRomsException(
                $"The Dragon's SuperDOS has no SDK build: set romDirectory or {DragonRomVariable} to the folder of MAME's sdtandy_fdc "
                    + $"set, put it in the cache's {DragonRomFolder}, or name a ROM with dosRom.");
        }

        string sdk = CocoSdkModules.SdkDirectory(args.FullPath("sdkRoms"));
        return CocoSdkModules.AssembleDragonDos(Path.Join(sdk, "Dragon", "DragonDos.asm")).Sections[0].Bytes.ToArray();

        byte[]? Dump(string folder)
        {
            try
            {
                return CocoRoms.LoadDragonDos(folder, superDos);
            }
            catch (FileNotFoundException)
            {
                return null;
            }
        }
    }

    /// <summary>
    ///  Says why a Dragon's launch would find no ROM: the dumps it asks for, or SuperDOS's. Another fault, such as one of
    ///  the wrong size, is still an exception.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROMs are there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the dump cannot be read.</exception>
    internal static string? MissingDragonRoms(JsonObject args)
    {
        try
        {
            CocoModel model = DragonModel(args);
            DragonRoms(args, model);
            DragonDisk(args, model, args.ImagePaths("disks", "game.vdk"));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    // The model a launch names, the Dragon 64 when it names none.
    private static CocoModel DragonModel(JsonObject args) => args.String("model") switch
    {
        null or "dragon64" => CocoModel.Dragon64,
        "dragon32" => CocoModel.Dragon32,
        "tano64" => CocoModel.Tano64,
        "dragon200" => CocoModel.Dragon200,
        "dragon200e" => CocoModel.Dragon200E,
        { } model => throw new ArgumentException($"model must be dragon32, dragon64, tano64, dragon200 or dragon200e, not {model}.")
    };

    /// <summary>
    ///  Gets the letters beyond ASCII that the machine's keyboard types, by their Latin-1 codes, or null for none.
    /// </summary>
    internal string? SpanishLetters => _machine.Configuration.Board.IsSpanishDragon ? CocoKeyboard.SpanishLetters : null;

    // MAME's name for a model's set, which its folder of dumps has.
    private static string DragonSet(CocoModel model) => model switch
    {
        CocoModel.Dragon32 => "dragon32",
        CocoModel.Dragon64 => "dragon64",
        CocoModel.Tano64 => "tanodr64",
        CocoModel.Dragon200E => "dragon200e",
        _ => "dragon200"
    };

    private static (CocoRoms Roms, string? Directory) DragonRoms(JsonObject args, CocoModel model)
    {
        string set = $"MAME's {DragonSet(model)} set";
        return LaunchRoms.Choose(
            args,
            DragonRomVariable,
            DragonRomFolder,
            dumps => LaunchRoms.Load(() => CocoRoms.Load(model, dumps), set),
            () => CocoSdkModules.BuildDragon(CocoSdkModules.SdkDirectory(args.FullPath("sdkRoms")), model));
    }

    // A Dragon's BASIC debugs against DragonBasic.asm, its 64K mode's against that source's other build, wherever the
    // memory map has its copy in RAM, and DragonDOS 1.0 against DragonDos.asm.
    private void AddDragonModules(DebugInfo debug, string sdk)
    {
        string source = Path.Join(sdk, "Dragon", "DragonBasic.asm");
        if (File.Exists(source))
        {
            CocoModel model = _machine.Model;
            debug.Add(new SourceMapModule(CocoSdkModules.AssembleDragonBasic(source, model), CocoMemoryArea.DragonBasic));
            if (_machine.Configuration.Board.IsDragon64)
            {
                debug.Add(new SourceMapModule(CocoSdkModules.AssembleDragonBasic(source, model, ram64K: true), area: null));
            }
        }

        // Another DOS may be in the controller, as dosRom fits.
        source = Path.Join(sdk, "Dragon", "DragonDos.asm");
        if (_machine.Bus.DiskController is DragonDiskController controller && File.Exists(source))
        {
            AssemblyResult dos = CocoSdkModules.AssembleDragonDos(source);
            if (dos.Sections[0].Bytes.Span.SequenceEqual(controller.Rom.Bytes))
            {
                debug.Add(new SourceMapModule(dos, CocoMemoryArea.Cartridge));
            }
        }
    }

    // The ROM in a cartridge image: all of it, or what follows a .dgn file's header.
    private static ReadOnlySpan<byte> PackRom(ReadOnlySpan<byte> image, string format) =>
        format == DragonCartridgeFile.Format ? DragonCartridgeFile.Rom(image) : image;

    private List<HardwareRow> DragonHardware()
    {
        CocoConfiguration configuration = _machine.Configuration;
        CocoBoard board = configuration.Board;
        string set = DragonSet(configuration.Model);
        OutputDevice printer = (_machine.Bus.Printer ?? throw new InvalidOperationException("A Dragon has a printer port.")).Device;
        List<HardwareRow> rows =
        [
            new("model", "Dragon", ModelName, "The launch's model: dragon32, dragon64, tano64, dragon200 or dragon200e."),
            new(
                "cpu",
                "Processor",
                $"{CpuNumber}E at {(board.HeldLines == 0 ? "0.895" : "0.889")} MHz",
                "The launch's cpu option: 6809 or 6309. The rate is doubled by the SAM's fast rate."),
            new(
                "rom",
                "ROM",
                (board.IsDragon64 ? $"{ModelName} BASIC and its 64K mode's" : $"{ModelName} BASIC")
                    + (SdkRoms ? ", from the SDK's sources" : ""),
                $"MAME's {set} set, from romDirectory, RETROCORE_DRAGON_ROMS or the cache's dragon-roms/extract, or the "
                    + "SDK's build, as the launch's roms option chooses."),
            new("memory", "Memory", $"{configuration.RamBytes / 1024} KB", MemoryDetail()),
            board.HeldLines == 0
                ? new("video", "Video", "MC6847 VDG, NTSC", "60 fields a second of 262 lines. The launch's artifacts option picks its colors.")
                : new(
                    "video",
                    "Video",
                    board.IsSpanishDragon ? "MC6847 VDG with a character ROM, PAL" : "MC6847 VDG, PAL",
                    "50 fields a second of 312 lines, with no artifact colors."),
            new("cassette", "Cassette", "Cassette recorder", "The cassette port, at 1500 baud.", [_machine.Cassette.Id]),
            new(
                "cartridge",
                "Cartridge",
                CartridgeText(_machine.Bus.DiskController),
                "The launch's cartridge, a ROM image or a .dgn file, or its disk controller.",
                [CartridgeSlotIds.Cartridge]),
            new(
                "disk",
                "Disk controller",
                _machine.Bus.DiskController switch
                {
                    null => "none",
                    DragonDiskController => "WD2797, Dragon Data's cartridge",
                    _ => "WD1793, the Color Computer's cartridge"
                },
                "The launch's diskController option, on by default when disks are given; dragonDos and dosRom pick its DOS.",
                _machine.Bus.DiskController is { } disk ? [.. disk.Drives.Select(drive => drive.Id)] : null),
            new(
                "printer",
                "Printer",
                "Parallel printer",
                "The Centronics port. It sends to a file named with Record, and holds what it gets until there is one.",
                [printer.Id])
        ];

        if (_machine.Bus.DragonSerial is { } serial)
        {
            rows.Add(new(
                "serial",
                "Serial",
                "RS-232 port, a 6551 ACIA",
                "The seven-pin port. POKE &H3FF,1 sends LLIST and PRINT #-2 to it.",
                [serial.Device.Id]));
        }

        return rows;

        string MemoryDetail() => board.IsDragon64
            ? "64 KB. BASIC uses 32 until EXEC 48000 starts its 64K mode."
            : "The launch's ramKilobytes option: 32 or 64 KB.";
    }
}
