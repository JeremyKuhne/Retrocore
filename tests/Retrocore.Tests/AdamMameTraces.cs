// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using Retrocore.Cpu.M6800;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's 6801 ROMs and MAME's instruction traces of them, for the oracle tests.
/// </summary>
/// <remarks>
///  <c>RETROCORE_COLECO_ROMS</c> names the folder of MAME's sets unzipped by set (the plans repository's
///  <c>RetroCore/assets/coleco-roms/extract</c>); MAME runs the Adam from its sibling <c>mame-rev57</c>, the ROM
///  path with the SmartWriter revision the Adam's own tests use. MAME (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c>
///  in the test cache) runs <c>tools/AdamOracle.lua</c>, which traces one processor with its debugger or takes the
///  screen.
/// </remarks>
internal static class AdamMameTraces
{
    /// <summary>
    ///  Loads a 6801's ROM from a set, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="set">The set, such as <c>adam_kb</c>.</param>
    /// <param name="file">The ROM's file in it.</param>
    /// <returns>The ROM.</returns>
    public static byte[] LoadRomOrSkip(string set, string file)
    {
        string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, set, file) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_COLECO_ROMS to a folder with MAME's Adam sets unzipped.");
        }

        return File.ReadAllBytes(path);
    }

    /// <summary>
    ///  Runs MAME's Adam from power-on and traces one 6801.
    /// </summary>
    /// <param name="cpu">The processor's tag, such as <c>:net1:kb:u2</c>.</param>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <returns>Each instruction's cycle count and registers before it.</returns>
    public static List<AdamTraceRow> Trace(string cpu, double seconds) =>
        Parse(RunTrace(cpu, seconds, onlyKeyboard: false));

    /// <summary>
    ///  Runs MAME's Adam from power-on, with only the keyboard on ADAMnet and only the memory expander in the
    ///  expansion slots, and traces its Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <returns>Each instruction's T-state count and registers before it.</returns>
    public static List<ColecoTraceRow> TraceZ80(double seconds) =>
        ColecoMameTraces.Parse(RunTrace(":u1", seconds, onlyKeyboard: true));

    /// <summary>
    ///  Runs MAME's Adam from power-on, with only the keyboard on ADAMnet (and the Digital Data Pack drive, with a
    ///  pack, and both disk drives, with a disk) and only the memory expander in the expansion slots, and takes its
    ///  screen, MAME's visible area of 280 × 216 dots.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="text">Text to type with MAME's natural keyboard, or null for none.</param>
    /// <param name="typeAt">The emulated second to start typing at.</param>
    /// <param name="dataPack">A <c>.ddp</c> image for the first drive, or null for no drive.</param>
    /// <param name="disk">A <c>.dsk</c> image for a disk drive, or null for no disk drives.</param>
    /// <param name="secondDrive">Whether the disk goes in the second disk drive rather than the first.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(
        double seconds,
        string? text = null,
        double typeAt = 10,
        string? dataPack = null,
        string? disk = null,
        bool secondDrive = false)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            Run(
                work,
                ":u1",
                seconds,
                Path.Join(work, "trace.log"),
                snapshot: true,
                onlyKeyboard: true,
                text,
                typeAt,
                dataPack,
                disk,
                secondDrive);

            string[] snapshots = Directory.GetFiles(work, "*.png", SearchOption.AllDirectories);
            snapshots.Should().ContainSingle("the Lua script takes one snapshot");
            return PngImage.Load(snapshots[0]);
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    // Runs MAME with the Lua script tracing one processor and returns the trace's lines.
    private static string[] RunTrace(string cpu, double seconds, bool onlyKeyboard)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            Run(work, cpu, seconds, output, snapshot: false, onlyKeyboard, text: null, typeAt: 0);
            File.Exists(output).Should().BeTrue("the Lua script traces");
            return File.ReadAllLines(output);
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    // Runs MAME with the Lua script, leaving its trace or snapshot in the work folder.
    private static void Run(
        string work,
        string cpu,
        double seconds,
        string output,
        bool snapshot,
        bool onlyKeyboard,
        string? text,
        double typeAt,
        string? dataPack = null,
        string? disk = null,
        bool secondDrive = false)
    {
        ColecoMameTraces.SkipWithoutMame();
        string extract = ColecoMameTraces.Directory ?? throw new InvalidOperationException("RETROCORE_COLECO_ROMS is not set.");
        string roms = Path.Join(Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(extract)), "mame-rev57");
        ProcessStartInfo start = new(ColecoMameTraces.Mame)
        {
            WorkingDirectory = work,
            UseShellExecute = false,
            RedirectStandardOutput = true
        };

        string[] arguments =
        [
            "adam", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
            "-snapshot_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
            "-debug", "-debugger", "none",
            "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
            "-autoboot_script", ColecoMameTraces.FindTool("AdamOracle.lua"), "-autoboot_delay", "0"
        ];

        foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
        if (onlyKeyboard)
        {
            // The printer and drives off ADAMnet, and the left expansion slot (the modem) empty; the right keeps its
            // memory expander, as ours has it.
            foreach (string slot in (string[])["-net2", "-net3", "-net4", "-net5", "-slot1"])
            {
                bool keep = (slot == "-net3" && dataPack is not null)
                    || (slot is "-net4" or "-net5" && disk is not null);

                if (keep) { continue; }

                start.ArgumentList.Add(slot);
                start.ArgumentList.Add(string.Empty);
            }
        }

        if (dataPack is not null)
        {
            start.ArgumentList.Add("-cass1");
            start.ArgumentList.Add(dataPack);
        }

        if (disk is not null)
        {
            start.ArgumentList.Add(secondDrive ? "-flop2" : "-flop1");
            start.ArgumentList.Add(disk);
        }

        start.Environment["RETRO_CPU"] = cpu;
        start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
        start.Environment["RETRO_OUT"] = output;
        if (snapshot) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
        if (text is not null)
        {
            start.Environment["RETRO_TYPE"] = text;
            start.Environment["RETRO_TYPE_AT"] = typeAt.ToString(CultureInfo.InvariantCulture);
        }

        using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
        process.StandardOutput.ReadToEnd();
        process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
    }

    /// <summary>
    ///  Reads a trace's lines: "cycles a b x s cc|PC: disassembly". The trace ends where the 6801 was reset again
    ///  (its cycles start over), as the Adam's master resets the network's devices.
    /// </summary>
    /// <param name="lines">The lines.</param>
    /// <returns>The rows.</returns>
    public static List<AdamTraceRow> Parse(IEnumerable<string> lines)
    {
        List<AdamTraceRow> rows = [];
        foreach (string line in lines)
        {
            int bar = line.IndexOf('|', StringComparison.Ordinal);
            if (bar < 0 || line.Length < bar + 5) { continue; }
            string[] fields = line[..bar].Split(' ');
            if (fields.Length != 6) { continue; }
            ulong cycles = ulong.Parse(fields[0], NumberStyles.None, CultureInfo.InvariantCulture);
            if (rows.Count > 0 && cycles < rows[^1].Cycles)
            {
                break;
            }

            rows.Add(new(
                cycles,
                (byte)Hex(fields[1]),
                (byte)Hex(fields[2]),
                Hex(fields[3]),
                Hex(fields[4]),
                (byte)Hex(fields[5]),
                Hex(line.AsSpan(bar + 1, 4))));
        }

        return rows;
    }

    /// <summary>
    ///  Runs a microcomputer from reset and traces it as MAME does: each instruction's cycles from the first
    ///  instruction and its registers before it. An interrupt's response counts toward the next instruction.
    /// </summary>
    /// <typeparam name="TBus">The external bus.</typeparam>
    /// <typeparam name="TPins">The pins.</typeparam>
    /// <param name="mcu">The microcomputer, reset.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<AdamTraceRow> Trace<TBus, TPins>(M6801Microcomputer<TBus, TPins> mcu, int count)
        where TBus : IBus<ushort, byte>
        where TPins : IM6801Pins
    {
        while (!mcu.Processor.IsInstructionBoundary || mcu.Processor.IsResetting)
        {
            mcu.StepCycle();
        }

        ulong start = mcu.CycleCount;
        List<AdamTraceRow> rows = [];
        while (rows.Count < count)
        {
            while (!mcu.Processor.IsInstructionBoundary)
            {
                mcu.StepCycle();
            }

            // An HD6301V1 can finish an instruction in the cycle that fetches it.
            ulong cycles = mcu.CycleCount - start;
            M6800Registers r = mcu.Processor.Registers;
            mcu.StepCycle();
            if (!mcu.Processor.LastCycle.IsOpcodeFetch)
            {
                // An interrupt's response, or a wait.
                continue;
            }

            rows.Add(new(cycles, r.A, r.B, r.X, r.S, r.CC, (ushort)mcu.Processor.LastCycle.Address));
        }

        return rows;
    }

    /// <summary>
    ///  Loads the Adam's ROMs from MAME's <c>adam</c> and <c>adam_kb</c> sets, and <c>adam_ddp</c>, <c>adam_fdc</c>
    ///  and <c>adam_prn</c> when asked, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="dataPack">
    ///  Whether to keep the Digital Data Pack controller's; without it the Adam has no Data Pack drive, as the
    ///  keyboard-only oracle runs MAME with <c>-net3 ""</c>.
    /// </param>
    /// <param name="disk">
    ///  Whether to keep the disk drives'; without it the Adam has no disk drives, as the keyboard-only oracle runs MAME
    ///  with <c>-net4 ""</c> and <c>-net5 ""</c>.
    /// </param>
    /// <param name="printer">
    ///  Whether to keep the printer's; without it the Adam has no printer, as the keyboard-only oracle runs MAME with
    ///  <c>-net2 ""</c>.
    /// </param>
    /// <returns>The ROMs.</returns>
    public static AdamRoms LoadAdamRomsOrSkip(bool dataPack = false, bool disk = false, bool printer = false)
    {
        return AdamRoms.Load(RomDirectoryOrSkip(dataPack, disk, printer)).Keeping(dataPack, disk, printer);
    }

    /// <summary>
    ///  Loads the Adam's ROMs as <see cref="LoadAdamRomsOrSkip"/> does when MAME's sets are there, and otherwise builds
    ///  them from the SDK's sources, which are byte-identical to the dumps.
    /// </summary>
    /// <param name="dataPack">Whether to keep the Digital Data Pack controller's.</param>
    /// <param name="disk">Whether to keep the disk drives'.</param>
    /// <param name="printer">Whether to keep the printer's.</param>
    /// <returns>The ROMs.</returns>
    public static AdamRoms LoadAdamRoms(bool dataPack = false, bool disk = false, bool printer = false)
    {
        string? directory = ColecoMameTraces.Directory;
        bool dumps = directory is not null
            && Has("adam", "os7.u2")
            && Has("adam_kb", "keyboard.u2")
            && (!dataPack || Has("adam_ddp", "tape rev a 8865.u24"))
            && (!disk || Has("adam_fdc", "adam disk u10 ad 31 rev a 09-27-84.u10"))
            && (!printer || Has("adam_prn", "printer.u2"));

        AdamRoms roms = directory is not null && dumps
            ? AdamRoms.Load(directory)
            : ColecoSdkModules.BuildAdamRoms(Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"));

        return roms.Keeping(dataPack, disk, printer);

        bool Has(string set, string file)
        {
            return File.Exists(Path.Join(directory, set, file));
        }
    }

    /// <summary>
    ///  Unzips a data pack from MAME's <c>adam_cass</c> software list (in <c>RETROCORE_COLECO_MEDIA</c>) into a file
    ///  for MAME to open, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The software's name, which is its zip's.</param>
    /// <param name="file">The image's name in the zip.</param>
    /// <returns>The file, for the caller to delete.</returns>
    public static string ExtractDataPackOrSkip(string name, string file) => ExtractOrSkip("adam_cass", name, file);

    /// <summary>
    ///  Unzips a disk from MAME's <c>adam_flop</c> software list (in <c>RETROCORE_COLECO_MEDIA</c>) into a file for
    ///  MAME to open, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The software's name, which is its zip's.</param>
    /// <param name="file">The image's name in the zip.</param>
    /// <returns>The file, for the caller to delete.</returns>
    public static string ExtractDiskOrSkip(string name, string file) => ExtractOrSkip("adam_flop", name, file);

    // Unzips an image from a software list's zip into a temporary file with the image's extension.
    private static string ExtractOrSkip(string list, string name, string file)
    {
        string? media = Environment.GetEnvironmentVariable("RETROCORE_COLECO_MEDIA");
        string? path = media is null ? null : Path.Join(media, list, list, name + ".zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_MEDIA to a folder with MAME's {list} software list unzipped.");
        }

        using ZipArchive zip = ZipFile.OpenRead(path);
        string image = Path.Join(Path.GetTempPath(), $"retrocore-{name}-{Guid.NewGuid():N}{Path.GetExtension(file)}");
        using Stream stream = (zip.GetEntry(file) ?? throw new FileNotFoundException(file, path)).Open();
        using FileStream output = File.Create(image);
        stream.CopyTo(output);
        return image;
    }

    /// <summary>
    ///  Gets the folder MAME's <c>adam</c> and <c>adam_kb</c> sets are unzipped in, with <c>adam_ddp</c>,
    ///  <c>adam_fdc</c> and <c>adam_prn</c> when asked, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="dataPack">Whether the Digital Data Pack controller's set is needed too.</param>
    /// <param name="disk">Whether the disk drives' set is needed too.</param>
    /// <param name="printer">Whether the printer's set is needed too.</param>
    /// <returns>The folder.</returns>
    public static string RomDirectoryOrSkip(bool dataPack = false, bool disk = false, bool printer = false)
    {
        LoadRomOrSkip("adam", "os7.u2");
        LoadRomOrSkip("adam_kb", "keyboard.u2");
        if (dataPack) { LoadRomOrSkip("adam_ddp", "tape rev a 8865.u24"); }
        if (disk) { LoadRomOrSkip("adam_fdc", "adam disk u10 ad 31 rev a 09-27-84.u10"); }
        if (printer) { LoadRomOrSkip("adam_prn", "printer.u2"); }
        return ColecoMameTraces.Directory ?? throw new InvalidOperationException("The dumps were found without a folder.");
    }

    /// <summary>
    ///  Runs an Adam and traces its Z80 as MAME does: each instruction's T-states before it and its registers;
    ///  interrupt responses and halted T-states make no rows.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(AdamMachine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        while (rows.Count < count)
        {
            ColecoTraceRow row = ColecoMameTraces.Row(machine.Processor.CycleCount, machine.Processor.Registers);
            ProcessorExecutionResult result = machine.StepInstruction();
            result.Stop.Should().NotBe(StepStop.BudgetExhausted);
            if (result.Stop == StepStop.Waiting)
            {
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

    private static ushort Hex(ReadOnlySpan<char> text) =>
        ushort.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
}
