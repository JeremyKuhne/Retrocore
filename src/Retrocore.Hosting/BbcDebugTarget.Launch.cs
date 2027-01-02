// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Devices;
using Retrocore.Media.Acorn;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;
using Retrocore.Media.Trs80;

namespace Retrocore.Hosting;

internal sealed partial class BbcDebugTarget
{
    private const string MosDump = "os12.rom";
    private const string BasicDump = "basic2.rom";
    private const string DnfsDump = "dnfs120.rom";
    private const string CharacterDump = "saa5050";

    /// <summary>
    ///  Launches a BBC Micro from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>.
    ///   Then they are MAME's dumps or the SDK's build of the same chips, by <see cref="LaunchRoms"/>' rule:
    ///   <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_BBC_ROMS</c> or the cache's <c>bbc-roms/extract</c>, each
    ///   holding the dumps under MAME's names: <c>os12.rom</c>, <c>basic2.rom</c>, <c>saa5050</c> and, with the disk
    ///   interface, <c>dnfs120.rom</c>, in the folder or its <c>bbcb</c> folder, or in their own MAME sets'
    ///   <c>saa5050</c> and <c>bbc_acorn8271</c> folders. The dumps are a whole set: a folder that lacks one of them
    ///   runs none of them.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, at power-on.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static BbcDebugTarget Launch(JsonObject args)
    {
        BbcModel model = (args.String("model") ?? "bbcb") switch
        {
            "bbcb" => BbcModel.ModelB,
            "bbca" => BbcModel.ModelA,
            _ => throw new ArgumentException("model must be bbcb or bbca.")
        };

        JsonNode?[] disks = args["disks"] is JsonArray given ? [.. given] : [];
        bool diskInterface = args.Bool("diskInterface") ?? model == BbcModel.ModelB;
        if (disks.Length != 0 && !diskInterface)
        {
            throw new ArgumentException("Disks need the disk interface.");
        }

        if (disks.Length > 2) { throw new ArgumentException("The disk interface has two drives, 0 and 1."); }

        string? sdkRoms = args.FullPath("sdkRoms");
        string sdk = BbcSdkModules.SdkDirectory(sdkRoms);
        LibraryRoms? library = LibraryRoms.For(args);
        (BbcRoms roms, string? directory) = library is not null
            ? (FromLibrary(args, library, model, diskInterface), null)
            : LaunchRoms.Choose(
                args,
                "RETROCORE_BBC_ROMS",
                "bbc-roms/extract",
                dumps => LoadRoms(dumps, diskInterface),
                () => BuildRoms(sdk, diskInterface));

        BbcMachine machine = new(roms, model, diskInterface);
        if (machine.Bus.PrinterPort is { } port)
        {
            // *FX6 has the operating system leave out line feeds from power on.
            LaunchPrinter.Connect(args, port, feedsAfterReturn: true);
        }
        else if (LaunchPrinter.IsWanted(args))
        {
            throw new ArgumentException("A printer needs a Model B, whose user VIA drives its port.");
        }

        BbcDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            Library = library,
            SdkRoms = library is null && directory is null
        };

        // boot holds SHIFT as the machine starts, as SHIFT-BREAK does, so the filing system boots its disk or tape.
        if (args.Bool("boot") == true) { machine.Keyboard.HoldShift(BbcMachine.ShiftBreakCycles); }
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("cassette") is { } cassette) { target.InsertTape(cassette); }
        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is JsonValue value && value.GetValue<string>() is { } image)
            {
                target.InsertDisk(drive, image);
            }
        }

        return target;
    }

    // MAME's dumps from a folder: the MOS, the character ROM, BASIC in socket 3 and, with the disk interface, the DFS
    // in socket 0.
    private static BbcRoms LoadRoms(string directory, bool diskInterface) => LaunchRoms.Load(
        () =>
        {
            // A folder that is not there says so, rather than that a chip is missing from it.
            if (!Directory.Exists(directory))
            {
                throw new DirectoryNotFoundException($"Could not find a part of the path '{directory}'.");
            }

            try
            {
                BbcRoms roms = new(Dump(directory, MosDump, "bbcb"), Dump(directory, CharacterDump, "saa5050"));
                roms.Fit(BasicSocket, Dump(directory, BasicDump, "bbcb"));
                if (diskInterface) { roms.Fit(DiskSocket, Dump(directory, DnfsDump, "bbc_acorn8271")); }
                return roms;
            }
            catch (ArgumentException exception)
            {
                // A chip of the wrong size cannot be read as the chip, so auto falls back from it.
                throw new InvalidDataException($"A ROM in {directory} is the wrong size: {exception.Message}", exception);
            }
        },
        diskInterface ? "MAME's bbcb, saa5050 and bbc_acorn8271 sets" : "MAME's bbcb and saa5050 sets");

    // The sockets that BASIC and the disk interface's filing system are in.
    private const int BasicSocket = 3;
    private const int DiskSocket = 0;

    private static BbcRoms FromLibrary(JsonObject args, LibraryRoms library, BbcModel model, bool diskInterface)
    {
        RomSelection board = library.Choose(args, model == BbcModel.ModelA ? "bbc-a" : "bbc-b");
        BbcRoms roms = new(board.Read("os"), board.Read("characters"));
        roms.Fit(BasicSocket, board.Read("basic"));
        if (diskInterface) { roms.Fit(DiskSocket, library.Choose(args, "bbc-disk-interface").Read("dnfs")); }
        return roms;
    }

    // The SDK's build of the same chips.
    private static BbcRoms BuildRoms(string sdk, bool diskInterface)
    {
        BbcRoms roms = new(Built(BbcSdkModules.AssembleMos), Built(BbcSdkModules.AssembleCharacters));
        roms.Fit(BasicSocket, Built(BbcSdkModules.AssembleBasic));
        if (diskInterface) { roms.Fit(DiskSocket, Built(BbcSdkModules.AssembleDnfs)); }
        return roms;

        byte[] Built(Func<string, Assembler.AssemblyResult> assemble) => assemble(sdk).Sections[0].Bytes.ToArray();
    }

    // A chip's dump in the folder, its bbcb folder (MAME's bbcb set, which the tests keep there, holds all four), or
    // its own set's folder, such as bbc_acorn8271.
    private static byte[] Dump(string directory, string name, string set)
    {
        foreach (string folder in (string[])[directory, Path.Join(directory, "bbcb"), Path.Join(directory, set)])
        {
            // Read rather than ask File.Exists first, which answers false for a chip it may not read; saa5050 is
            // also a set's folder, which is not the chip.
            string candidate = Path.Join(folder, name);
            if (Directory.Exists(candidate)) { continue; }
            try
            {
                return File.ReadAllBytes(candidate);
            }
            catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
            {
                // Not in this folder: try the next.
            }
        }

        throw new FileNotFoundException($"{name} is missing.", name);
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the MOS and BASIC set up their workspace.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * BbcTiming.CpuHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (BbcCassette, "insert"):
                InsertTape(path ?? throw new ArgumentException("path is required."));
                break;
            case (BbcCassette, "record") when path is not null:
                RecordTape(path, args.Bool("new") == true, MediaActions.Authorized(args));
                break;
            case (BbcCassette cassette, "record"):
                // RECORD over the tape in it at the head, or a blank one put in for it, saved later with Save As. A
                // tape put in to play is write-protected (InsertTape), so RECORD will not go down on it.
                if (cassette.Tape is null) { cassette.Insert(new AcornTape(), "Blank tape", changed: true); }
                cassette.Record();
                break;
            case (BbcCassette cassette, "play"):
                cassette.Play();
                break;
            case (BbcCassette cassette, "stop"):
                cassette.Stop();
                break;
            case (BbcCassette cassette, "rewind"):
                cassette.Rewind();
                break;
            case (BbcCassette cassette, "eject"):
                cassette.Eject();
                break;
            case (BbcFloppyDrive drive, "insert"):
                InsertDisk(drive.Drive, path ?? throw new ArgumentException("path is required."));
                break;
            case (BbcFloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (BbcFloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // retro/media: inserts, records and ejects tapes, presses the recorder's keys, and inserts and ejects disks.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string device = args.String("device") ?? throw new ArgumentException("device is required.");
        IDevice target;
        if (device == "disk")
        {
            int drive = args.Int("drive") ?? 0;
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
            throw new ArgumentException("device must be cassette or disk.");
        }

        // A changed tape or disk is held back and asked about, as from retro/device. One let go of is
        // ejected or replaced through the host, which keeps it for Undo.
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

    // A UEF tape, or a file with an .inf file beside it, which goes on a tape as the MOS would save it. The tape is
    // read before the one in the recorder comes out, so a file that cannot be read leaves it in.
    private void InsertTape(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        AcornTape tape;
        bool uef = UefFormat.IsUef(bytes);
        if (uef)
        {
            tape = UefFormat.Read(bytes);
        }
        else if (File.Exists(full + ".inf"))
        {
            tape = AcornTapeBuilder.Build([AcornTapeFile.FromInf(File.ReadAllText(full + ".inf"), bytes)]);
        }
        else
        {
            throw new ArgumentException($"{Path.GetFileName(full)} is not a UEF tape, and has no .inf file beside it.");
        }

        // A tape to play is write-protected, so the saved machine puts it back in at the next launch; a recording
        // (RecordTape) stays writable.
        tape.IsWriteProtected = true;
        _machine.Cassette.Eject();
        if (uef) { MediaActions.Register(tape, full, new AcornTapeCodec(), bytes); }
        _machine.Cassette.Insert(tape, full, uef ? "UEF" : "INF");
        _machine.Cassette.Play();
    }

    // A blank tape whose image is the path, written at once so that saving the recording replaces it, with RECORD and
    // PLAY down; a blank image's (isNew) only as a new file.
    private void RecordTape(string path, bool isNew, Overwrite? authorized)
    {
        string full = Path.GetFullPath(path);
        if (Directory.Exists(full) || Path.GetFileName(full).Length == 0)
        {
            throw new ArgumentException($"{full} is a folder; a recording needs a file name.");
        }

        AcornTape tape = new();
        byte[] blank = UefFormat.Write(tape.HalfCycles);
        TapeMedia.Write(full, blank, isNew, authorized);

        _machine.Cassette.Eject();
        MediaActions.Register(tape, full, new AcornTapeCodec(), blank);
        _machine.Cassette.Insert(tape, full);
        _machine.Cassette.Record();
    }

    /// <summary>
    ///  Gets the disk interface's drive 0, which SHIFT-BREAK boots.
    /// </summary>
    /// <exception cref="InvalidOperationException">The machine has no disk interface.</exception>
    internal BbcFloppyDrive BootDrive =>
        _machine.Drives.Count != 0 ? _machine.Drives[0] : throw new InvalidOperationException("The machine has no disk interface.");

    // An SSD, DSD, HFE or flux image; a DSD's second side is drive 2 or 3, the other side of drive 0 or 1.
    private void InsertDisk(int drive, string path)
    {
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive}; disks need the disk interface's drives 0 and 1.");
        }

        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        bool doubleSided = AcornDiskImage.IsDoubleSided(Path.GetExtension(full));
        (FloppyDisk disk, string format) = FluxImage.Read(bytes, Path.GetExtension(full))
            ?? (AcornDiskImage.Read(bytes, doubleSided), doubleSided ? "DSD" : "SSD");

        BbcFloppyDrive target = _machine.Drives[drive];
        target.Eject();
        MediaActions.Register(disk, full, FluxImage.IsFormat(format) ? FloppyImageCodec.ForImage(format, bytes) : new AcornDiskCodec(format), own);
        target.Insert(disk, full, format);
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["cassette"] = new JsonObject
        {
            ["path"] = _machine.Cassette.Media?.Label,
            ["recording"] = _machine.Cassette.Mode == TapeMode.Recording,
            ["motor"] = _machine.Cassette.Motor,
            ["atEnd"] = _machine.Cassette.Tape is not { } tape || _machine.Cassette.Position >= tape.HalfCycles.Count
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
