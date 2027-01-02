// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Cpc;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class CpcDebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's cpc-roms assets go.
    private const string RomVariable = "RETROCORE_CPC_ROMS";
    private const string RomFolder = "cpc-roms/extract";

    // MAME's name for the disk interface's ROM, and the set that has it alone.
    private const string DiskRom = "cpcados.rom";
    private const string DiskSet = "cpc_ddi1";

    // The firmware's entry MC START PROGRAM, what its jump block's entries start with, RST 1, and the byte that asks for
    // both ROMs off.
    private const ushort StartProgram = 0xBD16;
    private const byte JumpBlockCall = 0xCF;
    private const byte RomsOff = 0xFF;

    // The most T-states it may take, two seconds'.
    private const int StartProgramCycles = 8_000_000;

    /// <summary>
    ///  Builds a CPC from a launch's arguments: <c>model</c> <c>6128</c> (the default), <c>664</c> or <c>464</c>, its
    ///  ROMs, <c>diskInterface</c> true to fit a <c>464</c> with the DDI-1, which <c>disks</c> do too, <c>disks</c> for
    ///  drives A and B, a <c>cassette</c>, <c>.cdt</c>, <c>.tzx</c> or <c>.wav</c>, with <c>fastCassette</c> false to
    ///  play it at its own speed, a <c>printer</c>, <c>sound</c> <c>speaker</c> (the default) or <c>off</c>, and
    ///  <c>controllers</c> false to leave game controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then they are MAME's dumps in <c>romDirectory</c>, <c>RETROCORE_CPC_ROMS</c> or the cache's
    ///   <c>cpc-roms/extract</c> folder, or in their sets' folders there: <c>cpc464.rom</c>, <c>cpc664.rom</c> or
    ///   <c>cpc6128.rom</c>, and with disk drives <c>cpcados.rom</c>, which is in the sets <c>cpc664</c>, <c>cpc6128</c>
    ///   and <c>cpc_ddi1</c>. Without them, or with <c>roms</c> <c>sdk</c>, the launch builds the ROMs from the sources in
    ///   <c>sdkRoms</c>, else beside the host.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a ROM's dump is missing.</exception>
    /// <exception cref="InvalidDataException">A tape is damaged.</exception>
    internal static CpcDebugTarget Launch(JsonObject args)
    {
        CpcModel model = ModelOf(args);
        string?[] disks = args.ImagePaths("disks", "disk.dsk");
        (CpcRoms roms, LibraryRoms? library) = Roms(args, model, HasDisks(args, model, disks));
        CpcMachine machine = new(model, roms);
        CpcDebugTarget target = new(machine)
        {
            Library = library,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        target.InsertLaunchDisks(disks);
        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        LaunchPrinter.Connect(args, machine.Bus.PrinterPort);
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  Says that a launch's ROMs are missing, or gives <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            CpcModel model = ModelOf(args);
            Roms(args, model, HasDisks(args, model, args.ImagePaths("disks", "disk.dsk")));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the firmware and BASIC start.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * ((IMachineClock)_machine).ReferenceHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Has the firmware leave BASIC for a program in RAM, which then loads: MC START PROGRAM sets the firmware up again
    ///  and enters it with both ROMs off, an empty stack and interrupts on, and restarts the computer if it returns
    ///  (<i>CPC 464/664/6128 Firmware</i>, SOFT 968, 13.3 and entry 178).
    /// </summary>
    internal void LeaveBasic()
    {
        // Before the firmware has made its jump block there is nothing to leave.
        if (_machine.Bus.Read(StartProgram) != JumpBlockCall) { return; }
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            PC = StartProgram,
            HL = UsualLoadAddress,
            BC = RomsOff
        };

        for (int cycles = 0; cycles < StartProgramCycles; cycles++)
        {
            _machine.StepCycle();
            if (_machine.Processor.IsInstructionBoundary && ProgramCounter == UsualLoadAddress) { break; }
        }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (CpcCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (CpcCassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                SpectrumTape blank = new();
                SpectrumTapeCodec codec = CodecFor(path);
                string written = TapeMedia.Record(
                    path,
                    blank,
                    codec,
                    args.Bool("new") == true,
                    MediaActions.Authorized(args));

                cassette.Eject();
                cassette.Record(blank, written, codec.Format);
                break;
            case (CpcCassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            case (FloppyDrive drive, "insert"):
                // The image is read before the disk in the drive comes out, so one that cannot be read leaves it.
                FloppyMedia.Insert(drive, path ?? throw new ArgumentException("path is required."), FloppyFamily.Spectrum);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private void InsertLaunchDisks(string?[] disks)
    {
        IReadOnlyList<FloppyDrive> drives = _machine.Bus.Drives;
        if (disks.Length > 2) { throw new ArgumentException("A CPC has two drives."); }
        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is not { } disk) { continue; }
            if (!File.Exists(disk)) { throw new ArgumentException($"The disk {disk} doesn't exist."); }
            try
            {
                FloppyMedia.Insert(drives[drive], disk, FloppyFamily.Spectrum);
            }
            catch (Exception exception)
                when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                throw new ArgumentException($"The disk {disk} cannot be loaded: {exception.Message}", exception);
            }
        }
    }

    // A recording's image is a CDT one, or a TZX one by its name, which has the same bytes.
    private static SpectrumTapeCodec CodecFor(string? path) =>
        new(string.Equals(Path.GetExtension(path), ".tzx", StringComparison.OrdinalIgnoreCase)
            ? SpectrumTapeCodec.Tzx
            : SpectrumTapeCodec.Cdt);

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        CpcCassetteDrive drive = _machine.Bus.CassetteDrive;
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            drive.Eject();
            drive.Play(recording, full);
            return;
        }

        SpectrumTape tape = SpectrumTape.FromTzx(bytes);
        SpectrumTapeCodec codec = CodecFor(path);
        drive.Play(tape, full, codec.Format);
        MediaActions.Register(tape, full, codec, bytes);
    }

    private static CpcModel ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or "6128" => CpcModel.Cpc6128,
        "664" => CpcModel.Cpc664,
        "464" => CpcModel.Cpc464,
        string other => throw new ArgumentException($"model must be 464, 664 or 6128, not {other}.")
    };

    // Whether the machine has a disk interface: a 464 only if the launch gives it one, or names its drives' disks, even
    // none.
    private static bool HasDisks(JsonObject args, CpcModel model, string?[] disks)
    {
        bool? asked = args.Bool("diskInterface");
        if (model != CpcModel.Cpc464)
        {
            return asked != false ? true : throw new ArgumentException("Only a CPC 464 can be without a disk interface.");
        }

        return asked == false && disks.Any(disk => disk is not null)
            ? throw new ArgumentException("disks need the CPC 464's diskInterface.")
            : asked ?? disks.Length > 0;
    }

    private static string SetName(CpcModel model) => model switch
    {
        CpcModel.Cpc464 => "cpc464",
        CpcModel.Cpc664 => "cpc664",
        _ => "cpc6128"
    };

    private static (CpcRoms Roms, LibraryRoms? Library) Roms(JsonObject args, CpcModel model, bool disks)
    {
        if (LibraryRoms.For(args) is { } library)
        {
            byte[] system = library.Choose(args, SetName(model)).Read("system");
            return (new(system, disks ? library.Choose(args, "cpc-disk-interface").Read("amsdos") : []), library);
        }

        CpcRoms roms = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LoadRoms(directory, SetName(model), disks),
            () => CpcSdkModules.Build(args.FullPath("sdkRoms"), model, disks)).Roms;

        return (roms, null);
    }

    // The dumps in a folder, or in their sets' folders there.
    private static CpcRoms LoadRoms(string directory, string set, bool disks) => LaunchRoms.Load(
        () => new CpcRoms(
            File.ReadAllBytes(Dump(directory, $"{set}.rom", set)),
            disks ? File.ReadAllBytes(Dump(directory, DiskRom, set, DiskSet, "cpc6128", "cpc664")) : []),
        $"MAME's {set} set unzipped, in its folder or alone{(disks ? $", with {DiskRom}" : "")}");

    private static string Dump(string directory, string file, params IEnumerable<string> sets) =>
        sets.Select(set => Path.Join(directory, set, file)).Prepend(Path.Join(directory, file)).FirstOrDefault(File.Exists)
            ?? Path.Join(directory, file);
}
