// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using Retrocore.Media.Atari;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AtariDebugTarget
{
    private const int MaximumDrives = 4;
    private const int BasicSize = 0x2000;
    private const string RomVariable = "RETROCORE_ATARI_ROMS";
    private const string RomFolder = "atari8-roms/extract";

    /// <summary>
    ///  Launches an Atari 400 or 800 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The OS and floating point ROMs are MAME's dumps or the SDK's build of the same chips, by
    ///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_ATARI_ROMS</c> or the
    ///   cache's <c>atari8-roms/extract</c>, each holding MAME's <c>a800</c> or <c>a800pal</c> chips in the folder or
    ///   its <c>a800</c> or <c>a800pal</c> folder. Atari BASIC follows them: with the dumps, it is
    ///   <c>basic-revc.rom</c> (or <c>-reva</c>, <c>-revb</c>) in the dumps' folder or its <c>basic</c> folder when it
    ///   is there, else the SDK's build. The 810's firmware, which is the drive's and not the machine's, is MAME's
    ///   <c>atari810</c> set beside the dumps, or in an <c>atari810</c> folder in the folder the dumps are looked for
    ///   in whatever <c>roms</c> says (<see cref="LaunchRoms.Folder"/>), else the SDK's build. A BASIC or 810 dump
    ///   that cannot be read or is the wrong size refuses the launch from a folder it names (<c>romDirectory</c> or
    ///   <c>RETROCORE_ATARI_ROMS</c>), and is passed over for the SDK's build in the cache's folder.
    ///  </para>
    ///  <para>
    ///   Atari BASIC is in the left slot unless <c>basicCartridge</c> is <c>none</c> or <c>cartridge</c> names another.
    ///   An <c>executable</c> (an <c>.xex</c>) goes in drive 1 on a disk that boots it, as does a disk image.
    ///  </para>
    ///  <para>
    ///   <c>controllerType</c> is what is in the controller ports: joysticks unless it says paddles or a light pen. Game
    ///   controllers drive them unless <c>controllers</c> is false.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, at power-on.</returns>
    /// <exception cref="ArgumentException">
    ///  An argument is missing or invalid, or a dump in a folder the launch names is missing, cannot be read or is the
    ///  wrong size.
    /// </exception>
    internal static AtariDebugTarget Launch(JsonObject args)
    {
        AtariModel model = (args.String("model") ?? "atari800") switch
        {
            "atari800" => AtariModel.Atari800,
            "atari400" => AtariModel.Atari400,
            _ => throw new ArgumentException("model must be atari800 or atari400.")
        };

        AtariVideoStandard standard = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => AtariVideoStandard.Ntsc,
            "pal" => AtariVideoStandard.Pal,
            _ => throw new ArgumentException("video must be ntsc or pal.")
        };

        AtariGraphicsChip chip = (args.String("chip") ?? "gtia") switch
        {
            "gtia" => AtariGraphicsChip.Gtia,
            "ctia" => AtariGraphicsChip.Ctia,
            _ => throw new ArgumentException("chip must be gtia or ctia.")
        };

        int os = standard == AtariVideoStandard.Pal ? AtariSdkModules.OsPal : (args.String("os") ?? "b") switch
        {
            "b" => AtariSdkModules.OsRevisionB,
            "a" => AtariSdkModules.OsRevisionA,
            _ => throw new ArgumentException("os must be a or b; a PAL machine has the PAL OS.")
        };

        int? basic = (args.String("basicCartridge") ?? (args.String("cartridge") is null ? "c" : "none")) switch
        {
            "c" => AtariSdkModules.BasicRevisionC,
            "b" => AtariSdkModules.BasicRevisionB,
            "a" => AtariSdkModules.BasicRevisionA,
            "none" => null,
            _ => throw new ArgumentException("basicCartridge must be c, b, a or none.")
        };

        if (basic is not null && args.String("cartridge") is not null)
        {
            throw new ArgumentException("The left slot holds one cartridge: give basicCartridge none with a cartridge.");
        }

        AtariDiskDriveKind kind = (args.String("diskDrive") ?? "atari810") switch
        {
            "atari810" => AtariDiskDriveKind.Atari810,
            "sio" => AtariDiskDriveKind.CommandLevel,
            _ => throw new ArgumentException("diskDrive must be atari810 or sio.")
        };

        AtariControllerType controllers = AtariControllerInput.ParseType(args);

        JsonNode?[] disks = args["disks"] is JsonArray given ? [.. given] : [];
        string? executable = args.String("executable");
        if (executable is not null && disks.Length != 0 && disks[0] is not null)
        {
            throw new ArgumentException("An executable boots from drive 1, which disks also names.");
        }

        int drives = args.Int("diskDrives") ?? Math.Max(disks.Length, executable is null ? 0 : 1);
        if (drives is < 0 or > MaximumDrives) { throw new ArgumentException("diskDrives must be 0 to 4."); }
        if (disks.Length > drives)
        {
            throw new ArgumentException($"disks names {disks.Length} disks for {drives} drives.");
        }

        if (executable is not null && drives == 0) { throw new ArgumentException("An executable needs a disk drive."); }

        string? sdkRoms = args.FullPath("sdkRoms");
        string sdk = AtariSdkModules.SdkDirectory(sdkRoms);

        // The SDK's build is null here, and built below, so a launch on the dumps assembles nothing.
        (byte[]? dumps, string? directory) = LaunchRoms.Choose<byte[]?>(
            args,
            RomVariable,
            RomFolder,
            folder => LoadImage(folder, os),
            () => null);

        byte[] image = dumps ?? AtariSdkModules.BuildImage(sdk, os);

        // The 810's firmware is the drive's: found in the folders the dumps are looked for in, whatever roms says.
        byte[]? firmware = null;
        if (drives != 0 && kind == AtariDiskDriveKind.Atari810)
        {
            firmware = DriveFirmware(args, directory) ?? AtariSdkModules.Assemble810(sdk, 'C').Sections[0].Bytes.ToArray();
        }

        AtariCartridge? left = null;
        bool basicBuilt = false;
        if (args.String("cartridge") is { } cartridge)
        {
            left = AtariCartridge.Load(Path.GetFullPath(cartridge));
        }
        else if (basic is { } revision)
        {
            // BASIC follows the machine's ROMs: the dumps' when they are there, else the SDK's build.
            byte[]? dump = directory is null ? null : BasicDump(args, directory, revision);
            left = new AtariCartridge(dump ?? AtariSdkModules.AssembleBasic(sdk, revision).Sections[0].Bytes.ToArray());
            basicBuilt = dump is null;
        }

        AtariCartridge? right = null;
        if (args.String("rightCartridge") is { } rightCartridge)
        {
            if (model == AtariModel.Atari400) { throw new ArgumentException("The 400 has one cartridge slot."); }
            // A raw 8 KB image given for the right slot is a right-slot cartridge; a .car says its own type.
            byte[] bytes = File.ReadAllBytes(Path.GetFullPath(rightCartridge));
            right = bytes.AsSpan().StartsWith("CART"u8)
                ? AtariCartridge.Load(bytes)
                : new AtariCartridge(bytes, AtariCartridgeType.Right8);
        }

        AtariMachine machine = new(
            new AtariRoms(image, firmware ?? []),
            model,
            args.Int("ramKilobytes") is { } kilobytes ? kilobytes * 1024 : null,
            left,
            right,
            standard,
            chip,
            drives,
            kind);

        AtariDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            GraphicsChip = chip,
            SdkRoms = directory is null,
            SdkBasic = basicBuilt
        };

        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("cassette") is { } cassette) { target.InsertTape(cassette); }
        if (executable is not null) { target.InsertDisk(0, executable); }
        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is JsonValue value && value.GetValue<string>() is { } path)
            {
                target.InsertDisk(drive, path);
            }
        }

        // After every step that can refuse the launch, as nothing disposes a target whose launch throws.
        target._input.Start(controllers, args.Bool("controllers") ?? true);
        return target;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the OS sets up its vectors and the screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        ulong end = MachineTicks + (ulong)(seconds * ClockHertz);
        while (MachineTicks < end) { RunWithinMachineTicks(end - MachineTicks, 4096); }
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (Atari410, "insert"):
                InsertTape(path ?? throw new ArgumentException("path is required."));
                break;
            case (Atari410 cassette, "record") when path is not null:
                RecordTape(cassette, path, args.Bool("new") == true, MediaActions.Authorized(args));
                break;
            case (Atari410 cassette, "record"):
                // RECORD over the tape in it at the head, or a blank one put in for it.
                if (cassette.Tape is null) { cassette.Insert(new AtariTape([], "Blank tape"), "Blank tape"); }
                cassette.Record();
                break;
            case (Atari410 cassette, "play"):
                cassette.Play();
                break;
            case (Atari410 cassette, "stop"):
                cassette.Stop();
                break;
            case (Atari410 cassette, "rewind"):
                cassette.Rewind();
                break;
            case (Atari410 cassette, "eject"):
                cassette.Eject();
                break;
            case (Atari410 cassette, "writeProtect"):
                if (cassette.Tape is not { } tape) { throw new ArgumentException($"{cassette.Info.Name} is empty."); }
                tape.IsWriteProtected = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                break;
            case (AtariDiskDrive drive, "insert"):
                InsertDisk(drive.Number - 1, path ?? throw new ArgumentException("path is required."));
                break;
            case (AtariDiskDrive drive, "eject"):
                drive.Eject();
                break;
            case (AtariDiskDrive drive, "writeProtect"):
                if (drive.Disk is not { } disk) { throw new ArgumentException($"{drive.Info.Name} is empty."); }
                disk.IsWriteProtected = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // The OS's and the floating point package's dumps: in the folder, its a800 (or a800pal) folder, or that folder
    // beside it, so a variable naming one set's folder finds the other's as the tests do. A launch takes the folder
    // holding its standard's chips: the PAL chips for PAL, and for NTSC a folder without them, as LoadImageFromDirectory
    // would load them whatever the revision.
    private static byte[] LoadImage(string directory, int os) => LaunchRoms.Load(
        () =>
        {
            // A folder that is not there says so, rather than that a chip is missing from it.
            if (!Directory.Exists(directory))
            {
                throw new DirectoryNotFoundException($"Could not find a part of the path '{directory}'.");
            }

            bool pal = os == AtariSdkModules.OsPal;
            string set = pal ? "a800pal" : "a800";
            string parent = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(directory)) ?? directory;
            FileNotFoundException? missing = null;
            foreach (string candidate in (string[])[directory, Path.Join(directory, set), Path.Join(parent, set)])
            {
                if (!Directory.Exists(candidate)) { continue; }
                string palChip = Path.Join(candidate, "co15199.rom");
                if (File.Exists(palChip) != pal)
                {
                    missing ??= pal ? new FileNotFoundException("The PAL OS is missing.", palChip) : null;
                    continue;
                }

                try
                {
                    byte[] image = AtariRoms.LoadImageFromDirectory(candidate, os == AtariSdkModules.OsRevisionA ? 'A' : 'B');
                    if (AtariSdkModules.OsVersionOf(image.AsSpan(0x0800)) is { } found && found != os) { continue; }
                    return image;
                }
                catch (FileNotFoundException exception)
                {
                    missing ??= exception;
                }
            }

            throw missing ?? new FileNotFoundException($"The {set} set's chips are missing.", $"The {set} set's OS");
        },
        os == AtariSdkModules.OsPal ? "MAME's a800pal set" : "MAME's a800 set");

    // The 810's firmware, MAME's atari810 set: beside the dumps the launch runs, or in an atari810 folder in, beside or
    // the folder the dumps are looked for in; null for none. A chip that cannot be read, or is the wrong size, refuses
    // the launch from a folder it names (romDirectory or the variable), and is passed over for the build from the
    // cache's.
    private static byte[]? DriveFirmware(JsonObject args, string? dumps)
    {
        string? folder = dumps ?? LaunchRoms.Folder(args, RomVariable, RomFolder);
        if (folder is null) { return null; }
        bool named = NamesDumps(args);

        string parent = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(folder)) ?? folder;
        string[] folders = [Path.Join(folder, "atari810"), Path.Join(parent, "atari810"), folder];
        foreach (string candidate in folders)
        {
            foreach (string name in (string[])[Atari810Firmware.RevisionCFile, Atari810Firmware.RevisionBFile])
            {
                string path = Path.Join(candidate, name);
                if (Directory.Exists(path)) { continue; }
                string? problem;
                try
                {
                    // Read rather than ask File.Exists first, which answers false for a chip it may not read.
                    byte[] rom = File.ReadAllBytes(path);
                    if (rom.Length == Atari810.RomSize) { return rom; }
                    problem = $"{name} is {rom.Length} bytes, not {Atari810.RomSize}.";
                }
                catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
                {
                    continue;
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    problem = exception.Message;
                }

                if (named) { throw new ArgumentException($"romDirectory's chips cannot be read: {problem}"); }
            }
        }

        return null;
    }

    // Whether the launch names a folder of dumps, in romDirectory or RETROCORE_ATARI_ROMS, rather than the cache's.
    private static bool NamesDumps(JsonObject args)
    {
        string? variable = Environment.GetEnvironmentVariable(RomVariable);
        return !string.IsNullOrWhiteSpace(args.String("romDirectory")) || !string.IsNullOrWhiteSpace(variable);
    }

    // Atari BASIC's dump for a revision, in the directory or its basic folder, or null for its build. One that is not
    // 8 KB or cannot be read refuses the launch from a folder the launch names, and is passed over in the cache's.
    private static byte[]? BasicDump(JsonObject args, string directory, int revision)
    {
        bool named = NamesDumps(args);
        string name = $"basic-rev{(char)('a' + revision - 1)}.rom";
        foreach (string candidate in (string[])[Path.Join(directory, name), Path.Join(directory, "basic", name)])
        {
            if (Directory.Exists(candidate)) { continue; }
            string problem;
            try
            {
                // Read rather than ask File.Exists first, which answers false for a chip it may not read.
                byte[] rom = File.ReadAllBytes(candidate);
                if (rom.Length == BasicSize) { return rom; }
                problem = $"{name} is {rom.Length} bytes, not {BasicSize}.";
            }
            catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
            {
                continue;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                problem = exception.Message;
            }

            if (named) { throw new ArgumentException($"romDirectory's chips cannot be read: {problem}"); }
            return null;
        }

        return null;
    }

    // retro/media: inserts, records and ejects tapes, and inserts and ejects disks.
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
            throw new ArgumentException("device must be cassette or disk, with action insert or eject, or record for a cassette.");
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

    // A .cas tape, or a binary load file (.xex), which goes on a tape that boots it. The tape is read before the one in
    // the recorder comes out, so a file that cannot be read leaves it in.
    private void InsertTape(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        bool cas = !AtariExecutable.IsExecutable(bytes);
        AtariTape tape = cas ? AtariTape.Load(bytes) : AtariTapeBuilder.BootTape(bytes);
        _machine.Cassette.Eject();
        if (cas) { MediaActions.Register(tape, full, new AtariTapeCodec(), bytes); }
        _machine.Cassette.Insert(tape, full, cas ? "CAS" : "XEX");
        // PLAY down, so the tape moves when the OS runs the motor.
        _machine.Cassette.Play();
    }

    // A blank tape whose image is the path, written at once so that saving the recording replaces it, with RECORD and
    // PLAY down; a blank image's (isNew) only as a new file.
    private static void RecordTape(Atari410 cassette, string path, bool isNew, Overwrite? authorized)
    {
        string full = Path.GetFullPath(path);
        if (Directory.Exists(full) || Path.GetFileName(full).Length == 0)
        {
            throw new ArgumentException($"{full} is a folder; a recording needs a file name.");
        }

        AtariTape tape = new([], Path.GetFileName(full));
        byte[] blank = tape.ToCas();
        TapeMedia.Write(full, blank, isNew, authorized);

        cassette.Eject();
        MediaActions.Register(tape, full, new AtariTapeCodec(), blank);
        cassette.Insert(tape, full);
        cassette.Record();
    }

    // An ATR or XFD image, or a binary load file (.xex) on a disk that boots it.
    private void InsertDisk(int drive, string path)
    {
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive + 1}; the launch's diskDrives gives {_machine.Drives.Count}.");
        }

        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        AtariDiskDrive target = _machine.Drives[drive];
        if (AtariExecutable.IsExecutable(bytes))
        {
            target.Eject();
            target.Insert(AtariExecutable.BootDisk(bytes), full, "XEX");
            return;
        }

        string format = Path.GetExtension(full).TrimStart('.').ToUpperInvariant() == "XFD" ? "XFD" : "ATR";
        AtariDisk disk = AtariDisk.Load(bytes);
        target.Eject();
        MediaActions.Register(disk, full, AtariDiskCodec.For(format), bytes);
        target.Insert(disk, full, format);
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["cassette"] = new JsonObject
        {
            ["path"] = _machine.Cassette.Media?.Label,
            ["recording"] = _machine.Cassette.Mode == TapeMode.Recording,
            ["motor"] = _machine.Cassette.Motor,
            ["atEnd"] = _machine.Cassette.Tape is null || _machine.Cassette.Transport.Position >= _machine.Cassette.Transport.Length
        },
        ["disks"] = _machine.Drives.Select(drive => new JsonObject
        {
            ["drive"] = drive.Number - 1,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
