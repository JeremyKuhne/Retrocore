// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using System.Diagnostics;
using System.Globalization;
// An instruction's address with the registers before it; the B flag is left out, since MAME shows it set.
using Row = (ushort Pc, byte A, byte X, byte Y, byte P, byte S);

namespace Retrocore.Tests;

/// <summary>
///  The Apple III against MAME: from power-on, the boot ROM must run the same instructions with the same registers.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>%USERPROFILE%\Retrocore\mame\mame.exe</c>) runs <c>tools\Apple3Oracle.lua</c>,
///   which traces with its debugger. The tests are inconclusive without MAME or the ROM set.
///  </para>
///  <para>
///   Some things differ by nature, so the comparison allows for them. Loops that wait on the video beam or a timer
///   run as many times as the clocks say, and the clocks differ (our lines are the manual's 912 dots, MAME's 910),
///   so a loop repeated back to back counts once, as MAME's own trace collapses loops. A register that samples the
///   beam is masked. And the comparison stops where the ROM first asks the disk whether it spins: MAME's empty
///   drive is silent, while ours, like a real one, reads noise.
///  </para>
/// </remarks>
[TestClass]
public class Apple3OracleTests
{
    // F12B checks whether the drive spins; F12D is its first read of the data latch.
    private const ushort DriveCheck = 0xF12D;

    /// <summary>
    ///  The diagnostics, from power-on to the first disk access: RAM, ROM checksum, VIAs, serial port, keyboard,
    ///  character RAM and the screen.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void DiagnosticsMatchMame()
    {
        (string mame, string roms) = RequireMame();
        List<Row> expected = Collapse(WithoutRamp(RunMame(mame, roms, seconds: 1).Select(Normalize)));
        List<Row> actual = Collapse(WithoutRamp(RunMachine().Select(Normalize)));
        expected.Count.Should().BeGreaterThan(10_000, "MAME reached the drive check");

        int count = Math.Min(expected.Count, actual.Count);
        for (int i = 0; i < count; i++)
        {
            if (expected[i] != actual[i])
            {
                string context = string.Join(
                    '\n',
                    Enumerable.Range(Math.Max(0, i - 8), Math.Min(12, count - Math.Max(0, i - 8)))
                        .Select(j => $"{Show(expected[j])}    {Show(actual[j])}"));

                Assert.Fail($"Instruction {i} differs (MAME, then ours):\n{context}");
            }
        }

        actual.Count.Should().Be(expected.Count);
    }

    /// <summary>
    ///  The RETRY screen, pixel for pixel, but for the blinking cursor's cell under RETRY.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RetryScreenMatchesMame()
    {
        (string mame, string roms) = RequireMame();
        byte[] expected = RunMameFrame(mame, roms, seconds: 4, steps: [], disk: null);
        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3MachineTests.RunToRetry(machine);
        byte[] actual = machine.Video.RenderBitmap();
        expected.Should().HaveCount(actual.Length, "MAME's screen is 560×192 too");
        for (int y = 0; y < 192; y++)
        {
            for (int x = 0; x < 560; x++)
            {
                if (y is >= 8 and < 16 && x < 14) { continue; }
                int offset = ((y * 560) + x) * 4;
                if (!expected.AsSpan(offset, 3).SequenceEqual(actual.AsSpan(offset, 3)))
                {
                    Assert.Fail($"The first difference is at ({x}, {y}).");
                }
            }
        }
    }

    /// <summary>
    ///  Every video mode on a made-up screen, pixel for pixel: at RETRY, with the boot ROM's characters, both
    ///  machines' screen memory gets the same pattern and the switches the mode.
    /// </summary>
    /// <param name="switches">The <c>$C050-$C057</c> switches, one bit per pair.</param>
    /// <remarks>
    ///  <para>
    ///   Page 2 of the 80-column modes (6 and 7) is left out: MAME ignores the page there. MAME draws 80 columns green
    ///   and 140 dots of color in its text colors; both are matched up.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(0)]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(8)]
    [DataRow(9)]
    [DataRow(10)]
    [DataRow(11)]
    [DataRow(12)]
    [DataRow(13)]
    [DataRow(14)]
    [DataRow(15)]
    public void VideoModesMatchMame(int switches)
    {
        (string mame, string roms) = RequireMame();
        List<string> steps = ["4 stop", "4 fill 0400 0C00", "4 fill 2000 A000"];
        for (int i = 0; i < 4; i++) { steps.Add($"4 write {0xC050 + (2 * i) + ((switches >> i) & 1):X4} 00"); }
        byte[] expected = RunMameFrame(mame, roms, seconds: 4.2, steps, disk: null);
        for (int i = 0; i < expected.Length; i += 4) { MatchColors(expected.AsSpan(i, 3), switches); }

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3MachineTests.RunToRetry(machine);
        foreach ((int start, int end) in ((int, int)[])[(0x400, 0xC00), (0x2000, 0xA000)])
        {
            for (int address = start; address < end; address++)
            {
                machine.Bus.Write((ushort)address, Pattern(address));
            }
        }

        for (int i = 0; i < 4; i++) { machine.Bus.Write((ushort)(0xC050 + (2 * i) + ((switches >> i) & 1)), 0); }
        CompareScreens(expected, machine, cellWidth: (switches & 0x0A) == 2 ? 7 : 14);
    }

    /// <summary>
    ///  Screens of Apple's disks, pixel for pixel: SOS's System Utilities and Business BASIC in 80 columns, and the
    ///  dealer diagnostics' menu in 40.
    /// </summary>
    /// <param name="disk">The disk that boots.</param>
    /// <param name="text">Text that is on the screen once it is ready.</param>
    /// <remarks>
    ///  <para>
    ///   The Utilities load characters of their own, ©, a rule and the Apple keys' sign, which MAME draws garbled, so
    ///   their cells are left out.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("Apple3SOS1.3SysUtils.dsk", "Please select a command")]
    [DataRow("Apple3BusBasic1.23.dsk", "TOTAL BLOCKS")]
    [DataRow("Apple3Diagnostics.dsk", "TO QUIT")]
    public void BootedScreensMatchMame(string disk, string text)
    {
        (string mame, string roms) = RequireMame();
        string path = RequireFile(Disks, disk);
        byte[] expected = RunMameFrame(mame, roms, seconds: 45, steps: [], path);

        Apple3Machine machine = Apple3MachineTests.Machine();
        Insert(machine, path);
        RunUntil(machine, text);
        Compare(expected, machine, disk.Contains("SysUtils", StringComparison.Ordinal) ? IsOwnCharacter : null);

        static bool IsOwnCharacter(int column, int row) =>
            row is 2 or 18 || (column, row) is (0, 1) or (68, 17) or (65, 19);
    }

    /// <summary>
    ///  Apple II emulation's text, pixel for pixel: the DOS 3.3 System Master's greeting, then AppleSoft's normal,
    ///  inverse and flashing characters.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void EmulationTextMatchesMame()
    {
        (string mame, string roms) = RequireMame();
        string emulation = RequireFile(Disks, "Apple3Apple][emulation.dsk");
        string master = RequireFile(
            Path.Join(ExternalTestData.Root, "iie-disks"),
            "DOS 3.3 System Master - 680-0210-A (1982).dsk");

        const string Program = "INVERSE:PRINT \"INVERSE 12\":FLASH:PRINT \"FLASH 34\":NORMAL:PRINT \"DONE\"";
        string[] steps = [$"30 disk {SecondDisk}", "32 type \\r", $"60 type {Program}\\r"];
        byte[] expected = RunMameFrame(mame, roms, seconds: 75, steps, emulation, master);

        Apple3Machine machine = Apple3MachineTests.Machine();
        Insert(machine, emulation);
        RunUntil(machine, "CONFIGURATION MENU");
        Insert(machine, master);
        machine.Bus.QueueKey((byte)'\r');
        RunUntil(machine, "SYSTEM MASTER");
        RunUntil(machine, "]");
        foreach (char key in Program + "\r") { machine.Bus.QueueKey((byte)key); }
        RunUntil(machine, "\nDONE ");
        Compare(expected, machine);
    }

    // The byte Apple3Frame.lua's fill writes at an address.
    private static byte Pattern(int address) => (byte)((address * 40503L) >> 7);

    // Gives the machine two seconds to settle, then compares the screens.
    private static void Compare(byte[] expected, Apple3Machine machine, Func<int, int, bool>? except = null)
    {
        machine.RunFor(TimeSpan.FromSeconds(2));
        int switches = machine.Bus.AppleIIMode ? 0 : machine.Bus.VideoSwitches;
        for (int i = 0; i < expected.Length; i += 4) { MatchColors(expected.AsSpan(i, 3), switches); }
        CompareScreens(expected, machine, cellWidth: (switches & 0x0A) == 2 ? 7 : 14, except);
    }

    // Turns MAME's colors into ours where they differ: 80 columns are green, and 140 dots have the text's colors.
    private static void MatchColors(Span<byte> pixel, int switches)
    {
        int color = (pixel[0] << 16) | (pixel[1] << 8) | pixel[2];
        int match = (switches & 0x0A) == 2 && color == 0x11DD00
            ? 0xFFFFFF
            : (switches & 0x0B) != 11
                ? color
                : color switch
                {
                    0x550055 => 0xDD0033,
                    0xAAAAAA => 0x555555,
                    0x555555 => 0xAAAAAA,
                    0xFF99FF => 0xFF9988,
                    0xEEEE00 => 0xFFFF00,
                    0x44EEDD => 0x44FF99,
                    _ => color
                };

        pixel[0] = (byte)(match >> 16);
        pixel[1] = (byte)(match >> 8);
        pixel[2] = (byte)match;
    }

    // Compares a frame cell by cell, eight lines each. The machines' flash phases differ, so a cell may match either
    // phase of ours, half a flash (16 frames) apart. Cells except names, by column and row, are left out.
    private static void CompareScreens(
        byte[] expected,
        Apple3Machine machine,
        int cellWidth,
        Func<int, int, bool>? except = null)
    {
        byte[] first = machine.Video.RenderBitmap();
        machine.RunFor(TimeSpan.FromSeconds(16 * 262 * 912 / 14_318_180.0));
        byte[] second = machine.Video.RenderBitmap();
        expected.Should().HaveCount(first.Length, "MAME's screen is 560×192 too");
        for (int top = 0; top < 192; top += 8)
        {
            for (int left = 0; left < 560; left += cellWidth)
            {
                if (except?.Invoke(left / cellWidth, top / 8) == true) { continue; }
                if (!CellMatches(first, left, top) && !CellMatches(second, left, top))
                {
                    Assert.Fail($"The cell at ({left}, {top}) differs.");
                }
            }
        }

        bool CellMatches(byte[] actual, int left, int top)
        {
            for (int y = top; y < top + 8; y++)
            {
                int offset = ((y * 560) + left) * 4;
                if (!expected.AsSpan(offset, cellWidth * 4).SequenceEqual(actual.AsSpan(offset, cellWidth * 4)))
                {
                    return false;
                }
            }

            return true;
        }
    }

    private static string Disks => System.Environment.GetEnvironmentVariable("RETROCORE_APPLE3_DISKS")
        ?? Path.Join(ExternalTestData.Root, "apple3-disks");

    private static void Insert(Apple3Machine machine, string path)
    {
        machine.Drives[0].Eject();
        WozDisk media = SectorDiskConverter.Convert(File.ReadAllBytes(path), proDosOrder: false);
        machine.Drives[0].Insert(media, Path.GetFileName(path), "DSK");
    }

    private static void RunUntil(Apple3Machine machine, string text)
    {
        for (int tenth = 0; tenth < 900; tenth++)
        {
            if (string.Join('\n', machine.ReadTextScreen()).Contains(text, StringComparison.Ordinal)) { return; }
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }

        Assert.Fail($"'{text}' never came up:\n{string.Join('\n', machine.ReadTextScreen())}");
    }

    private static string RequireFile(string folder, string name)
    {
        string path = Path.Join(folder, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{name} is not in {folder}."); }
        return path;
    }

    private static (string Mame, string Roms) RequireMame()
    {
        string mame = System.Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string roms = Path.GetDirectoryName(Apple3MachineTests.RomDirectory) ?? ".";
        if (!File.Exists(mame) || !File.Exists(Path.Join(Apple3MachineTests.RomDirectory, Apple3Roms.BootRomFile)))
        {
            Assert.Inconclusive("MAME or the Apple III ROM set is missing.");
        }

        return (mame, roms);
    }

    // Leaves out what samples the beam. $F60F reads VIA 1's port B, whose bit 6 is screen blank, and masks it off
    // next; where the beam is then depends on the line length, 912 dots here and 910 in MAME.
    private static Row Normalize(Row row) => row.Pc == 0xF612 ? row with { A = (byte)(row.A & ~0x40) } : row;

    // Leaves out how long the analog test's ramp takes, which Y counts from $F669 on: MAME's lasts longer, and either is
    // short enough for the test. Y keeps the count until the ROM next loads another value, and A has it from TYA to AND.
    // Apple3BusTests checks the ramp's length.
    private static IEnumerable<Row> WithoutRamp(IEnumerable<Row> rows)
    {
        const int RampLoop = 0xF669;
        const int AfterTya = 0xF672;
        int? count = null;
        foreach (Row row in rows)
        {
            if (row.Pc is >= RampLoop and <= AfterTya) { count = row.Y; }
            if (count != row.Y)
            {
                count = null;
                yield return row;
                continue;
            }

            yield return row with { Y = 0, A = row.Pc == AfterTya ? (byte)0 : row.A };
        }
    }

    private static string Show(Row row) =>
        $"{row.Pc:X4} {row.A:X2} {row.X:X2} {row.Y:X2} {row.P:X2} {row.S:X2}";

    // Drops every repeat of a run of up to 8 rows that comes straight after itself.
    private static List<Row> Collapse(IEnumerable<Row> rows)
    {
        List<Row> collapsed = [];
        foreach (Row row in rows)
        {
            collapsed.Add(row);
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

    private static List<Row> RunMachine()
    {
        Apple3Machine machine = Apple3MachineTests.Machine();

        // The registers' power-on contents are happenstance; take MAME's once the reset sequence is done.
        for (int i = 0; i < 7; i++) { machine.StepCycle(); }
        ProcessorRegisters start = machine.Processor.Registers;
        start.X = 0x80;
        start.StackPointer = 0xFD;
        start.Status |= StatusRegister.Zero;
        machine.Processor.Registers = start;

        List<Row> rows = [];
        while (rows.Count < 2_000_000)
        {
            ProcessorRegisters r = machine.Processor.Registers;
            if (r.ProgramCounter == DriveCheck) { break; }
            rows.Add((r.ProgramCounter, r.Accumulator, r.X, r.Y, (byte)((byte)r.Status & 0xEF), r.StackPointer));
            machine.StepInstruction();
        }

        return rows;
    }

    private static List<Row> RunMame(string mame, string roms, int seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            string lua = FindTool("Apple3Oracle.lua");
            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            string[] arguments =
            [
                "apple3", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none", "-seconds_to_run", (seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", lua, "-autoboot_delay", "0"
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
            List<Row> rows = [];
            foreach (string line in File.ReadLines(output))
            {
                int bar = line.IndexOf('|', StringComparison.Ordinal);
                if (bar < 0 || line.Length < bar + 5) { continue; }
                ushort pc = ushort.Parse(line.AsSpan(bar + 1, 4), NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                if (pc == DriveCheck) { break; }
                string[] registers = line[..bar].Split(' ');
                rows.Add((
                    pc,
                    Hex(registers[0]),
                    Hex(registers[1]),
                    Hex(registers[2]),
                    (byte)(Hex(registers[3]) & 0xEF),
                    (byte)(int.Parse(registers[4], NumberStyles.HexNumber, CultureInfo.InvariantCulture) & 0xFF)));
            }

            return rows;
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }

        static byte Hex(string text) => byte.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
    }

    // The name, in MAME's working folder, of the copy of a disk that a step puts in.
    private const string SecondDisk = "second.dsk";

    private static byte[] RunMameFrame(
        string mame,
        string roms,
        double seconds,
        IReadOnlyList<string> steps,
        string? disk,
        string? second = null)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "frame.rgba");

            // MAME opens a disk to write it back, which locks the file; a copy keeps the fixture free for the tests that
            // read it at the same time.
            string? copy = null;
            if (disk is not null)
            {
                copy = Path.Join(work, Path.GetFileName(disk));
                File.Copy(disk, copy);
            }

            if (second is not null) { File.Copy(second, Path.Join(work, SecondDisk)); }
            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            string[] arguments =
            [
                "apple3", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", FindTool("Apple3Frame.lua"), "-autoboot_delay", "0",
                .. copy is null ? (string[])[] : ["-flop1", copy]
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_STEPS"] = string.Join('\n', steps);
            start.Environment["RETRO_OUT"] = output;
            using (Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start."))
            {
                process.StandardOutput.ReadToEnd();
                process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            }

            File.Exists(output).Should().BeTrue("the Lua script writes the frame");
            return File.ReadAllBytes(output);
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
