// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Diagnostics;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer against MAME: the same keystrokes at the same emulated times leave the same screen and BASIC
///  program in memory.
/// </summary>
[TestClass]
public class CocoOracleTests
{
    private const ushort ProgramStart = 0x0019;
    private const ushort VariablesStart = 0x001B;
    private const ushort CursorAddress = 0x0088;

    /// <summary>
    ///  Color BASIC 1.2 with Extended 1.1 on a 64 KB CoCo 2 types, lists and runs a program as MAME's does.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ExtendedColorBasicMatchesMame()
    {
        // Lowercase types unshifted letters, which Color BASIC shows as uppercase, on both.
        (double At, string Text)[] script =
        [
            (3, "10 for i=1 to 3:print i*i;:next\r"),
            (7, "20 print mem\r"),
            (10, "run\r"),
            (13, "list\r")
        ];

        Compare("coco", "b12e11", CocoModel.Coco2, 12, 11, script, finish: 17, landmark: "1  4  9");
    }

    /// <summary>
    ///  Color BASIC 1.3 on a CoCo 2B runs a program as MAME's does.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ColorBasic13MatchesMame()
    {
        (double At, string Text)[] script =
        [
            (3, "10 print \"hello\";2*21\r"),
            (7, "run\r")
        ];

        Compare("coco2b", bios: null, CocoModel.Coco2, 13, 11, script, finish: 10, landmark: "HELLO 42");
    }

    /// <summary>
    ///  Extended Color BASIC 2.0 on a 128 KB CoCo 3 runs a program in its 32-column screen as MAME's does.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Coco3MatchesMame()
    {
        (double At, string Text)[] script =
        [
            (4, "10 for i=1 to 4:print i*i;:next\r"),
            (8, "run\r")
        ];

        Compare("coco3", bios: null, CocoModel.Coco3, 0, 0, script, finish: 11, landmark: "1  4  9  16");
    }

    /// <summary>
    ///  The 1986 GIME's timer and border interrupts count as MAME's do, in a field timed by the vertical border: a
    ///  machine-language loop, polling <c>$FF92</c> with interrupts masked, counts the timer's underflows at the slow
    ///  input with a value of 1 (three lines each), then at the fast input with 1491 (417 µs each), then the
    ///  horizontal border's lines; BASIC prints the timer's counts to the nearest ten, so a phase that moves one by
    ///  one does not matter but the timer's offset and rates do, and the lines exactly, the GIME's 263.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 263-line field is MAME's after 0.289 (its raster timing, 2026-11-02, b2f889a0a). 0.289 and older count
    ///   262 lines, so with them only the timer's counts are MAME's, and the lines must be MAME's 262 and one more. A
    ///   build from master reports 0.289 until the next release and counts 263, so either is taken from 0.289.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Coco3GimeTimerAndBordersMatchMame()
    {
        // The field's lines are the last number printed, on a line of their own with the timer's two counts.
        bool shortField = ExternalTestData.MameRelease(Mame(out _)) <= 289;
        Compare(
            "coco3",
            bios: null,
            CocoModel.Coco3,
            0,
            0,
            GimeCountScript,
            finish: 64,
            landmark: " 9  4  263",
            oracleScreen: screen => shortField ? screen.Replace(" 9  4  262", " 9  4  263", StringComparison.Ordinal) : screen);
    }

    /// <summary>
    ///  The script for <see cref="Coco3GimeTimerAndBordersMatchMame"/>, typed lowercase, as unshifted keys. The loop
    ///  at <c>$7000</c>: <c>ORCC #$50</c>; acknowledge <c>$FF92</c>; <c>LDX #0</c>; wait for the vertical border;
    ///  then until the next, <c>LEAX 1,X</c> for each read of <c>$FF92</c> with the bit at <c>$7013</c> set;
    ///  <c>STX $7100</c>; <c>CLR $FF92</c>; <c>ANDCC #$AF</c>; <c>RTS</c>. On Retrocore it prints 9, 4 and 263 on the
    ///  1986 GIME, and 13, 4 and 263 on the 1987 GIME.
    /// </summary>
    private static readonly (double At, string Text)[] GimeCountScript =
    [
        (4, "10 clear200,&h6fff\r"),
        (7, "20 a$=\"1a50b6ff928e0000b6ff92850827f9b6ff92852027023001850827f3bf71007fff921caf39\"\r"),
        (15, "30 fori=0to36:poke&h7000+i,val(\"&h\"+mid$(a$,i*2+1,2)):next\r"),
        (22, "40 poke&hff91,0:poke&hff95,1:poke&hff94,0:poke&h7013,32:poke&hff92,40:exec&h7000:gosub90\r"),
        (31, "50 poke&hff91,32:poke&hff95,211:poke&hff94,5:poke&hff92,40:exec&h7000:gosub90\r"),
        (39, "60 poke&h7013,16:poke&hff92,24:exec&h7000:printpeek(&h7100)*256+peek(&h7101)\r"),
        (47, "70 poke&hff94,0:poke&hff95,0:poke&hff91,0:end\r"),
        (52, "90 printint((peek(&h7100)*256+peek(&h7101)+5)/10);:return\r"),
        (59, "run\r")
    ];

    /// <summary>
    ///  The Dragon 32's BASIC runs a program as MAME's does: its keys by its own matrix, its integer and floating-point
    ///  results, and an error.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Dragon32MatchesMame()
    {
        (double At, string Text)[] script =
        [
            (3, "10 for i=1 to 4:print i*i;sqr(i):next\r20 print \"@:;,-./xyz\";7*6\r"),
            (13, "run\r"),
            (16, "prnt\r?mem\r")
        ];

        Compare("dragon32", bios: null, CocoModel.Dragon32, 0, 0, script, finish: 20, landmark: "@:;,-./XYZ 42");
    }

    /// <summary>
    ///  The Dragon 32 signs on with the screen MAME's has two seconds after power on.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Dragon32SignsOnAsMame()
    {
        Compare("dragon32", bios: null, CocoModel.Dragon32, 0, 0, [], finish: 2, landmark: "16K BASIC INTERPRETER 1.0");
    }

    /// <summary>
    ///  The Dragon 64 and the machines built as it is run a program and start their 64K mode as MAME's do.
    /// </summary>
    /// <param name="driver">MAME's driver.</param>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("dragon64", CocoModel.Dragon64)]
    [DataRow("tanodr64", CocoModel.Tano64)]
    [DataRow("dragon200", CocoModel.Dragon200)]
    [TestCategory("Conformance")]
    public void Dragon64KModeMatchesMame(string driver, CocoModel model)
    {
        (double At, string Text)[] script =
        [
            (3, "10 for i=1 to 3:print i*i;sqr(i):next\rexec\r"),
            (9, "cls:run\r?mem;varptr(i)\r")
        ];

        Compare(driver, bios: null, model, 0, 0, script, finish: 14, landmark: " 9  1.73205081");
    }

    /// <summary>
    ///  The Dragon 200-E shows its lowercase, accented and other Spanish letters as MAME's does: the same codes, from
    ///  the same keys, in the ROM's BASIC and the 64K mode's.
    /// </summary>
    /// <param name="ram">Whether to start the 64K mode first.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [TestCategory("Conformance")]
    public void Dragon200EMatchesMame(bool ram)
    {
        // MAME types every letter without SHIFT, Ñ too, so the line is in lowercase, which BASIC shows and then refuses. It
        // types the accent and its vowel as two keys, and this keyboard as one letter. Each has a second to itself, as a
        // blink of the cursor soon after a character can lose the accent, and none is typed in the 64K mode, where an
        // accent leaves the keyboard dead to all but vowels.
        (double At, string Text)[] script =
        [
            (3, "10 FOR I=1 TO 3:PRINT I*I;SQR(I):NEXT\r"),
            (8, ram ? "EXEC 48000\r" : "\r"),
            (11, "RUN\r"),
            (13, "POKE &H149,0\r"),
            (15, "print\"abc ü ¡a? ¿b? @;+")
        ];

        (double, string)[] accented = ram ? [] : [(19, "á"), (20, "é"), (21, "í"), (22, "ó"), (23, "ú")];
        (double, string)[] accents = ram ? [] : [(19, "'a"), (20, "'e"), (21, "'i"), (22, "'o"), (23, "'u")];

        Compare(
            "dragon200e",
            bios: null,
            CocoModel.Dragon200E,
            0,
            0,
            [.. script, .. accented, (24, "ñ\"\r")],
            finish: 27,
            landmark: " 9  1.73205081",
            oracleScript: [.. script, .. accents, (24, "Ñ\"\r")]);
    }

    /// <summary>
    ///  The Brazilian clones and the Micro-SEP Model 3 sign on, run a program and report an error as MAME's do.
    /// </summary>
    /// <param name="driver">MAME's driver.</param>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("cp400", CocoModel.Cp400)]
    [DataRow("mx1600", CocoModel.Mx1600)]
    [DataRow("lzcolor64", CocoModel.Color64)]
    [DataRow("cd6809", CocoModel.Cd6809)]
    [DataRow("msm3", CocoModel.Microsep3)]
    [TestCategory("Conformance")]
    public void ClonesMatchMame(string driver, CocoModel model)
    {
        (double At, string Text)[] script =
        [
            (4, "10 for i=1 to 4:print i*i;sqr(i):next\r"),
            (9, "run\r"),
            (12, "prnt\r?mem\r")
        ];

        Compare(driver, bios: null, model, 0, 0, script, finish: 16, landmark: " 9  1.73205081");
    }

    /// <summary>
    ///  The Micro-SEP 1600's Spanish BASIC signs on, stores, lists and runs a program as MAME's does, with the tokens
    ///  Color BASIC's words have.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void Microsep1600MatchesMame()
    {
        (double At, string Text)[] script =
        [
            (4, "10 desde i=1 al 4:imprim i*i;raiz(i):sgte\r"),
            (10, "correr\r"),
            (13, "prnt\rlistar\r")
        ];

        Compare("ms1600", bios: null, CocoModel.Microsep1600, 0, 0, script, finish: 18, landmark: "10 DESDE I=1 AL 4:IMPRIM");
    }

    /// <summary>
    ///  A clone with its disk controller saves a program and lists the directory as MAME's does, with the same bytes on
    ///  the disk: Prológica's and Codimex's own Disk BASIC, and Tandy's on the others.
    /// </summary>
    /// <param name="driver">MAME's driver.</param>
    /// <param name="model">The model.</param>
    /// <param name="controller">MAME's cartridge.</param>
    [TestMethod]
    [DataRow("cp400", CocoModel.Cp400, "cp450_fdc")]
    [DataRow("mx1600", CocoModel.Mx1600, "fdc")]
    [DataRow("lzcolor64", CocoModel.Color64, "fdc")]
    [DataRow("cd6809", CocoModel.Cd6809, "cd6809_fdc")]
    [DataRow("ms1600", CocoModel.Microsep1600, "fdc")]
    [DataRow("msm3", CocoModel.Microsep3, "fdc")]
    [TestCategory("Conformance")]
    public void CloneDiskMatchesMame(string driver, CocoModel model, string controller)
    {
        // Disk BASIC's start-up gives the Micro-SEP 1600 English words.
        (double At, string Text)[] script = [(4, "10 print \"saved\";6*7\rsave \"hello\"\r"), (14, "dir\r")];
        const double Finish = 18;
        string mame = Mame(out string zips, "coco-clone-roms", $"{driver}.zip");
        Mame(out string tandy, "coco-roms", "coco_fdc.zip");
        byte[] formatted = JvcFormat.Write(JvcFormat.Formatted());
        string ram = CocoConfiguration.DefaultRamKilobytes(model).ToString(CultureInfo.InvariantCulture) + "K";
        (byte[] oracle, byte[]? oracleDisk) =
            RunMame(mame, $"{zips};{tandy}", driver, bios: null, ram, script, Finish, formatted, controller);

        CocoMachine machine = new(
            new() { Model = model },
            CocoTestRoms.Load(model),
            new CocoDiskController(CocoTestRoms.CloneDiskBasic(model)));

        FloppyDisk disk = JvcFormat.Read(formatted);
        machine.Bus.DiskController?.Drives[0].Insert(disk, "formatted", "dsk");
        Play(machine, script, Finish);

        int cursor = (oracle[CursorAddress] << 8) | oracle[CursorAddress + 1];
        string expected = Screen(address => address == cursor ? (byte)0x60 : oracle[address]);
        Console.WriteLine(expected);
        expected.Should().Contain("HELLO    BAS", "MAME got through the script");
        Screen(address => address == cursor ? (byte)0x60 : machine.Bus.Peek((ushort)address)).Should().Be(expected);
        JvcFormat.Write(disk).Should().Equal(oracleDisk);
    }

    /// <summary>
    ///  Disk Extended Color BASIC 1.1 saves a program to a formatted disk byte for byte as MAME's FDC does.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void DiskSaveMatchesMame()
    {
        (double At, string Text)[] script = [(3, "10 print \"saved\";6*7\rsave \"hello\"\r")];
        const double Finish = 14;
        string mame = Mame(out string zips);
        byte[] formatted = JvcFormat.Write(JvcFormat.Formatted());
        (byte[] oracle, byte[]? oracleDisk) = RunMame(mame, zips, "coco", "b12e11", "64K", script, Finish, formatted);

        CocoMachine machine = new(
            new() { Model = CocoModel.Coco2, RamKilobytes = 64 },
            CocoTestRoms.Load(CocoModel.Coco2),
            new CocoDiskController(CocoTestRoms.DiskBasic()));

        FloppyDisk disk = JvcFormat.Read(formatted);
        machine.Bus.DiskController?.Drives[0].Insert(disk, "formatted", "dsk");
        Play(machine, script, Finish);

        string expected = Screen(address => oracle[address]);
        Console.WriteLine(expected);
        expected.Should().Contain("SAVE \"HELLO\"", "MAME got through the script");
        Screen(address => machine.Bus.Peek((ushort)address)).Should().Be(expected);
        JvcFormat.Write(disk).Should().Equal(oracleDisk);
    }

    /// <summary>
    ///  DragonDOS formats a disk, saves a program, lists the directory and loads the program back as on MAME, with the
    ///  same screen and the same bytes on the disk.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   MAME's <c>sdtandy_fdc</c> is no oracle for SuperDOS: in 0.289 every disk command there is <c>?NR ERROR</c>.
    ///  </para>
    /// </remarks>
    /// <param name="driver">MAME's driver.</param>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("dragon32", CocoModel.Dragon32)]
    [DataRow("tanodr64", CocoModel.Tano64)]
    [TestCategory("Conformance")]
    public void DragonDiskMatchesMame(string driver, CocoModel model)
    {
        (double At, string Text)[] script =
        [
            (3, "dskinit\r"),
            (60, "10 print \"saved\";6*7\rsave \"hello\"\r"),
            (74, "new\rcls\rdir\r"),
            (80, "load \"hello\"\r"),
            (84, "list\r")
        ];

        const double Finish = 88;
        string mame = Mame(out string zips, "dragon-roms", $"{driver}.zip");
        byte[] blank = new byte[VdkFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize];
        string ram = model == CocoModel.Dragon32 ? "32K" : "64K";
        (byte[] oracle, byte[]? oracleDisk) = RunMame(mame, zips, driver, bios: null, ram, script, Finish, blank, "dragon_fdc");

        DragonDiskController pak = new(CocoTestRoms.DragonDos(), model);
        CocoMachine machine = new(new() { Model = model }, CocoTestRoms.Dragon(model), pak);
        FloppyDisk disk = JvcFormat.Read(blank);
        pak.Drives[0].Insert(disk, "blank", "JVC");
        Play(machine, script, Finish);

        int cursor = (oracle[CursorAddress] << 8) | oracle[CursorAddress + 1];
        string expected = Screen(address => address == cursor ? (byte)0x60 : oracle[address]);
        Console.WriteLine(expected);
        expected.Should().Contain("HELLO   .BAS").And.Contain("10 PRINT \"SAVED\";6*7", "MAME got through the script");
        Screen(address => address == cursor ? (byte)0x60 : machine.Bus.Peek((ushort)address)).Should().Be(expected);
        JvcFormat.Write(disk).Should().Equal(oracleDisk);
        VdkFormat.Encode(disk).Bytes[^blank.Length..].Should().Equal(oracleDisk);
    }

    private static void Play(CocoMachine machine, (double At, string Text)[] script, double finish)
    {
        foreach ((double at, string text) in script)
        {
            machine.Run((ulong)(at * machine.Configuration.Board.ClockHertz) - machine.Processor.CycleCount);
            foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character).Should().BeTrue(); }
        }

        machine.Run((ulong)(finish * machine.Configuration.Board.ClockHertz) - machine.Processor.CycleCount);
    }

    private static string Mame(out string zips, string folder = "coco-roms", string set = "coco.zip")
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        zips = Path.Join(ExternalTestData.Root, folder, "mame");
        if (!File.Exists(mame) || !File.Exists(Path.Join(zips, set)))
        {
            Assert.Inconclusive($"MAME ({mame}) or its ROMs ({Path.Join(zips, set)}) are missing.");
        }

        return mame;
    }

    private static void Compare(
        string driver,
        string? bios,
        CocoModel model,
        int color,
        int extended,
        (double At, string Text)[] script,
        double finish,
        string landmark,
        Func<string, string>? oracleScreen = null,
        (double At, string Text)[]? oracleScript = null)
    {
        CocoBoard board = CocoBoard.For(model);
        string mame = board.IsDragon
            ? Mame(out string zips, "dragon-roms", $"{driver}.zip")
            : board.CloneSet is not null ? Mame(out zips, "coco-clone-roms", $"{driver}.zip") : Mame(out zips);

        int kilobytes = model switch
        {
            CocoModel.Coco3 or CocoModel.Microsep3 => 128,
            CocoModel.Dragon32 => 32,
            _ => 64
        };

        string ram = $"{kilobytes}K";
        (byte[] oracle, _) = RunMame(mame, zips, driver, bios, ram, oracleScript ?? script, finish, disk: null);
        CocoMachine machine = CocoMachineTests.Create(model, color, extended, kilobytes);
        Play(machine, script, finish);

        // The cursor blinks, so its cell depends on the moment and is left out.
        int oracleCursor = (oracle[CursorAddress] << 8) | oracle[CursorAddress + 1];
        int cursor = (machine.Bus.Peek(CursorAddress) << 8) | machine.Bus.Peek(CursorAddress + 1);
        cursor.Should().Be(oracleCursor);
        string expected = Screen(address => address == oracleCursor ? (byte)0x60 : oracle[address]);
        if (oracleScreen is not null) { expected = oracleScreen(expected); }
        string actual = Screen(address => address == cursor ? (byte)0x60 : machine.Bus.Peek((ushort)address));
        Console.WriteLine(expected);
        expected.Should().Contain(landmark, "MAME got through the script");
        actual.Should().Be(expected);

        // The codes themselves, which tell apart the characters that the text shows alike.
        if (oracleScreen is null)
        {
            Codes(address => machine.Bus.Peek((ushort)address)).Should().Equal(Codes(address => oracle[address]));
        }

        byte[] Codes(Func<int, byte> read) =>
            [.. Enumerable.Range(0x0400, 0x200).Select(address => address == cursor ? (byte)0x60 : read(address))];

        int start = (oracle[ProgramStart] << 8) | oracle[ProgramStart + 1];
        int end = (oracle[VariablesStart] << 8) | oracle[VariablesStart + 1];
        ((machine.Bus.Peek(ProgramStart) << 8) | machine.Bus.Peek(ProgramStart + 1)).Should().Be(start);
        byte[] program = [.. Enumerable.Range(start, end - start).Select(address => machine.Bus.Peek((ushort)address))];
        program.Should().Equal(oracle[start..end]);
    }

    private static string Screen(Func<int, byte> read) => string.Join(
        '\n',
        Enumerable.Range(0, 16).Select(row => new string(
            [.. Enumerable.Range(0, 32).Select(column => CocoVideo.Character(read(0x0400 + (row * 32) + column)))])));

    // Runs MAME and returns its address space at the end and, with a disk in drive 0, the disk as MAME left it.
    private static (byte[] Memory, byte[]? Disk) RunMame(
        string mame,
        string zips,
        string driver,
        string? bios,
        string ram,
        (double At, string Text)[] script,
        double finish,
        byte[]? disk,
        string controller = "fdc")
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "memory.bin");
            string fired = Path.Join(work, "fired.txt");
            string lua = Path.GetFullPath(Path.Join(AppContext.BaseDirectory, "..", "..", "..", "..", "tools", "Trs80Oracle.lua"));
            if (!File.Exists(lua)) { lua = FindTool("Trs80Oracle.lua"); }

            List<string> arguments = [driver, "-rompath", zips, "-cfg_directory", work, "-nvram_directory", work];
            if (bios is not null) { arguments.AddRange(["-bios", bios]); }
            string image = Path.Join(work, "disk.dsk");
            arguments.AddRange(["-ramsize", ram]);
            if (disk is null)
            {
                arguments.AddRange(["-ext", ""]);
            }
            else
            {
                File.WriteAllBytes(image, disk);
                arguments.AddRange(["-ext", controller, "-flop1", image]);
            }

            arguments.AddRange(["-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo"]);
            arguments.AddRange(["-seconds_to_run", ((int)finish + 5).ToString(CultureInfo.InvariantCulture)]);
            arguments.AddRange(["-autoboot_script", lua]);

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
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            // Both streams drain as MAME runs, so a full pipe can't stall it.
            Task<string> errors = process.StandardError.ReadToEndAsync();
            Task<string> standard = process.StandardOutput.ReadToEndAsync();
            process.WaitForExit(120_000).Should().BeTrue("MAME finishes");
            Task.WaitAll(errors, standard);
            File.Exists(output).Should().BeTrue($"the Lua script dumps memory; MAME said: {standard.Result}{errors.Result}");
            MameSchedule.ShouldHaveFiredOnTime(script, File.ReadAllText(fired));
            return (File.ReadAllBytes(output), disk is null ? null : File.ReadAllBytes(image));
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
            string path = Path.Join(directory.FullName, "tools", name);
            if (File.Exists(path)) { return path; }
        }

        throw new FileNotFoundException(name);
    }
}
