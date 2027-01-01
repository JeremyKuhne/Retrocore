// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AtariDebugTarget
{
    private const int MaximumDrives = 4;
    private const int BasicSize = 0x2000;
    private const string RomVariable = "RETROCORE_ATARI_ROMS";
    private const string RomFolder = "atari8-roms/extract";

    /// <summary>
    ///  Launches an Atari 400, 800, XL or XE from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The OS and floating point ROMs are MAME's dumps or the SDK's build of the same chips, by
    ///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_ATARI_ROMS</c> or the
    ///   cache's <c>atari8-roms/extract</c>, each holding MAME's <c>a800</c> or <c>a800pal</c> chips in the folder or
    ///   its <c>a800</c> or <c>a800pal</c> folder. Atari BASIC follows them: with the dumps, it is
    ///   <c>basic-revc.rom</c> (or <c>-reva</c>, <c>-revb</c>) in the dumps' folder or its <c>basic</c> folder when it
    ///   is there, else the SDK's build. The 810's or 1050's firmware, which is the drive's and not the machine's, is
    ///   MAME's <c>atari810</c> or <c>atari1050</c> set beside the dumps, or in a folder of that name in the folder the
    ///   dumps are looked for in whatever <c>roms</c> says (<see cref="LaunchRoms.Folders"/>), else the SDK's build. A
    ///   BASIC or drive dump that cannot be read or is the wrong size refuses the launch from a folder it names (<c>romDirectory</c> or
    ///   <c>RETROCORE_ATARI_ROMS</c>), and is passed over for the SDK's build in the cache's folder.
    ///  </para>
    ///  <para>
    ///   An XL's or XE's OS is its own set's (<c>a600xl</c>, or <c>a800xl</c>, <c>a65xe</c> or <c>a130xe</c>, whose OS
    ///   is the same, <c>a800xe</c>'s for an XE with <c>os</c> <c>3</c>, or the 1200XL's two chips in <c>a1200xl</c>),
    ///   else the SDK's build of <c>OsXl.asm</c>. All but the 1200XL have Atari BASIC built in, where
    ///   <c>basicCartridge</c> says its revision, by default the one it was sold with, and <c>none</c>, the
    ///   default with an <c>executable</c>, holds OPTION as the power comes on, which is how its OS leaves BASIC off. A
    ///   <c>cartridge</c> covers it, and OPTION is left alone for the cartridge to read.
    ///  </para>
    ///  <para>
    ///   Atari BASIC is in the 400's, 800's and 1200XL's left slot unless <c>basicCartridge</c> is <c>none</c> or
    ///   <c>cartridge</c> names another. A SpartaDOS X cartridge has a slot of its own, which <c>basicCartridge</c>
    ///   puts BASIC in, and <c>pluggedCartridge</c> any other cartridge.
    ///   An <c>executable</c> (an <c>.xex</c>) goes in drive 1 on a disk that boots it, as does a disk image.
    ///  </para>
    ///  <para>
    ///   <c>controllerType</c> is what is in the controller ports: joysticks unless it says paddles, a light pen or a
    ///   KoalaPad. Game controllers drive them unless <c>controllers</c> is false.
    ///  </para>
    ///  <para>
    ///   <c>serialPorts</c> puts the 850's serial ports on the bus, off by default as their handler, which the OS then
    ///   boots when there is no disk drive, takes memory.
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
            "atari1200xl" => AtariModel.Atari1200XL,
            "atari600xl" => AtariModel.Atari600XL,
            "atari800xl" => AtariModel.Atari800XL,
            "atari65xe" => AtariModel.Atari65XE,
            "atari130xe" => AtariModel.Atari130XE,
            _ => throw new ArgumentException(
                "model must be atari800, atari400, atari1200xl, atari600xl, atari800xl, atari65xe or atari130xe.")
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

        bool xl = model.IsXl;
        if (xl && chip == AtariGraphicsChip.Ctia) { throw new ArgumentException("The XL and XE have no CTIA."); }
        bool builtIn = model.HasBuiltInBasic;
        int os = xl
            ? XlOs(model, args.String("os"))
            : standard == AtariVideoStandard.Pal ? AtariSdkModules.OsPal : (args.String("os") ?? "b") switch
            {
                "b" => AtariSdkModules.OsRevisionB,
                "a" => AtariSdkModules.OsRevisionA,
                _ => throw new ArgumentException("os must be a or b on a 400 or 800; a PAL machine has the PAL OS.")
            };

        string? executable = args.String("executable");
        string basicDefault = args.String("cartridge") is not null || (builtIn && executable is not null)
            ? "none"
            : model is AtariModel.Atari600XL or AtariModel.Atari800XL ? "b" : "c";

        int? basic = (args.String("basicCartridge") ?? basicDefault) switch
        {
            "c" => AtariSdkModules.BasicRevisionC,
            "b" => AtariSdkModules.BasicRevisionB,
            "a" => AtariSdkModules.BasicRevisionA,
            "none" => null,
            _ => throw new ArgumentException("basicCartridge must be c, b, a or none.")
        };

        AtariDiskDriveKind kind = (args.String("diskDrive") ?? "atari810") switch
        {
            "atari810" => AtariDiskDriveKind.Atari810,
            "atari1050" => AtariDiskDriveKind.Atari1050,
            "sio" => AtariDiskDriveKind.CommandLevel,
            _ => throw new ArgumentException("diskDrive must be atari810, atari1050 or sio.")
        };

        AtariControllerType controllers = AtariControllerInput.ParseType(args);

        JsonNode?[] disks = args["disks"] is JsonArray given ? [.. given] : [];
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
            Load,
            () => null);

        byte[] image = dumps ?? LaunchRoms.Built(args, RomVariable, RomFolder, Build, Load);
        byte[] Load(string folder) => xl ? LoadXlImage(folder, model, os) : LoadImage(folder, os);
        byte[] Build() => xl ? AtariSdkModules.AssembleXlOs(sdk, os).Sections[0].Bytes.ToArray() : AtariSdkModules.BuildImage(sdk, os);

        // The drive's firmware is its own: found in the folders the dumps are looked for in, whatever roms says.
        byte[]? firmware = null;
        if (drives != 0 && kind != AtariDiskDriveKind.CommandLevel)
        {
            firmware = DriveFirmware(args, directory, kind);
            firmware ??= (kind == AtariDiskDriveKind.Atari1050
                ? AtariSdkModules.Assemble1050(sdk, 'L')
                : AtariSdkModules.Assemble810(sdk, 'C')).Sections[0].Bytes.ToArray();
        }

        // An XL's BASIC is in it even when OPTION leaves it off.
        byte[]? basicRom = null;
        bool basicBuilt = false;
        if ((basic ?? (builtIn ? SoldBasic(model) : null)) is { } revision)
        {
            // BASIC follows the machine's ROMs: the dumps' when they are there, else the SDK's build.
            basicRom = directory is null ? null : BasicDump(args, directory, revision, builtIn);
            basicBuilt = basicRom is null;
            basicRom ??= AtariSdkModules.AssembleBasic(sdk, revision).Sections[0].Bytes.ToArray();
        }

        AtariCartridge? left = LeftCartridge(args, builtIn ? null : basicRom);

        AtariCartridge? right = null;
        if (args.String("rightCartridge") is { } rightCartridge)
        {
            if (model != AtariModel.Atari800)
            {
                throw new ArgumentException("Only the 800 has a right cartridge slot.");
            }

            // A raw 8 KB image given for the right slot is a right-slot cartridge; a .car says its own type.
            byte[] bytes = File.ReadAllBytes(Path.GetFullPath(rightCartridge));
            right = bytes.AsSpan().StartsWith("CART"u8)
                ? AtariCartridge.Load(bytes)
                : new AtariCartridge(bytes, AtariCartridgeType.Right8);
        }

        AtariMachine machine = new(
            new AtariRoms(image, firmware ?? [], builtIn ? basicRom : null),
            model,
            args.Int("ramKilobytes") is { } kilobytes ? kilobytes * 1024 : null,
            left,
            right,
            standard,
            chip,
            drives,
            kind,
            args.Bool("serialPorts") ?? false);

        if (args.Bool("selfTestJumper") is { } jumper)
        {
            if (model != AtariModel.Atari1200XL) { throw new ArgumentException("Only the 1200XL has selfTestJumper."); }
            machine.Bus.SetSelfTestJumper(jumper);
        }

        // The 850 has the printer's carriage return end a line.
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort.Port, feedsAfterReturn: true);
        AtariDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            GraphicsChip = chip,
            SdkRoms = directory is null,
            SdkBasic = basicBuilt,
            BasicOff = builtIn && basic is null && left is null,
            BootsTape = args.Bool("boot") ?? false
        };

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("cassette") is { } cassette) { target.InsertTape(cassette); }
        target.HoldAtPowerOn();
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

    // The left slot: the cartridge given, or BASIC where it is a cartridge. A SpartaDOS X cartridge has a slot of its own
    // on top, for BASIC or for pluggedCartridge.
    private static AtariCartridge? LeftCartridge(JsonObject args, byte[]? basic)
    {
        AtariCartridge? plugged = null;
        if (args.String("pluggedCartridge") is { } path)
        {
            if (args.String("cartridge") is null)
            {
                throw new ArgumentException("pluggedCartridge goes in a SpartaDOS X cartridge, which cartridge names.");
            }

            if (basic is not null)
            {
                throw new ArgumentException("A SpartaDOS X cartridge's slot holds one: give pluggedCartridge or basicCartridge.");
            }

            plugged = AtariCartridge.Load(Path.GetFullPath(path));
        }
        else if (basic is not null)
        {
            plugged = new AtariCartridge(basic);
        }

        if (args.String("cartridge") is not { } cartridge) { return plugged; }

        byte[] image = File.ReadAllBytes(Path.GetFullPath(cartridge));
        AtariCartridge left = AtariCartridge.Load(image);
        if (plugged is null) { return left; }
        if (!left.HasSlot)
        {
            throw new ArgumentException(basic is null
                ? "pluggedCartridge needs a SpartaDOS X cartridge, a .car of its type."
                : "The left slot holds one cartridge: give basicCartridge none with a cartridge.");
        }

        return AtariCartridge.Load(image, plugged);
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the OS sets up its vectors and the screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        ulong end = MachineTicks + (ulong)(seconds * ClockHertz);
        while (MachineTicks < end)
        {
            // With nothing to run, the XL's OS goes on to its self-test, or the 1200XL's to its logo, which takes the
            // screen and the interrupts: a program loads before it does. The 1200XL's jumper J1 starts the self-test
            // another way, which doesn't stop here.
            if (_machine.Model.IsXl && AtSelfTest()) { return; }
            RunWithinMachineTicks(end - MachineTicks, _machine.Model.IsXl ? 1 : 4096);
        }

        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // Whether the CPU is about to run what DOSVEC points at when it is the ROM's, the self-test or the 1200XL's logo.
    private bool AtSelfTest()
    {
        ushort at = (ushort)ProgramCounter;
        return _machine.Processor.IsInstructionBoundary
            && _machine.Bus.Area(at) == AtariMemoryArea.OperatingSystem
            && at == Word(Dosvec);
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
                if (cassette.Tape is null) { cassette.Insert(new AtariTape(), "Blank tape"); }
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

    // The BASIC an XL or XE was sold with.
    private static int SoldBasic(AtariModel model) => model is AtariModel.Atari600XL or AtariModel.Atari800XL
        ? AtariSdkModules.BasicRevisionB
        : AtariSdkModules.BasicRevisionC;

    // The build of the XL's OS that a model has: its own, or the one of its two that the launch asks for.
    private static int XlOs(AtariModel model, string? asked) => (model, asked) switch
    {
        (AtariModel.Atari1200XL, null or "11") => AtariSdkModules.Os1200XL,
        (AtariModel.Atari1200XL, "10") => AtariSdkModules.Os1200XLFirst,
        (AtariModel.Atari1200XL, _) => throw new ArgumentException("os must be 10 or 11 on a 1200XL."),
        (AtariModel.Atari600XL, null) => AtariSdkModules.Os600XL,
        (AtariModel.Atari65XE or AtariModel.Atari130XE, "3") => AtariSdkModules.Os800XE,
        (_, null) or (AtariModel.Atari65XE or AtariModel.Atari130XE, "2") => AtariSdkModules.Os800XL,
        (AtariModel.Atari65XE or AtariModel.Atari130XE, _) => throw new ArgumentException("os must be 2 or 3 on an XE."),
        _ => throw new ArgumentException("os chooses a 400's, 800's, 1200XL's or XE's OS; the 600XL and 800XL have one each.")
    };

    // The sets that hold an XL's or XE's OS, its own first: the 800XL, 65XE and 130XE have the same chip.
    private static string[] XlSets(AtariModel model, int os) => model switch
    {
        _ when os == AtariSdkModules.Os800XE => ["a800xe", "a65xe", "a130xe"],
        AtariModel.Atari1200XL => ["a1200xl"],
        AtariModel.Atari600XL => ["a600xl"],
        AtariModel.Atari65XE => ["a65xe", "a130xe", "a800xl"],
        AtariModel.Atari130XE => ["a130xe", "a65xe", "a800xl"],
        _ => ["a800xl", "a65xe", "a130xe"]
    };

    // The chips an XL's or XE's OS is in, by address.
    private static string[] XlChips(int os) => os switch
    {
        AtariSdkModules.Os1200XLFirst => ["co60616a.rom", "co60617a.rom"],
        AtariSdkModules.Os1200XL => ["co60616b.rom", "co60617b.rom"],
        AtariSdkModules.Os600XL => ["co62024.rom"],
        AtariSdkModules.Os800XE => ["c300717.rom"],
        _ => ["co61598b.rom"]
    };

    // An XL's or XE's OS: in the folder, a set's folder in it, or a set's folder beside it.
    private static byte[] LoadXlImage(string directory, AtariModel model, int os) => LaunchRoms.Load<byte[]>(
        () =>
        {
            if (!Directory.Exists(directory))
            {
                throw new DirectoryNotFoundException($"Could not find a part of the path '{directory}'.");
            }

            string[] chips = XlChips(os);
            int size = AtariRoms.XlSize / chips.Length;
            string parent = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(directory)) ?? directory;
            string[] sets = XlSets(model, os);
            string[] folders =
                [directory, .. sets.Select(set => Path.Join(directory, set)), .. sets.Select(set => Path.Join(parent, set))];

            foreach (string folder in folders)
            {
                if (!chips.All(chip => File.Exists(Path.Join(folder, chip)))) { continue; }
                return
                [
                    .. chips.SelectMany(chip =>
                    {
                        byte[] bytes = File.ReadAllBytes(Path.Join(folder, chip));
                        return bytes.Length == size
                            ? bytes
                            : throw new InvalidDataException($"{chip} is {bytes.Length} bytes, not {size}.");
                    })
                ];
            }

            throw new FileNotFoundException("The XL's OS is missing.", Path.Join(directory, chips.First(chip => !File.Exists(Path.Join(directory, chip)))));
        },
        $"MAME's {XlSets(model, os)[0]} set");

    // The drive's firmware, MAME's atari810 or atari1050 set: beside the dumps the launch runs, or in a folder of the
    // set's name in, beside or the folder the dumps are looked for in; null for none. A chip that cannot be read, or is
    // the wrong size, refuses the launch from a folder it names (romDirectory or the variable), and is passed over for
    // the build from the cache's.
    private static byte[]? DriveFirmware(JsonObject args, string? dumps, AtariDiskDriveKind kind)
    {
        bool is1050 = kind == AtariDiskDriveKind.Atari1050;
        string set = is1050 ? "atari1050" : "atari810";
        int size = is1050 ? Atari1050.RomSize : Atari810.RomSize;
        string[] names = is1050
            ? [.. "LKJH".Select(Atari1050Firmware.File)]
            : [Atari810Firmware.RevisionCFile, Atari810Firmware.RevisionBFile];

        List<(string Candidate, bool Named)> candidates = [];
        foreach (string folder in LaunchRoms.Folders(args, RomVariable, RomFolder, dumps))
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            string parent = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(folder)) ?? folder;
            candidates.AddRange([(Path.Join(folder, set), named), (Path.Join(parent, set), named), (folder, named)]);
        }

        foreach ((string candidate, bool named) in candidates)
        {
            foreach (string name in names)
            {
                string path = Path.Join(candidate, name);
                if (Directory.Exists(path)) { continue; }
                string? problem;
                try
                {
                    // Read rather than ask File.Exists first, which answers false for a chip it may not read.
                    byte[] rom = File.ReadAllBytes(path);
                    if (rom.Length == size) { return rom; }
                    problem = $"{name} is {rom.Length} bytes, not {size}.";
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

    // Atari BASIC's dump for a revision, in the directory or its basic folder, or null for its build. One that is not
    // 8 KB or cannot be read refuses the launch from a folder the launch names, and is passed over in the cache's. The
    // XL and XE's sets hold it as a chip of their own, rev. B or C.
    private static byte[]? BasicDump(JsonObject args, string directory, int revision, bool xl)
    {
        bool named = LaunchRoms.IsNamed(args, RomVariable, directory);
        string file = $"basic-rev{(char)('a' + revision - 1)}.rom";
        List<string> candidates = [Path.Join(directory, file), Path.Join(directory, "basic", file)];
        if (xl && revision != AtariSdkModules.BasicRevisionA)
        {
            bool c = revision == AtariSdkModules.BasicRevisionC;
            string chip = c ? "co24947a.rom" : "co60302a.rom";
            string parent = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(directory)) ?? directory;
            string[] sets = c ? ["a130xe", "a65xe"] : ["a800xl", "a600xl"];
            candidates.Add(Path.Join(directory, chip));
            candidates.AddRange(sets.Select(set => Path.Join(directory, set, chip)));
            candidates.AddRange(sets.Select(set => Path.Join(parent, set, chip)));
        }

        foreach (string candidate in candidates)
        {
            string name = Path.GetFileName(candidate);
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

    // A .cas tape, a WAV recording of one, or a binary load file (.xex), which goes on a tape that boots it. The tape is
    // read before the one in the recorder comes out, so a file that cannot be read leaves it in.
    private void InsertTape(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        AtariTape tape;
        if (AtariExecutable.IsExecutable(bytes))
        {
            tape = AtariTapeBuilder.BootTape(bytes);
            _machine.Cassette.Eject();
            _machine.Cassette.Insert(tape, full, "XEX");
        }
        else
        {
            (tape, AtariTapeCodec codec, bool losesSound) = AtariTapeCodec.Load(bytes);
            _machine.Cassette.Eject();

            // Save has no file for a stereo recording, whose sound it would lose: Save As names one.
            if (!losesSound) { MediaActions.Register(tape, full, codec, bytes); }
            _machine.Cassette.Insert(tape, full, codec.Format);
        }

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

        // A .wav path takes the recording as its sound, which has no place for a description; any other as .cas.
        bool wave = string.Equals(Path.GetExtension(path), ".wav", StringComparison.OrdinalIgnoreCase);
        AtariTape tape = new([], wave ? "" : Path.GetFileName(full));
        AtariTapeCodec codec = new(wave ? "WAV" : "CAS");
        byte[] blank = codec.Encode(tape.Snapshot()).Bytes.ToArray();
        TapeMedia.Write(full, blank, isNew, authorized);

        cassette.Eject();
        MediaActions.Register(tape, full, codec, blank);
        cassette.Insert(tape, full, codec.Format);
        cassette.Record();
    }

    // An ATR, ATX or XFD image, flux captures, or a binary load file (.xex) on a disk that boots it. An ATX and flux have no
    // codec: they aren't written.
    private void InsertDisk(int drive, string path)
    {
        if (drive < 0 || drive >= _machine.Drives.Count)
        {
            throw new ArgumentException($"There is no drive {drive + 1}; the launch's diskDrives gives {_machine.Drives.Count}.");
        }

        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        AtariDiskDrive target = _machine.Drives[drive];
        if (AtariExecutable.IsExecutable(bytes))
        {
            target.Eject();
            target.Insert(AtariExecutable.BootDisk(bytes), full, "XEX");
            return;
        }

        bool xfd = Path.GetExtension(full).TrimStart('.').ToUpperInvariant() == "XFD";
        string? flux = FluxImage.Find(bytes) is { } found && found != HfeFormat.Name ? found : null;
        string format = flux ?? (AtariDisk.IsAtx(bytes) ? "ATX" : xfd ? "XFD" : "ATR");
        AtariDisk disk = flux is null
            ? AtariDisk.Load(bytes)
            : AtariFlux.Load(bytes, flux);

        target.Eject();
        MediaActions.Register(disk, full, AtariDiskCodec.For(format), own);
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
