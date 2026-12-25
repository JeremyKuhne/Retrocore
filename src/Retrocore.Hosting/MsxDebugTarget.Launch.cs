// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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

    // The NMS 8250's set, and its BIOS and BASIC, extension and disk interface's ROMs.
    private const string NmsSetName = "nms8250";
    private const string NmsBiosName = "d23c256eac.ic119";
    private const string NmsSubRomName = "d23128ec.ic118";
    private const string NmsDiskRomName = "v1.08.ic117";

    // The year that the MSX2's clock counts from.
    private const int ClockBaseYear = 1980;

    // The file that the launch keeps the clock's memory in, or null.
    private BatteryRamFile? _clockMemory;

    /// <summary>
    ///  Builds an MSX from a launch's arguments: <c>model</c> <c>svi728</c> (the default) or <c>nms8250</c>, its ROMs,
    ///  <c>video</c> <c>ntsc</c> (the default) or <c>pal</c>, which is all the NMS 8250 can be, a <c>cartridge</c> image,
    ///  on the <c>cartridgeBoard</c> named or else the one its program tells, with its RAM kept in the file
    ///  <c>cartridgeRam</c>, and the same three with <c>cartridge2</c> for the NMS 8250's second slot, <c>disks</c> for the
    ///  two drives of a disk interface, which <c>diskController</c> true fits without them, and which the NMS 8250 has
    ///  unless that is false, its clock's <c>time</c> and the file <c>batteryRam</c> for its memory, a <c>cassette</c>,
    ///  <c>.cas</c> or <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, a <c>printer</c>,
    ///  <c>sound</c> <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game controllers
    ///  out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is MAME's dump, <c>728bios.rom</c>, in <c>romDirectory</c>, <c>RETROCORE_MSX_ROMS</c> or the cache's
    ///   <c>msx-roms/extract</c> folder, or in the <c>svi728</c> folder of it. When no folder is named and the cache's
    ///   has none (and <c>roms</c> is not <c>dumps</c>), or with <c>roms: sdk</c>, it is the SDK's build of the same ROM,
    ///   from <c>Msx.asm</c> in <c>sdkRoms</c>, else beside the host. The disk interface's ROM is <c>fs_cf351.rom</c>,
    ///   where the dumps are looked for, or in the <c>fscf351</c> folder there; the SDK has no source for it. Nor has it
    ///   for the NMS 8250's, <c>d23c256eac.ic119</c>, <c>d23128ec.ic118</c> and <c>v1.08.ic117</c>, there or in the
    ///   <c>nms8250</c> folder.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump it calls for is missing.</exception>
    /// <exception cref="InvalidDataException">The SDK's source has errors.</exception>
    internal static MsxDebugTarget Launch(JsonObject args)
    {
        MsxModel model = ModelOf(args);
        bool nms = model == MsxModel.Nms8250;
        bool pal = args.String("video") switch
        {
            null => nms,
            "ntsc" when nms => throw new ArgumentException("The NMS 8250 is a PAL machine: leave video out."),
            "ntsc" => false,
            "pal" => true,
            string other => throw new ArgumentException($"video is ntsc or pal, not {other}.")
        };

        RequireOwnFiles(args);
        string? clockMemory = args.FullPath("batteryRam");
        if (clockMemory is not null && !nms)
        {
            throw new ArgumentException("batteryRam keeps the memory of the NMS 8250's clock, which the SVI-728 doesn't have.");
        }

        (MsxRoms roms, string? directory) = Roms(args, model);
        string?[] disks = args.ImagePaths("disks", "disk.dsk");
        MsxDiskInterface? diskInterface = DiskInterface(args, model, disks);
        MsxMachine machine = nms
            ? MsxMachine.CreateNms8250(roms, diskInterface)
            : new(roms, pal ? Tms9918Model.Tms9929A : Tms9918Model.Tms9918A, diskInterface);

        MsxDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            SdkRoms = directory is null
        };

        if (machine.Bus.Clock is { } clock)
        {
            clock.SetTime(args.String("time") is { } text ? ParseTime(text) : DateTime.Now, ClockBaseYear);
            if (clockMemory is not null) { target.KeepClockMemory(clock, clockMemory); }
        }

        target.InsertLaunchCartridges(args);
        target.InsertLaunchDisks(disks);

        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort);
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
            Roms(args, model);
            DiskInterface(args, model, args.ImagePaths("disks", "disk.dsk"));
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
        NmsSetName => MsxModel.Nms8250,
        string other => throw new ArgumentException($"model must be {SetName} or {NmsSetName}, not {other}.")
    };

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 1986-09-15T09:30:00.");

    // Loads the clock's memory from the file when it exists, and keeps the file to save it to.
    private void KeepClockMemory(Rp5c01 clock, string path)
    {
        _clockMemory = new(path);
        byte[] memory = new byte[Rp5c01.MemorySize];
        if (!_clockMemory.Load(memory, "batteryRam file", "the clock's memory")) { return; }
        clock.LoadMemory(memory);
        _clockMemory.MarkSaved(clock.Memory);
    }

    private static (MsxRoms Roms, string? Directory) Roms(JsonObject args, MsxModel model) => model == MsxModel.Nms8250
        ? LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            LoadNmsRoms,
            () => throw new MissingRomsException(
                $"The NMS 8250 needs its ROMs, MAME's {NmsSetName} set, as the SDK has no build of them: set romDirectory "
                    + $"or {RomVariable} to a folder with {NmsBiosName}, {NmsSubRomName} and {NmsDiskRomName}, or with a "
                    + $"folder {NmsSetName} that has them."))
        : LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            LoadBios,
            () => MsxSdkModules.Build(args.FullPath("sdkRoms")));

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS and BASIC set up their work area.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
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

    private static MsxRoms LoadNmsRoms(string directory) => LaunchRoms.Load(
        () => new MsxRoms(
            File.ReadAllBytes(Chip(directory, NmsSetName, NmsBiosName)),
            File.ReadAllBytes(Chip(directory, NmsSetName, NmsSubRomName))),
        $"MAME's {NmsSetName} set unzipped, in its folder or alone");

    // A chip's dump in a folder, or in its set's folder there.
    private static string Chip(string directory, string set, string name)
    {
        string alone = Path.Join(directory, name);
        string folder = Path.Join(directory, set);
        return File.Exists(alone) || !Directory.Exists(folder) ? alone : Path.Join(folder, name);
    }
}
