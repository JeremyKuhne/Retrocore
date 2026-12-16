// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The instruction traces of the Lisa's COPs and floppy disk controller from MAME, for the oracle tests.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>%USERPROFILE%\Retrocore\mame\mame.exe</c>) runs <c>tools\LisaOracle.lua</c>
///   on the <c>lisa2</c> set in <c>RETROCORE_LISA_ROMS</c>, which traces both COPs and the floppy disk controller's
///   6504 with its debugger.
///  </para>
/// </remarks>
internal static class LisaMameTraces
{
    /// <summary>
    ///  Gets the path to MAME.
    /// </summary>
    public static string Mame => Environment.GetEnvironmentVariable("RETROCORE_MAME")
        ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

    /// <summary>
    ///  Gets the path to the COPs' firmware in the <c>lisa2</c> set.
    /// </summary>
    public static string Rom => Path.Join(LisaVideoProms.Directory, "lisa2", "341-0064a.u9f");

    /// <summary>
    ///  Loads the COPs' firmware, or ends the test inconclusive without MAME or the sets it runs.
    /// </summary>
    /// <returns>The firmware.</returns>
    public static byte[] LoadRomOrSkip()
    {
        SkipWithoutMame();
        return File.ReadAllBytes(Rom);
    }

    /// <summary>
    ///  Gets the path to the floppy disk controller's ROM in the <c>lisa2fdc</c> set.
    /// </summary>
    public static string FloppyRom => Path.Join(LisaVideoProms.Directory, "lisa2fdc", "341-0290-b");

    /// <summary>
    ///  Loads the floppy disk controller's ROM, or ends the test inconclusive without MAME or the sets it runs.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static byte[] LoadFloppyRomOrSkip()
    {
        SkipWithoutMame();
        return File.ReadAllBytes(FloppyRom);
    }

    /// <summary>
    ///  Runs MAME's Lisa 2 from power-up and traces both COPs and the floppy disk controller.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <returns>The address of each instruction each processor ran, skipped ones left out.</returns>
    public static (List<ushort> Io, List<ushort> Keyboard, List<ushort> Floppy) RunMame(int seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            Run(work, seconds, main: false);
            return (Read(Path.Join(work, "io.log")), Read(Path.Join(work, "keyboard.log")), Read(Path.Join(work, "floppy.log")));
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }

        static List<ushort> Read(string path)
        {
            List<ushort> addresses = [];
            foreach (string line in File.ReadLines(path))
            {
                int colon = line.IndexOf(':', StringComparison.Ordinal);
                if (colon is < 3 or > 4) { continue; }
                addresses.Add(
                    ushort.Parse(line.AsSpan(0, colon), NumberStyles.HexNumber, CultureInfo.InvariantCulture));
            }

            return addresses;
        }
    }

    /// <summary>
    ///  Runs MAME's Lisa 2 from power-up and traces the 68000.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <returns>
    ///  The address of each instruction the 68000 ran, skipped ones left out, with the 68000's clocks when it started.
    /// </returns>
    public static List<(uint Address, ulong Clocks)> RunMameMain(int seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            Run(work, seconds, main: true);
            List<(uint Address, ulong Clocks)> instructions = [];
            foreach (string line in File.ReadLines(Path.Join(work, "main.log")))
            {
                // "36 FE00F6: move.w ...", or a note such as "   (interrupted at FE0DA2, IRQ 64)".
                int space = line.IndexOf(' ', StringComparison.Ordinal);
                if (space <= 0 || line.Length < space + 8 || line[space + 7] != ':') { continue; }
                instructions.Add((
                    uint.Parse(line.AsSpan(space + 1, 6), NumberStyles.HexNumber, CultureInfo.InvariantCulture),
                    ulong.Parse(line.AsSpan(0, space), NumberStyles.None, CultureInfo.InvariantCulture)));
            }

            return instructions;
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    // Runs MAME with the Lua script, leaving the traces in the work folder.
    private static void Run(string work, int seconds, bool main)
    {
        string output = Path.Join(work, "io.log");
        string keyboard = Path.Join(work, "keyboard.log");
        string floppy = Path.Join(work, "floppy.log");
        ProcessStartInfo start = new(Mame)
        {
            WorkingDirectory = work,
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };

        string[] arguments =
        [
            "lisa2", "-rompath", LisaVideoProms.Directory, "-cfg_directory", work, "-nvram_directory", work,
            "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
            "-debug", "-debugger", "none", "-seconds_to_run", (seconds + 5).ToString(CultureInfo.InvariantCulture),
            "-autoboot_script", FindTool("LisaOracle.lua"), "-autoboot_delay", "0"
        ];

        foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
        start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
        start.Environment["RETRO_OUT"] = output;
        start.Environment["RETRO_KEYBOARD_OUT"] = keyboard;
        start.Environment["RETRO_FLOPPY_OUT"] = floppy;
        if (main) { start.Environment["RETRO_MAIN_OUT"] = Path.Join(work, "main.log"); }
        using (Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start."))
        {
            process.StandardOutput.ReadToEnd();
            process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
        }

        File.Exists(output).Should().BeTrue("the Lua script traces");
        File.Exists(keyboard).Should().BeTrue("the Lua script traces");
        File.Exists(floppy).Should().BeTrue("the Lua script traces");
        if (main) { File.Exists(Path.Join(work, "main.log")).Should().BeTrue("the Lua script traces"); }
    }

    /// <summary>
    ///  Cuts a trace before the first time <paramref name="from"/> goes on to <paramref name="to"/>.
    /// </summary>
    /// <param name="addresses">The trace.</param>
    /// <param name="from">The instruction.</param>
    /// <param name="to">The instruction after it that marks the cut.</param>
    /// <returns>The trace up to and including that <paramref name="from"/>.</returns>
    public static List<ushort> CutBefore(List<ushort> addresses, ushort from, ushort to)
    {
        for (int i = 1; i < addresses.Count; i++)
        {
            if (addresses[i] == to && addresses[i - 1] == from)
            {
                return addresses[..i];
            }
        }

        Assert.Fail($"MAME's trace never goes from ${from:X3} to ${to:X3}.");
        return addresses;
    }

    /// <summary>
    ///  Drops every repeat of a run of up to 8 addresses that comes straight after itself, as loops that wait on a
    ///  timer run as many times as the clocks say.
    /// </summary>
    /// <param name="addresses">The trace.</param>
    /// <returns>The collapsed trace.</returns>
    public static List<ushort> Collapse(IEnumerable<ushort> addresses)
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

    /// <summary>
    ///  Compares two collapsed traces, showing the first difference in context.
    /// </summary>
    /// <param name="expected">MAME's.</param>
    /// <param name="actual">Ours.</param>
    public static void ShouldMatch(List<ushort> expected, List<ushort> actual)
    {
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

    // MAME's lisa2 needs both sets, the machine's and the floppy disk controller's.
    private static void SkipWithoutMame()
    {
        if (!File.Exists(Mame) || !File.Exists(Rom) || !File.Exists(FloppyRom))
        {
            Assert.Inconclusive("MAME or the Lisa 2 ROM sets (lisa2, lisa2fdc in RETROCORE_LISA_ROMS) are missing.");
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
