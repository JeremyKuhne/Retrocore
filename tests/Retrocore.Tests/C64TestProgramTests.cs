// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The 64 against VICE's test programs, run as fixtures and never committed: Wolfgang Lorenz's suite and the chosen
///  CIA and VIC-II programs, from VICE's <c>testprogs</c> (sourceforge.net/p/vice-emu/code), as the testbench's
///  <c>x64sc</c> list names them. Each program is put in memory as a load would put it and run, and writes its result
///  to VICE's debug cartridge at <c>$D7FF</c>, 0 for a pass, within the list's cycles.
/// </summary>
/// <remarks>
///  The programs are in <c>RETROCORE_VICE_TESTPROGS</c>, or <c>vice-testprogs</c> under <c>RETROCORE_CACHE</c>, laid
///  out as in VICE's repository, with the list as <c>x64sc-chosen.txt</c>; without them the tests are inconclusive.
///  <c>RETROCORE_VICE_FILTER</c> keeps only the programs whose path contains it. A program listed in
///  <c>C64TestProgramKnownFailures.txt</c> is run too: failing, its test is inconclusive with the list's reason, and
///  passing, it fails until it leaves the list, so the list only shrinks. The programs that use a drive get a 1541 at
///  device 8, from MAME's <c>c1541</c> set beside the 64's (see
///  <see cref="C64DiskTests"/>); without it they are inconclusive.
/// </remarks>
[TestClass]
public class C64TestProgramTests
{
    // The cycles a run takes in steps, between looks at the debug cartridge.
    private const int Step = 500;

    // The programs that talk to a drive at device 8, which get a 1541: fuxxortest's readme says ef2-inst1, whose drive
    // test test-fuxxored also runs, fails without true drive emulation. The others run without, as a drive steps
    // every cycle.
    private static readonly HashSet<string> s_drivePrograms =
    [
        "general/fuxxortest/ef2-inst1.prg",
        "general/fuxxortest/test-fuxxored.prg"
    ];

    /// <summary>
    ///  Gets the folder holding the programs.
    /// </summary>
    internal static string Root => Environment.GetEnvironmentVariable("RETROCORE_VICE_TESTPROGS")
        ?? Path.Join(ExternalTestData.Root, "vice-testprogs");

    /// <summary>
    ///  Gets the exit-code tests of the list: the program's path, the cycles allowed, and the options.
    /// </summary>
    public static IEnumerable<object[]> ExitCodeTests => Entries("exitcode");

    /// <summary>
    ///  The program writes 0 to the debug cartridge within its cycles.
    /// </summary>
    /// <param name="program">The program's path, from the list's folders.</param>
    /// <param name="cycles">The cycles allowed, from power-on.</param>
    /// <param name="options">The list's options: the VIC-II and the CIAs.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DynamicData(nameof(ExitCodeTests))]
    public void ExitCodeTestPasses(string program, long cycles, string options)
    {
        (byte? exit, C64Machine machine) = Run(program, cycles, options);
        if (Known("exitcode", program, options, passed: exit == 0))
        {
            return;
        }

        IEnumerable<string> lines = machine.ReadTextScreen().Select(line => line.TrimEnd());
        string screen = string.Join('\n', lines.Where(line => line.Length > 0));
        exit.Should().Be(0, $"{program} ({options}) writes 0 to $D7FF for a pass, null if none in {cycles} cycles:\n{screen}");
    }

    /// <summary>
    ///  Gets the screenshot tests of the list, as <see cref="ExitCodeTests"/>.
    /// </summary>
    public static IEnumerable<object[]> ScreenshotTests => Entries("screenshot");

    /// <summary>
    ///  The frame after the program stops, or its cycles run out, matches VICE's reference screenshot: aligned on the
    ///  text window's top left, each of the reference's colours stands for one of the VIC-II's sixteen throughout,
    ///  and no two for the same, so the palettes need not agree. A 6569 reference is used where there is one, for the
    ///  chip the 64's PAL model is, and otherwise the general one.
    /// </summary>
    /// <param name="program">The program's path, from the list's folders.</param>
    /// <param name="cycles">The cycles allowed, from power-on.</param>
    /// <param name="options">The list's options.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DynamicData(nameof(ScreenshotTests))]
    public void ScreenshotMatchesVice(string program, long cycles, string options)
    {
        string? reference = Reference(program, options);
        if (reference is null)
        {
            Assert.Inconclusive($"{program} has no reference screenshot for {options}.");
        }

        // The reference first, so an unreadable one stops the test before the long run.
        PngImage image;
        try
        {
            image = PngImage.Load(reference);
        }
        catch (InvalidDataException exception)
        {
            Assert.Inconclusive($"{reference} cannot be read: {exception.Message}");
            return;
        }

        C64Machine machine = Run(program, cycles, options).Machine;
        VicII vic = machine.Bus.Vic;
        ulong frames = vic.Frames;
        bool ntsc = vic.LinesPerFrame < 300;
        while (vic.Frames == frames || (ntsc && vic.Line < 13))
        {
            machine.Run(1);
        }

        // VICE's NTSC screenshots are 247 lines and its PAL ones 272.
        string? difference = Compare(image, image.Height < 260, vic, ntsc);
        if (Known("screenshot", program, options, passed: difference is null))
        {
            return;
        }

        difference.Should().BeNull($"{program} ({options}) matches {Path.GetFileName(reference)}");
    }

    /// <summary>
    ///  Runs a program from power-on until it writes to the debug cartridge or its cycles run out.
    /// </summary>
    /// <param name="program">The program's path.</param>
    /// <param name="cycles">The cycles allowed.</param>
    /// <param name="options">The options.</param>
    /// <returns>What it wrote, or null, and the machine.</returns>
    internal static (byte? Exit, C64Machine Machine) Run(string program, long cycles, string options)
    {
        C64Machine machine = Start(program, options);

        // VICE stops at the first write to the debug cartridge, or at the cycles' limit, counted from power-on.
        while (machine.Bus.DebugExit is null && (long)machine.Bus.Cycles < cycles)
        {
            machine.Run(Step);
        }

        return (machine.Bus.DebugExit, machine);
    }

    /// <summary>
    ///  The VIC-II's spans draw every frame as its dot loop does, over programs that switch modes mid-line, open the
    ///  borders, scroll and move the bad lines: two machines run each in step, one with spans and one without.
    /// </summary>
    /// <param name="program">The program.</param>
    [TestMethod]
    [DataRow("VICII/videomode/videomode-v.prg")]
    [DataRow("VICII/videomode/videomode-w.prg")]
    [DataRow("VICII/videomode/rmwtest.prg")]
    [DataRow("VICII/border/border-bm-ysh.prg")]
    [DataRow("VICII/border/border-mcbm.prg")]
    [DataRow("VICII/border/hvborder1.prg")]
    [DataRow("VICII/colorsplit/colorsplit.prg")]
    [DataRow("VICII/fldscroll/fldscroll-2A-60.prg")]
    [DataRow("VICII/screenpos/screenpos.prg")]
    [DataRow("VICII/D011Test/disable-bad.prg")]
    [DataRow("VICII/vsp-tester/vsp-tester.prg")]
    [DataRow("VICII/dentest/den01-48-1.prg")]
    [DataRow("VICII/gfxfetch/gfxfetch.prg")]
    [DataRow("VICII/flibug/blackmail-fixed.prg")]
    public void SpansDrawAsTheDotLoopDoes(string program)
    {
        C64Machine spans = Start(program, "vicii-pal");
        C64Machine dots = Start(program, "vicii-pal");
        dots.Vic.DrawsSpans = false;
        int size = spans.Vic.Width * spans.Vic.Height * 4;
        byte[] spanFrame = new byte[size];
        byte[] dotFrame = new byte[size];
        for (int frame = 0; frame < 250; frame++)
        {
            spans.Run((ulong)spans.Vic.CyclesPerFrame);
            dots.Run((ulong)dots.Vic.CyclesPerFrame);
            spans.Vic.Render(spanFrame, scanned: true);
            dots.Vic.Render(dotFrame, scanned: true);
            if (!spanFrame.AsSpan().SequenceEqual(dotFrame))
            {
                int pixel = spanFrame.AsSpan().CommonPrefixLength(dotFrame) / 4;
                Assert.Fail($"Frame {frame} differs first at ({pixel % spans.Vic.Width}, {pixel / spans.Vic.Width}).");
            }
        }

        spans.Bus.Cycles.Should().Be(dots.Bus.Cycles);
    }

    /// <summary>
    ///  Builds a machine for a program from power-on, through READY., and starts the program.
    /// </summary>
    /// <param name="program">The program's path.</param>
    /// <param name="options">The options.</param>
    /// <returns>The machine, the program typed in.</returns>
    private static C64Machine Start(string program, string options)
    {
        // The 8565 and 8562, the later VIC-IIs with their grey dots, are not modelled.
        HashSet<string> chosen = Options(options);
        if (chosen.Contains("vicii-new"))
        {
            Assert.Inconclusive($"{program} wants the 8565 or 8562, which the 64 does not model.");
        }

        string path = Path.Join(Root, program);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"{path} is missing; fetch VICE's test programs into {Root}.");
        }

        if (!File.Exists(Path.Join(C64MachineTests.RomDirectory, "901226-01.u3")))
        {
            Assert.Inconclusive("Set RETROCORE_C64_ROMS to a folder with MAME's c64 set unzipped as c64.");
        }

        VicIIModel model = VicIIModel.Mos6569;
        if (chosen.Contains("vicii-ntscold"))
        {
            model = VicIIModel.Mos6567R56A;
        }
        else if (chosen.Contains("vicii-ntsc"))
        {
            model = VicIIModel.Mos6567R8;
        }

        Cia6526Revision cia = chosen.Contains("cia-new") ? Cia6526Revision.Mos8521 : Cia6526Revision.Mos6526;
        byte[] file = File.ReadAllBytes(path);
        int start = file.Length >= 2 ? file[0] | (file[1] << 8) : 0;
        if (file.Length < 3 || start + file.Length - 2 > 0xD000)
        {
            Assert.Inconclusive($"{program} does not load below the I/O area as a program file.");
        }

        C64Roms roms = C64Roms.LoadFromDirectory(C64MachineTests.RomDirectory, 3);
        C64Machine machine = new(roms, model, cia: cia);
        if (s_drivePrograms.Contains(program))
        {
            machine.AddDisk(C64DiskTests.DriveRoms());
        }

        machine.Bus.DebugCartridge = true;
        string[] screen = C64MachineTests.RunToReady(machine);
        if (!screen.Any(line => line.StartsWith("READY.", StringComparison.Ordinal)))
        {
            Assert.Inconclusive("The 64 did not reach READY.");
        }

        // A BASIC program runs, as VICE's autostart has it; anything else is called where it loads.
        Load(machine, file);
        foreach (char key in start == 0x0801 ? "RUN\r" : $"SYS{start}\r")
        {
            machine.Keyboard.Type((byte)key).Should().BeTrue();
        }

        return machine;
    }

    /// <summary>
    ///  Each known failure names a test the list has, once.
    /// </summary>
    [TestMethod]
    public void KnownFailuresNameListedTests()
    {
        if (!File.Exists(Path.Join(Root, "x64sc-chosen.txt"))
            || Environment.GetEnvironmentVariable("RETROCORE_VICE_FILTER") is not null)
        {
            Assert.Inconclusive("VICE's test programs are not fetched, or a filter narrows them.");
        }

        HashSet<string> tests = [];
        foreach (string kind in (string[])["exitcode", "screenshot"])
        {
            foreach (object[] row in Entries(kind))
            {
                tests.Add($"{kind}|{row[0]}|{row[2]}|");
            }
        }

        List<string> known = [];
        foreach (string line in File.ReadLines(Path.Join(AppContext.BaseDirectory, "C64TestProgramKnownFailures.txt")))
        {
            if (line.Length > 0 && !line.StartsWith('#'))
            {
                known.Add(line[..(line.LastIndexOf('|') + 1)]);
            }
        }

        known.Should().OnlyHaveUniqueItems();
        known.Where(key => !tests.Contains(key)).Should().BeEmpty("each line names a listed test");
    }

    // Whether a program is a known failure: inconclusive while it fails, a failure once it passes.
    private static bool Known(string kind, string program, string options, bool passed)
    {
        string list = Path.Join(AppContext.BaseDirectory, "C64TestProgramKnownFailures.txt");
        string key = $"{kind}|{program}|{options}|";
        string? entry = File.ReadLines(list).FirstOrDefault(line => line.StartsWith(key, StringComparison.Ordinal));
        if (entry is null)
        {
            return false;
        }

        if (passed)
        {
            Assert.Fail($"{program} ({options}) now passes; take it out of C64TestProgramKnownFailures.txt.");
        }

        Assert.Inconclusive($"{program} ({options}) is a known failure: {entry[key.Length..]}");
        return true;
    }

    // The options' words before any comment or warning, which may hold anything.
    private static HashSet<string> Options(string options) =>
        [.. options.Split(' ').TakeWhile(word => !word.StartsWith("comment:", StringComparison.Ordinal))];

    // The reference VICE's testbench would take for the chip the options choose, preferring the 6569's.
    private static string? Reference(string program, string options)
    {
        string folder = Path.Join(Root, Path.GetDirectoryName(program), "references");
        string name = Path.GetFileName(program);
        HashSet<string> chosen = Options(options);
        string[] suffixes = ["-6569", ""];
        if (chosen.Contains("vicii-ntscold"))
        {
            suffixes = ["-ntscold", "-ntsc", ""];
        }
        else if (chosen.Contains("vicii-ntsc"))
        {
            suffixes = ["-ntsc", ""];
        }

        return suffixes
            .Select(suffix => Path.Join(folder, name + suffix + ".png"))
            .FirstOrDefault(File.Exists);
    }

    // Compares the frame with the reference on the text window's top left, (32, 35) in a PAL screenshot of VICE's
    // and (32, 23) in an NTSC one, and (32, 35) or (32, 10) in the VIC-II's frame; returns where they first differ, or
    // null.
    private static string? Compare(PngImage image, bool ntscReference, VicII vic, bool ntsc)
    {
        int referenceTop = ntscReference ? 23 : 35;
        int frameTop = ntsc ? 10 : 35;
        const int Left = -32;
        int top = -Math.Min(referenceTop, frameTop);
        int right = Math.Min(image.Width - 32, vic.Width - 32);
        int bottom = Math.Min(image.Height - referenceTop, vic.Height - frameTop);
        Dictionary<int, int> toIndex = [];
        Dictionary<int, int> toColour = [];
        int differing = 0;
        string? first = null;
        for (int y = top; y < bottom; y++)
        {
            for (int x = Left; x < right; x++)
            {
                int colour = image[x + 32, y + referenceTop];
                int index = vic.ScannedColour(x + 32, y + frameTop);
                toIndex.TryAdd(colour, index);
                toColour.TryAdd(index, colour);
                if (toIndex[colour] != index || toColour[index] != colour)
                {
                    differing++;
                    first ??= $"({x}, {y}) from the text window: ${colour:X6} against colour {index}";
                }
            }
        }

        if (first is not null)
        {
            return $"{differing} pixels differ, first at {first}";
        }

        // Black and white anchor the mapping, so a frame drawn in consistently wrong colours does not match.
        if (toColour.TryGetValue(0, out int black) && (black & 0xC0C0C0) != 0)
        {
            return $"colour 0 stands for ${black:X6}, not black";
        }

        return toColour.TryGetValue(1, out int white) && (white & 0xC0C0C0) != 0xC0C0C0
            ? $"colour 1 stands for ${white:X6}, not white"
            : null;
    }

    // Puts a program where its first two bytes say, as LOAD"",8,1 does, points BASIC's variables past it, and leaves
    // device 8 as the current device (FA, $BA), as the load does; test-fuxxored's drive test relies on that.
    private static void Load(C64Machine machine, byte[] file)
    {
        int start = file[0] | (file[1] << 8);
        int end = start + file.Length - 2;
        machine.Bus.Write(0xBA, 8);
        for (int index = 2; index < file.Length; index++)
        {
            machine.Bus.Write((ushort)(start + index - 2), file[index]);
        }

        foreach (ushort pointer in (ushort[])[0x2D, 0x2F, 0x31, 0xAE])
        {
            machine.Bus.Write(pointer, (byte)end);
            machine.Bus.Write((ushort)(pointer + 1), (byte)(end >> 8));
        }
    }

    private static IEnumerable<object[]> Entries(string kind)
    {
        string list = Path.Join(Root, "x64sc-chosen.txt");
        if (!File.Exists(list))
        {
            yield return ["missing", 0L, ""];
            yield break;
        }

        string? filter = Environment.GetEnvironmentVariable("RETROCORE_VICE_FILTER");
        foreach (string line in File.ReadLines(list))
        {
            string[] fields = line.Split(',');
            if (fields.Length < 4 || fields[2] != kind)
            {
                continue;
            }

            string folder = fields[0].StartsWith("../", StringComparison.Ordinal) ? fields[0][3..] : fields[0];
            string program = folder.TrimEnd('/') + "/" + fields[1];
            if (filter is not null && !program.Contains(filter, StringComparison.Ordinal))
            {
                continue;
            }

            long cycles = long.Parse(fields[3], CultureInfo.InvariantCulture);
            yield return [program, cycles, string.Join(' ', fields.Skip(4))];
        }
    }
}
