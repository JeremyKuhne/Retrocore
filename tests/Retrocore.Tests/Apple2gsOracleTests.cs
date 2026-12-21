// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's ROM 01 against MAME's <c>apple2gsr1</c>: from reset the 65C816 must run the same instructions.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c> in the test cache) runs <c>tools/Apple2gsOracle.lua</c>,
///   which traces the processor with its debugger. The test is inconclusive without MAME or the ROM
///   (<see cref="Apple2gsRoms"/>).
///  </para>
///  <para>
///   The two are compared up to where the ROM first looks for a drive on the disk port, at <c>$FF64E2</c>: MAME's
///   machine has drives and ours none. That is some 630,000 instructions. Only the addresses are compared, and not
///   those of the ROM's waits for the keyboard microcontroller, whose lengths follow its pace, or a block move's
///   repeats, which MAME traces and we do not. MAME starts with the stack pointer at <c>$01FF</c>, where the reset
///   sequence's three stack cycles leave ours at <c>$01FC</c>, and reads <c>$80</c> from the Speed register after its
///   reset, where the Hardware Reference's second chapter has it cleared.
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsOracleTests
{
    private const uint FirstDriveCheck = 0xFF_64E2;

    private static string Mame => Environment.GetEnvironmentVariable("RETROCORE_MAME")
        ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

    /// <summary>
    ///  From reset to the first look for a drive, on a machine with no expansion card.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Rom01StartUpMatchesMame()
    {
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, Apple2gsRoms.LoadOrSkip(Apple2gsRoms.Rom01));
        if (!File.Exists(Mame)) { Assert.Inconclusive("MAME is missing (RETROCORE_MAME)."); }

        List<uint> expected = [];
        foreach (uint address in Trace(seconds: 2.5)) { Add(expected, address); }
        int end = expected.IndexOf(FirstDriveCheck);
        end.Should().BeGreaterThan(600_000, "MAME's ROM reached the disk port");
        expected = expected[..(end + 1)];

        List<uint> actual = [];
        for (int clocks = 0; actual.Count < expected.Count && clocks < 20_000_000; clocks++)
        {
            if (machine.Cpu.IsInstructionBoundary) { Add(actual, machine.Cpu.ProgramCounter); }
            machine.StepCycle();
        }

        actual.Count.Should().Be(expected.Count, "ours ran as far");
        for (int i = 0; i < expected.Count; i++)
        {
            if (actual[i] == expected[i]) { continue; }
            int first = Math.Max(0, i - 8);
            string context = string.Join(
                '\n',
                Enumerable.Range(first, Math.Min(12, expected.Count - first))
                    .Select(j => $"{expected[j]:X6}    {actual[j]:X6}"));

            Assert.Fail($"Instruction {i} differs (MAME, then ours):\n{context}");
        }
    }

    // Adds an instruction's address unless it repeats the last or is in one of the ROM's loops that wait for the
    // keyboard microcontroller to take or give a byte.
    private static void Add(List<uint> addresses, uint address)
    {
        bool waits = address is (>= 0xFF_83E4 and <= 0xFF_83EC)
            or (>= 0xFF_8446 and <= 0xFF_844F)
            or (>= 0xFF_8501 and <= 0xFF_850C)
            or (>= 0xFF_8515 and <= 0xFF_8520);

        if (!waits && (addresses.Count == 0 || addresses[^1] != address)) { addresses.Add(address); }
    }

    // Runs MAME from power-up; returns the 24-bit address of each instruction.
    private static List<uint> Trace(double seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "main.log");
            ProcessStartInfo start = new(Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true
            };

            string[] arguments =
            [
                "apple2gsr1", "-rompath", Apple2gsRoms.Directory, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none", "-seconds_to_run", "8", "-ramsize", "256K",
                "-autoboot_script", FindTool("Apple2gsOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = output;
            using (Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start."))
            {
                process.StandardOutput.ReadToEnd();
                process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            }

            File.Exists(output).Should().BeTrue("the Lua script traces");
            List<uint> addresses = [];
            foreach (string line in File.ReadLines(output))
            {
                // "166763 3f00 176f 0000 01e4 0000 25 FF:8504: lda DATAREG", or a note about an interrupt.
                string[] fields = line.Split(' ', 9);
                if (fields.Length < 8 || fields[7].Length != 8 || fields[7][2] != ':') { continue; }
                addresses.Add(
                    uint.Parse(fields[7].AsSpan(0, 2), NumberStyles.HexNumber, CultureInfo.InvariantCulture) << 16
                        | uint.Parse(fields[7].AsSpan(3, 4), NumberStyles.HexNumber, CultureInfo.InvariantCulture));
            }

            return addresses;
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static string FindTool(string name)
    {
        for (DirectoryInfo? folder = new(AppContext.BaseDirectory); folder is not null; folder = folder.Parent)
        {
            string candidate = Path.Join(folder.FullName, "tools", name);
            if (File.Exists(candidate)) { return candidate; }
        }

        throw new FileNotFoundException(name);
    }
}
