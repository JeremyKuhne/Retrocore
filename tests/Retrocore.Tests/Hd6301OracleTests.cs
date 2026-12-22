// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The HD6301V1 microcomputer against MAME's trace of the Atari ST's keyboard.
/// </summary>
/// <remarks>
///  <c>RETROCORE_ATARIST_ROMS</c> names a folder with MAME's ST sets unzipped, beside MAME's own <c>mame</c> folder.
/// </remarks>
[TestClass]
public class Hd6301OracleTests
{
    /// <summary>
    ///  The ST keyboard's firmware, with nothing pressed or moved, runs as MAME's does from the keyboard's power-on
    ///  to its first read of the counter: the same instructions, cycles and registers.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Two things differ. The wait for the receiver's wake-up ends at once here, as the
    ///   receiver counts its ten 1s from when it was enabled (MC6801 Reference Manual, 6.5.1); MAME counts them from
    ///   when WU was set. And MAME counts the timer from the first instruction and reads it as of the instruction's
    ///   start, where here it runs from the reset and is read in the cycle that reads it.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void StKeyboardMatchesMame()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_ATARIST_ROMS");
        string? rom = directory is null ? null : Path.Join(directory, "st", "keyboard.u1");
        if (directory is null || !File.Exists(rom))
        {
            Assert.Inconclusive("Set RETROCORE_ATARIST_ROMS to a folder with MAME's Atari ST sets unzipped.");
            return;
        }

        List<AdamTraceRow> expected = TraceMame(directory, seconds: 0.3);
        M6801TestPins pins = new();
        Array.Fill(pins.Inputs, (byte)0xFF);
        pins.Inputs[4] = 0xF0;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(
            new RamBus(new byte[0x10000]),
            pins,
            File.ReadAllBytes(rom),
            M6800Model.Hd6301V1);

        mcu.Reset();
        List<AdamTraceRow> actual = SkipWakeUp(AdamMameTraces.Trace(mcu, expected.Count));
        expected = SkipWakeUp(expected);
        int index = 0;
        while (index < Math.Min(expected.Count, actual.Count) && actual[index] == expected[index]) { index++; }
        index.Should().BeGreaterThan(23_000, "the ROM's checksum and the RAM's test run before it");
        expected[index - 1].PC.Should().Be(0xF129, "the traces part at the first LDD $09, which reads the counter");
    }

    // The firmware's wait for the receiver's wake-up to end, from the TIM at $F043 to the BNE at $F046, is left out, and
    // the rows after it count their cycles from its end.
    private static List<AdamTraceRow> SkipWakeUp(List<AdamTraceRow> rows)
    {
        int start = rows.FindIndex(row => row.PC == 0xF043);
        int end = rows.FindIndex(start, row => row.PC is not (0xF043 or 0xF046));
        ulong cycles = rows[end].Cycles - rows[start].Cycles;
        return [.. rows.Take(start), .. rows.Skip(end).Select(row => row with { Cycles = row.Cycles - cycles })];
    }

    private static List<AdamTraceRow> TraceMame(string roms, double seconds)
    {
        ColecoMameTraces.SkipWithoutMame();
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
                "st", "-rompath", Path.Join(Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(roms)), "mame"),
                "-cfg_directory", work, "-nvram_directory", work, "-video", "none", "-sound", "none", "-nothrottle",
                "-skip_gameinfo", "-debug", "-debugger", "none", "-seconds_to_run", "5",
                "-autoboot_script", ColecoMameTraces.FindTool("AdamOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_CPU"] = ":ikbd:cpu";
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = output;
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            process.StandardOutput.ReadToEnd();
            process.WaitForExit(120_000).Should().BeTrue("MAME finishes");

            // MAME starts the keyboard, resets it within its first instructions, and starts it again.
            List<string> lines = [.. File.ReadLines(output)];
            int first = lines.FindLastIndex(line => line.StartsWith("0 ", StringComparison.Ordinal));
            return AdamMameTraces.Parse(lines.Skip(first));
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }
}
