// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K's ROM against MAME's <c>mac128k</c>: from reset the 68000 must run the same instructions.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c> in the test cache) runs <c>tools/MacOracle.lua</c>, which
///   traces the processor with its debugger. The test is inconclusive without MAME or the ROM (<see cref="MacRoms"/>).
///  </para>
///  <para>
///   The two are compared up to where the ROM first lets interrupts in, at <c>$400460</c>, some 928,000 instructions
///   in: past the ROM's checksum, the memory test, the boot beep, the real-time clock and the drivers' set-up. Only the
///   addresses are compared, and not those of the beep's waits for vertical blanking: MAME's 68000 doesn't wait for
///   the board's memory slots, so its program runs faster than ours, and once interrupts are on they fall between
///   different instructions.
///  </para>
/// </remarks>
[TestClass]
public class MacOracleTests
{
    private const uint InterruptsOn = 0x40_0460;

    // The beep's wait for the VIA's vertical blanking flag.
    private const uint BlankWaitStart = 0x40_0252;
    private const uint BlankWaitEnd = 0x40_0258;

    private static string Mame => Environment.GetEnvironmentVariable("RETROCORE_MAME")
        ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

    /// <summary>
    ///  From reset to the first interrupts.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartUpMatchesMame()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac128K);
        if (!File.Exists(Mame)) { Assert.Inconclusive("MAME is missing (RETROCORE_MAME)."); }

        List<uint> expected = [.. Trace(seconds: 2).Where(Counts)];
        int end = expected.IndexOf(InterruptsOn);
        end.Should().BeGreaterThan(900_000, "MAME's ROM let interrupts in");
        expected = expected[..(end + 1)];

        List<uint> actual = [];
        while (actual.Count < expected.Count && machine.Clock < 4 * MacintoshMachine.ClocksPerSecond)
        {
            machine.Step();
            if (!machine.Processor.IsInstructionBoundary) { continue; }
            uint address = machine.Processor.Registers.ProgramCounter;
            if (Counts(address)) { actual.Add(address); }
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

    private static bool Counts(uint address) => address is < BlankWaitStart or > BlankWaitEnd;

    // Runs MAME from power-up; returns the address of each instruction.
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
                "mac128k", "-rompath", MacRoms.Directory, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none", "-seconds_to_run", "8",
                "-autoboot_script", FindTool("MacOracle.lua"), "-autoboot_delay", "0"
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
                // "14979129 400460: move    #$2000, SR", or a note about an exception.
                string[] fields = line.Split(' ', 3);
                if (fields.Length < 3 || fields[1].Length != 7 || fields[1][6] != ':') { continue; }
                addresses.Add(uint.Parse(fields[1].AsSpan(0, 6), NumberStyles.HexNumber, CultureInfo.InvariantCulture));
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
