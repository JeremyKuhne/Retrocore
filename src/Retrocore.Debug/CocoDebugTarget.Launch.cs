// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class CocoDebugTarget
{
    /// <summary>
    ///  Launches a Color Computer from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are the dumps in <c>romDirectory</c> (or <c>RETROCORE_COCO_ROMS</c>) under MAME's names, such as
    ///   <c>bas12.rom</c>, <c>extbas11.rom</c>, <c>coco3.rom</c> and <c>disk11.rom</c>, in the directory or its
    ///   <c>coco</c>, <c>coco2b</c>, <c>coco3</c>, <c>coco_fdc</c> and <c>coco_rs232</c> folders. Without either, or
    ///   with either blank, every model's ROMs are built from the SDK's sources. With <c>rs232Pak</c>, the pak's
    ///   terminal ROM is its dump, <c>deluxe_rs-232_program_pak_1983_26-2226_tandy.rom</c>, when it is with the other
    ///   dumps, and otherwise built from <c>Rs232Pak.asm</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static CocoDebugTarget Launch(JsonObject args)
    {
        CocoModel model = (args.String("model") ?? "coco2") switch
        {
            "coco1" => CocoModel.Coco1,
            "coco2" => CocoModel.Coco2,
            "coco3" => CocoModel.Coco3,
            _ => throw new ArgumentException("model must be coco1, coco2 or coco3.")
        };

        int color = Version(args.String("colorBasic") ?? "1.2", "colorBasic", "1.0", "1.1", "1.2", "1.3");
        int extended = Version(args.String("extendedBasic") ?? "1.1", "extendedBasic", "none", "1.0", "1.1");
        CocoArtifactColors artifacts = (args.String("artifacts") ?? "blue-red") switch
        {
            "blue-red" => CocoArtifactColors.BlueRed,
            "red-blue" => CocoArtifactColors.RedBlue,
            "none" => CocoArtifactColors.None,
            _ => throw new ArgumentException("artifacts must be blue-red, red-blue or none.")
        };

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

        if (gime != CocoGimeRevision.Gime1986 && model != CocoModel.Coco3)
        {
            throw new ArgumentException("gime is a CoCo 3 option.");
        }

        CocoConfiguration configuration = new()
        {
            Model = model,
            RamKilobytes = args.Int("ramKilobytes"),
            LowercaseVdg = args.Bool("lowercase") ?? false,
            ArtifactColors = artifacts,
            RgbMonitor = rgb,
            GimeRevision = gime
        };

        // A blank romDirectory, as ${env:RETROCORE_COCO_ROMS} gives when it is not set, names no dumps.
        string? directory = args.String("romDirectory");
        if (string.IsNullOrWhiteSpace(directory))
        {
            directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS");
        }

        if (string.IsNullOrWhiteSpace(directory)) { directory = null; }
        CocoRoms roms;
        CocoDiskController? disk = null;
        string?[] disks = args.ImagePaths("disks", "game.dsk");
        MultiPakLayout? layout = MultiPakLayout.Parse(args);
        bool fitsDisk = layout?.Has(MultiPakLayout.DiskController) ?? args.Bool("diskController") ?? disks.Length != 0;
        bool fitsPak = layout?.Has(MultiPakLayout.Rs232Pak) ?? args.Bool("rs232Pak") ?? false;
        if (layout is not null && disks.Length != 0 && !fitsDisk)
        {
            throw new ArgumentException("disks need a disk controller: put \"diskController\" in one of multiPak's slots.");
        }

        if (directory is null)
        {
            // Without dumps, the ROMs are built from the SDK's sources: Color, Extended and Disk BASIC, or the
            // CoCo 3's ROM.
            string? sdkRoms = args.String("sdkRoms");
            string sdk = CocoSdkModules.SdkDirectory(sdkRoms is null ? null : Path.GetFullPath(sdkRoms));
            if (model == CocoModel.Coco3)
            {
                roms = CocoRoms.ForCoco3(CocoSdkModules.AssembleCoco3(sdk).Image);
            }
            else
            {
                AssemblyResult colorBasic = CocoSdkModules.AssembleColorBasic(Path.Join(sdk, "ColorBasic.asm"), color);
                ReadOnlySpan<byte> extendedBasic = extended == 0
                    ? []
                    : CocoSdkModules.AssembleExtendedBasic(Path.Join(sdk, "ExtendedBasic.asm"), extended).Sections[0].Bytes.Span;

                roms = CocoRoms.ForCoco12(colorBasic.Sections[0].Bytes.Span, extendedBasic);
            }

            if (fitsDisk)
            {
                int version = Version(args.String("diskBasic") ?? "1.1", "diskBasic", "1.0", "1.1");
                disk = new(CocoSdkModules.AssembleDiskBasic(Path.Join(sdk, "DiskBasic.asm"), version).Sections[0].Bytes.Span);
            }

            CocoDebugTarget sdkTarget = Finish(args, configuration, roms, disk, disks, fitsPak ? Rs232PakRom(sdk) : null, layout);
            sdkTarget.SdkRoms = true;
            return sdkTarget;
        }

        try
        {
            roms = CocoRoms.Load(model, directory, color, extended);
            if (fitsDisk)
            {
                int version = Version(args.String("diskBasic") ?? "1.1", "diskBasic", "1.0", "1.1");
                disk = new(CocoRoms.LoadDiskBasic(directory, version));
            }
        }
        catch (FileNotFoundException exception)
        {
            throw new ArgumentException($"{exception.FileName} is missing; romDirectory needs the Color Computer ROM dumps.");
        }

        // The pak's ROM is the dump when it is there, and otherwise built from its source like the other ROMs.
        byte[]? rs232Rom = fitsPak ? CocoRoms.LoadRs232Pak(directory) : null;
        if (rs232Rom is null && fitsPak)
        {
            string? sdkRoms = args.String("sdkRoms");
            string sdk = CocoSdkModules.SdkDirectory(sdkRoms is null ? null : Path.GetFullPath(sdkRoms));
            rs232Rom = Rs232PakRom(sdk);
        }

        return Finish(args, configuration, roms, disk, disks, rs232Rom, layout);
    }

    // The RS-232 Pak's ROM built from Rs232Pak.asm.
    private static byte[] Rs232PakRom(string sdk) =>
        CocoSdkModules.AssembleRs232Pak(Path.Join(sdk, "Rs232Pak.asm")).Sections[0].Bytes.ToArray();

    // Builds the machine and puts in the media the launch names.
    private static CocoDebugTarget Finish(
        JsonObject args,
        CocoConfiguration configuration,
        CocoRoms roms,
        CocoDiskController? disk,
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
        }
        else
        {
            CocoCartridge? pack = args.String("cartridge") is { } cartridge
                ? new(File.ReadAllBytes(Path.GetFullPath(cartridge)), args.Bool("autostart") ?? true)
                : null;

            machine.Bus.CartridgePort = Port(pack, disk, rs232);
        }

        CocoDebugTarget target = new(machine) { FastCassette = args.Bool("fastCassette") ?? true };
        target.SetSound(args.String("sound") ?? "speaker");

        machine.Bus.SerialPort.Cable = (args.String("serialCable") ?? "printer") switch
        {
            "printer" => CocoSerialCable.Printer,
            "line" => CocoSerialCable.Line,
            _ => throw new ArgumentException("serialCable must be printer or line.")
        };

        int baud = args.Int("serialBaud") ?? CocoSerialPort.DefaultBaudRate;
        if (baud is < 50 or > 19_200) { throw new ArgumentException("serialBaud must be 50 to 19200."); }
        machine.Bus.SerialPort.BaudRate = baud;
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

    // What the cartridge port holds: one pak alone, or two or more in a Multi-Pak, the RS-232 Pak in slot 1, a ROM pack
    // in slot 3 and the disk controller in slot 4, where the Multi-Pak's owner's manual suggests. The switch selects the
    // ROM pack, or else the disk controller, so that its ROM has the slot as it did with no Multi-Pak.
    private static CocoPak? Port(CocoCartridge? pack, CocoDiskController? disk, CocoRs232Pak? rs232)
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

    /// <inheritdoc/>
    public void DeviceAction(Machines.Devices.IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (CocoCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (CocoCassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder. A .wav
                // path takes the recording as the sound it plays; any other as .cas.
                CassetteImage blank = new();
                bool wave = string.Equals(Path.GetExtension(path), ".wav", StringComparison.OrdinalIgnoreCase);
                IImageCodec codec = wave ? new CocoTapeCodec(WaveTapeCodec.Name) : new CassetteCodec();
                string full = TapeMedia.Record(path, blank, codec);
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

        // A changed disk or recording is held back, as from retro/device, so an older client cannot lose it. One let go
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
