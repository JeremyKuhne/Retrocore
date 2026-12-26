// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Diagnostics;
using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The Spectrum's ROMs, and MAME's instruction traces and screens, for the Spectrum's tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_SPECTRUM_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans
///   repository's <c>RetroCore/assets/spectrum-roms/extract</c>), which is also MAME's ROM path. MAME runs
///   <c>tools/ColecoOracle.lua</c>, which traces any machine's Z80 (<see cref="ColecoMameTraces"/>).
///  </para>
/// </remarks>
internal static class SpectrumMameTraces
{
    // MAME's 128 starts the picture 2 T-states later after the interrupt than the FAQ's measurements have it.
    private static readonly SpectrumTiming s_mame128 = new()
    {
        ClockHertz = SpectrumTiming.Spectrum128.ClockHertz,
        CyclesPerLine = SpectrumTiming.Spectrum128.CyclesPerLine,
        LinesPerFrame = SpectrumTiming.Spectrum128.LinesPerFrame,
        PictureStart = SpectrumTiming.Spectrum128.PictureStart + 2,
        InterruptLength = SpectrumTiming.Spectrum128.InterruptLength
    };

    // MAME's +2A and +3 stop making the Z80 wait after 128 T-states of a line, where the FAQ has one more with a wait.
    private static readonly SpectrumTiming s_mamePlus3 = new()
    {
        ClockHertz = SpectrumTiming.Plus3.ClockHertz,
        CyclesPerLine = SpectrumTiming.Plus3.CyclesPerLine,
        LinesPerFrame = SpectrumTiming.Plus3.LinesPerFrame,
        PictureStart = SpectrumTiming.Plus3.PictureStart,
        InterruptLength = SpectrumTiming.Plus3.InterruptLength,
        WaitLength = 128
    };

    /// <summary>
    ///  Loads a model's ROMs' dumps. Without them the 48K's ROM is built from the SDK's source, and for another model the
    ///  test ends inconclusive.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    public static SpectrumRoms LoadRoms(SpectrumModel model = SpectrumModel.Spectrum48K)
    {
        if (model != SpectrumModel.Spectrum48K) { return LoadRomsOrSkip(model); }
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_ROMS");
        string? path = directory is null ? null : Path.Join(directory, "spectrum", "spectrum.rom");
        return File.Exists(path)
            ? new(File.ReadAllBytes(path))
            : SpectrumSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs"));
    }

    /// <summary>
    ///  Loads a model's ROMs' dumps, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    public static SpectrumRoms LoadRomsOrSkip(SpectrumModel model = SpectrumModel.Spectrum48K)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_ROMS");
        string set = MameSystem(model);
        string[] names = model switch
        {
            SpectrumModel.Spectrum128 => ["zx128_0.rom", "zx128_1.rom"],
            SpectrumModel.Plus2 => ["zxp2_0.rom", "zxp2_1.rom"],
            SpectrumModel.Plus2A or SpectrumModel.Plus3 => ["40092.ic7", "40093.ic8"],
            _ => ["spectrum.rom"]
        };

        string[] paths = [.. names.Select(name => Path.Join(directory, set, name))];
        if (directory is null || !paths.All(File.Exists))
        {
            Assert.Inconclusive($"Set RETROCORE_SPECTRUM_ROMS to a folder with MAME's {set} set unzipped.");
        }

        byte[][] roms = [.. paths.Select(File.ReadAllBytes)];
        if (roms.Length == 1) { return new(roms[0]); }
        if (roms[0].Length == SpectrumRoms.RomSize) { return new(roms[0], roms[1]); }
        (Range low, Range high) = (..SpectrumRoms.RomSize, SpectrumRoms.RomSize..);
        return new(roms[0].AsSpan(low), roms[0].AsSpan(high), roms[1].AsSpan(low), roms[1].AsSpan(high));
    }

    /// <summary>
    ///  Gets a model's name in MAME.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The system.</returns>
    public static string MameSystem(SpectrumModel model) => model switch
    {
        SpectrumModel.Spectrum128 => "spec128",
        SpectrumModel.Plus2 => "specpls2",
        SpectrumModel.Plus2A => "specpl2a",
        SpectrumModel.Plus3 => "specpls3",
        _ => "spectrum"
    };

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="model">The model.</param>
    /// <returns>The machine.</returns>
    public static SpectrumMachine MameStart(SpectrumRoms roms, SpectrumModel model = SpectrumModel.Spectrum48K)
    {
        SpectrumMachine machine = Create(model, roms);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            A = 0x00,
            F = 0x40,
            IX = 0xFFFF,
            IY = 0xFFFF,
            SP = 0x0000
        };

        StartMamesFrame(machine);
        return machine;
    }

    /// <summary>
    ///  Makes a 48K machine, a 128 or a +3 about to run a <c>.sna</c> snapshot, as MAME is at power-on when it is given one. It
    ///  leaves the border as it is.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="file">The snapshot, a 48K machine's or a 128's with page 0 at $C000.</param>
    /// <returns>The machine.</returns>
    public static SpectrumMachine MameStart(SpectrumRoms roms, byte[] file)
    {
        const int End = 27 + 0xC000;
        bool is128 = file.Length > End;
        SpectrumModel model = !is128
            ? SpectrumModel.Spectrum48K
            : roms.Roms.Count == 4 ? SpectrumModel.Plus3 : SpectrumModel.Spectrum128;

        SpectrumMachine machine = Create(model, roms);
        for (int i = 27; i < End; i++) { machine.Bus.Write((ushort)(0x4000 + i - 27), file[i]); }

        ushort Word(int offset) => BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(offset));
        ushort stack = Word(23);
        machine.Processor.Registers = new()
        {
            I = file[0],
            AlternateHL = Word(1),
            AlternateDE = Word(3),
            AlternateBC = Word(5),
            AlternateAF = Word(7),
            HL = Word(9),
            DE = Word(11),
            BC = Word(13),
            IY = Word(15),
            IX = Word(17),
            R = file[20],
            AF = Word(21),
            SP = is128 ? stack : (ushort)(stack + 2),
            InterruptMode = file[25],
            PC = Word(is128 ? End : 27 + stack - 0x4000)
        };

        StartMamesFrame(machine);
        return machine;
    }

    private static SpectrumMachine Create(SpectrumModel model, SpectrumRoms roms) => model switch
    {
        SpectrumModel.Spectrum128 or SpectrumModel.Plus2 => new(model, roms, s_mame128),
        SpectrumModel.Plus2A or SpectrumModel.Plus3 => new(model, roms, s_mamePlus3),
        _ => new(model, roms)
    };

    // MAME's frames start 24 T-states after the first multiples of a frame from power-on.
    private static void StartMamesFrame(SpectrumMachine machine)
    {
        SpectrumUla ula = machine.Bus.Ula;
        for (int cycle = 24; cycle < ula.CyclesPerFrame; cycle++) { ula.Tick(); }
    }

    /// <summary>
    ///  Runs MAME's Spectrum from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <param name="system">MAME's system.</param>
    /// <param name="snapshot">A program to load, its file's name and bytes, or null for none.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(
        double seconds,
        string system = "spectrum",
        (string Name, byte[] Bytes)? snapshot = null)
    {
        return Run(
            seconds,
            system,
            picture: false,
            snapshot,
            work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));
    }

    /// <summary>
    ///  Runs MAME's Spectrum from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="system">MAME's system.</param>
    /// <param name="snapshot">A program to load, its file's name and bytes, or null for none.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(
        double seconds,
        string system = "spectrum",
        (string Name, byte[] Bytes)? snapshot = null)
    {
        return Run(
            seconds,
            system,
            picture: true,
            snapshot,
            work => PngImage.Load(System.IO.Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()));
    }

    /// <summary>
    ///  Runs a machine and traces it as MAME's trace does, leaving out the instruction an interrupt response takes the
    ///  place of and a halted processor's waiting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(SpectrumMachine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        while (rows.Count < count)
        {
            ColecoTraceRow row = ColecoMameTraces.Row(machine.Clock, machine.Processor.Registers);
            StepStop stop = machine.StepInstruction().Stop;
            stop.Should().NotBe(StepStop.BudgetExhausted);
            if (stop == StepStop.Waiting)
            {
                for (int cycles = 0; machine.Processor.IsWaiting; cycles++)
                {
                    Assert.IsLessThan(80_000, cycles, "The machine halted with no interrupt to end it.");
                    machine.StepCycle();
                }

                continue;
            }

            if (stop != StepStop.InterruptEntered) { rows.Add(row); }
        }

        return rows;
    }

    /// <summary>
    ///  Runs a 128 or +3 and traces it as <see cref="Trace(SpectrumMachine, int)"/> does, but for the time that ports
    ///  take in the picture, where the documents and MAME differ.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Writing the 128's bank register there takes 6 T-states longer than MAME's: MAME stops the Z80's clock for the
    ///   first two of such a write's four T-states only, though its port's address is in the shared RAM for all of them,
    ///   and does for all of them with other such ports. MAME makes a +2A's and +3's Z80 wait for port <c>$FE</c> as a
    ///   48K's, up to 6 T-states, where the FAQ says it doesn't. After either, the ULA is put where MAME's is, and the
    ///   trace's clock too.
    ///  </para>
    ///  <para>
    ///   MAME's +3 also says that its empty drives aren't write-protected, where a 3-inch drive's manual says that they
    ///   are; the Z80 gets MAME's answer, with which the ROM finds no drive B.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The machine.</param>
    /// <param name="expected">MAME's trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> TraceAsMame(SpectrumMachine machine, List<ColecoTraceRow> expected)
    {
        const int MostWait = 6;
        const byte Protected = 0x40;
        List<ColecoTraceRow> rows = [];

        // The T-states by which MAME's clock is ahead.
        long ahead = 0;
        while (rows.Count < expected.Count)
        {
            bool differs = machine.Bus.Ula.Timing.HasGateArray ? UsesUlaPort(machine) : WritesBank(machine);
            bool readsDisk = Instruction(machine) is (0xED, 0x78) && machine.Processor.Registers.BC == 0x3FFD;
            rows.AddRange(Trace(machine, 1).Select(row => row with { Clocks = (ulong)((long)row.Clocks + ahead) }));
            if (rows.Count == expected.Count) { break; }
            if (readsDisk && (machine.Processor.Registers.A ^ Protected) == expected[rows.Count].AF >> 8)
            {
                machine.Processor.Registers = machine.Processor.Registers with { AF = expected[rows.Count].AF };
            }

            if (!differs) { continue; }
            long difference = (long)expected[rows.Count].Clocks - ((long)machine.Clock + ahead);
            bool isKnown = machine.Bus.Ula.Timing.HasGateArray
                ? difference is > 0 and <= MostWait
                : difference == -MostWait;

            if (!isKnown) { continue; }
            ahead += difference;
            SpectrumUla ula = machine.Bus.Ula;
            for (long cycle = difference < 0 ? -ula.CyclesPerFrame : 0; cycle < difference; cycle++) { ula.Tick(); }
        }

        return rows;
    }

    private static bool WritesBank(SpectrumMachine machine) =>
        Instruction(machine) is (0xED, 0x79) && (machine.Processor.Registers.BC & 0x8002) == 0;

    // IN A,(n) and OUT (n),A, or an instruction with the port in BC.
    private static bool UsesUlaPort(SpectrumMachine machine) => Instruction(machine) switch
    {
        (0xD3 or 0xDB, byte port) => (port & 1) == 0,
        (0xED, byte code) => (code & 0xC6) == 0x40 && (machine.Processor.Registers.BC & 1) == 0,
        _ => false
    };

    private static (byte First, byte Second) Instruction(SpectrumMachine machine)
    {
        ushort pc = machine.Processor.Registers.PC;
        return (machine.Bus.Read(pc), machine.Bus.Read((ushort)(pc + 1)));
    }

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(
        double seconds,
        string system,
        bool picture,
        (string Name, byte[] Bytes)? snapshot,
        Func<string, T> read)
    {
        string roms = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_ROMS")
            ?? throw new InvalidOperationException("RETROCORE_SPECTRUM_ROMS is not set.");

        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            ProcessStartInfo start = new(ColecoMameTraces.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true
            };

            string[] arguments =
            [
                system, "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-snapshot_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", ColecoMameTraces.FindTool("ColecoOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            if (snapshot is { } program)
            {
                string image = Path.Join(work, program.Name);
                File.WriteAllBytes(image, program.Bytes);
                start.ArgumentList.Add("-dump");
                start.ArgumentList.Add(image);
            }

            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = Path.Join(work, "trace.log");
            if (picture) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            process.StandardOutput.ReadToEnd();
            process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            return read(work);
        }
        finally
        {
            System.IO.Directory.Delete(work, recursive: true);
        }
    }
}
