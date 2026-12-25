// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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

    // The ROM's dump by MAME's name, and the set it is in.
    private const string RomName = "spectrum.rom";
    private const string SetName = "spectrum";

    /// <summary>
    ///  Builds a Spectrum from a launch's arguments: <c>model</c> <c>48k</c> (the default) or <c>16k</c>, its ROM, a
    ///  <c>cartridge</c> image in the ZX Interface 2, a <c>cassette</c>, <c>.tap</c>, <c>.tzx</c> or <c>.wav</c>, with
    ///  <c>fastCassette</c> false to play it at its own speed, an <c>executable</c>, a snapshot, <c>.sna</c> or
    ///  <c>.z80</c>, to start from, <c>joystickInterface</c> <c>kempston</c> (the default), <c>sinclair</c>, <c>cursor</c> or <c>none</c>,
    ///  <c>sound</c> <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game controllers
    ///  out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is MAME's dump, <c>spectrum.rom</c>, in <c>romDirectory</c>, <c>RETROCORE_SPECTRUM_ROMS</c> or the
    ///   cache's <c>spectrum-roms/extract</c> folder, or in the <c>spectrum</c> folder of it.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on or as the snapshot has it, and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
    /// <exception cref="InvalidDataException">A tape or snapshot is damaged.</exception>
    internal static SpectrumDebugTarget Launch(JsonObject args)
    {
        SpectrumModel model = ModelOf(args);
        SpectrumJoystickInterface joystickInterface = InterfaceOf(args);
        SpectrumMachine machine = new(model, Roms(args));
        machine.Bus.JoystickInterface = joystickInterface;
        SpectrumDebugTarget target = new(machine) { FastCassette = args.Bool("fastCassette") ?? true };
        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        if (args.FullPath("executable") is { } snapshot)
        {
            machine.Load(SpectrumSnapshot.Read(File.ReadAllBytes(snapshot)));
            target._snapshot = snapshot;
        }

        // A snapshot goes on with the ROM it was saved with, so a cartridge beside it waits for a reset.
        if (args.String("cartridge") is { Length: > 0 } cartridge)
        {
            target.InsertCartridge(cartridge, hash: null);
            if (target._snapshot is null) { machine.Reset(); }
        }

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
            Roms(args);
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
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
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
        string other => throw new ArgumentException($"model must be 48k or 16k, not {other}.")
    };

    private static SpectrumJoystickInterface InterfaceOf(JsonObject args) => args.String("joystickInterface") switch
    {
        null or "kempston" => SpectrumJoystickInterface.Kempston,
        "sinclair" => SpectrumJoystickInterface.Sinclair,
        "cursor" => SpectrumJoystickInterface.Cursor,
        "none" => SpectrumJoystickInterface.None,
        string other => throw new ArgumentException(
            $"joystickInterface must be kempston, sinclair, cursor or none, not {other}.")
    };

    private static SpectrumRoms Roms(JsonObject args) => LaunchRoms.Choose(
        args,
        RomVariable,
        RomFolder,
        LoadRom,
        () => throw new MissingRomsException(
            $"The ZX Spectrum needs its ROM, MAME's {SetName} set, as the SDK has no build of it: set romDirectory or "
                + $"{RomVariable} to a folder with {RomName}, or with a folder {SetName} that has it.")).Roms;

    // The dump in a folder, or in its set's folder there.
    private static SpectrumRoms LoadRom(string directory)
    {
        string alone = Path.Join(directory, RomName);
        string folder = Path.Join(directory, SetName);
        return LaunchRoms.Load(
            () => new SpectrumRoms(File.ReadAllBytes(
                File.Exists(alone) || !Directory.Exists(folder) ? alone : Path.Join(folder, RomName))),
            $"MAME's {SetName} set unzipped, in its folder or alone");
    }
}
