// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Diagnostics;
using System.Globalization;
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

    /// <summary>
    ///  Loads a model's ROMs, or ends the test inconclusive without them.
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
            _ => ["spectrum.rom"]
        };

        string[] paths = [.. names.Select(name => Path.Join(directory, set, name))];
        if (directory is null || !paths.All(File.Exists))
        {
            Assert.Inconclusive($"Set RETROCORE_SPECTRUM_ROMS to a folder with MAME's {set} set unzipped.");
        }

        byte[][] roms = [.. paths.Select(File.ReadAllBytes)];
        return roms.Length == 1 ? new(roms[0]) : new(roms[0], roms[1]);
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
    ///  Makes a 48K machine or a 128 about to run a <c>.sna</c> snapshot, as MAME is at power-on when it is given one. It
    ///  leaves the border as it is.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="file">The snapshot, a 48K machine's or a 128's with page 0 at $C000.</param>
    /// <returns>The machine.</returns>
    public static SpectrumMachine MameStart(SpectrumRoms roms, byte[] file)
    {
        const int End = 27 + 0xC000;
        bool is128 = file.Length > End;
        SpectrumMachine machine = Create(is128 ? SpectrumModel.Spectrum128 : SpectrumModel.Spectrum48K, roms);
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

    private static SpectrumMachine Create(SpectrumModel model, SpectrumRoms roms) =>
        model >= SpectrumModel.Spectrum128 ? new(model, roms, s_mame128) : new(model, roms);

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
    ///  Runs a 128 and traces it as <see cref="Trace(SpectrumMachine, int)"/> does, where writing the bank register in
    ///  the picture takes it 6 T-states longer than MAME's: MAME stops the Z80's clock for the first two of such a
    ///  write's four T-states only, though its port's address is in the shared RAM for all of them, and does for all of
    ///  them with other such ports. There the ULA is put 6 T-states back and the trace's clock too.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="expected">MAME's trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> TraceAsMame(SpectrumMachine machine, List<ColecoTraceRow> expected)
    {
        const int Difference = 6;
        List<ColecoTraceRow> rows = [];
        ulong back = 0;
        while (rows.Count < expected.Count)
        {
            ushort pc = machine.Processor.Registers.PC;
            bool banks = machine.Bus.Read(pc) == 0xED
                && machine.Bus.Read((ushort)(pc + 1)) == 0x79
                && (machine.Processor.Registers.BC & 0x8002) == 0;

            rows.AddRange(Trace(machine, 1).Select(row => row with { Clocks = row.Clocks - back }));
            if (banks
                && rows.Count < expected.Count
                && expected[rows.Count].Clocks + Difference == machine.Clock - back)
            {
                back += Difference;
                SpectrumUla ula = machine.Bus.Ula;
                for (int cycle = Difference; cycle < ula.CyclesPerFrame; cycle++) { ula.Tick(); }
            }
        }

        return rows;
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
