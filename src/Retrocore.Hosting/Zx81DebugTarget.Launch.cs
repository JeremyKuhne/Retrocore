// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Zx81;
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
    private const int Zx81EmptyLine = 0x0413;
    private const int Zx80EmptyLine = 0x0283;

    // The ZX80's ROM's wait between the end of a picture and reading the keys, in its call at $0320.
    private const int Zx80AfterPicture = 0x0141;

    /// <summary>
    ///  Builds a machine from a launch's arguments: <c>model</c> <c>zx81</c> (the default), <c>zx80</c>, <c>ts1000</c>
    ///  or <c>ts1500</c>, its ROM, and <c>ramKilobytes</c>, 16 (the default), with a RAM pack on any but a
    ///  <c>ts1500</c>, or what is inside, 1, or 2 in a <c>ts1000</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is a dump, in <c>romDirectory</c>, <c>RETROCORE_ZX81_ROMS</c> or the cache's <c>zx81-roms/extract</c>
    ///   folder, there or in the folder of MAME's set: <c>zx80.rom</c>; <c>zx81b.rom</c>, <c>zx81a.rom</c> or
    ///   <c>zx81.rom</c>, the newest that is there; a TS1000's <c>zx81a.rom</c>; or a TS1500's <c>d2364c_649.u2</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the ROM's dump is missing.</exception>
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

        return new(new(model, Roms(args), ram));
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
        // The ZX81's ROM goes around its loop for a key with the NMIs making the picture, which goes on while the
        // program runs, and has nothing on the stack. The ZX80's has finished a picture where it waits before it reads
        // the keys, and the return address of its call for one is on the stack.
        bool isZx80 = _machine.KeyLoop < 0;
        int idle = isZx80 ? Zx80AfterPicture : _machine.KeyLoop;
        int frames = 2 * _machine.Bus.Display.CyclesPerFrame;
        for (int cycles = 0; cycles < frames && !IsAt(idle); cycles++) { _machine.StepCycle(); }
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
        _machine.Processor.Registers = _machine.Processor.Registers with { Iff1 = false, Iff2 = false };
        if (!IsAt(idle)) { return; }

        ushort stack = _machine.Processor.Registers.SP;
        if (!isZx80) { stack -= 2; }
        int back = isZx80 ? Zx80EmptyLine : Zx81EmptyLine;
        Load(stack, [(byte)back, (byte)(back >> 8)]);
        _machine.Processor.Registers = _machine.Processor.Registers with { SP = stack };

        bool IsAt(int address) =>
            _machine.Processor.IsInstructionBoundary && _machine.Processor.Registers.PC == address;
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

    private static Zx81Roms Roms(JsonObject args)
    {
        Zx81Model model = ModelOf(args);
        return LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LoadRoms(directory, model),
            () => throw new MissingRomsException(
                $"The SDK has no source of this ROM: set romDirectory or {RomVariable} to a folder with {Needs(model)}.")).Roms;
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
