// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Zx81;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Zx81DebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's zx81-roms assets go.
    private const string RomVariable = "RETROCORE_ZX81_ROMS";
    private const string RomFolder = "zx81-roms/extract";

    // The RAM of a launch that doesn't say: with the 16K RAM pack, which most programs need.
    private const int DefaultRam = 16;

    // Where the ROMs start an empty line to edit: every 8K version's, and the ZX80's.
    private const ushort Zx81EmptyLine = 0x0413;
    private const ushort Zx80EmptyLine = 0x0283;

    // Where every 8K version starts each picture that it makes with nothing else to do, in FAST: a ZX80 with that ROM
    // always, as its board has no NMIs.
    private const int Zx81Picture = 0x0229;

    // The ZX80's ROM's wait between the end of a picture and reading the keys, in its call at $0320.
    private const int Zx80AfterPicture = 0x0141;

    // Where a ZX81 program's file starts in memory; where every version's LOAD ends, by going back to SLOW if CDFLAG
    // asks for it; and where a command returns to.
    private const int Zx81Program = 0x4009;
    private const ushort Zx81EndLoad = 0x0207;
    private const ushort Zx81AfterCommand = 0x0676;

    // FLAGS, and what the ZX81's ROM puts there to run a line and not only check it.
    private const ushort Flags = Zx81BasicDialect.Flags;
    private const byte RunsLine = 0x80;

    // A port that stops the ULA's NMIs when written.
    private const ushort StopInterrupts = 0xFFFD;

    // The most seconds the ROM takes to test the RAM and show its first picture.
    private const int LongestStart = 6;

    // The launch's program, or null.
    private string? _program;

    /// <summary>
    ///  Builds a machine from a launch's arguments: <c>model</c> <c>zx81</c> (the default), <c>zx80</c>, <c>ts1000</c>
    ///  or <c>ts1500</c>, its ROM, <c>ramKilobytes</c>, 16 (the default), with a RAM pack on any but a
    ///  <c>ts1500</c>, or what is inside, 1, or 2 in a <c>ts1000</c>, a <c>cassette</c>, <c>.tzx</c>, <c>.p</c>,
    ///  <c>.p81</c>, <c>.o</c> or <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, a
    ///  <c>printer</c>, <c>zxprinter</c>, and an <c>executable</c>, a program's file, to start.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is the library's (<see cref="LibraryRoms"/>), unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. Then it is a dump, in <c>romDirectory</c>, <c>RETROCORE_ZX81_ROMS</c> or the cache's <c>zx81-roms/extract</c>
    ///   folder, there or in the folder of MAME's set: <c>zx80.rom</c>; <c>zx81b.rom</c>, <c>zx81a.rom</c> or
    ///   <c>zx81.rom</c>, the newest that is there; a TS1000's <c>zx81a.rom</c>; or a TS1500's <c>d2364c_649.u2</c>.
    ///   Without it, or with <c>roms: sdk</c>, it is the SDK's build of the same ROM, from <c>Zx81.asm</c> or the ZX80's
    ///   <c>Zx80/Zx80.asm</c> in <c>sdkRoms</c>, else beside the host.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run, or with the program as <c>LOAD</c> leaves it.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
    /// <exception cref="InvalidDataException">A tape or program is damaged.</exception>
    internal static Zx81DebugTarget Launch(JsonObject args)
    {
        Zx81Model model = ModelOf(args);
        int inside = Zx81Machine.InternalRam(model);
        int ram = args.Int("ramKilobytes") ?? DefaultRam;
        if (ram != inside && ram != DefaultRam)
        {
            string sizes = inside == DefaultRam ? $"{DefaultRam}" : $"{inside} or {DefaultRam}";
            throw new ArgumentException($"ramKilobytes must be {sizes}, not {ram}.");
        }

        (Zx81Roms roms, LibraryRoms? library) = Roms(args);
        Zx81DebugTarget target = new(new(model, roms, ram))
        {
            Library = library,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        if (args.String("cassette") is { } tape) { target.Insert(tape); }
        if (LaunchPrinter.ConnectExpansionPort(args, Zx81Machine.ClockHertz) is { } printer)
        {
            target._machine.AddPrinter(printer);
        }

        if (args.FullPath("executable") is { } program) { target.StartProgram(program); }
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
        _machine.Run((ulong)(seconds * Zx81Machine.ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Leaves BASIC for a program: with BASIC's stack, on which is a way back to an empty line, and interrupts off.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The program may end with a <c>RET</c> if it keeps <c>IY</c>, as one that <c>USR</c> calls may. A ROM that
    ///   hasn't come to wait for a key is left where it is, with no way back.
    ///  </para>
    /// </remarks>
    internal void LeaveBasic()
    {
        bool isIdle = WaitForBasic(2 * _machine.Bus.Display.CyclesPerFrame);
        _machine.Processor.Registers = _machine.Processor.Registers with { Iff1 = false, Iff2 = false };
        if (isIdle) { Push(HasZx80Rom ? Zx80EmptyLine : Zx81EmptyLine); }
    }

    // Runs until BASIC waits for a key, or gives up after some T-states, between instructions either way. To leave BASIC
    // takes what it has on its stack then off it.
    private bool WaitForBasic(int cycles, bool leave = true)
    {
        // The ZX81's ROM goes around its loop for a key with the NMIs making the picture. In FAST it calls for pictures
        // before that loop, so the loop's address is on the stack. The ZX80's has finished a picture where it waits
        // before it reads the keys, and has the return address of its call for one there.
        for (int i = 0; i < cycles; i++)
        {
            Z80Registers registers = _machine.Processor.Registers;
            if (_machine.Processor.IsInstructionBoundary)
            {
                if (!HasZx80Rom && registers.PC == _machine.KeyLoop) { return true; }
                if (registers.PC == (HasZx80Rom ? Zx80AfterPicture : Zx81Picture) && (HasZx80Rom || Returns(registers.SP)))
                {
                    if (leave) { _machine.Processor.Registers = registers with { SP = (ushort)(registers.SP + 2) }; }
                    return true;
                }
            }

            _machine.StepCycle();
        }

        FinishInstruction();
        return false;

        bool Returns(ushort stack) =>
            (Peek(stack) | (Peek((ushort)(stack + 1)) << 8)) == _machine.KeyLoop;
    }

    // Runs to the end of the instruction, and to that of a HALT, as new registers don't wake the Z80 from one. An interrupt
    // ends each HALT of a picture within a line or two. A program's own may have none, so it is left after a frame.
    private void FinishInstruction()
    {
        int left = _machine.Bus.Display.CyclesPerFrame;
        while (!_machine.Processor.IsInstructionBoundary || (_machine.Processor.IsWaiting && left > 0))
        {
            _machine.StepCycle();
            left--;
        }
    }

    private void Push(int value)
    {
        ushort stack = (ushort)(_machine.Processor.Registers.SP - 2);
        Load(stack, [(byte)value, (byte)(value >> 8)]);
        _machine.Processor.Registers = _machine.Processor.Registers with { SP = stack };
    }

    /// <summary>
    ///  Starts the machine, and then a program from its file, as <c>LOAD</c> leaves it.
    /// </summary>
    /// <param name="path">The <c>.p</c>, <c>.p81</c> or <c>.o</c> file.</param>
    /// <exception cref="ArgumentException">
    ///  It is no such file, or the machine has another's ROM or too little RAM.
    /// </exception>
    /// <exception cref="InvalidDataException">The file is damaged.</exception>
    private void StartProgram(string path)
    {
        string format = SpectrumTapeCodec.For(Path.GetExtension(path)).Format;
        if (format is not (SpectrumTapeCodec.P or SpectrumTapeCodec.P81 or SpectrumTapeCodec.O))
        {
            throw new ArgumentException("executable must be a .p, .p81 or .o file.");
        }

        bool isZx80 = format == SpectrumTapeCodec.O;
        if (isZx80 != HasZx80Rom)
        {
            throw new ArgumentException(isZx80
                ? "The program is a ZX80's: launch it with model zx80."
                : "The program is a ZX81's, which a ZX80's ROM can't run: launch it with model zx81.");
        }

        byte[] image = File.ReadAllBytes(path);
        ReadOnlySpan<byte> memory = Zx81Tape.Memory(image, format);
        int start = isZx80 ? RamStart : Zx81Program;
        int ram = _machine.Bus.Ram.Length;
        if (start - RamStart + memory.Length > ram)
        {
            throw new ArgumentException(ram < DefaultRam * 1024
                ? $"The program needs more than {ram / 1024} KB: launch it with ramKilobytes 16."
                : "The program needs more RAM than the machine can have.");
        }

        if (!WaitForBasic(LongestStart * Zx81Machine.ClockHertz))
        {
            throw new ArgumentException("The ROM doesn't start BASIC.");
        }

        // LOAD runs in FAST, and the ZX81's ends as any command does: with SLOW again, if the program was saved in it, and
        // the program's next line. After the ZX80's comes an empty line.
        _machine.Bus.Out(StopInterrupts, 0);
        Load(start, memory);
        if (!isZx80)
        {
            Load(Flags, [RunsLine]);
            Push(Zx81AfterCommand);
        }

        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            PC = isZx80 ? Zx80EmptyLine : Zx81EndLoad,
            Iff1 = false,
            Iff2 = false
        };

        _program = path;
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (Zx81CassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (Zx81CassetteDrive cassette, "record"):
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
            case (Zx81CassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // A recording's image is a program's file by its name, or else TZX.
    private SpectrumTapeCodec CodecFor(string? path)
    {
        SpectrumTapeCodec codec = SpectrumTapeCodec.For(Path.GetExtension(path) ?? "");
        if (codec.Format is not (SpectrumTapeCodec.P or SpectrumTapeCodec.P81 or SpectrumTapeCodec.O)) { return new(); }
        CheckTape(codec);
        return codec;
    }

    // Refuses the file of a program that the other ROM saves.
    private void CheckTape(SpectrumTapeCodec codec)
    {
        bool isOther = HasZx80Rom
            ? codec.Format is SpectrumTapeCodec.P or SpectrumTapeCodec.P81
            : codec.Format == SpectrumTapeCodec.O;

        if (isOther)
        {
            throw new ArgumentException(HasZx80Rom
                ? "A .p or .p81 file is a ZX81's program, and this machine has the ZX80's ROM."
                : "A .o file is a ZX80's program, and this machine has the ZX81's ROM.");
        }
    }

    // The tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in. A WAV
    // file, whatever its name, is a recording, played as sound; anything else is a tape.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        Zx81CassetteDrive drive = _machine.Bus.CassetteDrive;
        if (WaveFile.IsWave(bytes))
        {
            WaveTape recording = new(bytes);
            MediaActions.Register(recording, full, new WaveTapeCodec(), bytes);
            drive.Eject();
            drive.Play(recording, full);
            return;
        }

        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.LoadZx81(bytes, full);
        CheckTape(codec);
        drive.Play(tape, full, codec.Format);
        MediaActions.Register(tape, full, codec, bytes);
    }

    private static Zx81Model ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or "zx81" => Zx81Model.Zx81,
        "zx80" => Zx81Model.Zx80,
        "ts1000" => Zx81Model.Ts1000,
        "ts1500" => Zx81Model.Ts1500,
        string other => throw new ArgumentException($"model must be zx81, zx80, ts1000 or ts1500, not {other}.")
    };

    // A model's ROM's dumps by MAME's names, the newest first, and the set they are in.
    private static (string Set, string[] Files) RomFiles(Zx81Model model) => model switch
    {
        Zx81Model.Zx80 => ("zx80", ["zx80.rom"]),
        Zx81Model.Ts1000 => ("ts1000", ["zx81a.rom"]),
        Zx81Model.Ts1500 => ("ts1500", ["d2364c_649.u2"]),
        _ => ("zx81", ["zx81b.rom", "zx81a.rom", "zx81.rom"])
    };

    private static (Zx81Roms Roms, LibraryRoms? Library) Roms(JsonObject args)
    {
        Zx81Model model = ModelOf(args);
        if (LibraryRoms.For(args) is { } library)
        {
            RomSelection chosen = library.Choose(args, model switch
            {
                Zx81Model.Zx80 => "zx80",
                Zx81Model.Ts1000 => "ts1000",
                Zx81Model.Ts1500 => "ts1500",
                _ => "zx81"
            });

            return (new(chosen.Read("basic")), library);
        }

        Zx81Roms roms = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LoadRoms(directory, model),
            () => Zx81SdkModules.Build(args.FullPath("sdkRoms"), model)).Roms;

        return (roms, null);
    }

    private static string Needs(Zx81Model model) => $"MAME's {RomFiles(model).Set} set unzipped, in its folder or alone";

    // The dump in its set's folder in a folder, or in the folder itself.
    private static Zx81Roms LoadRoms(string directory, Zx81Model model)
    {
        (string set, string[] files) = RomFiles(model);
        string[] places = [.. files.Select(file => Path.Join(directory, set, file)), .. files.Select(file => Path.Join(directory, file))];
        string path = places.FirstOrDefault(File.Exists) ?? places[^1];
        return LaunchRoms.Load(() => new Zx81Roms(File.ReadAllBytes(path)), Needs(model));
    }
}
