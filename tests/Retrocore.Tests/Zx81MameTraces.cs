// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The ZX80's and ZX81's ROMs, and MAME's instruction traces and screens, for their tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_ZX81_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans
///   repository's <c>RetroCore/assets/zx81-roms/extract</c>), which is also MAME's ROM path. MAME runs
///   <c>tools/ColecoOracle.lua</c>, which traces any machine's Z80 (<see cref="ColecoMameTraces"/>).
///  </para>
/// </remarks>
internal static class Zx81MameTraces
{
    /// <summary>
    ///  Loads a model's ROM's dump, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">The ROM's file, or null for the one MAME takes by default.</param>
    /// <returns>The ROM.</returns>
    public static Zx81Roms LoadRomsOrSkip(Zx81Model model, string? rom = null)
    {
        string file = rom ?? model switch
        {
            Zx81Model.Zx80 => "zx80.rom",
            Zx81Model.Ts1000 => "zx81a.rom",
            Zx81Model.Ts1500 => "d2364c_649.u2",
            _ => "zx81b.rom"
        };

        string? directory = Environment.GetEnvironmentVariable("RETROCORE_ZX81_ROMS");
        string path = Path.Join(directory, MameSystem(model), file);
        return directory is not null && File.Exists(path)
            ? new(File.ReadAllBytes(path))
            : throw new AssertInconclusiveException(
                $"Set RETROCORE_ZX81_ROMS to a folder with MAME's {MameSystem(model)} set unzipped.");
    }

    /// <summary>
    ///  Loads a model's ROM's dump, or without it builds the ROM from the SDK's source.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">The ROM's file, or null for the model's own.</param>
    /// <returns>The ROM.</returns>
    public static Zx81Roms LoadRomsOrBuild(Zx81Model model, string? rom = null)
    {
        try
        {
            return LoadRomsOrSkip(model, rom);
        }
        catch (AssertInconclusiveException)
        {
            // The versions by MAME's names; the TS1000's is the second under the same one.
            string folder = Path.Join(AppContext.BaseDirectory, "Inputs", "Zx81");
            return Path.GetFileName(rom) switch
            {
                "zx81.rom" => Zx81SdkModules.Build(folder, 1),
                "zx81a.rom" => Zx81SdkModules.Build(folder, 2),
                "zx81b.rom" => Zx81SdkModules.Build(folder, 3),
                "d2364c_649.u2" => Zx81SdkModules.Build(folder, 4),
                "zx80.rom" => Zx81SdkModules.Build(folder, Zx81Model.Zx80),
                null => Zx81SdkModules.Build(folder, model),
                _ => throw new ArgumentException($"{rom} has no version.", nameof(rom))
            };
        }
    }

    /// <summary>
    ///  Gets a model's name in MAME.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The system.</returns>
    public static string MameSystem(Zx81Model model) => model.ToString().ToLowerInvariant();

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROM.</param>
    /// <returns>The machine, with MAME's RAM: 1 KB in a ZX80 and 16 KB in a ZX81.</returns>
    public static Zx81Machine MameStart(Zx81Model model, Zx81Roms roms)
    {
        Zx81Machine machine = new(model, roms, model == Zx81Model.Zx80 ? null : 16);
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
    ///  Runs MAME from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <param name="model">The model.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(double seconds, Zx81Model model) => Run(
        seconds,
        model,
        picture: false,
        poke: null,
        work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));

    /// <summary>
    ///  Runs MAME from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="model">The model.</param>
    /// <param name="address">Where to write bytes in memory after four of them.</param>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(double seconds, Zx81Model model, ushort address, byte[] bytes) => Run(
        seconds,
        model,
        picture: true,
        $"{address:X4}:{Convert.ToHexString(bytes)}",
        work => PngImage.Load(Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()));

    /// <summary>
    ///  Runs a machine and traces it as MAME's trace does, leaving out the instruction an interrupt response takes the
    ///  place of and a halted processor's waiting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(Zx81Machine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        while (rows.Count < count)
        {
            bool waited = machine.Processor.IsWaiting;
            ColecoTraceRow row = ColecoMameTraces.Row(machine.Clock, machine.Processor.Registers);
            StepStop stop = machine.StepInstruction().Stop;
            stop.Should().NotBe(StepStop.BudgetExhausted);
            if (stop != StepStop.InterruptEntered && !waited) { rows.Add(row); }
        }

        return rows;
    }

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(double seconds, Zx81Model model, bool picture, string? poke, Func<string, T> read)
    {
        string roms = Environment.GetEnvironmentVariable("RETROCORE_ZX81_ROMS")
            ?? throw new InvalidOperationException("RETROCORE_ZX81_ROMS is not set.");

        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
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
                MameSystem(model), "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-snapshot_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", ColecoMameTraces.FindTool("ColecoOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = Path.Join(work, "trace.log");
            if (picture) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
            if (poke is not null) { start.Environment["RETRO_POKE"] = poke; }
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            process.StandardOutput.ReadToEnd();
            process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            return read(work);
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }
}
