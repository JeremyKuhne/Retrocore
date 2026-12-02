// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class C64DebugTarget
{
    /// <summary>
    ///  Launches a 64 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>video</c> is <c>ntsc</c> (the 6567R8, the default) or <c>pal</c> (the 6569); <c>vicModel</c>
    ///   <c>6567r56a</c> is the first NTSC VIC-II, with 64 cycles a line. The ROMs are the dumps in
    ///   <c>romDirectory</c> (or <c>RETROCORE_C64_ROMS</c>) under MAME's names, in the directory or in its <c>c64</c>
    ///   folder, as the SDK has no source of the kernal until phase C3b. <c>kernal</c> is the kernal's revision, 1, 2
    ///   or 3 (the default). <c>sid</c> is <c>6581</c> (the default) or <c>8580</c>; <c>cia</c> is <c>6526</c> (the
    ///   default) or <c>8521</c>. <c>sound</c> is <c>speaker</c> (the default), which plays the SID, or <c>off</c>.
    ///  </para>
    ///  <para>
    ///   Game controllers drive the joysticks unless <c>controllers</c> is false: the first in control port 2, or
    ///   the port <c>joystickPort</c> names, and the second in the other.
    ///  </para>
    ///  <para>
    ///   BASIC's thread takes its addresses from the VIC-20's BASIC source in the SDK, or in <c>sdkRoms</c>, which the
    ///   64's BASIC shares (<see cref="C64BasicSymbols"/>).
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, through the reset sequence.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static C64DebugTarget Launch(JsonObject args)
    {
        bool pal = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => false,
            "pal" => true,
            _ => throw new ArgumentException("video must be ntsc or pal.")
        };

        VicIIModel model = (args.String("vicModel")?.ToLowerInvariant(), pal) switch
        {
            (null, false) or ("6567r8", false) => VicIIModel.Mos6567R8,
            ("6567r56a", false) => VicIIModel.Mos6567R56A,
            (null, true) or ("6569", true) => VicIIModel.Mos6569,
            ("6567r8" or "6567r56a" or "6569", _) => throw new ArgumentException(
                "vicModel is 6567r8 or 6567r56a with video ntsc, and 6569 with video pal."),
            _ => throw new ArgumentException("vicModel must be 6567r8, 6567r56a or 6569.")
        };

        int revision = args.Int("kernal") ?? 3;
        if (revision is < 1 or > 3) { throw new ArgumentException("kernal must be 1, 2 or 3."); }

        SidModel sid = (args.String("sid") ?? "6581") switch
        {
            "6581" => SidModel.Mos6581,
            "8580" => SidModel.Mos8580,
            _ => throw new ArgumentException("sid must be 6581 or 8580.")
        };

        Cia6526Revision cia = (args.String("cia") ?? "6526") switch
        {
            "6526" => Cia6526Revision.Mos6526,
            "8521" => Cia6526Revision.Mos8521,
            _ => throw new ArgumentException("cia must be 6526 or 8521.")
        };

        int port = args.Int("joystickPort") ?? 2;
        if (port is not (1 or 2)) { throw new ArgumentException("joystickPort must be 1 or 2."); }

        // A blank romDirectory, as ${env:RETROCORE_C64_ROMS} gives when it is not set, names no dumps.
        string? directory = args.String("romDirectory");
        if (string.IsNullOrWhiteSpace(directory))
        {
            directory = Environment.GetEnvironmentVariable("RETROCORE_C64_ROMS");
        }

        if (string.IsNullOrWhiteSpace(directory))
        {
            throw new ArgumentException(
                "The 64 needs MAME's c64 ROM set: set romDirectory, or RETROCORE_C64_ROMS, to the folder that holds "
                    + "it.");
        }

        string folder = DumpFolder(Path.GetFullPath(directory));
        C64Roms roms;
        try
        {
            roms = C64Roms.LoadFromDirectory(folder, revision);
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            string chip = exception is FileNotFoundException missing
                ? Path.GetFileName(missing.FileName) ?? "A chip"
                : folder;

            throw new ArgumentException($"{chip} is missing; romDirectory needs MAME's c64 ROM set.");
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
        {
            throw new ArgumentException($"romDirectory's chips cannot be read: {exception.Message}");
        }

        C64Machine machine = new(roms, model, sid, cia);
        C64DebugTarget target = new(machine)
        {
            KernalRevision = revision,
            ControllerPort = port
        };

        target.SetSound(args.String("sound") ?? "speaker");
        target.StartControllers(args);

        // BASIC's addresses, from the VIC-20's BASIC, which the 64's is moved; a BASIC that is not gets no thread.
        string? sources = args.String("sdkRoms") is { } given ? Path.GetFullPath(given) : null;
        string sdk = Vic20DebugTarget.SdkDirectory(sources);
        if (File.Exists(Path.Join(sdk, "Basic.asm")))
        {
            Assembler.AssemblyResult vic20 = Vic20SdkModules.AssembleBasic(sdk, VicVideoStandard.Ntsc);
            Dictionary<string, long> symbols = C64BasicSymbols.FromVic20(vic20.SymbolsWithHistoricalNames);
            C64Bus bus = machine.Bus;
            Func<ushort, byte> rom = address => bus.PeekRom(C64Bank.Basic, address) ?? 0;
            if (C64BasicSymbols.Matches(vic20.Sections[0].Bytes.Span, symbols, rom))
            {
                target.SetBasicSymbols(symbols);
            }
        }

        // Power-up's reset sequence takes seven cycles, after which the kernal's first instruction is next.
        machine.Run(7);
        return target;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the kernal and BASIC set up their RAM.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * _machine.CpuHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Loads a <c>.prg</c> file as the kernal's LOAD does. A BASIC program, one at <c>$0801</c>, is linked where
    ///  BASIC's program starts and BASIC's pointers are set past it; <c>RUN</c> is typed when asked. Any other is
    ///  machine code, which starts at its entry.
    /// </summary>
    /// <param name="prg">The file's bytes.</param>
    /// <param name="run">Whether to run a BASIC program.</param>
    /// <param name="entry">The machine code's entry, or null for its first byte.</param>
    /// <exception cref="ArgumentException">The file is too short, or does not fit in RAM.</exception>
    internal void LoadPrg(ReadOnlySpan<byte> prg, bool run, int? entry)
    {
        if (prg.Length < 3) { throw new ArgumentException("A .prg file is its load address and at least a byte."); }
        int address = prg[0] | (prg[1] << 8);
        bool basic = address == C64Machine.BasicStart;

        // A BASIC program goes where TXTTAB says, which the kernal sets as it starts: before then it is zero.
        if (basic && (_machine.Bus.Peek(0x2B) | (_machine.Bus.Peek(0x2C) << 8)) < 0x0400)
        {
            throw new ArgumentException(
                "A BASIC .prg loads where BASIC's program starts, which the kernal has not set yet; give bootSeconds "
                    + "time to start.");
        }

        (ushort start, _) = _machine.LoadProgram(prg);
        if (!basic)
        {
            ProgramCounter = checked((ushort)(entry ?? start));
            return;
        }

        if (run)
        {
            foreach (char key in "RUN\r") { Key(key); }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Datasette's keys and tape, as the VIC-20's are worked; the 1541s and cartridges come with phase C4e.
    ///  </para>
    /// </remarks>
    public void DeviceAction(IDevice device, string action, JsonObject args)
    {
        if (device is not CommodoreDatasette deck)
        {
            throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }

        switch (action)
        {
            case "insert":
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                CommodoreTapeMedia.Insert(deck, path);
                break;
            case "play":
                deck.Play();
                break;
            case "record":
                // RECORD over the tape in it at the head, or a blank one put in for it.
                if (deck.Tape is null)
                {
                    deck.Insert(new CommodoreTape(), "Blank tape", "TAP", changed: true);
                }

                deck.Record();
                break;
            case "stop":
                deck.Stop();
                break;
            case "rewind":
                deck.Rewind();
                break;
            case "eject":
                deck.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // The folder of the chips: the directory, or its MAME set's folder.
    private static string DumpFolder(string directory)
    {
        string set = Path.Join(directory, "c64");
        return Directory.Exists(set) ? set : directory;
    }
}
