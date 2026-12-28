// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Diagnostics;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  The Model III, 4 and II against MAME: both run the same keystrokes on the same ROMs, then their video RAM must
///  match, cell for cell.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>; or <c>mame/mame</c> or <c>mame/mame.exe</c> under
///   <see cref="ExternalTestData.Root"/>; or a Linux package's) runs <c>tools/Trs80Model3Oracle.lua</c> with MAME's
///   ROM sets (<c>trs80m3</c>, <c>trs80m4</c> and <c>trs80m2</c>, as zip or 7z) in <c>trs80-roms/mame</c>. The
///   machines here run the SDK's builds of the ROMs these tests use, byte-identical to MAME's dumps of them; without
///   its set, the Model 4's tests give MAME its <c>trs80m4</c> set built from those sources. The DOS tests use
///   the images in <c>trs80-disks</c>. The others are inconclusive without their sets, and the DOS tests without
///   the images.
///  </para>
/// </remarks>
[TestClass]
public partial class Trs80Model3OracleTests
{
    /// <summary>
    ///  Model III BASIC without a disk: <c>Cass?</c> and <c>Memory Size?</c>, a typed program, its run and the free
    ///  memory.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Model3BasicMatchesMame()
    {
        (double At, string Text)[] script =
        [
            (2, "\r"),
            (4, "\r"),
            (8, "10 FOR I=1 TO 3:PRINT I*I;:NEXT\r"),
            (11, "RUN\r"),
            (13, "PRINT MEM\r")
        ];

        Compare(Trs80Model3Variant.Model3, script, finish: 16, disk: null, landmark: "1  4  9");
    }

    /// <summary>
    ///  Model 4 BASIC without a disk, as the Model III's.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Model4BasicMatchesMame()
    {
        (double At, string Text)[] script =
        [
            (2, "\r"),
            (4, "\r"),
            (8, "10 FOR I=1 TO 3:PRINT I*I;:NEXT\r"),
            (11, "RUN\r"),
            (13, "PRINT MEM\r")
        ];

        Compare(Trs80Model3Variant.Model4, script, finish: 16, disk: null, landmark: "1  4  9");
    }

    /// <summary>
    ///  The Model 4's function keys in a BASIC program that shows each <c>INKEY$</c>'s code: F1 twice (its <c>$60</c>
    ///  is shift-@'s code, so one press pauses the program and the next key resumes it and is kept), F2 and F3,
    ///  unshifted and with each shift key. MAME presses the keys as matrix switches, as here.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Model4FunctionKeysMatchMame()
    {
        List<(double At, string Text)> script =
        [
            (2, "\r"),
            (4, "\r"),
            (8, "10 A$=INKEY$:IF A$=\"\" THEN 10\r"),
            (11, "20 PRINT ASC(A$);:GOTO 10\r"),
            (14, "RUN\r")
        ];

        // MAME's natural keyboard is still typing RUN for a while; the presses wait for it, and each is held 0.2 s.
        double at = 18;
        foreach (string? shift in new[] { null, "Left Shift", "Right Shift" })
        {
            foreach (string key in new[] { "F1", "F1", "F2", "F3" })
            {
                if (shift is not null) { script.Add((at, Key(shift, pressed: true))); }
                script.Add((at + 0.1, Key(key, pressed: true)));
                script.Add((at + 0.3, Key(key, pressed: false)));
                if (shift is not null) { script.Add((at + 0.4, Key(shift, pressed: false))); }
                at += 0.5;
            }
        }

        Compare(Trs80Model3Variant.Model4, [.. script], finish: at + 1, disk: null, landmark: " 96  27  8  96  27  8  96  27  8");
    }

    /// <summary>
    ///  The Model 4 ROM's clock at 2 MHz: after the same 20 seconds, its count of interrupts (<c>TICKIT</c> and the
    ///  seconds and minutes at <c>$4216</c>-<c>$4218</c>) is MAME's, within two ticks. MAME, 0.264 and 0.289 alike,
    ///  keeps the clock at 30 Hz at 4 MHz too, where the Model 4's technical reference gives 60 Hz, so the fast clock
    ///  is tested against the reference instead (<c>Trs80Model3RomTests.Model4RomClockCountsTheInterrupts</c>).
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Model4ClockMatchesMame()
    {
        (double At, string Text)[] script =
        [
            (2, "\r"),
            (4, "\r")
        ];

        (byte[] dump, Trs80Model3Machine machine) = Compare(Trs80Model3Variant.Model4, script, finish: 20, disk: null, landmark: "READY");
        int Ticks(Func<int, byte> read) => (((read(0x4218) * 60) + read(0x4217)) * 30) + 30 - read(0x4216);
        int mame = Ticks(address => dump[address]);
        int ours = Ticks(address => machine.Bus.Peek((ushort)address));
        Console.WriteLine($"Clock interrupts counted: {ours} here, {mame} in MAME.");
        mame.Should().BeInRange(19 * 30, 20 * 30, "MAME's clock counted about 30 a second");
        // MAME dumps at the first frame at or after the finish, up to a sixtieth of a second late, and its timer's
        // phase need not be this side's every other frame: allow two ticks.
        ours.Should().BeInRange(mame - 2, mame + 2);
    }

    /// <summary>
    ///  Each DOS boots from drive 0, takes the date and time and lists its directory. The images are in
    ///  <c>trs80-disks</c>; see <c>docs/Trs80Model3And2.md</c>. TRSDOS 1.3 and 6.0 run from both their DMK images and
    ///  their IMD copies; MAME 0.264 does not read the DMK images, so those two need MAME 0.289. TRSDOS 1.3's banner
    ///  counts MAME's two drives and this side's four, and has scrolled off by the last screen.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The image's file name.</param>
    /// <param name="listed">A file its directory lists.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "TRSDOS13.imd", "MEMTEST/CMD")]
    [DataRow(Trs80Model3Variant.Model3, "TRSDOS13.dmk", "MEMTEST/CMD")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "ALEDIT/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.imd", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "REPAIR/CMD")]
    public void DosMatchesMame(Trs80Model3Variant variant, string image, string listed)
    {
        string disk = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(disk)) { Assert.Inconclusive($"{disk} is missing."); }
        (double At, string Text)[] script =
        [
            (15, "11/14/86\r"),
            (18, "\r"),
            (22, "DIR\r")
        ];

        Compare(variant, script, finish: 60, disk, landmark: listed);
    }

    /// <summary>
    ///  Each Model II boot ROM tests the machine, finds no disk in drive 0 and asks for one, as MAME's does with the
    ///  same version, chosen by its BIOS name.
    /// </summary>
    /// <param name="version">The boot ROM's version, as <c>Model2Boot.asm</c> numbers it.</param>
    /// <param name="bios">MAME's name for it.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(1, "c8ff")]
    [DataRow(2, "2bff")]
    [DataRow(3, "2119")]
    [DataRow(5, "9733")]
    public void Model2BootMatchesMame(int version, string bios)
    {
        string mame = FindMame();
        string sets = Path.Join(Root, "trs80-roms", "mame");
        if (!Directory.Exists(sets) || !Directory.EnumerateFiles(sets, "trs80m2.*").Any())
        {
            Assert.Inconclusive("MAME's trs80m2 ROM set is missing.");
        }

        const double Finish = 6;
        byte[] dump = RunMame(mame, sets, "trs80m2", ":video_ram", [], Finish, disk: null, ["-bios", bios], cpu: ":u12");

        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] boot = Trs80SdkModules.AssembleModel2Boot(Path.Join(roms, "Model2Boot.asm"), version).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules.AssembleModel2CharacterGenerator(Path.Join(roms, "Model2CharacterGenerator.asm"))
            .Sections[0].Bytes.ToArray();

        Trs80Model2Machine machine = new(new Trs80Model2Configuration(), new Trs80Model2Roms(boot, characters));
        machine.Run((ulong)(Finish * Trs80Model2Timing.ClockHertz));

        const int Cells = 80 * 24;
        string expected = Screen(dump[0x10000..(0x10000 + Cells)], 80);
        Console.WriteLine(expected);
        expected.Should().Contain("INSERT DISKETTE", "MAME's boot ROM asks for a diskette");
        Match(dump[0x10000..(0x10000 + Cells)], [.. Enumerable.Range(0, Cells).Select(machine.Bus.Video.Read)], 80);
    }

    /// <summary>
    ///  Each Model II TRSDOS boots from drive 0, with version 5 of the boot ROM (MAME's <c>9733</c>), takes the date
    ///  and time, and lists its directory, whose heading shows the time. MAME's port A reads the drive's two-sided and
    ///  disk change signals active low, opposite to the Technical Reference Manual's, which the script corrects
    ///  (<c>RETRO_FLIP</c>); uncorrected, TRSDOS 1.2 in MAME restores the drive before each access it checks, and asks
    ///  for the date about 13 seconds later. Each key is typed at its own time, a tenth of a second apart, so the clock
    ///  is set at the same moment on both sides: MAME's natural keyboard types a string about that fast, where this
    ///  side's keyboard sends each code at the end of a scan once the last is taken.
    /// </summary>
    /// <param name="image">The image's file name, in <c>trs80-disks</c>.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("M2TRSDOS12.imd")]
    [DataRow("M2TRSDOS20A.imd")]
    [DataRow("M2TRSDOS20B.imd")]
    public void Model2DosMatchesMame(string image)
    {
        string disk = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(disk)) { Assert.Inconclusive($"{disk} is missing."); }
        string mame = FindMame();
        string sets = Path.Join(Root, "trs80-roms", "mame");
        if (!Directory.Exists(sets) || !Directory.EnumerateFiles(sets, "trs80m2.*").Any())
        {
            Assert.Inconclusive("MAME's trs80m2 ROM set is missing.");
        }

        (double At, string Text)[] script =
        [
            .. Keystrokes(25, "11/14/1986\r"),
            .. Keystrokes(30, "12.00.00\r"),
            .. Keystrokes(40, "DIR\r")
        ];

        const double Finish = 50;
        byte[] dump = RunMame(mame, sets, "trs80m2", ":video_ram", script, Finish, disk, ["-bios", "9733"], cpu: ":u12");

        Trs80Model2Machine machine = Trs80Model2RomTests.Create();
        (FloppyDisk floppy, string format) = Trs80DiskImage.Read(File.ReadAllBytes(disk), Path.GetExtension(disk));
        machine.Drives[0].Insert(floppy, image, format);
        ulong time = 0;
        foreach ((double at, string text) in script)
        {
            ulong target = (ulong)(at * Trs80Model2Timing.ClockHertz);
            machine.Run(target - time);
            time = target;
            foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
        }

        machine.Run((ulong)(Finish * Trs80Model2Timing.ClockHertz) - time);

        const int Cells = 80 * 24;
        byte[] oracle = dump[0x10000..(0x10000 + Cells)];
        Console.WriteLine(Screen(oracle, 80));
        Encoding.Latin1.GetString(oracle).Should().ContainEquivalentOf("DISK NAME:", "MAME listed the directory");
        Encoding.Latin1.GetString(oracle).Should().ContainEquivalentOf("TRSDOS READY", "MAME got through the script");
        byte[] ours = [.. Enumerable.Range(0, Cells).Select(machine.Bus.Video.Read)];

        AllowHeadingSeconds(oracle, ours);
        Match(oracle, ours, 80);
    }

    /// <summary>
    ///  LS-DOS 6.3.1 on the Model II boots from drive 0, with version 5 of the boot ROM, takes the date and lists its
    ///  directory; in the second row it first dumps memory to a new file, <c>SAVED/CMD</c>, which the listing then
    ///  shows. MAME's <c>trs80m2</c> reads no DMK image (its software list marks <c>lsdos631</c> unsupported), so MAME
    ///  runs an IMD copy of <c>M2LSDOS631.dmk</c> that the media library writes, and this side runs the DMK image
    ///  itself.
    /// </summary>
    /// <param name="command">A command run before the listing, or empty for none.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("")]
    [DataRow("DUMP SAVED/CMD (START=X'7000',END=X'70FF',TRA=X'7000')")]
    public void Model2LsDosMatchesMame(string command)
    {
        string disk = TestMedia.PathOf("trs80-disks", "M2LSDOS631.dmk");
        if (!File.Exists(disk)) { Assert.Inconclusive($"{disk} is missing."); }
        string mame = FindMame();
        string sets = Path.Join(Root, "trs80-roms", "mame");
        if (!Directory.Exists(sets) || !Directory.EnumerateFiles(sets, "trs80m2.*").Any())
        {
            Assert.Inconclusive("MAME's trs80m2 ROM set is missing.");
        }

        (FloppyDisk floppy, string format) = Trs80DiskImage.Read(File.ReadAllBytes(disk), ".dmk");
        DirectoryInfo work = Directory.CreateTempSubdirectory("retrocore-imd");
        string copy = Path.Join(work.FullName, "M2LSDOS631.imd");
        byte[] dump;
        try
        {
            EncodedImage imd = ImdFormat.Encode(floppy);
            imd.Losses.Should().BeEmpty("MAME's copy holds all the DMK image's sectors");
            File.WriteAllBytes(copy, imd.Bytes);
            // A command is typed at 30 seconds and the listing asked for 20 seconds later, LS-DOS having written the
            // file within 10 seconds here and in MAME.
            bool writes = command.Length > 0;
            (double At, string Text)[] script =
            [
                .. Keystrokes(20, "11/14/86\r"),
                .. Keystrokes(23, "\r"),
                .. writes ? Keystrokes(30, command + "\r") : [],
                .. Keystrokes(writes ? 50 : 30, "DIR\r")
            ];

            double finish = writes ? 60 : 40;
            dump = RunMame(mame, sets, "trs80m2", ":video_ram", script, finish, copy, ["-bios", "9733"], cpu: ":u12");

            Trs80Model2Machine machine = Trs80Model2RomTests.Create();
            machine.Drives[0].Insert(floppy, "M2LSDOS631.dmk", format);
            ulong time = 0;
            foreach ((double at, string text) in script)
            {
                ulong target = (ulong)(at * Trs80Model2Timing.ClockHertz);
                machine.Run(target - time);
                time = target;
                foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
            }

            machine.Run((ulong)(finish * Trs80Model2Timing.ClockHertz) - time);

            const int Cells = 80 * 24;
            byte[] oracle = dump[0x10000..(0x10000 + Cells)];
            Console.WriteLine(Screen(oracle, 80));
            Encoding.Latin1.GetString(oracle).Should().Contain("FLOPPY/DCT", "MAME listed the directory");
            if (writes)
            {
                Encoding.Latin1.GetString(oracle).Should().Contain("SAVED/CMD    +", "MAME wrote the file");
            }

            Match(oracle, [.. Enumerable.Range(0, Cells).Select(machine.Bus.Video.Read)], 80);
        }
        finally
        {
            work.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  TRSDOS-II 4.2 boots with 512K, takes the date and time, runs <c>BOOT16</c>, which loads and then stops with
    ///  <c>68000 Memory Fault</c> on both sides, as neither has the Model 16's 68000 board, and lists its directory.
    ///  MAME 0.264 and 0.289 refuse its Teledisk image for cylinder 72 side 1, which Teledisk listed over more than one
    ///  turn, so MAME runs an IMD copy that the media library writes from the image as read here, and this side runs
    ///  the Teledisk image itself. MAME's clock gains over a minute as TRSDOS-II boots (see
    ///  <see cref="AllowHeadingTime"/>), so the heading's time is checked against the time the clock was set instead.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Model2TrsdosIIMatchesMame()
    {
        string disk = TestMedia.PathOf("trs80-disks", "M16TRSDOS42.td0");
        if (!File.Exists(disk)) { Assert.Inconclusive($"{disk} is missing."); }
        string mame = FindMame();
        string sets = Path.Join(Root, "trs80-roms", "mame");
        if (!Directory.Exists(sets) || !Directory.EnumerateFiles(sets, "trs80m2.*").Any())
        {
            Assert.Inconclusive("MAME's trs80m2 ROM set is missing.");
        }

        (FloppyDisk floppy, string format) = Trs80DiskImage.Read(File.ReadAllBytes(disk), ".td0");
        DirectoryInfo work = Directory.CreateTempSubdirectory("retrocore-imd");
        string copy = Path.Join(work.FullName, "M16TRSDOS42.imd");
        try
        {
            EncodedImage imd = ImdFormat.Encode(floppy);
            imd.Losses.Should().BeEmpty("MAME's copy holds all the Teledisk image's sectors");
            File.WriteAllBytes(copy, imd.Bytes);

            // Both ask for the date by 29 seconds and are ready again by 59, BOOT16 having stopped.
            const double Set = 36;
            const double Listed = 60;
            (double At, string Text)[] script =
            [
                .. Keystrokes(30, "11/14/1986\r"),
                .. Keystrokes(Set, "12.00.00\r"),
                .. Keystrokes(Listed, "DIR\r")
            ];

            const double Finish = 75;
            byte[] dump = RunMame(
                mame, sets, "trs80m2", ":video_ram", script, Finish, copy, ["-bios", "9733", "-ramsize", "512K"], cpu: ":u12");

            Trs80Model2Machine machine = Trs80Model2RomTests.Create(ramKilobytes: 512);
            machine.Drives[0].Insert(floppy, "M16TRSDOS42.td0", format);
            ulong time = 0;
            foreach ((double at, string text) in script)
            {
                ulong target = (ulong)(at * Trs80Model2Timing.ClockHertz);
                machine.Run(target - time);
                time = target;
                foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
            }

            machine.Run((ulong)(Finish * Trs80Model2Timing.ClockHertz) - time);

            const int Cells = 80 * 24;
            byte[] oracle = dump[0x10000..(0x10000 + Cells)];
            Console.WriteLine(Screen(oracle, 80));
            Encoding.Latin1.GetString(oracle).Should().Contain("BIGBEN", "MAME listed the directory");
            byte[] ours = [.. Enumerable.Range(0, Cells).Select(machine.Bus.Video.Read)];

            // The clock starts at the time's ENTER, its ninth key; the listing starts at DIR's ENTER, its fourth.
            AllowHeadingTime(oracle, ours, elapsed: (Listed + 0.3) - (Set + 0.8));
            Match(oracle, ours, 80);
        }
        finally
        {
            work.Delete(recursive: true);
        }
    }

    private static string Root => ExternalTestData.Root;

    // A time in a TRSDOS directory heading, hours, minutes and seconds.
    [GeneratedRegex(@"\d\d\.\d\d\.(\d\d)", RegexOptions.CultureInvariant)]
    private static partial Regex Clock();

    // MAME's Model II clock gains two or three seconds as TRSDOS starts, raising the NMI again when TRSDOS enables it
    // after an acknowledged tick (the clock here latches each tick: Trs80Model2Tests.ClockLatchesEachTick),
    // so the seconds of the time in a directory listing's heading may differ: both headings must show a time at the
    // same place, and its seconds are taken from MAME's.
    private static void AllowHeadingSeconds(byte[] oracle, byte[] ours)
    {
        System.Text.RegularExpressions.Match theirs = Clock().Match(Encoding.Latin1.GetString(oracle, 0, 80));
        System.Text.RegularExpressions.Match mine = Clock().Match(Encoding.Latin1.GetString(ours, 0, 80));
        theirs.Success.Should().BeTrue("MAME's heading shows the time");
        mine.Success.Should().BeTrue("the heading shows the time");
        mine.Index.Should().Be(theirs.Index, "the heading shows the time where MAME's does");
        Console.WriteLine($"The heading's time: {mine.Value} here, {theirs.Value} in MAME.");
        int seconds = theirs.Groups[1].Index;
        ours[seconds] = oracle[seconds];
        ours[seconds + 1] = oracle[seconds + 1];
    }

    // MAME's Model II clock raises the NMI again whenever port $FF is written with the clock interrupt enabled while
    // the divided vertical sync is high, where the Technical Reference Manual's logic latches each tick, which
    // reading $FE clears (Trs80Model2Tests.ClockLatchesEachTick). TRSDOS-II writes $FF hundreds of times a second
    // as it boots, and MAME 0.289 then acknowledges up to about 280 ticks a second where 30 come, gaining over a
    // minute (0.264's heading, run by hand, gained as much). The heading's time here must be the time since the clock
    // was set, 12.00.00, within the listing's start, and the whole time is taken from MAME's.
    private static void AllowHeadingTime(byte[] oracle, byte[] ours, double elapsed)
    {
        System.Text.RegularExpressions.Match theirs = Clock().Match(Encoding.Latin1.GetString(oracle, 0, 80));
        System.Text.RegularExpressions.Match mine = Clock().Match(Encoding.Latin1.GetString(ours, 0, 80));
        theirs.Success.Should().BeTrue("MAME's heading shows the time");
        mine.Success.Should().BeTrue("the heading shows the time");
        mine.Index.Should().Be(theirs.Index, "the heading shows the time where MAME's does");
        Console.WriteLine($"The heading's time: {mine.Value} here, {theirs.Value} in MAME.");
        TimeSpan time = TimeSpan.ParseExact(mine.Value, @"hh\.mm\.ss", CultureInfo.InvariantCulture) - TimeSpan.FromHours(12);
        time.TotalSeconds.Should().BeInRange(Math.Floor(elapsed), Math.Ceiling(elapsed) + 2, "the clock keeps time from when it was set");
        theirs.Value.Length.Should().Be(mine.Value.Length);
        Encoding.Latin1.GetBytes(theirs.Value).CopyTo(ours, theirs.Index);
    }

    // An entry for each key in the text, a tenth of a second apart from the time given.
    private static IEnumerable<(double At, string Text)> Keystrokes(double at, string text) =>
        text.Select((character, index) => (at + (index / 10.0), character.ToString()));

    // Returns MAME's dump, the address space then video RAM, and the machine here, once their screens match.
    private static (byte[] Dump, Trs80Model3Machine Machine) Compare(
        Trs80Model3Variant variant,
        (double At, string Text)[] script,
        double finish,
        string? disk,
        string landmark)
    {
        string mame = FindMame();
        string driver = variant == Trs80Model3Variant.Model4 ? "trs80m4" : "trs80m3";
        string sets = Path.Join(Root, "trs80-roms", "mame");
        string? built = null;

        // Each driver needs its own set, as a zip, 7z or folder: trs80m4's ROM is not in trs80m3's.
        bool installed = Directory.Exists(Path.Join(sets, driver));
        installed |= Directory.Exists(sets) && Directory.EnumerateFiles(sets, driver + ".*").Any();
        if (!installed)
        {
            if (variant != Trs80Model3Variant.Model4)
            {
                Assert.Inconclusive($"MAME's {driver} ROM set is missing.");
            }

            built = sets = BuildModel4Set();
        }

        byte[] dump;
        try
        {
            dump = RunMame(mame, sets, driver, ":videoram", script, finish, disk);
        }
        finally
        {
            if (built is not null) { Directory.Delete(built, recursive: true); }
        }

        Trs80Model3Machine machine = Create(variant, disk);
        Run(machine, script, finish);

        // The Model III's screen, 64x16, fills its 1K of video RAM. The Model 4's first 1,920 bytes, its 80x24 screen
        // while the 6845 starts at 0 as the DOSes here leave it, are compared in either mode, so that a mode this side
        // failed to switch to cannot hide the cells past 64x16; past them a DOS's leftovers differ. The screens are
        // shown as this side's mode lays them out.
        int cells = variant == Trs80Model3Variant.Model4 ? 80 * 24 : 64 * 16;
        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        int shown = columns * machine.Bus.Video.Rows;
        byte[] oracle = dump[0x10000..(0x10000 + cells)];
        byte[] ours = [.. Enumerable.Range(0, cells).Select(machine.Bus.Video.Read)];
        Console.WriteLine(Screen(oracle, columns));

        // A line's text runs on in video RAM however the rows wrap, so the landmark is found in either mode.
        Encoding.Latin1.GetString(oracle).Should().Contain(landmark, "MAME got through the script");

        // A DOS blinks its cursor, so the two may catch it in different phases: one cell may differ, where one side
        // shows a space, and only where the cursor waits, after everything else on the screen.
        int[] differing = [.. Enumerable.Range(0, oracle.Length).Where(index => oracle[index] != ours[index])];
        if (differing is [int cursor]
            && cursor < shown
            && (oracle[cursor] == ' ' || ours[cursor] == ' ')
            && oracle.AsSpan(cursor + 1, shown - cursor - 1).IndexOfAnyExcept((byte)' ') < 0)
        {
            ours[cursor] = oracle[cursor];
        }

        Match(oracle, ours, columns);
        return (dump, machine);
    }

    // Without MAME's sets, builds its trs80m4 set from the SDK's sources, which are byte-identical to its dumps: the
    // hashes are those MAME lists for the set (mame -listroms trs80m4), so MAME runs the same bytes it would.
    private static string BuildModel4Set()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] system = Trs80SdkModules.AssembleModel3(Path.Join(roms, "Model3.asm"), 4).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules
            .AssembleModel3CharacterGenerator(Path.Join(roms, "Model3CharacterGenerator.asm"), model4P: false)
            .Sections[0].Bytes.ToArray();

        Convert.ToHexStringLower(SHA1.HashData(system)).Should().Be("752555fdd0ff23abc9f35c6e03d9d9b4c0e9677b");
        Convert.ToHexStringLower(SHA1.HashData(characters)).Should().Be("c52ee41439bd5e57c3b113ebfd61c951e2af4446");

        string root = Directory.CreateTempSubdirectory("retrocore-trs80m4").FullName;
        string set = Directory.CreateDirectory(Path.Join(root, "trs80m4")).FullName;
        File.WriteAllBytes(Path.Join(set, "trs80m4.rom"), system);
        File.WriteAllBytes(Path.Join(set, "8044316a.u36"), characters);
        return root;
    }

    // A script entry that presses or releases a key by MAME's name for it on row 7 (LINE7).
    private static string Key(string field, bool pressed) => $"@:LINE7,{field},{(pressed ? 1 : 0)}";

    // The key a MAME row 7 field name presses.
    private static Trs80Key Row7Key(string field) => field switch
    {
        "Left Shift" => Trs80Key.Shift,
        "Right Shift" => Trs80Key.RightShift,
        "F1" => Trs80Key.F1,
        "F2" => Trs80Key.F2,
        "F3" => Trs80Key.F3,
        _ => throw new ArgumentOutOfRangeException(nameof(field), field, "Not a row 7 key.")
    };

    // Compares video RAM byte for byte, showing this side's screen and the first differing cell when they differ.
    private static void Match(byte[] oracle, byte[] ours, int columns)
    {
        int first = Enumerable.Range(0, oracle.Length).FirstOrDefault(index => oracle[index] != ours[index], -1);
        if (first < 0) { return; }
        Console.WriteLine($"Ours:\n{Screen(ours, columns)}");
        Assert.Fail($"Video RAM differs at cell {first}, row {first / columns}, column {first % columns}: "
            + $"${ours[first]:X2} here, ${oracle[first]:X2} in MAME.");
    }

    private static Trs80Model3Machine Create(Trs80Model3Variant variant, string? disk)
    {
        if (disk is null) { return Create(variant, image: null, label: ""); }
        (FloppyDisk image, string format) = Trs80DiskImage.Read(File.ReadAllBytes(disk), Path.GetExtension(disk));
        return Create(variant, image, Path.GetFileName(disk), format);
    }

    /// <summary>
    ///  Creates a Model III or 4 as MAME's is, from the SDK's ROM sources, with a disk in drive 0 and the controller
    ///  fitted, or neither.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The disk, or null for none.</param>
    /// <param name="label">The disk's label.</param>
    /// <param name="format">The disk's image format.</param>
    /// <returns>The machine.</returns>
    internal static Trs80Model3Machine Create(Trs80Model3Variant variant, FloppyDisk? image, string label, string format = "DMK")
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        int model = variant == Trs80Model3Variant.Model4 ? 4 : 3;
        byte[] system = Trs80SdkModules.AssembleModel3(Path.Join(roms, "Model3.asm"), model).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules
            .AssembleModel3CharacterGenerator(Path.Join(roms, "Model3CharacterGenerator.asm"), model4P: false)
            .Sections[0].Bytes.ToArray();

        // MAME's Model III has 48K, its Model 4 64K. Its drives are a configuration switch, off by default, which the
        // runs with a disk turn on: the controller is fitted when they are.
        Trs80Model3Configuration configuration = new()
        {
            Variant = variant,
            RamKilobytes = variant == Trs80Model3Variant.Model4 ? 64 : 48,
            DiskController = image is not null
        };

        Trs80Model3Machine machine = new(configuration, new Trs80Model3Roms(system, characters));
        if (image is not null) { machine.Drives[0].Insert(image, label, format); }
        return machine;
    }

    /// <summary>
    ///  Runs the schedule in the devices' time, which counts 2 MHz T-states whether the Z80 runs at 2 or 4 MHz,
    ///  typing each entry when its time comes.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="script">Each entry's time in seconds and its keys.</param>
    /// <param name="finish">The time in seconds to run to.</param>
    internal static void Run(Trs80Model3Machine machine, (double At, string Text)[] script, double finish)
    {
        double time = 0;
        void RunTo(double seconds)
        {
            double target = seconds * Trs80Model3Timing.ClockHertz;
            while (time < target)
            {
                bool fast = machine.Bus.Fast;
                machine.StepCycle();
                time += fast ? 0.5 : 1;
            }
        }

        // Type, as MAME, types an uppercase letter with shift, which matters where a DOS starts with caps lock off, as
        // TRSDOS 6 and LS-DOS do.
        foreach ((double at, string text) in script)
        {
            RunTo(at);
            if (text.StartsWith("@:LINE7,", StringComparison.Ordinal))
            {
                string[] parts = text.Split(',');
                machine.Bus.Keyboard.Set(Row7Key(parts[1]), pressed: parts[2] == "1");
                continue;
            }

            foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
        }

        RunTo(finish);
    }

    private static byte[] RunMame(
        string mame,
        string sets,
        string driver,
        string share,
        (double At, string Text)[] script,
        double finish,
        string? disk,
        string[]? options = null,
        string cpu = ":maincpu")
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            // No .ini file is read, so neither the user's settings nor a machine's own, such as a trs80m3.ini choosing
            // another BIOS, change the run.
            List<string> arguments =
            [
                driver, "-rompath", sets, "-cfg_directory", Path.Join(work, "cfg"), "-nvram_directory", work,
                "-noreadconfig", "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-seconds_to_run", ((int)finish + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", FindTool("Trs80Model3Oracle.lua")
            ];

            arguments.AddRange(options ?? []);
            // The Model III's and 4's drives are a configuration switch, which a run with a disk turns on; the Model
            // II's are always fitted.
            if (disk is not null && driver != "trs80m2")
            {
                Directory.CreateDirectory(Path.Join(work, "cfg"));
                File.WriteAllText(Path.Join(work, "cfg", driver + ".cfg"), $$"""
                    <?xml version="1.0"?>
                    <mameconfig version="10"><system name="{{driver}}"><input>
                    <port tag=":CONFIG" type="CONFIG" mask="128" defvalue="0" value="128" />
                    </input></system></mameconfig>
                    """);
            }

            if (disk is not null)
            {
                // MAME opens a disk to write it back, which locks the file; a copy keeps the fixture free for the tests
                // that read it at the same time.
                string copy = Path.Join(work, Path.GetFileName(disk));
                File.Copy(disk, copy);
                arguments.AddRange(["-flop1", copy]);
            }

            string output = Path.Join(work, "memory.bin");
            string fired = Path.Join(work, "fired.txt");
            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            start.Environment["RETRO_SCRIPT"] = MameSchedule.Script(script);
            start.Environment["RETRO_FIRED"] = fired;
            start.Environment["RETRO_END"] = MameSchedule.Seconds(finish);
            start.Environment["RETRO_OUT"] = output;
            start.Environment["RETRO_SHARE"] = share;
            start.Environment["RETRO_CPU"] = cpu;

            // MAME's trs80m2 reads the drive's active-low two-sided and disk change signals into the PIO's port A as
            // they are, so a single-sided diskette reads as two-sided and an unopened door as opened, where the
            // Technical Reference Manual's Table 7 gives 1 for a two-sided diskette and for a door opened. TRSDOS then
            // restores the drive before each access it checks, and lists its directory seconds later. An empty drive
            // reads 0 for both in MAME (its twosid_r and dskchg_r with no image), as one that has held no disk does
            // here, so only a run with a disk is corrected.
            if (driver == "trs80m2" && disk is not null) { start.Environment["RETRO_FLIP"] = "E0,06"; }
            else { start.Environment.Remove("RETRO_FLIP"); }

            // MAME's trs80m2 doesn't initialize the divider that halves the vertical sync for its clock, so the clock's
            // phase is whatever the memory held: 0, or anything else. MAME raises the NMI as $FF enables the clock in one
            // phase and not in the other, where LS-DOS then hangs before it asks for the date. It starts at 0, as here.
            if (driver == "trs80m2") { start.Environment["RETRO_CLEAR"] = "m_rtc_int"; }
            else { start.Environment.Remove("RETRO_CLEAR"); }
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            // Both streams drain as MAME runs, so the timeout holds even if MAME stops with them open.
            Task<string> errors = process.StandardError.ReadToEndAsync();
            Task<string> standard = process.StandardOutput.ReadToEndAsync();
            if (!process.WaitForExit(120_000))
            {
                process.Kill(entireProcessTree: true);
                process.WaitForExit();
                Assert.Fail("MAME did not finish within 120 seconds.");
            }

            Task.WaitAll(errors, standard);
            File.Exists(output).Should().BeTrue($"the Lua script dumps memory: {errors.Result}");
            MameSchedule.ShouldHaveFiredOnTime(script, File.ReadAllText(fired));
            return File.ReadAllBytes(output);
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    private static string FindMame()
    {
        string? named = Environment.GetEnvironmentVariable("RETROCORE_MAME");
        string[] candidates = named is not null
            ? [named]
            : [Path.Join(Root, "mame", "mame.exe"), Path.Join(Root, "mame", "mame"), "/usr/games/mame", "/usr/bin/mame"];

        string? found = candidates.FirstOrDefault(File.Exists);
        if (found is null) { Assert.Inconclusive("MAME is missing."); }
        return found;
    }

    // Video RAM as text, a line to a row: graphics characters as #, control codes as dots.
    private static string Screen(byte[] video, int columns)
    {
        string[] rows = new string[video.Length / columns];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] line = new char[columns];
            for (int column = 0; column < columns; column++)
            {
                byte code = video[(row * columns) + column];
                line[column] = code is >= 0x20 and < 0x7F ? (char)code : code >= 0x80 ? '#' : '.';
            }

            rows[row] = new string(line).TrimEnd();
        }

        return string.Join('\n', rows).TrimEnd('\n');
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
