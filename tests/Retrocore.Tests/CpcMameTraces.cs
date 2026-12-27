// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  The CPC's ROMs, and MAME's instruction traces and screens, for the CPC's tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_CPC_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans repository's
///   <c>RetroCore/assets/cpc-roms/extract</c>), which is also MAME's ROM path. MAME runs <c>tools/ColecoOracle.lua</c>,
///   which traces any machine's Z80 (<see cref="ColecoMameTraces"/>). It can be given a program in place of the ROM,
///   which it runs with a warning.
///  </para>
/// </remarks>
internal static class CpcMameTraces
{
    /// <summary>
    ///  Loads a model's ROMs' dumps, or without them builds the same ROMs from the SDK's sources. A 464 has no disk
    ///  interface.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    public static CpcRoms LoadRoms(CpcModel model) =>
        Dumps(model) ?? CpcSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs"), model, disks: model != CpcModel.Cpc464);

    /// <summary>
    ///  Loads a model's ROMs' dumps, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    public static CpcRoms LoadRomsOrSkip(CpcModel model = CpcModel.Cpc464)
    {
        CpcRoms? roms = Dumps(model);
        if (roms is null)
        {
            Assert.Inconclusive($"Set RETROCORE_CPC_ROMS to a folder with MAME's {MameSystem(model)} set unzipped.");
        }

        return roms;
    }

    private static CpcRoms? Dumps(CpcModel model)
    {
        string set = MameSystem(model);
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_CPC_ROMS");
        string system = Path.Join(directory, set, set + ".rom");
        string disk = Path.Join(directory, set, "cpcados.rom");
        bool hasDisk = model != CpcModel.Cpc464;
        return directory is null || !File.Exists(system) || (hasDisk && !File.Exists(disk))
            ? null
            : new(File.ReadAllBytes(system), hasDisk ? File.ReadAllBytes(disk) : []);
    }

    /// <summary>
    ///  Gets a model's name in MAME.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The system.</returns>
    public static string MameSystem(CpcModel model) => model switch
    {
        CpcModel.Cpc664 => "cpc664",
        CpcModel.Cpc6128 => "cpc6128",
        _ => "cpc464"
    };

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">The model.</param>
    /// <returns>The machine.</returns>
    public static CpcMachine MameStart(CpcRoms roms, CpcModel model = CpcModel.Cpc464)
    {
        CpcMachine machine = new(model, roms);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            A = 0x00,
            F = 0x40,
            IX = 0xFFFF,
            IY = 0xFFFF,
            SP = 0x0000
        };

        return machine;
    }

    /// <summary>
    ///  Runs MAME's CPC from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <param name="model">The model.</param>
    /// <param name="program">A program to run in place of the 464's ROM, 32K, or null for the ROM.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(
        double seconds,
        CpcModel model = CpcModel.Cpc464,
        byte[]? program = null)
    {
        return Run(
            seconds,
            model,
            picture: false,
            program,
            work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));
    }

    /// <summary>
    ///  Runs MAME's CPC from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="model">The model.</param>
    /// <param name="program">A program to run in place of the 464's ROM, 32K, or null for the ROM.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(
        double seconds,
        CpcModel model = CpcModel.Cpc464,
        byte[]? program = null)
    {
        return Run(
            seconds,
            model,
            picture: true,
            program,
            work => PngImage.Load(System.IO.Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()));
    }

    /// <summary>
    ///  Runs a machine and traces it as MAME's trace does, leaving out the instruction an interrupt response takes the
    ///  place of and a halted processor's waiting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(CpcMachine machine, int count)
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
                    Assert.IsLessThan(CpcVideo.FrameCycles * 2, cycles, "The machine halted with no interrupt to end it.");
                    machine.StepCycle();
                }

                continue;
            }

            if (stop != StepStop.InterruptEntered) { rows.Add(row); }
        }

        return rows;
    }

    /// <summary>
    ///  Gives a trace's rows the microsecond in which each instruction's fetch gets the memory, in place of the T-state
    ///  in which it starts: MAME counts some of an instruction's waiting as the next one's.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <returns>The row in microseconds.</returns>
    public static ColecoTraceRow InMicroseconds(ColecoTraceRow row) => row with { Clocks = (row.Clocks + 3) / 4 };

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(double seconds, CpcModel model, bool picture, byte[]? program, Func<string, T> read)
    {
        string roms = Environment.GetEnvironmentVariable("RETROCORE_CPC_ROMS")
            ?? throw new InvalidOperationException("RETROCORE_CPC_ROMS is not set.");

        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string system = MameSystem(model);
            if (program is not null)
            {
                roms = Path.Join(work, "roms");
                string set = System.IO.Directory.CreateDirectory(Path.Join(roms, system)).FullName;
                File.WriteAllBytes(Path.Join(set, system + ".rom"), program);
            }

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
