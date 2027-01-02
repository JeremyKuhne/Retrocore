// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's msx-roms assets go.
    private const string RomVariable = "RETROCORE_MSX_ROMS";
    private const string RomFolder = "msx-roms/extract";

    // The ROM's dump by MAME's name, and the set it is in.
    private const string BiosName = "728bios.rom";
    private const string SetName = "svi728";

    // The CX5M's model, its sets, PAL and NTSC, with their BIOS and BASIC, and the FM unit's set and program: the later
    // one for the board with a YM2151.
    private const string Cx5mModel = "cx5m";
    private const string Cx5mSetName = "yis503f";
    private const string Cx5mBiosName = "yis503f.rom";
    private const string Cx5muSetName = "cx5mu";
    private const string Cx5muBiosName = "ym2301-23907.tmm23256p-2011";
    private const string FmUnitSetName = "msx_cart_sfg05";
    private const string FmUnitRomName = "sfg05a.rom";

    // The FM unit in the ROM library.
    private const string FmUnitHardware = "msx-sfg05";

    // The NMS 8250's set, and its BIOS and BASIC, extension and disk interface's ROMs.
    private const string NmsSetName = "nms8250";
    private const string NmsBiosName = "d23c256eac.ic119";
    private const string NmsSubRomName = "d23128ec.ic118";
    private const string NmsDiskRomName = "v1.08.ic117";

    // The FS-A1WX's set, and its ROMs: the BIOS and BASIC, their extension, the Kanji driver, the FM music's BASIC and
    // tones, the built-in programs, the Kanji font and the disk interface's.
    private const string WxSetName = "fsa1wx";
    private const string WxDiskRomName = "a1wxdisk.rom";
    private static readonly string[] s_wxRomNames =
        ["a1wxbios.rom", "a1wxext.rom", "a1wxkdr.rom", "a1wxmusp.rom", "a1wxfirm.rom", "a1wxkfn.rom"];

    // The FS-A1ST's set, and its ROMs: one with the BIOS, BASIC, disk interface's and all else, and the Kanji font.
    private const string StSetName = "fsa1st";
    private const string StFirmwareName = "a1stfirm.rom";
    private const string StKanjiName = "a1stkfn.rom";

    // The year that the MSX2's clock counts from.
    private const int ClockBaseYear = 1980;

    // The file that the launch keeps the battery's memory in, or null: the clock's, then the Panasonics' programs' RAM.
    private BatteryRamFile? _batteryMemory;

    /// <summary>
    ///  Builds an MSX from a launch's arguments: <c>model</c> <c>svi728</c> (the default), <c>cx5m</c>,
    ///  <c>nms8250</c>, <c>fsa1wx</c> or <c>fsa1st</c>, its ROMs, <c>video</c> <c>ntsc</c> (the SVI-728's default) or
    ///  <c>pal</c> (the CX5M's), a choice those two alone have, the CX5M's <c>fmUnit</c>, which false leaves out, a
    ///  <c>cartridge</c> image, on the <c>cartridgeBoard</c> named or else the one its program tells, with its RAM
    ///  kept in the file <c>cartridgeRam</c>, and the same three with <c>cartridge2</c> for the others' second slot,
    ///  <c>disks</c> for the drives of a disk interface, which <c>diskController</c> true fits without them, in the
    ///  CX5M's second slot, and which the MSX2s have unless that is false, their clock's <c>time</c> and the file
    ///  <c>batteryRam</c> for what their battery keeps, the Panasonics' <c>programSwitch</c>, which true starts their
    ///  built-in programs, a <c>cassette</c>, <c>.cas</c> or <c>.wav</c>, with <c>fastCassette</c> false to play it
    ///  at its own speed, a <c>printer</c>, <c>sound</c> <c>speaker</c> (the default) or <c>off</c>, and
    ///  <c>controllers</c> false to leave game controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>. What follows is that older rule.
    ///   The ROM is MAME's dump, <c>728bios.rom</c>, in <c>romDirectory</c>, <c>RETROCORE_MSX_ROMS</c> or the cache's
    ///   <c>msx-roms/extract</c> folder, or in the <c>svi728</c> folder of it. When no folder is named and the
    ///   cache's has none (and <c>roms</c> is not <c>dumps</c>), or with <c>roms: sdk</c>, it is the SDK's build of
    ///   the same ROM, from <c>Msx.asm</c> in <c>sdkRoms</c>, else beside the host. The disk interface's ROM is
    ///   <c>fs_cf351.rom</c>, where the dumps are looked for, or in the <c>fscf351</c> folder there, or without it the
    ///   SDK's build of it, from <c>DiskRom.asm</c>, which has a build of the NMS 8250's and FS-A1WX's too. The
    ///   NMS 8250's others are <c>d23c256eac.ic119</c> and <c>d23128ec.ic118</c>, there or in the <c>nms8250</c> folder,
    ///   the FS-A1WX's six others have names that start with <c>a1wx</c>, there or in the <c>fsa1wx</c> folder, and the
    ///   FS-A1ST's are <c>a1stfirm.rom</c> and <c>a1stkfn.rom</c>, there or in the <c>fsa1st</c> folder. These too are
    ///   the SDK's builds by the same rule, without the Panasonics' built-in programs, which have no source, so
    ///   <c>programSwitch</c> needs the dumps. The CX5M's BIOS and BASIC are <c>yis503f.rom</c>, or on NTSC
    ///   <c>ym2301-23907.tmm23256p-2011</c>, there or in the <c>yis503f</c> or <c>cx5mu</c> folder, and its FM unit's
    ///   program is <c>sfg05a.rom</c>, there or in the <c>msx_cart_sfg05</c> folder, or each is the SDK's build, as the SVI-728's.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump it calls for is missing.</exception>
    /// <exception cref="InvalidDataException">The SDK's source has errors.</exception>
    internal static MsxDebugTarget Launch(JsonObject args)
    {
        MsxModel model = ModelOf(args);
        bool pal = IsPalLaunch(args, model);

        RequireOwnFiles(args);
        string? batteryMemory = args.FullPath("batteryRam");
        if (batteryMemory is not null && !HasOwnDrives(model))
        {
            throw new ArgumentException("batteryRam keeps what an MSX2's battery does, and an MSX has none.");
        }

        if (args.Bool("fmUnit") is not null && model != MsxModel.Cx5m)
        {
            throw new ArgumentException($"fmUnit is the FM synthesizer of model {Cx5mModel}.");
        }

        if (args.Bool("programSwitch") is not null && model is not (MsxModel.FsA1wx or MsxModel.FsA1st))
        {
            throw new ArgumentException($"programSwitch is the switch on the front of models {WxSetName} and {StSetName}.");
        }

        if (args.String("cassette") is not null && model == MsxModel.FsA1st)
        {
            throw new ArgumentException("The FS-A1ST has no cassette port.");
        }

        LibraryRoms? library = LibraryRoms.For(args);
        (MsxRoms roms, string? directory) = Roms(args, library, model, pal);
        string?[] disks = args.ImagePaths("disks", "disk.dsk");
        IMsxDiskInterface? diskInterface = DiskInterface(args, library, model, disks);
        (MsxFmUnit? unit, string? unitDirectory) = model == MsxModel.Cx5m ? FmUnit(args, library) : (null, null);
        Tms9918Model video = pal ? Tms9918Model.Tms9929A : Tms9918Model.Tms9918A;
        MsxMachine machine = model switch
        {
            MsxModel.Cx5m => MsxMachine.CreateCx5m(roms, unit, video, (MsxDiskInterface?)diskInterface),
            MsxModel.Nms8250 => MsxMachine.CreateNms8250(roms, (MsxDiskInterface?)diskInterface),
            MsxModel.FsA1wx => MsxMachine.CreateFsA1wx(roms, (MsxTc8566DiskInterface?)diskInterface),
            MsxModel.FsA1st => MsxMachine.CreateFsA1st(roms, HasDiskInterface(args, model, disks)),
            _ => new(roms, video, (MsxDiskInterface?)diskInterface)
        };

        MsxDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            Library = library,
            SdkRoms = library is null && directory is null,
            SdkFmUnit = library is null && unit is not null && unitDirectory is null,
            HasPrograms = roms.HasPrograms
        };

        if (machine.Bus.Clock is { } clock)
        {
            clock.SetTime(args.String("time") is { } text ? ParseTime(text) : DateTime.Now, ClockBaseYear);
            if (batteryMemory is not null) { target.KeepBatteryMemory(clock, batteryMemory); }
        }

        bool programs = args.Bool("programSwitch") ?? false;
        if (machine.Bus.PanasonicPorts is { } ports) { ports.ProgramSwitch = programs; }
        if (machine.Bus.SystemIc is { } system) { system.ProgramSwitch = programs; }

        target.InsertLaunchCartridges(args);
        target.InsertLaunchDisks(disks);

        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort);
        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  Says which of a launch's ROMs is missing, or gives <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            MsxModel model = ModelOf(args);
            LibraryRoms? library = LibraryRoms.For(args);
            Roms(args, library, model, IsPalLaunch(args, model));
            if (model == MsxModel.Cx5m) { FmUnit(args, library); }
            DiskInterface(args, library, model, args.ImagePaths("disks", "disk.dsk"));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static MsxModel ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or SetName => MsxModel.Svi728,
        Cx5mModel => MsxModel.Cx5m,
        NmsSetName => MsxModel.Nms8250,
        WxSetName => MsxModel.FsA1wx,
        StSetName => MsxModel.FsA1st,
        string other => throw new ArgumentException(
            $"model must be {SetName}, {Cx5mModel}, {NmsSetName}, {WxSetName} or {StSetName}, not {other}.")
    };

    // Whether the launch's video, or else the model, is PAL.
    private static bool IsPalLaunch(JsonObject args, MsxModel model) => args.String("video") switch
    {
        null => model is MsxModel.Nms8250 or MsxModel.Cx5m,
        "ntsc" when model == MsxModel.Nms8250 =>
            throw new ArgumentException("The NMS 8250 is a PAL machine: leave video out."),
        "pal" when model == MsxModel.FsA1wx =>
            throw new ArgumentException("The FS-A1WX is an NTSC machine: leave video out."),
        "pal" when model == MsxModel.FsA1st =>
            throw new ArgumentException("The FS-A1ST is an NTSC machine: leave video out."),
        "ntsc" => false,
        "pal" => true,
        string other => throw new ArgumentException($"video is ntsc or pal, not {other}.")
    };

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 1986-09-15T09:30:00.");

    // Loads the battery's memory from the file when it exists, and keeps the file to save it to.
    private void KeepBatteryMemory(Rp5c01 clock, string path)
    {
        _batteryMemory = new(path);
        Span<byte> ram = _machine.Bus.Firmware is { } firmware ? firmware.Ram : [];
        byte[] memory = new byte[Rp5c01.MemorySize + ram.Length];
        string what = ram.IsEmpty ? "the clock's memory" : "the clock's memory and the built-in programs' RAM";
        if (!_batteryMemory.Load(memory, "batteryRam file", what)) { return; }
        clock.LoadMemory(memory.AsSpan(0, Rp5c01.MemorySize));
        memory.AsSpan(Rp5c01.MemorySize).CopyTo(ram);
        _batteryMemory.MarkSaved(BatteryMemory(clock));
    }

    // What the battery keeps: the clock's memory, and after it the RAM of the Panasonics' built-in programs.
    private byte[] BatteryMemory(Rp5c01 clock) =>
        _machine.Bus.Firmware is { } firmware ? [.. clock.Memory, .. firmware.Ram] : [.. clock.Memory];

    private static (MsxRoms Roms, string? Directory) Roms(JsonObject args, LibraryRoms? library, MsxModel model, bool pal)
    {
        if (library is not null) { return (FromLibrary(args, library, model, pal), null); }
        Func<string, MsxRoms> load = model switch
        {
            MsxModel.Cx5m => pal ? LoadCx5mRoms : LoadCx5muRoms,
            MsxModel.Nms8250 => LoadNmsRoms,
            MsxModel.FsA1wx => LoadWxRoms,
            MsxModel.FsA1st => LoadStRoms,
            _ => LoadBios
        };

        return LaunchRoms.Choose(args, RomVariable, RomFolder, load, Build);

        // The SDK has the source of all of a computer's ROMs but the Panasonics' built-in programs.
        MsxRoms Build()
        {
            if (args.Bool("programSwitch") == true && model is (MsxModel.FsA1wx or MsxModel.FsA1st))
            {
                string set = model == MsxModel.FsA1wx ? WxSetName : StSetName;
                throw new MissingRomsException(
                    "programSwitch starts Panasonic's built-in programs, and the SDK's build of the ROMs has none: set "
                        + $"romDirectory or {RomVariable} to a folder with MAME's {set} set, with roms auto or dumps, or "
                        + "leave programSwitch out for MSX BASIC.");
            }

            return MsxSdkModules.Build(args.FullPath("sdkRoms"), model, pal);
        }
    }

    private static MsxRoms FromLibrary(JsonObject args, LibraryRoms library, MsxModel model, bool pal)
    {
        RomSelection board = library.Choose(args, model switch
        {
            MsxModel.Cx5m => pal ? Cx5mModel : Cx5muSetName,
            MsxModel.Nms8250 => NmsSetName,
            MsxModel.FsA1wx => WxSetName,
            MsxModel.FsA1st => StSetName,
            _ => SetName
        });

        MsxRoms roms = model switch
        {
            MsxModel.Nms8250 => new(board.Read("bios"), board.Read("extension")),
            MsxModel.FsA1wx => new(
                board.Read("bios"),
                board.Read("extension"),
                board.Read("kanji-driver"),
                board.Read("music"),
                board.Read("firmware"),
                board.Read("characters")),
            MsxModel.FsA1st => MsxRoms.CreateFsA1st(board.Read("firmware"), board.Read("characters")),
            _ => new(board.Read("bios"))
        };

        return args.Bool("programSwitch") == true && !roms.HasPrograms && !LaunchRoms.MayMiss(args)
            ? throw new MissingRomsException(
                "programSwitch starts Panasonic's built-in programs, and this machine's firmware ROM has none: choose your own "
                    + $"dump of it, such as {(model == MsxModel.FsA1wx ? s_wxRomNames[4] : StFirmwareName)}, for the "
                    + "firmware socket, or leave programSwitch out for MSX BASIC.")
            : roms;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS and BASIC set up their work area.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        // The FS-A1ST's clock counts the R800's, two to a T-state.
        IMachineClock clock = _machine;
        ulong end = clock.Ticks + (ulong)(seconds * clock.TicksPerSecond.Hertz);
        while (clock.Ticks < end) { _machine.StepCycle(); }
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (ICartridgeSlot<MsxCartridge> slot, "insert"):
                MediaActions.CartridgeGeneration(slot, args);
                (string full, byte[] bytes, string format, string hash) = MediaActions.CartridgeImage(
                    path ?? throw new ArgumentException("path is required."),
                    args.String("sha256") ?? args.String("sourceHash"));

                // The file is read before the slot changes, so one that can't be is not written over later.
                LaunchCartridgeOf(slot).SaveRam(onlyChanged: false);
                MsxCartridge cartridge = LaunchCartridgeOf(slot).CartridgeOf(bytes, hash);
                slot.Insert(cartridge, full, format, MsxCartridgeBoards.NameOf(cartridge.Board), full, hash);
                break;
            case (ICartridgeSlot<MsxCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                LaunchCartridgeOf(slot).SaveRam(onlyChanged: false);
                slot.Eject();
                break;
            case (MsxCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (MsxCassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                CassetteImage blank = new();
                string written = TapeMedia.Record(
                    path,
                    blank,
                    new CassetteCodec(),
                    args.Bool("new") == true,
                    MediaActions.Authorized(args));

                cassette.Eject();
                cassette.Record(blank, written);
                break;
            case (MsxCassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            case (FloppyDrive drive, "insert"):
                // The image is read before the disk in the drive comes out, so one that cannot be read leaves it.
                FloppyMedia.Insert(drive, path ?? throw new ArgumentException("path is required."), FloppyFamily.Msx);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                bool locked = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                drive.SetWriteProtected(locked);
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a .cas tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        MsxCassetteDrive drive = _machine.Bus.CassetteDrive;
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            drive.Eject();
            drive.Play(recording, full);
            return;
        }

        (CassetteImage tape, full) = TapeMedia.ReadCassette(full);
        drive.Eject();
        drive.Play(tape, full);
    }

    private static MsxRoms LoadBios(string directory) => LaunchRoms.Load(
        () => new MsxRoms(File.ReadAllBytes(Chip(directory, SetName, BiosName))),
        $"MAME's {SetName} set unzipped, in its folder or alone");

    private static MsxRoms LoadCx5mRoms(string directory) => LaunchRoms.Load(
        () => new MsxRoms(File.ReadAllBytes(Chip(directory, Cx5mSetName, Cx5mBiosName))),
        $"MAME's {Cx5mSetName} set unzipped, in its folder or alone");

    private static MsxRoms LoadCx5muRoms(string directory) => LaunchRoms.Load(
        () => new MsxRoms(File.ReadAllBytes(Chip(directory, Cx5muSetName, Cx5muBiosName))),
        $"MAME's {Cx5muSetName} set unzipped, in its folder or alone");

    // The CX5M's FM unit and the folder of its ROM's dump, or null for the SDK's build. There is no unit when the launch
    // leaves it out.
    private static (MsxFmUnit? Unit, string? Directory) FmUnit(JsonObject args, LibraryRoms? library)
    {
        if (args.Bool("fmUnit") == false) { return (null, null); }
        return library is not null
            ? (new(library.Choose(args, FmUnitHardware).Read("rom")), null)
            : LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                LoadFmUnit,
                () => MsxSdkModules.BuildFmUnit(args.FullPath("sdkRoms")));
    }

    private static MsxFmUnit LoadFmUnit(string directory) => LaunchRoms.Load(
        () => new MsxFmUnit(File.ReadAllBytes(Chip(directory, FmUnitSetName, FmUnitRomName))),
        $"MAME's {FmUnitSetName} set for the CX5M's FM unit, unzipped, in its folder or alone (fmUnit false leaves the unit out)");

    private static MsxRoms LoadNmsRoms(string directory) => LaunchRoms.Load(
        () => new MsxRoms(
            File.ReadAllBytes(Chip(directory, NmsSetName, NmsBiosName)),
            File.ReadAllBytes(Chip(directory, NmsSetName, NmsSubRomName))),
        $"MAME's {NmsSetName} set unzipped, in its folder or alone");

    private static MsxRoms LoadWxRoms(string directory) => LaunchRoms.Load(
        () =>
        {
            byte[][] roms = [.. s_wxRomNames.Select(name => File.ReadAllBytes(Chip(directory, WxSetName, name)))];
            return new MsxRoms(
                bios: roms[0],
                subRom: roms[1],
                kanjiDriver: roms[2],
                music: roms[3],
                firmware: roms[4],
                kanjiFont: roms[5]);
        },
        $"MAME's {WxSetName} set unzipped, in its folder or alone");

    private static MsxRoms LoadStRoms(string directory) => LaunchRoms.Load(
        () => MsxRoms.CreateFsA1st(
            File.ReadAllBytes(Chip(directory, StSetName, StFirmwareName)),
            File.ReadAllBytes(Chip(directory, StSetName, StKanjiName))),
        $"MAME's {StSetName} set unzipped, in its folder or alone");

    // A chip's dump in a folder, or in its set's folder there.
    private static string Chip(string directory, string set, string name)
    {
        string alone = Path.Join(directory, name);
        string folder = Path.Join(directory, set);
        return File.Exists(alone) || !Directory.Exists(folder) ? alone : Path.Join(folder, name);
    }
}
