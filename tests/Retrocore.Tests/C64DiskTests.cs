// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The 64 with a 1541 on its serial bus, through the kernal's and the drive's own DOS.
/// </summary>
/// <remarks>
///  <para>
///   The drive's ROMs are MAME's <c>c1541</c> set, unzipped beside the 64's (<see cref="C64MachineTests.RomRoot"/>),
///   or the SDK's builds without it; the disks are its <c>c64_flop</c> list, under
///   <c>%USERPROFILE%\Retrocore\c64-media\extract</c>. The tests that need the disks are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class C64DiskTests
{
    /// <summary>
    ///  Makes a machine with a 1541 as device 8, at power-on, on the dumps or the SDK's builds.
    /// </summary>
    /// <param name="model">The VIC-II, which sets the 64's clock against the drive's.</param>
    /// <returns>The machine, and its drive.</returns>
    internal static (C64Machine Machine, Cbm1541 Drive) Machine(VicIIModel model = VicIIModel.Mos6567R8)
    {
        C64Machine machine = C64MachineTests.Machine(model);
        return (machine, machine.AddDisk(DriveRoms()));
    }

    /// <summary>
    ///  Gets MAME's <c>c1541</c> set, or the SDK's byte-identical build of its chips without it.
    /// </summary>
    /// <returns>The drive's ROMs.</returns>
    internal static Cbm1541Roms DriveRoms() => CbmDriveRoms.Load(Path.Join(C64MachineTests.RomRoot, "c1541"));

    /// <summary>
    ///  <c>LOAD "$",8</c> reads the 1541 demo disk's directory as a program, which LIST shows, down to its blocks
    ///  free, on both standards.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8)]
    [DataRow(VicIIModel.Mos6567R56A)]
    [DataRow(VicIIModel.Mos6569)]
    public void DirectoryLists(VicIIModel model)
    {
        (C64Machine machine, Cbm1541 drive) = Machine(model);
        byte[] image = Image("1541demo", "1541-demo.1540024-02.d64");
        drive.Drive.Insert(D64Format.Read(image), "1541-demo.d64", "D64");
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"$\",8\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "LIST\r");
        WaitForReady(machine);
        Shows(machine, drive, $"{FreeBlocks(image)} BLOCKS FREE.");
        Shows(machine, drive, "\"PERFORMANCE TEST\"");
    }

    /// <summary>
    ///  The 1541 demo disk's programs run: HOW TO USE prints its instructions, and C-64 WEDGE loads DOS 5.1 from the
    ///  disk, whose <c>@$</c> lists the directory.
    /// </summary>
    [TestMethod]
    public void DemoDiskRuns()
    {
        (C64Machine machine, Cbm1541 drive) = Machine();
        drive.Drive.Insert(D64Format.Read(Image("1541demo", "1541-demo.1540024-02.d64")), "1541-demo.d64", "D64");
        C64MachineTests.RunToReady(machine);

        C64MachineTests.Type(machine, "LOAD\"HOW TO USE\",8\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        machine.RunFor(TimeSpan.FromSeconds(3));
        Shows(machine, drive, "DISKETTE INSTRUCTIONS");

        // The reset keeps RAM, and so the old screen, until the kernal clears it.
        machine.Reset();
        machine.RunFor(TimeSpan.FromSeconds(1));
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"C-64 WEDGE\",8\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        WaitForReady(machine);
        Shows(machine, drive, "DOS MANAGER");
        // The wedge lists the directory without a READY.
        C64MachineTests.Type(machine, "@$\r");
        WaitForText(machine, "BLOCKS FREE.");
        Shows(machine, drive, "BLOCKS FREE.");
    }

    /// <summary>
    ///  A blank disk formatted with <c>N</c> takes a program with SAVE, which LOAD brings back and VERIFY finds the
    ///  same; then <c>R</c> renames it, <c>S</c> scratches it, <c>V</c> validates the disk and <c>I</c> initializes it,
    ///  each answering on the command channel. The disk saves as a D64 that names the file.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8)]
    [DataRow(VicIIModel.Mos6569)]
    public void FormatSaveLoadAndCommands(VicIIModel model)
    {
        (C64Machine machine, Cbm1541 drive) = Machine(model);
        CommodoreDisk disk = CommodoreDisk.Blank();
        drive.Drive.Insert(disk, "blank", "G64", changed: true);
        C64MachineTests.RunToReady(machine);

        Command(machine, "N0:RETROCORE,RC").Should().Contain("RESULT 0 OK");
        C64MachineTests.Type(machine, "NEW\r10 PRINT \"DISK\";6*7\r");
        C64MachineTests.Type(machine, "SAVE\"PROG\",8\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "NEW\rLOAD\"PROG\",8\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        WaitForReady(machine);
        Shows(machine, drive, "DISK 42");
        C64MachineTests.Type(machine, "VERIFY\"PROG\",8\r");
        WaitForReady(machine);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "OK", Screen(machine));

        (byte[] image, IReadOnlyList<string> unreadable) = D64Format.Write(disk);
        unreadable.Should().BeEmpty();
        image.AsSpan(((17 * 21) + 1) * 256, 256).IndexOf("PROG"u8).Should().BePositive("the directory names the file");

        Command(machine, "R0:RENAMED=PROG").Should().Contain("RESULT 0 OK");
        Command(machine, "S0:RENAMED").Should().Contain("RESULT 1 FILES SCRATCHED");
        Command(machine, "V0").Should().Contain("RESULT 0 OK");
        Command(machine, "I0").Should().Contain("RESULT 0 OK");
    }

    /// <summary>
    ///  Two drives, as devices 8 and 9, each list their own disk; the machine lists them as its devices, and one
    ///  taken off the bus no longer answers.
    /// </summary>
    [TestMethod]
    public void DrivesListTheirOwnDisks()
    {
        (C64Machine machine, Cbm1541 first) = Machine();
        Cbm1541 second = machine.AddDisk(DriveRoms(), 9);
        machine.Disks.Select(unit => unit.Address).Should().Equal(8, 9);
        machine.Devices.Should().Equal(machine.Cassette, first.Drive, second.Drive);
        FluentActions.Invoking(() => machine.AddDisk(DriveRoms(), 9)).Should().Throw<ArgumentException>();

        byte[] demo = Image("1541demo", "1541-demo.1540024-02.d64");
        byte[] other = Image("c64demo");
        first.Drive.Insert(D64Format.Read(demo), "1541-demo.d64", "D64");
        second.Drive.Insert(D64Format.Read(other), "c64-demo.d64", "D64");
        C64MachineTests.RunToReady(machine);

        ListsDisk(machine, first, 8, demo);
        ListsDisk(machine, second, 9, other);

        machine.RemoveDisk(9).Should().BeTrue();
        machine.RemoveDisk(9).Should().BeFalse();
        machine.Devices.Should().Equal(machine.Cassette, first.Drive);
        C64MachineTests.Type(machine, "NEW\rLOAD\"$\",9\r");
        WaitForReady(machine);
        Shows(machine, first, "DEVICE NOT PRESENT");
    }

    /// <summary>
    ///  The reset line resets the drives with the 64: a drive's processor starts again at its reset vector, which it
    ///  reaches after the reset's seven cycles.
    /// </summary>
    [TestMethod]
    public void ResetResetsTheDrives()
    {
        (C64Machine machine, Cbm1541 drive) = Machine();
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        ushort vector = (ushort)(drive.Bus.Read(0xFFFC) | (drive.Bus.Read(0xFFFD) << 8));
        machine.Reset();

        // Twelve of the 64's cycles, 11 or 12 of the drive's: the reset's seven, then an instruction or two.
        machine.Run(12);
        drive.Processor.Registers.ProgramCounter.Should().BeInRange(vector, (ushort)(vector + 4));
    }

    /// <summary>
    ///  Programs from MAME's <c>c64_flop</c> list load from their disks with <c>LOAD"*",8</c>, to BASIC's start.
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    [TestMethod]
    [DataRow("c64demo")]
    [DataRow("bldrdash")]
    public void MameDiskLoads(string software)
    {
        (C64Machine machine, Cbm1541 drive) = Machine();
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(Image(software));
        drive.Drive.Insert(disk, software, codec.Format);
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"*\",8\r");
        WaitForReady(machine);
        Shows(machine, drive, "LOADING");
        if (Screen(machine).Contains("ERROR", StringComparison.Ordinal))
        {
            Assert.Fail(DriveState(machine, drive));
        }

        (machine.Bus.Peek(0x2D) | (machine.Bus.Peek(0x2E) << 8)).Should().BeGreaterThan(0x0810, "a program loaded");
    }

    /// <summary>
    ///  Fast loaders from MAME's <c>c64_flop</c> list, which upload code to the drive and move bytes over CLK and DATA
    ///  on their own timing, load their programs to their menus or title screens. The disks go in write protected, as
    ///  MAME mounts a list's originals, which had no notch. The 1660 modem demo times its loader for NTSC, so it runs
    ///  on the 6567R8; it waits for a key on its first page, whose text is read in the upper-case set, which drops its
    ///  capitals.
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    /// <param name="model">The VIC-II.</param>
    /// <param name="text">Text the program's screen shows once it has loaded.</param>
    /// <param name="startsItself">Whether the program starts itself once loaded, so needs no RUN.</param>
    [TestMethod]
    [DataRow("1660demo", VicIIModel.Mos6567R8, "ELCOME TO", true)]
    [DataRow("2ndreal", VicIIModel.Mos6567R8, "1 - AUTOSTART DEMO", false)]
    [DataRow("2ndreal", VicIIModel.Mos6569, "1 - AUTOSTART DEMO", false)]
    public void FastLoadersLoad(string software, VicIIModel model, string text, bool startsItself)
    {
        (C64Machine machine, Cbm1541 drive) = Machine(model);
        const bool writeProtected = true;
        const int seconds = 60;
        bool ranInDrive = LoadAndRun(machine, drive, software, writeProtected, startsItself, seconds, until: text);
        Shows(machine, drive, text);
        ranInDrive.Should().BeTrue("the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  Bionic Commando, Capcom U.S.A.'s release, loads with its fast loader on NTSC to its title, whose menu offers to
    ///  start the game.
    /// </summary>
    [TestMethod]
    public void BionicCommandoLoads()
    {
        (C64Machine machine, Cbm1541 drive) = Machine();
        const bool writeProtected = true;
        const bool startsItself = false;
        const int seconds = 150;
        const string title = "START GAME";
        bool ranInDrive = LoadAndRun(machine, drive, "bionicco", writeProtected, startsItself, seconds, until: title);
        Shows(machine, drive, title);
        ranInDrive.Should().BeTrue("the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  Defender of the Crown's V-MAX! loader, on NTSC, moves two bits at a time over CLK and DATA with no handshake
    ///  for each pair: the drive puts them out a few cycles after it sees the 64's signal, and the 64 reads them 17 of
    ///  its cycles after it gave it, a margin of a few microseconds that holds only if each side samples the lines in
    ///  the middle of its cycle and the drives' cycles and the 64's interleave in time. Loaded, it shows Cinemaware's
    ///  title.
    /// </summary>
    [TestMethod]
    public void DefenderOfTheCrownLoads()
    {
        (C64Machine machine, Cbm1541 drive) = Machine();
        const bool writeProtected = true;
        const bool startsItself = true;
        const int seconds = 60;
        const string title = "C  I  N  E  M  A  W  A  R  E";
        bool ranInDrive = LoadAndRun(machine, drive, "dotc", writeProtected, startsItself, seconds, until: title);
        Shows(machine, drive, title);
        ranInDrive.Should().BeTrue("the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  Rambo III, Ocean's PAL release, loads its first side with its own fast loader to its attract mode, whose score
    ///  table comes through whole only if every byte does: a loader that misses its timing loads it with the table's
    ///  first rank lost.
    /// </summary>
    [TestMethod]
    public void RamboIiiLoadsItsScoreTable()
    {
        (C64Machine machine, Cbm1541 drive) = Machine(VicIIModel.Mos6569);
        const bool writeProtected = true;
        const bool startsItself = true;
        const int seconds = 90;
        const string table = "1.  MOI  500000";
        const string side = "rambo_iii_s1[ocean_1988](pal).g64";
        bool ranInDrive = LoadAndRun(
            machine,
            drive,
            "rambo3",
            writeProtected,
            startsItself,
            seconds,
            until: table,
            entry: side);

        Shows(machine, drive, table);
        ranInDrive.Should().BeTrue("the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  Rambo III, Taito's NTSC release (V-MAX! v3), loads to its attract mode's score table. Its loader counts bits
    ///  from a sync across track 20's join, an 11-zero run that reads as 12 at the zone the boot selects; only the read
    ///  amplifier's noise, which frames the run differently on each turn, gets it past.
    /// </summary>
    [TestMethod]
    public void RamboIiiNtscLoadsPastItsTrackJoin()
    {
        (C64Machine machine, Cbm1541 drive) = Machine(VicIIModel.Mos6567R8);
        const bool writeProtected = true;
        const bool startsItself = true;
        const int seconds = 90;
        const string table = "1.  MOI  500000";
        const string disk = "rambo3n/rambo_iii[taito_1989](vmax3)(!).g64";
        bool ranInDrive = LoadAndRun(
            machine,
            drive,
            "rambo3",
            writeProtected,
            startsItself,
            seconds,
            until: table,
            entry: disk);

        Shows(machine, drive, table);
        ranInDrive.Should().BeTrue("the loader ran code it put in the drive's RAM");
    }

    /// <summary>
    ///  Bounty Bob Strikes Back's loader sets the drive's port B directions from the write protect sensor, so that
    ///  on a disk with a notch, a copy, ATNA becomes an input: it floats high into the 1541's XOR gate, which then
    ///  pulls DATA whenever the 64 lets ATN go, corrupting the bytes the loader sends. The original, protected, passes
    ///  the drive's check and loads on; the copy stops with the loader's checksum error, which it writes into the
    ///  screen at <c>$065D</c> in ASCII.
    /// </summary>
    /// <param name="writeProtected">Whether the disk is protected, as the original was.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void BountyBobChecksTheWriteProtectThroughAtna(bool writeProtected)
    {
        (C64Machine machine, Cbm1541 drive) = Machine(VicIIModel.Mos6569);
        const bool startsItself = false;
        const int seconds = 60;
        bool ranInDrive = LoadAndRun(machine, drive, "bbsb", writeProtected, startsItself, seconds, until: null);
        ranInDrive.Should().BeTrue("the loader ran its code in the drive");
        byte[] message = [.. Enumerable.Range(0x065D, 14).Select(address => machine.Bus.Peek((ushort)address))];
        bool failed = message.AsSpan().SequenceEqual("CHECKSUM ERROR"u8);
        failed.Should().Be(!writeProtected, Screen(machine));

        // The copy's loader stops in a loop, BMI $021B, whose program counter reads $021B-$021D; the original's goes
        // on.
        bool stopped = machine.Processor.Registers.ProgramCounter is >= 0x021B and <= 0x021D;
        stopped.Should().Be(!writeProtected, "only the copy's loader stops");

        // The drive's check of the original's track 12 passes and marks itself so by INC $0390, which turns the
        // LDA #$00 of the drive's own lock-up into LDA #$01; the copy's load stops at track 1's block, before it.
        byte passed = (byte)(writeProtected ? 1 : 0);
        drive.Ram[0x0390].Should().Be(passed, "only the original reaches the drive's check and passes it");
    }

    // Puts a disk from MAME's list in, loads its first program with LOAD"*",8,1, RUNs it unless it starts itself, and
    // runs for up to the seconds given or until the screen shows the text; returns whether the drive ran code from its
    // RAM meanwhile.
    private static bool LoadAndRun(
        C64Machine machine,
        Cbm1541 drive,
        string software,
        bool writeProtected,
        bool startsItself,
        int seconds,
        string? until,
        string? entry = null)
    {
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(Image(software, entry));
        drive.Drive.Insert(disk, software, codec.Format);
        drive.Drive.SetWriteProtected(writeProtected);
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"*\",8,1\r");
        if (!startsItself)
        {
            WaitForReady(machine);
            C64MachineTests.Type(machine, "RUN\r");
        }

        bool ranInDrive = false;
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            ranInDrive |= drive.Processor.Registers.ProgramCounter < 0x0800;
            if (until is not null && Screen(machine).Contains(until, StringComparison.Ordinal))
            {
                break;
            }
        }

        return ranInDrive;
    }

    /// <summary>
    ///  Runs until the line above the cursor reads <c>READY.</c>, failing after 120 emulated seconds.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal static void WaitForReady(C64Machine machine)
    {
        for (int tenth = 0; tenth < 1200; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));

            if (IsReady(machine))
            {
                return;
            }
        }

        Assert.Fail($"Never READY:\n{Screen(machine)}");
    }

    // Runs until the screen shows the text, for up to 120 emulated seconds; Shows then fails if it never does.
    private static void WaitForText(C64Machine machine, string text)
    {
        for (int tenth = 0; tenth < 1200 && !Screen(machine).Contains(text, StringComparison.Ordinal); tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }
    }

    // Whether the line above the kernal's cursor row, at $D6, reads READY., as it does once a command is done.
    private static bool IsReady(C64Machine machine)
    {
        int row = machine.Bus.Peek(0xD6);
        return row is > 0 and < 25
            && !machine.Keyboard.IsTyping
            && machine.ReadTextScreen()[row - 1].StartsWith("READY.", StringComparison.Ordinal);
    }

    // LOAD "$" from a device and LIST, which must show the disk's blocks free, as its BAM counts them.
    private static void ListsDisk(C64Machine machine, Cbm1541 drive, int device, byte[] image)
    {
        C64MachineTests.Type(machine, $"NEW\rLOAD\"$\",{device}\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "LIST\r");
        WaitForReady(machine);
        Shows(machine, drive, $"{FreeBlocks(image)} BLOCKS FREE.");
    }

    // The BAM is track 18 sector 0; each track's free count is at 4 × track, and track 18's is not counted.
    private static int FreeBlocks(byte[] image)
    {
        int bam = 17 * 21 * 256;
        return Enumerable.Range(1, 35).Where(track => track != 18).Sum(track => image[bam + (4 * track)]);
    }

    // Fails with the screen and the drive's state unless the screen shows the text.
    private static void Shows(C64Machine machine, Cbm1541 drive, string text)
    {
        if (!Screen(machine).Contains(text, StringComparison.Ordinal))
        {
            Assert.Fail($"No {text}:\n{DriveState(machine, drive)}");
        }
    }

    /// <summary>
    ///  Sends a command to the drive's command channel and prints its answer: RESULT, the number and the message.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="command">The command.</param>
    /// <returns>The screen, its lines joined.</returns>
    internal static string Command(C64Machine machine, string command)
    {
        // The program clears the screen first, so only its answer shows; BASIC's lines take 80 characters at most.
        string open = "OPEN15,8,15,\"" + command + "\"";
        string program = "NEW\r5 PRINTCHR$(147)\r10 " + open + ":INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\rRUN\r";
        C64MachineTests.Type(machine, program);
        WaitForReady(machine);
        return string.Concat(machine.ReadTextScreen());
    }

    private static string DriveState(C64Machine machine, Cbm1541 drive)
    {
        string jobs = string.Join(' ', Enumerable.Range(0, 8).Select(i => drive.Ram[i].ToString("X2")));
        return $"{Screen(machine)}\npos {drive.Drive.Position} motor {drive.Drive.Motor} jobs {jobs}"
            + $" pc {drive.Processor.Registers.ProgramCounter:X4}";
    }

    /// <summary>
    ///  Reads a disk image from MAME's <c>c64_flop</c> list.
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    /// <param name="entry">The file in its zip, or null for the first.</param>
    /// <returns>The image.</returns>
    internal static byte[] Image(string software, string? entry = null)
    {
        string list = Path.Join(ExternalTestData.Root, "c64-media", "extract", "c64_flop", "c64_flop");
        string zip = Path.Join(list, software + ".zip");
        if (!File.Exists(zip))
        {
            Assert.Inconclusive("MAME's c64_flop list is missing; see c64-media's README.");
        }

        using ZipArchive archive = ZipFile.OpenRead(zip);
        ZipArchiveEntry? file = entry is null ? archive.Entries[0] : archive.GetEntry(entry);
        if (file is null)
        {
            Assert.Inconclusive($"{entry} is missing from {software}.zip.");
            return [];
        }

        using MemoryStream stream = new();
        using (Stream data = file.Open())
        {
            data.CopyTo(stream);
        }

        return stream.ToArray();
    }

    /// <summary>
    ///  Gets the text screen.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>Its lines.</returns>
    internal static string Screen(C64Machine machine) => string.Join('\n', machine.ReadTextScreen());
}
