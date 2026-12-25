// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Chips;
using Retrocore.Cpu.M6809;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class CocoDebugTarget
{
    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_COCO_ROMS";
    private const string RomFolder = "coco-roms/extract";

    /// <summary>
    ///  Launches a Color Computer or a clone, or a Dragon (<see cref="LaunchDragon"/>), from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule:
    ///   <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_COCO_ROMS</c> or the cache's <c>coco-roms/extract</c>,
    ///   each holding the dumps under MAME's names, such as <c>bas12.rom</c>, <c>extbas11.rom</c> and
    ///   <c>coco3.rom</c>, in the folder or its <c>coco</c>, <c>coco2b</c>, <c>coco3</c>, <c>coco_fdc</c> and
    ///   <c>coco_rs232</c> folders. The cartridges' ROMs, Disk BASIC's (<c>disk10.rom</c> or <c>disk11.rom</c>) and
    ///   with <c>rs232Pak</c> the pak's (<c>deluxe_rs-232_program_pak_1983_26-2226_tandy.rom</c>), are their dumps
    ///   when they are in the folder the dumps are looked for in (<see cref="LaunchRoms.Folders"/>), whatever
    ///   <c>roms</c> says, and otherwise built from <c>DiskBasic.asm</c> and <c>Rs232Pak.asm</c>.
    ///  </para>
    ///  <para>
    ///   <see cref="CloneRoms"/> finds a clone's own ROMs.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static CocoDebugTarget Launch(JsonObject args)
    {
        if (args.String("machine") == DebugMachines.Dragon) { return LaunchDragon(args); }

        CocoModel model = Model(args);
        CocoBoard board = CocoBoard.For(model);
        bool clone = board.CloneSet is not null;
        if (clone && (args.ContainsKey("colorBasic") || args.ContainsKey("extendedBasic")))
        {
            throw new ArgumentException($"A {board.Name} has its own BASIC: leave colorBasic and extendedBasic out.");
        }

        int color = Version(args.String("colorBasic") ?? "1.2", "colorBasic", "1.0", "1.1", "1.2", "1.3");
        int extended = Version(args.String("extendedBasic") ?? "1.1", "extendedBasic", "none", "1.0", "1.1");
        CocoArtifactColors artifacts = ArtifactColors(args, board.PalM ? "none" : "blue-red");

        bool rgb = (args.String("monitor") ?? "composite") switch
        {
            "composite" => false,
            "rgb" => true,
            _ => throw new ArgumentException("monitor must be composite or rgb.")
        };

        CocoGimeRevision gime = (args.String("gime") ?? "1986") switch
        {
            "1986" => CocoGimeRevision.Gime1986,
            "1987" => CocoGimeRevision.Gime1987,
            _ => throw new ArgumentException("gime must be 1986 or 1987.")
        };

        // The GIME and the monitor it drives are the CoCo 3's; their defaults are accepted on any model.
        if (gime != CocoGimeRevision.Gime1986 && !board.HasGime)
        {
            throw new ArgumentException("gime is a CoCo 3 option.");
        }

        if (rgb && !board.HasGime)
        {
            throw new ArgumentException("monitor is a CoCo 3 option.");
        }

        CocoConfiguration configuration = new()
        {
            Model = model,
            RamKilobytes = args.Int("ramKilobytes"),
            LowercaseVdg = args.Bool("lowercase") ?? false,
            ArtifactColors = artifacts,
            RgbMonitor = rgb,
            GimeRevision = gime,
            Cpu = CpuVariant(args)
        };

        string? sdkRoms = args.FullPath("sdkRoms");
        string sdk = CocoSdkModules.SdkDirectory(sdkRoms);
        (CocoRoms roms, string? directory) = clone ? CloneRoms(args, model, sdk) : LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            dumps => LaunchRoms.Load(() => CocoRoms.Load(model, dumps, color, extended), ColorDumps),
            () => BuildRoms(model, sdk, color, extended));

        CocoDiskController? disk = null;
        string?[] disks = args.ImagePaths("disks", "game.dsk");
        MultiPakLayout? layout = MultiPakLayout.Parse(args);
        bool fitsDisk = layout?.Has(MultiPakLayout.DiskController) ?? args.Bool("diskController") ?? disks.Any(path => path is not null);
        bool fitsPak = layout?.Has(MultiPakLayout.Rs232Pak) ?? args.Bool("rs232Pak") ?? false;
        if (layout is not null && disks.Any(path => path is not null) && !fitsDisk)
        {
            throw new ArgumentException("disks need a disk controller: put \"diskController\" in one of multiPak's slots.");
        }

        // The cartridges' ROMs, Disk BASIC's and the RS-232 Pak's, are the dumps beside the machine's when they are
        // there, whichever ROMs the machine runs, and otherwise built from their sources like the other ROMs. A dump
        // that is the wrong size or cannot be read refuses the launch from a folder it names, and is passed over for
        // the build in the cache's folder, as the machine's own are under auto.
        List<string> cartridges = LaunchRoms.Folders(args, RomVariable, RomFolder, clone ? null : directory);
        if (fitsDisk && clone && !args.ContainsKey("diskBasic") && CloneDiskBasic(args, model, sdk) is { } own)
        {
            disk = new(own);
        }
        else if (fitsDisk)
        {
            int version = Version(args.String("diskBasic") ?? "1.1", "diskBasic", "1.0", "1.1");
            string file = $"disk{version}.rom";
            byte[]? dump = CartridgeDump(args, RomVariable, cartridges, folder => DiskBasicDump(folder, version), DiskBasicSize, file);
            disk = new(dump ?? DiskBasicRom(sdk, version));
        }

        byte[]? rs232Rom = null;
        if (fitsPak)
        {
            string file = CocoRs232Pak.RomFileName;
            rs232Rom = CartridgeDump(args, RomVariable, cartridges, CocoRoms.LoadRs232Pak, Rs232PakSize, file) ?? Rs232PakRom(sdk);
        }

        CocoDebugTarget target = Finish(args, configuration, roms, disk, disks, rs232Rom, layout);
        target.SdkRoms = directory is null;
        if (KoalaPad.IsLaunched(args)) { target.ConnectPad(); }
        return target;
    }

    // The model a launch names.
    private static CocoModel Model(JsonObject args) => (args.String("model") ?? "coco2") switch
    {
        "coco1" => CocoModel.Coco1,
        "coco2" => CocoModel.Coco2,
        "coco3" => CocoModel.Coco3,
        "cp400" => CocoModel.Cp400,
        "mx1600" => CocoModel.Mx1600,
        "color64" => CocoModel.Color64,
        "cd6809" => CocoModel.Cd6809,
        "microsep1600" => CocoModel.Microsep1600,
        "microsep3" => CocoModel.Microsep3,
        _ => throw new ArgumentException(
            "model must be coco1, coco2, coco3, cp400, mx1600, color64, cd6809, microsep1600 or microsep3.")
    };

    // The CPU the launch's cpu option names.
    private static M6809Variant CpuVariant(JsonObject args) => (args.String("cpu") ?? "6809") switch
    {
        "6809" => M6809Variant.MC6809,
        "6309" => M6809Variant.HD6309,
        _ => throw new ArgumentException("cpu must be 6809 or 6309.")
    };

    // The machine's own ROMs built from the SDK's sources: Color and Extended BASIC, or the CoCo 3's ROM.
    private static CocoRoms BuildRoms(CocoModel model, string sdk, int color, int extended)
    {
        if (model == CocoModel.Coco3) { return CocoRoms.ForCoco3(CocoSdkModules.AssembleCoco3(sdk).Image); }

        AssemblyResult colorBasic = CocoSdkModules.AssembleColorBasic(Path.Join(sdk, "ColorBasic.asm"), color);
        ReadOnlySpan<byte> extendedBasic = extended == 0
            ? []
            : CocoSdkModules.AssembleExtendedBasic(Path.Join(sdk, "ExtendedBasic.asm"), extended).Sections[0].Bytes.Span;

        return CocoRoms.ForCoco12(colorBasic.Sections[0].Bytes.Span, extendedBasic);
    }

    private const string ColorDumps = "the Color Computer ROM dumps";
    private const int DiskBasicSize = 0x2000;
    private const int Rs232PakSize = 0x1000;

    // Disk BASIC's dump in a folder, or null when it is not there.
    private static byte[]? DiskBasicDump(string folder, int version)
    {
        try
        {
            return CocoRoms.LoadDiskBasic(folder, version);
        }
        catch (FileNotFoundException)
        {
            return null;
        }
    }

    // A cartridge's dump in the first of the folders that has it, or null for its build when none has. A dump that is
    // the wrong size or cannot be read refuses the launch when the launch names the folder, and is passed over when the
    // folder is one of the user's or the cache's.
    private static byte[]? CartridgeDump(
        JsonObject args,
        string variable,
        List<string> folders,
        Func<string, byte[]?> load,
        int size,
        string file,
        string needs = ColorDumps)
    {
        foreach (string folder in folders)
        {
            try
            {
                byte[]? dump = LaunchRoms.Load(
                    () => load(folder) switch
                    {
                        { } rom when rom.Length != size => throw new InvalidDataException($"{file} is {rom.Length} bytes, not {size}."),
                        var rom => rom
                    },
                    needs);

                if (dump is not null) { return dump; }
            }
            catch (ArgumentException) when (!LaunchRoms.IsNamed(args, variable, folder))
            {
                // The next folder may have one that can be read.
            }
        }

        return null;
    }

    // The artifact colors a launch names.
    private static CocoArtifactColors ArtifactColors(JsonObject args, string other = "blue-red") => (args.String("artifacts") ?? other) switch
    {
        "blue-red" => CocoArtifactColors.BlueRed,
        "red-blue" => CocoArtifactColors.RedBlue,
        "none" => CocoArtifactColors.None,
        _ => throw new ArgumentException("artifacts must be blue-red, red-blue or none.")
    };

    // Disk BASIC built from DiskBasic.asm.
    private static byte[] DiskBasicRom(string sdk, int version, CocoModel model = CocoModel.Coco2) =>
        CocoSdkModules.AssembleDiskBasic(Path.Join(sdk, "DiskBasic.asm"), version, model).Sections[0].Bytes.ToArray();

    // The RS-232 Pak's ROM built from Rs232Pak.asm.
    private static byte[] Rs232PakRom(string sdk) =>
        CocoSdkModules.AssembleRs232Pak(Path.Join(sdk, "Rs232Pak.asm")).Sections[0].Bytes.ToArray();

    // Builds the machine and puts in the media the launch names.
    private static CocoDebugTarget Finish(
        JsonObject args,
        CocoConfiguration configuration,
        CocoRoms roms,
        CocoDiskPak? disk,
        string?[] disks,
        byte[]? rs232Rom,
        MultiPakLayout? layout)
    {
        // The pak's ROM is there whenever the launch fits the pak, the dump or its build.
        CocoRs232Pak? rs232 = rs232Rom is null ? null : new(rs232Rom);
        CocoMachine machine = new(configuration, roms);
        if (layout is not null)
        {
            machine.Bus.CartridgePort = layout.Build(disk, rs232);
            layout.Mounts(machine);
        }
        else
        {
            CocoCartridge? pack = null;
            string? full = null;
            string? format = null;
            string? hash = null;
            if (args.String("cartridge") is { } cartridge)
            {
                (string path, byte[] bytes, string imageFormat, string imageHash) = MediaActions.CartridgeImage(cartridge);
                pack = new(PackRom(bytes, imageFormat), args.Bool("autostart") ?? true);
                full = path;
                format = imageFormat;
                hash = imageHash;
            }

            machine.Bus.CartridgePort = Port(pack, disk, rs232);
            if (pack is not null && full is not null && format is not null)
            {
                int slot = machine.Bus.MultiPak?.SlotOf(pack) ?? 0;
                machine.CartridgeSlots.MountAtLaunch(slot, new(pack, full, format, "ROM pack", full, hash));
            }
        }

        CocoDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            _autostart = args.Bool("autostart") ?? true
        };

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");

        if (machine.Bus.Printer is { } printer) { LaunchPrinter.Connect(args, printer.Port, feedsAfterReturn: true); }
        else { ConnectSerialPort(args, machine.Bus.SerialPort); }

        if (args.String("cassette") is { } cassette) { target.Insert(cassette); }
        if (disks.Length > WesternDigitalFloppyDiskController.DriveCount)
        {
            throw new ArgumentException("The disk controller has four drives.");
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } image)
            {
                target.Insert(drive, image);
            }
        }

        return target;
    }

    // What is at the other end of the serial I/O port's cable.
    private static void ConnectSerialPort(JsonObject args, CocoSerialPort port)
    {
        port.Cable = (args.String("serialCable") ?? "printer") switch
        {
            "printer" => CocoSerialCable.Printer,
            "line" => CocoSerialCable.Line,
            _ => throw new ArgumentException("serialCable must be printer or line.")
        };

        int baud = args.Int("serialBaud") ?? CocoSerialPort.DefaultBaudRate;
        if (baud is < 50 or > 19_200) { throw new ArgumentException("serialBaud must be 50 to 19200."); }
        port.BaudRate = baud;
        if (port.Cable == CocoSerialCable.Line)
        {
            if (LaunchPrinter.IsWanted(args)) { throw new ArgumentException("A printer needs serialCable printer."); }
            return;
        }

        // BASIC ends lines with a carriage return alone.
        LaunchPrinter.ConnectSerial(
            args,
            CocoTiming.TimeRate,
            "the serial I/O port, PIA 1's PA1 and PB0",
            port.Connect,
            feedsAfterReturn: true);
    }

    // What the cartridge port holds: one pak alone, or two or more in a Multi-Pak, the RS-232 Pak in slot 1, a ROM pack
    // in slot 3 and the disk controller in slot 4, where the Multi-Pak's owner's manual suggests. The switch selects the
    // ROM pack, or else the disk controller, so that its ROM has the slot as it did with no Multi-Pak.
    private static CocoPak? Port(CocoCartridge? pack, CocoDiskPak? disk, CocoRs232Pak? rs232)
    {
        CocoPak?[] fitted = [rs232, pack, disk];
        if (fitted.Count(pak => pak is not null) < 2) { return pack ?? disk ?? (CocoPak?)rs232; }
        CocoMultiPak multiPak = new(pack is not null ? 3 : disk is not null ? 4 : 1);
        multiPak.Fit(1, rs232);
        multiPak.Fit(3, pack);
        multiPak.Fit(4, disk);
        return multiPak;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so BASIC sets up its RAM.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        ulong due = _machine.Bus.TimeUnits + (ulong)(seconds * Clock.TicksPerSecond.Hertz);
        while (_machine.Bus.TimeUnits < due) { _machine.StepCycle(); }

        // A program loads between instructions.
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(Machines.Devices.IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (ICartridgeSlot<CocoCartridge> slot, "insert"):
                MediaActions.CartridgeGeneration(slot, args);
                (string imagePath, byte[] bytes, string format, string hash) =
                    MediaActions.CartridgeImage(path ?? throw new ArgumentException("path is required."),
                        args.String("sha256") ?? args.String("sourceHash"));

                CocoCartridge cartridge = new(PackRom(bytes, format), args.Bool("autostart") ?? slot.Cartridge?.Autostart ?? _autostart);
                slot.Insert(cartridge, imagePath, format, "ROM pack", imagePath, hash);
                break;
            case (ICartridgeSlot<CocoCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                slot.Eject();
                break;
            case (CocoCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (CocoCassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder. A .wav
                // path takes the recording as the sound it plays; any other as .cas.
                CassetteImage blank = new();
                bool wave = string.Equals(Path.GetExtension(path), ".wav", StringComparison.OrdinalIgnoreCase);
                IImageCodec codec = wave ? new CocoTapeCodec(WaveTapeCodec.Name) : new CassetteCodec();
                string full = TapeMedia.Record(path, blank, codec, args.Bool("new") == true, MediaActions.Authorized(args));
                cassette.Eject();
                cassette.Record(blank, full, codec.Format);
                break;
            case (CocoCassetteDrive cassette, "eject"):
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

    // A version argument's number, such as 12 for "1.2", or 0 for "none".
    private static int Version(string value, string name, params string[] allowed)
    {
        if (!allowed.Contains(value))
        {
            throw new ArgumentException($"{name} must be {string.Join(", ", allowed[..^1])} or {allowed[^1]}.");
        }

        string digits = value.Replace(".", "", StringComparison.Ordinal);
        return value == "none" ? 0 : int.Parse(digits, System.Globalization.CultureInfo.InvariantCulture);
    }

    // retro/media: inserts, records and ejects cassettes, and inserts and ejects disks.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string device = args.String("device") ?? throw new ArgumentException("device is required.");
        int drive = args.Int("drive") ?? 0;
        IReadOnlyList<FloppyDrive> drives = Drives;
        Machines.Devices.IDevice target;
        if (device == "disk")
        {
            if (drive < 0 || drive >= drives.Count) { throw new ArgumentException($"There is no drive {drive}."); }
            target = drives[drive];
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

    private IReadOnlyList<FloppyDrive> Drives => _machine.Bus.DiskController?.Drives ?? [];

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a .cas tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            _machine.Cassette.Eject();
            _machine.Cassette.Play(recording, full);
            return;
        }

        (CassetteImage tape, full) = TapeMedia.ReadCassette(full);
        _machine.Cassette.Eject();
        _machine.Cassette.Play(tape, full);
    }

    private void Insert(int drive, string path)
    {
        if (drive < 0 || drive >= Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive}; disks need the disk controller.");
        }

        FloppyMedia.Insert(Drives[drive], path, FloppyFamily.Coco);
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["cassette"] = new JsonObject
        {
            ["path"] = _machine.Cassette.Media?.Label,
            ["recording"] = _machine.Cassette.Transport.Mode == Machines.Devices.TapeMode.Recording,
            ["motor"] = _machine.Bus.CassetteMotor,
            ["atEnd"] = _machine.Bus.Cassette.AtEnd
        },
        ["disks"] = Drives.Select(drive => new JsonObject
        {
            ["drive"] = drive.Drive,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
