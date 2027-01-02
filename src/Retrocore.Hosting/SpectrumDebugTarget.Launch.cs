// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class SpectrumDebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's spectrum-roms assets go.
    private const string RomVariable = "RETROCORE_SPECTRUM_ROMS";
    private const string RomFolder = "spectrum-roms/extract";

    // A 128's bank register's port, and what it has as a program runs in BASIC: page 0 and the second ROM; and a +2A's
    // and +3's second register's, with which that is the fourth ROM.
    private const ushort BankPort = 0x7FFD;
    private const byte BasicBank = 0x10;
    private const ushort SecondBankPort = 0x1FFD;
    private const byte BasicSecondBank = 0x04;

    // Where a 128's editor keeps the bank register, and BASIC's stack pointer while it uses its own, and where a +2A's
    // and +3's keep the second register and that pointer.
    private const ushort SavedBank = 0x5B5C;
    private const ushort SavedStack = 0x5B81;
    private const ushort SavedSecondBank = 0x5B67;
    private const ushort SavedPlus3Stack = 0x5B6A;

    // Where BASIC's variables start, after the editor's work area, which ends in its stack.
    private const ushort SystemVariables = 0x5C00;

    /// <summary>
    ///  Builds a Spectrum from a launch's arguments: <c>model</c> <c>48k</c> (the default), <c>16k</c>, <c>128k</c>,
    ///  <c>plus2</c>, <c>plus2a</c> or <c>plus3</c>, its ROM, a <c>cartridge</c> image in the ZX Interface 2, which a
    ///  <c>plus2a</c> and <c>plus3</c> don't take, <c>disks</c> for a <c>plus3</c>'s two drives, a <c>cassette</c>,
    ///  <c>.tap</c>, <c>.tzx</c> or <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, an
    ///  <c>executable</c>, a snapshot, <c>.sna</c> or <c>.z80</c>, to start from, a <c>printer</c> on a <c>plus2a</c>'s
    ///  or <c>plus3</c>'s port, or on the others <c>zxprinter</c> or one on the serial port of the ZX Interface 1,
    ///  <c>interface1</c>, with <c>interface1Rom</c> 1 or 2 for its ROM's version, up to eight <c>microdrives</c>, <c>.mdr</c>
    ///  images, and <c>serialBaud</c>, by default 9600, for its serial port,
    ///  <c>joystickInterface</c> <c>kempston</c> (the default, but <c>sinclair</c> on the Amstrad
    ///  models, which have its ports built in), <c>sinclair</c>, <c>cursor</c> or <c>none</c>, <c>sound</c>
    ///  <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then a 48K's is MAME's dump,
    ///   <c>spectrum.rom</c>, in <c>romDirectory</c>, <c>RETROCORE_SPECTRUM_ROMS</c> or the
    ///   cache's <c>spectrum-roms/extract</c> folder, or in the <c>spectrum</c> folder of it. A 128's are
    ///   <c>zx128_0.rom</c> and <c>zx128_1.rom</c>, or in the folder <c>spec128</c>, and a +2's <c>zxp2_0.rom</c> and
    ///   <c>zxp2_1.rom</c>, or in <c>specpls2</c>. A +2A's and a +3's are <c>40092.ic7</c> and <c>40093.ic8</c>, or in
    ///   <c>specpl2a</c> or <c>specpls3</c>. When no folder is named and the cache's has none (and <c>roms</c> is not
    ///   <c>dumps</c>), or with <c>roms: sdk</c>, they are the SDK's builds of the same ROMs, from the sources in
    ///   <c>sdkRoms</c>, <c>Spectrum.asm</c> and for the later models those of their other ROMs, else beside the host.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on or as the snapshot has it, and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
    /// <exception cref="InvalidDataException">A tape or snapshot is damaged.</exception>
    internal static SpectrumDebugTarget Launch(JsonObject args)
    {
        SpectrumModel model = ModelOf(args);
        SpectrumJoystickInterface joystickInterface = InterfaceOf(args, model);
        (SpectrumRoms roms, LibraryRoms? library) = Roms(args);
        SpectrumMachine machine = new(model, roms);
        machine.Bus.JoystickInterface = joystickInterface;
        string? cartridge = args.String("cartridge") is { Length: > 0 } image ? image : null;
        if (cartridge is not null && !machine.Bus.TakesCartridges)
        {
            throw new ArgumentException("The ZX Interface 2's cartridges don't work on a Spectrum +2A or +3.");
        }

        SpectrumDebugTarget target = new(machine)
        {
            Library = library,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        if (args.FullPath("executable") is { } snapshot)
        {
            SpectrumSnapshot state = SpectrumSnapshot.Read(File.ReadAllBytes(snapshot));
            if (state.SecondBankRegister is not null && machine.Bus.TakesCartridges)
            {
                throw new ArgumentException("The snapshot is of a Spectrum +2A or +3: launch it with model plus2a or plus3.");
            }

            if (state.BankRegister is not null && !machine.Bus.Is128)
            {
                throw new ArgumentException("The snapshot is of a Spectrum 128: launch it with model 128k or a later one.");
            }

            machine.Load(state);
            target._snapshot = snapshot;
        }

        // A snapshot goes on with the ROM it was saved with, so a cartridge beside it waits for a reset.
        if (cartridge is not null)
        {
            target.InsertCartridge(cartridge, hash: null);
            if (target._snapshot is null) { machine.Reset(); }
        }

        target.InsertLaunchDisks(args.ImagePaths("disks", "disk.dsk"));
        if (machine.Bus.PrinterPort is { } port)
        {
            LaunchPrinter.Connect(args, port);
        }
        else
        {
            int clock = machine.Bus.Ula.Timing.ClockHertz;
            if (LaunchPrinter.ConnectExpansionPort(args, clock, orParallel: true) is { } zxPrinter)
            {
                machine.AddPrinter(zxPrinter);
            }
        }

        target.ConnectInterface1(args);

        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  Says that a launch's ROM is missing, or gives <see langword="null"/> when it is there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            (_, LibraryRoms? library) = Roms(args);
            if (WantsInterface1(args)) { Interface1Rom(args, library); }
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the ROM tests the RAM and sets up BASIC.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * _machine.Bus.Ula.Timing.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Leaves a 128's menu for a program, which finds what BASIC's <c>USR</c> gives it: 48K BASIC's ROM, page 0 at
    ///  <c>$C000</c> and BASIC's stack. The menu's editor has its own ROM, page and small stack in their place.
    /// </summary>
    internal void LeaveMenu()
    {
        SpectrumBus bus = _machine.Bus;
        bool isPlus3 = !bus.TakesCartridges;
        ushort savedStack = isPlus3 ? SavedPlus3Stack : SavedStack;

        // While the RAM is as power-on leaves it there is no menu to leave.
        if (!bus.Is128 || bus.AreaAt(0) == SpectrumMemoryArea.Cartridge || bus.Read((ushort)(savedStack + 1)) == 0)
        {
            return;
        }

        // The menu's interrupts and calls go through the other ROM, with BASIC's stack or with interrupts off, so it
        // runs until it is on its own again, or for two frames if it isn't there yet.
        for (int cycles = 0; !InMenu(); cycles++)
        {
            if (cycles >= 2 * bus.Ula.CyclesPerFrame && _machine.Processor.IsInstructionBoundary) { return; }
            _machine.StepCycle();
        }

        int stack = bus.Read(savedStack) | (bus.Read((ushort)(savedStack + 1)) << 8);
        bus.Out(BankPort, BasicBank);
        bus.Write(SavedBank, BasicBank);
        if (isPlus3)
        {
            bus.Out(SecondBankPort, BasicSecondBank);
            bus.Write(SavedSecondBank, BasicSecondBank);
        }

        _machine.Processor.Registers = _machine.Processor.Registers with { SP = (ushort)stack };

        bool InMenu() => _machine.Processor.IsInstructionBoundary
            && _machine.Processor.Registers.Iff1
            && bus.AreaAt(0) == SpectrumMemoryArea.Rom
            && _machine.Processor.Registers.SP < SystemVariables
            && _machine.Processor.Registers.SP > savedStack
            && bus.Read((ushort)(savedStack + 1)) >= SystemVariables >> 8;
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (ICartridgeSlot<SpectrumCartridge> slot, "insert"):
                MediaActions.CartridgeGeneration(slot, args);
                InsertCartridge(
                    path ?? throw new ArgumentException("path is required."),
                    args.String("sha256") ?? args.String("sourceHash"));

                break;
            case (ICartridgeSlot<SpectrumCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                slot.Eject();
                break;
            case (SpectrumCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (SpectrumCassetteDrive cassette, "record"):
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
            case (SpectrumCassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            case (FloppyDrive drive, "insert"):
                // The image is read before the disk in the drive comes out, so one that cannot be read leaves it.
                FloppyMedia.Insert(drive, path ?? throw new ArgumentException("path is required."), FloppyFamily.Spectrum);
                break;
            case (MicrodriveUnit drive, "insert"):
                InsertMicrodrive(drive, path ?? throw new ArgumentException("path is required."));
                break;
            case (MicrodriveUnit drive, "eject"):
                drive.Eject();
                break;
            case (MicrodriveUnit drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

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
        if (drives.Count == 0 && disks.Any(disk => disk is not null))
        {
            throw new ArgumentException("disks go in a Spectrum +3's drives: set model to plus3.");
        }

        if (drives.Count > 0 && disks.Length > drives.Count)
        {
            throw new ArgumentException($"The Spectrum +3 has {drives.Count} drives.");
        }

        for (int drive = 0; drive < drives.Count && drive < disks.Length; drive++)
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

    // A recording's image is a TAP one by its name, or else TZX.
    private static SpectrumTapeCodec CodecFor(string? path) =>
        new(string.Equals(Path.GetExtension(path), ".tap", StringComparison.OrdinalIgnoreCase)
            ? SpectrumTapeCodec.Tap
            : SpectrumTapeCodec.Tzx);

    private void InsertCartridge(string path, string? hash)
    {
        (string full, byte[] bytes, string format, string sourceHash) = MediaActions.CartridgeImage(path, hash);
        _machine.Bus.CartridgeSlot.Insert(new(bytes), full, format, board: null, full, sourceHash);
    }

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        SpectrumCassetteDrive drive = _machine.Bus.CassetteDrive;
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            drive.Eject();
            drive.Play(recording, full);
            return;
        }

        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.Load(bytes);
        drive.Play(tape, full, codec.Format);
        MediaActions.Register(tape, full, codec, bytes);
    }

    private static SpectrumModel ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or "48k" => SpectrumModel.Spectrum48K,
        "16k" => SpectrumModel.Spectrum16K,
        "128k" => SpectrumModel.Spectrum128,
        "plus2" => SpectrumModel.Plus2,
        "plus2a" => SpectrumModel.Plus2A,
        "plus3" => SpectrumModel.Plus3,
        string other => throw new ArgumentException($"model must be 48k, 16k, 128k, plus2, plus2a or plus3, not {other}.")
    };

    private static SpectrumJoystickInterface InterfaceOf(JsonObject args, SpectrumModel model) => args.String("joystickInterface") switch
    {
        null when model >= SpectrumModel.Plus2 => SpectrumJoystickInterface.Sinclair,
        null or "kempston" => SpectrumJoystickInterface.Kempston,
        "sinclair" => SpectrumJoystickInterface.Sinclair,
        "cursor" => SpectrumJoystickInterface.Cursor,
        "none" => SpectrumJoystickInterface.None,
        string other => throw new ArgumentException(
            $"joystickInterface must be kempston, sinclair, cursor or none, not {other}.")
    };

    // A model's ROMs' dumps by MAME's names, and the set they are in.
    private static (string Set, string[] Files) RomFiles(SpectrumModel model) => model switch
    {
        SpectrumModel.Spectrum128 => ("spec128", ["zx128_0.rom", "zx128_1.rom"]),
        SpectrumModel.Plus2 => ("specpls2", ["zxp2_0.rom", "zxp2_1.rom"]),
        SpectrumModel.Plus2A => ("specpl2a", ["40092.ic7", "40093.ic8"]),
        SpectrumModel.Plus3 => ("specpls3", ["40092.ic7", "40093.ic8"]),
        _ => ("spectrum", ["spectrum.rom"])
    };

    private static (SpectrumRoms Roms, LibraryRoms? Library) Roms(JsonObject args)
    {
        SpectrumModel model = ModelOf(args);
        if (LibraryRoms.For(args) is { } library) { return (FromLibrary(args, library, model), library); }
        SpectrumRoms roms = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LoadRoms(directory, model),
            () => SpectrumSdkModules.Build(args.FullPath("sdkRoms"), model)).Roms;

        return (roms, null);
    }

    private static SpectrumRoms FromLibrary(JsonObject args, LibraryRoms library, SpectrumModel model)
    {
        RomSelection chosen = library.Choose(args, model switch
        {
            SpectrumModel.Spectrum128 => "spectrum-128",
            SpectrumModel.Plus2 => "spectrum-plus2",
            SpectrumModel.Plus2A => "spectrum-plus2a",
            SpectrumModel.Plus3 => "spectrum-plus3",
            _ => "spectrum"
        });

        return model switch
        {
            SpectrumModel.Plus2A or SpectrumModel.Plus3 => new(Half("rom-01", 0), Half("rom-01", 1), Half("rom-23", 0), Half("rom-23", 1)),
            SpectrumModel.Spectrum128 or SpectrumModel.Plus2 => new(chosen.Read("rom-0"), chosen.Read("rom-1")),
            _ => new(chosen.Read("rom"))
        };

        // Each of the two chips has two ROMs.
        ReadOnlySpan<byte> Half(string socket, int half) => chosen.Read(socket).AsSpan(half * SpectrumRoms.RomSize, SpectrumRoms.RomSize);
    }

    // The dumps in a folder, or in their set's folder there.
    private static SpectrumRoms LoadRoms(string directory, SpectrumModel model)
    {
        (string set, string[] files) = RomFiles(model);
        string folder = Path.Join(directory, set);
        string from = File.Exists(Path.Join(directory, files[0])) || !Directory.Exists(folder) ? directory : folder;
        return LaunchRoms.Load(
            () =>
            {
                byte[][] roms = [.. files.Select(file => File.ReadAllBytes(Path.Join(from, file)))];
                return model switch
                {
                    // Each of the two chips has two ROMs.
                    SpectrumModel.Plus2A or SpectrumModel.Plus3 => new SpectrumRoms(
                        roms[0].AsSpan(..SpectrumRoms.RomSize),
                        roms[0].AsSpan(SpectrumRoms.RomSize..),
                        roms[1].AsSpan(..SpectrumRoms.RomSize),
                        roms[1].AsSpan(SpectrumRoms.RomSize..)),
                    SpectrumModel.Spectrum128 or SpectrumModel.Plus2 => new SpectrumRoms(roms[0], roms[1]),
                    _ => new SpectrumRoms(roms[0])
                };
            },
            $"MAME's {set} set unzipped, in its folder or alone");
    }
}
