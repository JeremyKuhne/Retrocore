// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace's ROM, and MAME's instruction traces and screens, for their tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_JUPITER_ACE_ROMS</c> names a folder with MAME's <c>jupace</c> set unzipped in a folder of that name
///   (the plans repository's <c>RetroCore/assets/jupiter-ace-roms/extract</c>), which is also MAME's ROM path. MAME
///   runs <c>tools/ColecoOracle.lua</c>, which traces any machine's Z80 (<see cref="ColecoMameTraces"/>).
///  </para>
/// </remarks>
internal static class JupiterAceMameTraces
{
    private const string Variable = "RETROCORE_JUPITER_ACE_ROMS";
    private const string System = "jupace";

    /// <summary>
    ///  Loads the ROM's dump, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static JupiterAceRoms LoadRomsOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable(Variable);
        string first = Path.Join(directory, System, "rom-a.z1");
        string second = Path.Join(directory, System, "rom-b.z2");
        return directory is not null && File.Exists(first) && File.Exists(second)
            ? new([.. File.ReadAllBytes(first), .. File.ReadAllBytes(second)])
            : throw new AssertInconclusiveException($"Set {Variable} to a folder with MAME's {System} set unzipped.");
    }

    /// <summary>
    ///  Loads the ROM's dump, or without it builds the ROM from the SDK's source.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static JupiterAceRoms LoadRomsOrBuild()
    {
        try
        {
            return LoadRomsOrSkip();
        }
        catch (AssertInconclusiveException)
        {
            return JupiterAceSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs", "JupiterAce"));
        }
    }

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <returns>The machine, with 48 KB of RAM besides its own, so that no address of its space is empty.</returns>
    public static JupiterAceMachine MameStart(JupiterAceRoms roms)
    {
        JupiterAceMachine machine = new(roms, 48);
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
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(double seconds) => Run(
        seconds,
        picture: false,
        poke: null,
        work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));

    /// <summary>
    ///  Runs MAME from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="address">Where to write bytes in memory after four of them.</param>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(double seconds, ushort address, byte[] bytes) => Run(
        seconds,
        picture: true,
        $"{address:X4}:{Convert.ToHexString(bytes)}",
        work => PngImage.Load(Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()));

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(double seconds, bool picture, string? poke, Func<string, T> read)
    {
        string roms = Environment.GetEnvironmentVariable(Variable)
            ?? throw new InvalidOperationException($"{Variable} is not set.");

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
                System, "-ramsize", "48K", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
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
