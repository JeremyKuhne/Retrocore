// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The ColecoVision's ROM and MAME's instruction traces of it, for the oracle tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_COLECO_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans
///   repository's <c>RetroCore/assets/coleco-roms/extract</c>), which is also MAME's ROM path. MAME
///   (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c> in the test cache) runs <c>tools/ColecoOracle.lua</c>, which
///   traces the Z80 with its debugger. <c>RETROCORE_COLECO_MEDIA</c> names the folder of MAME's software lists unzipped
///   by list (the plans repository's <c>RetroCore/assets/coleco-media/extract</c>), for cartridges.
///  </para>
/// </remarks>
internal static class ColecoMameTraces
{
    /// <summary>
    ///  Gets the folder of ROM sets, or null.
    /// </summary>
    public static string? Directory => Environment.GetEnvironmentVariable("RETROCORE_COLECO_ROMS");

    /// <summary>
    ///  Gets the path to MAME.
    /// </summary>
    public static string Mame => Environment.GetEnvironmentVariable("RETROCORE_MAME")
        ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

    /// <summary>
    ///  Loads OS7 from MAME's <c>coleco</c> set, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static ColecoRoms LoadRomsOrSkip() => LoadRomsOrSkip("coleco", "313_10031-4005_73108a.u2");

    /// <summary>
    ///  Loads the PAL OS7 from MAME's <c>colecop</c> set, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static ColecoRoms LoadPalRomsOrSkip() => LoadRomsOrSkip("colecop", "r72114a_8317.u2");

    private static ColecoRoms LoadRomsOrSkip(string set, string rom)
    {
        string? path = Directory is { } directory ? Path.Join(directory, set, rom) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's {set} set unzipped.");
        }

        return new(File.ReadAllBytes(path));
    }

    /// <summary>
    ///  Loads a cartridge from MAME's <c>coleco</c> software list, its ROMs put together in order, or ends the test
    ///  inconclusive without it.
    /// </summary>
    /// <param name="name">The software's name, which is its zip's.</param>
    /// <param name="roms">The ROMs' names in the zip, from <c>$8000</c> up.</param>
    /// <returns>The cartridge's image.</returns>
    public static byte[] LoadCartridgeOrSkip(string name, params string[] roms)
    {
        string? media = Environment.GetEnvironmentVariable("RETROCORE_COLECO_MEDIA");
        string? path = media is null ? null : Path.Join(media, "coleco", "coleco", name + ".zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_COLECO_MEDIA to a folder with MAME's coleco software list unzipped.");
        }

        using ZipArchive zip = ZipFile.OpenRead(path);
        using MemoryStream image = new();
        foreach (string rom in roms)
        {
            using Stream stream = (zip.GetEntry(rom) ?? throw new FileNotFoundException(rom, path)).Open();
            stream.CopyTo(image);
        }

        return image.ToArray();
    }

    /// <summary>
    ///  Ends the test inconclusive without MAME.
    /// </summary>
    public static void SkipWithoutMame()
    {
        if (!File.Exists(Mame)) { Assert.Inconclusive("MAME is missing (set RETROCORE_MAME)."); }
    }

    /// <summary>
    ///  Runs MAME's ColecoVision from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <param name="cartridge">The cartridge's image, or null for none.</param>
    /// <param name="system">MAME's system: <c>coleco</c>, or <c>colecop</c> for the PAL machine.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(double seconds, byte[]? cartridge = null, string system = "coleco")
    {
        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            Run(work, seconds, output, snapshot: false, cartridge, system);
            File.Exists(output).Should().BeTrue("the Lua script traces");
            return Parse(File.ReadLines(output));
        }
        finally
        {
            System.IO.Directory.Delete(work, recursive: true);
        }
    }

    /// <summary>
    ///  Reads a Z80 trace's lines: "clocks af bc de hl ix iy sp|PC: disassembly".
    /// </summary>
    /// <param name="lines">The lines.</param>
    /// <returns>The instructions' rows.</returns>
    public static List<ColecoTraceRow> Parse(IEnumerable<string> lines)
    {
        List<ColecoTraceRow> rows = [];
        foreach (string line in lines)
        {
            // "11 0040 0000 0000 0000 ffff ffff 73b9|0003: jp   $006E"
            string[] fields = line.Split(' ', 9);
            if (!IsInstruction(fields))
            {
                continue;
            }

            rows.Add(new(
                ulong.Parse(fields[0], NumberStyles.None, CultureInfo.InvariantCulture),
                Hex(fields[1]),
                Hex(fields[2]),
                Hex(fields[3]),
                Hex(fields[4]),
                Hex(fields[5]),
                Hex(fields[6]),
                Hex(fields[7].AsSpan(0, 4)),
                Hex(fields[7].AsSpan(5, 4))));
        }

        return rows;
    }

    /// <summary>
    ///  Runs MAME's ColecoVision from power-on and takes its screen, MAME's visible area of 280 × 216 dots.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="cartridge">The cartridge's image, or null for none.</param>
    /// <param name="system">MAME's system: <c>coleco</c>, or <c>colecop</c> for the PAL machine.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(double seconds, byte[]? cartridge = null, string system = "coleco")
    {
        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            Run(work, seconds, Path.Join(work, "trace.log"), snapshot: true, cartridge, system);
            string[] snapshots = System.IO.Directory.GetFiles(work, "*.png", SearchOption.AllDirectories);
            snapshots.Should().ContainSingle("the Lua script takes one snapshot");
            return PngImage.Load(snapshots[0]);
        }
        finally
        {
            System.IO.Directory.Delete(work, recursive: true);
        }
    }

    // Runs MAME with the Lua script, leaving its trace or snapshot in the work folder.
    private static void Run(string work, double seconds, string output, bool snapshot, byte[]? cartridge, string system)
    {
        string roms = Directory ?? throw new InvalidOperationException("RETROCORE_COLECO_ROMS is not set.");
        ProcessStartInfo start = new(Mame)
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
            "-autoboot_script", FindTool("ColecoOracle.lua"), "-autoboot_delay", "0"
        ];

        foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
        if (cartridge is not null)
        {
            string image = Path.Join(work, "cartridge.col");
            File.WriteAllBytes(image, cartridge);
            start.ArgumentList.Add("-cart");
            start.ArgumentList.Add(image);
        }

        start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
        start.Environment["RETRO_OUT"] = output;
        if (snapshot) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
        using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
        process.StandardOutput.ReadToEnd();
        process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
    }

    /// <summary>
    ///  Runs a machine and traces it as MAME's trace does: each instruction's T-state count and registers before it,
    ///  leaving out the instruction an interrupt response takes the place of and a halted processor's waiting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(ColecoVisionMachine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        while (rows.Count < count)
        {
            ColecoTraceRow row = Row(machine);
            ProcessorExecutionResult result = machine.StepInstruction();
            result.Stop.Should().NotBe(StepStop.BudgetExhausted);
            if (result.Stop == StepStop.Waiting)
            {
                // Halted: MAME traces HALT once, then the interrupt's handler.
                // A frame is under 60,000 T-states, so a halt longer than one never ends.
                for (int cycles = 0; machine.Processor.IsWaiting; cycles++)
                {
                    Assert.IsLessThan(60_000, cycles, "The machine halted with no interrupt to end it.");
                    machine.StepCycle();
                }

                continue;
            }

            if (result.Stop != StepStop.InterruptEntered) { rows.Add(row); }
        }

        return rows;
    }

    /// <summary>
    ///  Compares two traces, showing the first difference in context.
    /// </summary>
    /// <param name="expected">MAME's.</param>
    /// <param name="actual">Ours.</param>
    public static void ShouldMatch(List<ColecoTraceRow> expected, List<ColecoTraceRow> actual)
    {
        int count = Math.Min(expected.Count, actual.Count);
        for (int i = 0; i < count; i++)
        {
            if (expected[i] != actual[i])
            {
                int first = Math.Max(0, i - 6);
                string context = string.Join(
                    '\n',
                    Enumerable.Range(first, Math.Min(10, count - first))
                        .Select(j => $"{expected[j]}\n{actual[j]}"));

                Assert.Fail($"Instruction {i} differs (MAME, then ours):\n{context}");
            }
        }
    }

    private static ColecoTraceRow Row(ColecoVisionMachine machine) =>
        Row(machine.Processor.CycleCount, machine.Processor.Registers);

    /// <summary>
    ///  Makes a trace row from a Z80's state before an instruction.
    /// </summary>
    /// <param name="cycles">Its T-state count.</param>
    /// <param name="registers">Its registers.</param>
    /// <returns>The row.</returns>
    internal static ColecoTraceRow Row(ulong cycles, Z80Registers registers)
    {
        return new(
            cycles,
            (ushort)((registers.A << 8) | registers.F),
            (ushort)((registers.B << 8) | registers.C),
            (ushort)((registers.D << 8) | registers.E),
            (ushort)((registers.H << 8) | registers.L),
            registers.IX,
            registers.IY,
            registers.SP,
            registers.PC);
    }

    private static ushort Hex(ReadOnlySpan<char> text) =>
        ushort.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);

    // An instruction row's eighth field is "sp|PC:".
    private static bool IsInstruction(string[] fields) =>
        fields.Length >= 8 && fields[7].Length >= 10 && fields[7][4] == '|' && fields[7][9] == ':';

    /// <summary>
    ///  Finds a file in the repository's <c>tools</c> folder from the test's output folder.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its path.</returns>
    internal static string FindTool(string name)
    {
        DirectoryInfo? directory = new(AppContext.BaseDirectory);
        for (; directory is not null; directory = directory.Parent)
        {
            string candidate = Path.Join(directory.FullName, "tools", name);
            if (File.Exists(candidate)) { return candidate; }
        }

        throw new FileNotFoundException(name);
    }
}
