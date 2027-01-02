// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Devices;
using Retrocore.Machines.JupiterAce;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class JupiterAceDebugTarget
{
    // The machine's variable, its folder in the cache, where the plans repository's jupiter-ace-roms assets go, and
    // MAME's set and its two files.
    private const string RomVariable = "RETROCORE_JUPITER_ACE_ROMS";
    private const string RomFolder = "jupiter-ace-roms/extract";
    private const string RomSet = "jupace";
    private const string FirstRom = "rom-a.z1";
    private const string SecondRom = "rom-b.z2";

    // The kilobytes inside, and those of a launch that doesn't say: with a 16K RAM pack, which most programs need.
    private const int InternalRam = 3;
    private const int DefaultRam = InternalRam + 16;

    // The ROM's loop that waits for a line, from the address that its second instruction goes back to, and where it
    // starts to wait.
    private const int LineLoop = 0x059B;
    private const int LineLoopBranch = 0x059D;
    private const ushort WaitForLine = 0x0594;

    // STATIN, whose bit 0 is set while the ROM takes keys.
    private const int InputState = 0x3C28;
    private const byte TakesKeys = 0x01;

    // The most seconds the ROM takes to size the RAM and wait for a line: less than one with 48 KB.
    private const int LongestStart = 3;

    // The launch's snapshot, or null.
    private string? _snapshot;

    /// <summary>
    ///  Builds a machine from a launch's arguments: its ROM, <c>ramKilobytes</c>, 3, what is inside, or 19 (the
    ///  default), 35 or 51 with a RAM pack, <c>sound</c> <c>speaker</c> (the default) or <c>off</c>, a <c>cassette</c>,
    ///  <c>.tap</c>, <c>.tzx</c> or <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, and an
    ///  <c>executable</c>, an <c>.ace</c> snapshot to go on from, which brings the RAM pack that it needs when the
    ///  launch doesn't say.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then it is a dump, in <c>romDirectory</c>, <c>RETROCORE_JUPITER_ACE_ROMS</c> or the cache's
    ///   <c>jupiter-ace-roms/extract</c> folder: MAME's <c>jupace</c> set's <c>rom-a.z1</c> and <c>rom-b.z2</c>, there
    ///   or in its folder. Without it, or with <c>roms: sdk</c>, it is the SDK's build of the same ROM, from
    ///   <c>JupiterAce.asm</c> in <c>sdkRoms</c>, else beside the host.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run, or where the snapshot was made.</returns>
    /// <exception cref="ArgumentException">
    ///  An argument is wrong, or a dump that the launch asks for is missing.
    /// </exception>
    /// <exception cref="InvalidDataException">
    ///  A tape or snapshot is damaged, or the SDK's source has errors.
    /// </exception>
    internal static JupiterAceDebugTarget Launch(JsonObject args)
    {
        string? path = args.FullPath("executable");
        if (path is not null && !Path.GetExtension(path).Equals(".ace", StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException("executable must be an .ace file.");
        }

        JupiterAceSnapshot? snapshot = path is null ? null : JupiterAceSnapshot.Read(File.ReadAllBytes(path));
        int needed = InternalRam + (snapshot?.PackKilobytes ?? 0);
        int ram = args.Int("ramKilobytes") ?? Math.Max(needed, DefaultRam);
        if (ram is not (InternalRam or DefaultRam or 35 or 51))
        {
            throw new ArgumentException($"ramKilobytes must be {InternalRam}, {DefaultRam}, 35 or 51, not {ram}.");
        }

        if (ram < needed)
        {
            throw new ArgumentException($"The snapshot needs {needed} KB: launch it with ramKilobytes {needed}.");
        }

        (JupiterAceRoms roms, LibraryRoms? library) = Roms(args);
        JupiterAceDebugTarget target = new(new(roms, ram - InternalRam))
        {
            Library = library,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        if (snapshot is not null)
        {
            // The ROM runs first, as a snapshot doesn't have all of a pack of more than 16 KB, such as the stack at its
            // end.
            target.WaitForForth(LongestStart * JupiterAceMachine.ClockHertz);
            target._machine.Load(snapshot);
            target._snapshot = path;
        }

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
    ///  Runs the machine in emulated time, before a program loads, so the ROM sizes the RAM and starts FORTH.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * JupiterAceMachine.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Leaves FORTH for a program, with FORTH's stack, on which is a way back to its wait for a line.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The program may end with a <c>RET</c> if it keeps <c>IX</c> and <c>IY</c>. Until then the ROM's interrupt
    ///   doesn't put keys on the screen, as while a word runs. A ROM that hasn't come to wait for a line is left where
    ///   it is, with no way back.
    ///  </para>
    /// </remarks>
    internal void LeaveForth()
    {
        if (!WaitForForth(2 * JupiterAceVideo.FrameCycles)) { return; }
        Z80Registers registers = _machine.Processor.Registers;
        ushort stack = (ushort)(registers.SP - 2);
        Load(stack, [(byte)(WaitForLine & 0xFF), WaitForLine >> 8]);
        Load(InputState, [(byte)(Peek(InputState) & ~TakesKeys)]);
        _machine.Processor.Registers = registers with { SP = stack };
    }

    /// <summary>
    ///  Gets whether the ROM waits for a line, for FORTH or for a word that has <c>QUERY</c>, at an instruction's start.
    /// </summary>
    internal bool WaitsForLine =>
        _machine.Processor.Registers.PC is LineLoop or LineLoopBranch && (Peek(InputState) & TakesKeys) != 0;

    // Runs until FORTH waits for a line, or gives up after some T-states, between instructions either way.
    private bool WaitForForth(int cycles)
    {
        for (int i = 0; i < cycles || !_machine.Processor.IsInstructionBoundary; i++)
        {
            if (_machine.Processor.IsInstructionBoundary && WaitsForLine) { return true; }
            _machine.StepCycle();
        }

        return false;
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (JupiterAceCassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (JupiterAceCassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                SpectrumTape blank = new();
                SpectrumTapeCodec codec = TapeCodec(Path.GetExtension(path));
                string written = TapeMedia.Record(
                    path,
                    blank,
                    codec,
                    args.Bool("new") == true,
                    MediaActions.Authorized(args));

                cassette.Eject();
                cassette.Record(blank, written, codec.Format);
                break;
            case (JupiterAceCassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <summary>
    ///  Gets the codec that writes a tape by its file's extension: TZX's, or else TAP's.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot.</param>
    /// <returns>The codec.</returns>
    internal static SpectrumTapeCodec TapeCodec(string? extension) =>
        new((extension ?? "").TrimStart('.').Equals(SpectrumTapeCodec.Tzx, StringComparison.OrdinalIgnoreCase)
            ? SpectrumTapeCodec.Tzx
            : SpectrumTapeCodec.AceTap);

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        JupiterAceCassetteDrive drive = _machine.Bus.CassetteDrive;
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            drive.Eject();
            drive.Play(recording, full);
            return;
        }

        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.LoadAce(bytes);
        drive.Play(tape, full, codec.Format);
        MediaActions.Register(tape, full, codec, bytes);
    }

    private static (JupiterAceRoms Roms, LibraryRoms? Library) Roms(JsonObject args)
    {
        if (LibraryRoms.For(args) is { } library)
        {
            RomSelection chosen = library.Choose(args, "jupiter-ace");
            return (new([.. chosen.Read("low"), .. chosen.Read("high")]), library);
        }

        JupiterAceRoms roms = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            LoadRoms,
            () => JupiterAceSdkModules.Build(args.FullPath("sdkRoms"))).Roms;

        return (roms, null);
    }

    private static string Needs => $"MAME's {RomSet} set unzipped, in its folder or alone";

    // The dump in its set's folder in a folder, or in the folder itself.
    private static JupiterAceRoms LoadRoms(string directory)
    {
        string set = Path.Join(directory, RomSet);
        string folder = File.Exists(Path.Join(set, FirstRom)) ? set : directory;
        return LaunchRoms.Load(
            () => new JupiterAceRoms(
                [.. File.ReadAllBytes(Path.Join(folder, FirstRom)), .. File.ReadAllBytes(Path.Join(folder, SecondRom))]),
            Needs);
    }
}
