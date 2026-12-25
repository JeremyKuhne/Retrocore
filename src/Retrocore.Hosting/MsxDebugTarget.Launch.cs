// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media;
using Retrocore.Media.Trs80;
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

    /// <summary>
    ///  Builds an MSX from a launch's arguments: <c>model</c> <c>svi728</c> (the default, and the only one), its ROM,
    ///  <c>video</c> <c>ntsc</c> (the default) or <c>pal</c>, a <c>cartridge</c> image, on the <c>cartridgeBoard</c>
    ///  named or else the one its program tells, with its RAM kept in the file <c>cartridgeRam</c>, <c>disks</c> for the
    ///  two drives of a disk interface, which <c>diskController</c> true fits without them, a <c>cassette</c>,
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
    ///   where the dumps are looked for, or in the <c>fscf351</c> folder there; the SDK has no source for it.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump it calls for is missing.</exception>
    /// <exception cref="InvalidDataException">The SDK's source has errors.</exception>
    internal static MsxDebugTarget Launch(JsonObject args)
    {
        if ((args.String("model") ?? SetName) is not SetName and string model)
        {
            throw new ArgumentException($"model must be {SetName}, not {model}.");
        }

        bool pal = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => false,
            "pal" => true,
            string other => throw new ArgumentException($"video is ntsc or pal, not {other}.")
        };

        (MsxRoms roms, string? directory) = Roms(args);
        string?[] disks = args.ImagePaths("disks", "disk.dsk");
        MsxDiskInterface? diskInterface = DiskInterface(args, disks);
        MsxMachine machine = new(roms, pal ? Tms9918Model.Tms9929A : Tms9918Model.Tms9918A, diskInterface);
        MsxDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            SdkRoms = directory is null
        };

        target.InsertLaunchCartridge(args);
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
            Roms(args);
            DiskInterface(args, args.ImagePaths("disks", "disk.dsk"));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static (MsxRoms Roms, string? Directory) Roms(JsonObject args) => LaunchRoms.Choose(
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
                SaveRecordings();
                MsxCartridge cartridge = CartridgeOf(bytes, hash);
                slot.Insert(cartridge, full, format, MsxCartridgeBoards.NameOf(cartridge.Board), full, hash);
                break;
            case (ICartridgeSlot<MsxCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                SaveRecordings();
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
        () =>
        {
            string alone = Path.Join(directory, BiosName);
            return new MsxRoms(File.ReadAllBytes(File.Exists(alone) ? alone : Path.Join(directory, SetName, BiosName)));
        },
        $"MAME's {SetName} set unzipped, in its folder or alone");
}
