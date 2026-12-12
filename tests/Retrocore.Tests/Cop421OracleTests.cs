// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;
using System.Diagnostics;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The COP421 against MAME: from power-on, the Lisa 2's I/O board COP (341-0064A) must run the same instructions.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>%USERPROFILE%\Retrocore\mame\mame.exe</c>) runs <c>tools\LisaCopOracle.lua</c>,
///   which traces the COP with its debugger, on the <c>lisa2</c> set in <c>RETROCORE_LISA_ROMS</c>. The test is
///   inconclusive without MAME or the ROM set.
///  </para>
///  <para>
///   Our COP runs alone, its inputs held: G at 4, L at $FF and SI high, which is what MAME's Lisa shows it through
///   start-up. Loops that wait on the timer run as many times as the clocks say, and MAME's timer phase depends on its
///   scheduler, so a run of up to 8 addresses repeated back to back counts once. The firmware tests the power switch on
///   G3 with <c>SKGBZ 3</c> at $25E, $262 and, in a loop, $276; the comparison stops where MAME's switch first reads 1,
///   the first time the test at $276 doesn't skip. Ours, its G3 held at 0, skips at every visit, so it stops at the
///   same visit by counting them.
///  </para>
/// </remarks>
[TestClass]
public class Cop421OracleTests
{
    // SKGBZ 3, and the RET it skips while the power switch reads 0.
    private const ushort PowerSwitchTest = 0x276;
    private const ushort PowerSwitchOn = 0x278;

    /// <summary>
    ///  Start-up, until MAME's power switch first reads 1: RAM clearing, the timer waits and the serial handshake.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartUpMatchesMame()
    {
        string mame = System.Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string rom = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0064a.u9f");
        if (!File.Exists(mame) || !File.Exists(rom))
        {
            Assert.Inconclusive("MAME or the Lisa 2 ROM set (RETROCORE_LISA_ROMS) is missing.");
        }

        List<ushort> mameAddresses = RunMame(mame, LisaVideoProms.Directory, seconds: 1);
        int tests = mameAddresses.Count(address => address == PowerSwitchTest);
        tests.Should().BeGreaterThan(1, "the switch reads 0 at first");
        List<ushort> expected = Collapse(mameAddresses);
        expected.Count.Should().BeGreaterThan(400, "MAME reached the power switch test");
        List<ushort> actual = Collapse(RunCop(File.ReadAllBytes(rom), tests));

        int count = Math.Min(expected.Count, actual.Count);
        for (int i = 0; i < count; i++)
        {
            if (expected[i] != actual[i])
            {
                int first = Math.Max(0, i - 8);
                string context = string.Join(
                    '\n',
                    Enumerable.Range(first, Math.Min(12, count - first))
                        .Select(j => $"{expected[j]:X3}    {actual[j]:X3}"));

                Assert.Fail($"Instruction {i} differs (MAME, then ours):\n{context}");
            }
        }

        actual.Count.Should().Be(expected.Count);
    }

    // Drops every repeat of a run of up to 8 addresses that comes straight after itself.
    private static List<ushort> Collapse(IEnumerable<ushort> addresses)
    {
        List<ushort> collapsed = [];
        foreach (ushort address in addresses)
        {
            collapsed.Add(address);
            for (int length = 1; length <= 8 && collapsed.Count >= 2 * length; length++)
            {
                int start = collapsed.Count - length;
                bool repeat = true;
                for (int i = 0; i < length && repeat; i++)
                {
                    repeat = collapsed[start + i] == collapsed[start - length + i];
                }

                if (repeat)
                {
                    collapsed.RemoveRange(start, length);
                    break;
                }
            }
        }

        return collapsed;
    }

    // The address of each instruction run, skipped ones left out as in MAME's trace, through the given number of
    // power switch tests.
    private static List<ushort> RunCop(byte[] rom, int tests)
    {
        Cop421TestPins pins = new() { GInput = 4, LInput = 0xFF, SerialInput = true };
        Cop421Processor<Cop421TestPins> cop = new(rom, pins);
        List<ushort> addresses = [];
        while (addresses.Count < 1_000_000)
        {
            if (cop.IsInstructionBoundary && !cop.Skipping)
            {
                addresses.Add((ushort)cop.ProgramCounter);
                if (cop.ProgramCounter == PowerSwitchTest && --tests == 0) { break; }
            }

            cop.Step();
        }

        return addresses;
    }

    private static List<ushort> RunMame(string mame, string roms, int seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            string[] arguments =
            [
                "lisa2", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none", "-seconds_to_run", (seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", FindTool("LisaCopOracle.lua"), "-autoboot_delay", "0"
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
            List<ushort> addresses = [];
            foreach (string line in File.ReadLines(output))
            {
                if (line.Length < 4 || line[3] != ':') { continue; }
                ushort address = ushort.Parse(line.AsSpan(0, 3), NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                if (address == PowerSwitchOn && addresses.Count > 0 && addresses[^1] == PowerSwitchTest) { break; }
                addresses.Add(address);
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
        for (DirectoryInfo? directory = new(AppContext.BaseDirectory); directory is not null; directory = directory.Parent)
        {
            string candidate = Path.Join(directory.FullName, "tools", name);
            if (File.Exists(candidate)) { return candidate; }
        }

        throw new FileNotFoundException(name);
    }
}
