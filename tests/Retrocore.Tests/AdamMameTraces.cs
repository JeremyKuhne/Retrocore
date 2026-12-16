// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Cpu.M6800;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's 6801 ROMs and MAME's instruction traces of them, for the oracle tests.
/// </summary>
/// <remarks>
///  <c>RETROCORE_COLECO_ROMS</c> names the folder of MAME's sets unzipped by set (the plans repository's
///  <c>RetroCore/assets/coleco-roms/extract</c>); MAME runs the Adam from its sibling <c>mame-rev57</c>, the ROM
///  path with the SmartWriter revision the Adam's own tests use. MAME (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c>
///  in the test cache) runs <c>tools/AdamOracle.lua</c>, which traces one 6801 with its debugger.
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
    public static List<AdamTraceRow> Trace(string cpu, double seconds)
    {
        ColecoMameTraces.SkipWithoutMame();
        string extract = ColecoMameTraces.Directory ?? throw new InvalidOperationException("RETROCORE_COLECO_ROMS is not set.");
        string roms = Path.Join(Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(extract)), "mame-rev57");

        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            ProcessStartInfo start = new(ColecoMameTraces.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true
            };

            string[] arguments =
            [
                "adam", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo", "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", ColecoMameTraces.FindTool("AdamOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_CPU"] = cpu;
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = output;
            using (Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start."))
            {
                process.StandardOutput.ReadToEnd();
                process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            }

            File.Exists(output).Should().BeTrue("the Lua script traces");
            return Parse(File.ReadLines(output));
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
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

            ulong cycles = mcu.CycleCount - start;
            mcu.StepCycle();
            if (!mcu.Processor.LastCycle.IsOpcodeFetch)
            {
                // An interrupt's response, or a wait.
                continue;
            }

            M6800Registers r = mcu.Processor.Registers;
            rows.Add(new(cycles, r.A, r.B, r.X, r.S, r.CC, (ushort)mcu.Processor.LastCycle.Address));
        }

        return rows;
    }

    private static ushort Hex(ReadOnlySpan<char> text) =>
        ushort.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
}
