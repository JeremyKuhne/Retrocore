// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Volumes;
using System.Collections.Concurrent;
using System.Globalization;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Model I boots Tandy's ROMs: externally supplied dumps that MAME's hashes identify, never committed, or
///  without them the SDK's byte-identical builds.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are read from <c>RETROCORE_TRS80_ROMS</c>, or <c>%USERPROFILE%\Retrocore\trs80-roms\extract</c>:
///   <c>rom-a.z1</c>, <c>rom-b.z2</c> and <c>rom-c.z3</c> (Level II 1.2), the same with <c>_alt</c> (1.3),
///   <c>level1.rom</c> and <c>mcm6670p.z29</c>.
///  </para>
/// </remarks>
[TestClass]
public class Trs80RomTests
{
    /// <summary>
    ///  Level II asks the memory size, reaches READY, and runs a line of BASIC.
    /// </summary>
    [TestMethod]
    public void LevelTwoBootsToReady()
    {
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain("MEMORY SIZE?");

        // An empty answer sizes all 48K of RAM, about two seconds.
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Screen(machine).Should().Contain("RADIO SHACK LEVEL II BASIC").And.Contain("READY");

        Type(machine, "PRINT 2+3*4\r");
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain(" 14 ");
    }

    /// <summary>
    ///  Level II's exponent sign is the up arrow's code, <c>$5B</c>, so a typed or pasted ^ is that key, as [ is.
    /// </summary>
    [TestMethod]
    public void LevelTwoTakesTypedExponents()
    {
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Type(machine, "PRINT 2^3+1;2[4+1;ASC(\"^\")\r");
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain(" 9  17  91 ");
    }

    /// <summary>
    ///  A program pasted in one go arrives whole, though Level II doesn't read the keyboard for 130 ms while it stores
    ///  a line with numbers and functions, more than twice the gap between keys.
    /// </summary>
    [TestMethod]
    public void LevelTwoTakesAPastedProgram()
    {
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Type(machine, "\r");
        Run(machine, seconds: 3);

        string[] program =
        [
            "20 FOR X=0 TO 127",
            "30 SET(X,24-20*SIN(X/10))",
            "40 SET(X,24-20*COS(X/10))",
            "50 NEXT X",
            "60 IF INKEY$=\"\" THEN 60"
        ];

        Type(machine, string.Join('\r', program) + "\rCLS\rLIST\r");
        Run(machine, seconds: 1);
        string screen = Screen(machine);
        foreach (string line in program) { screen.Should().Contain(line); }
    }

    /// <summary>
    ///  Level II 1.3 debounces keys and pauses after each one, and typing still reaches it intact, doubled
    ///  letters included.
    /// </summary>
    [TestMethod]
    public void LevelTwoPointThreeTakesTypedLines()
    {
        byte[] level2 = [.. Chip("rom-a_alt.z1"), .. Chip("rom-b_alt.z2"), .. Chip("rom-c_alt.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain("MEM SIZE?");
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Screen(machine).Should().Contain("R/S L2 BASIC");

        Type(machine, "PRINT \"HELLO\";1+2\r");
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain("HELLO 3");
    }

    /// <summary>
    ///  LPRINT waits while the printer is busy, so a slow one gets every character.
    /// </summary>
    [TestMethod]
    public void LevelTwoWaitsForThePrinter()
    {
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        SlowPrinter printer = new(Trs80Timing.ClockHertz / 20);
        machine.Bus.PrinterPort.Connect(printer);
        Run(machine, seconds: 1);
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Type(machine, "LPRINT \"SLOW BUT SURE\":PRINT 6*7\r");
        Run(machine, seconds: 0.5);
        Screen(machine).Should().NotContain(" 42 ", "it is still printing");
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain(" 42 ");
        printer.Characters.Should().Equal("SLOW BUT SURE\r"u8.ToArray());
        printer.Lost.Should().Be(0);
    }

    /// <summary>
    ///  Level II saves a program to tape with CSAVE, and CLOAD reads it back after NEW.
    /// </summary>
    [TestMethod]
    public void LevelTwoSavesAndLoadsCassettes()
    {
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { DiskController = false }, new(level2, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Type(machine, "10 PRINT \"SAVED\";7*6\r");

        Media.Trs80.CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        Type(machine, "CSAVE \"A\"\r");
        RunUntil(machine, () => machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 30);
        machine.Bus.Cassette.Stop();
        tape.Bytes.Count.Should().BeGreaterThan(256);
        tape.Bytes.Should().Contain(0xA5, "the sync byte after the leader");

        Type(machine, "NEW\r");
        Run(machine, seconds: 1);
        machine.Bus.Cassette.Play(tape);
        Type(machine, "CLOAD \"A\"\r");
        RunUntil(machine, () => machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 30);
        Type(machine, "CLS\r");
        Run(machine, seconds: 0.5);
        Type(machine, "RUN\r");
        Run(machine, seconds: 1);
        Screen(machine).Should().Contain("SAVED 42");
    }

    /// <summary>
    ///  What CSAVE sends to the recorder reads as the bytes that it saved, at Level II's 500 baud and Level I's 250.
    /// </summary>
    /// <param name="isLevel1">Whether the ROM is Level I's.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ItsSoundReads(bool isLevel1)
    {
        byte[] rom = isLevel1 ? Chip("level1.rom") : [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Configuration configuration = isLevel1
            ? new() { Rom = Trs80Rom.Level1, RamKilobytes = 16, ExpansionInterface = false }
            : new() { DiskController = false };

        Trs80Machine machine = new(configuration, new(rom, Chip("mcm6670p.z29")));
        Run(machine, seconds: 1);
        Type(machine, "\r");
        Run(machine, seconds: 3);
        Type(machine, "10 PRINT \"SAVED\";7*6\r");
        Run(machine, seconds: 1);
        Media.Trs80.CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        foreach (char character in isLevel1 ? "CSAVE\r" : "CSAVE \"A\"\r")
        {
            machine.Bus.Keyboard.Type((byte)character);
        }

        while (!machine.Bus.Cassette.MotorOn) { machine.Run(8); }
        byte[] wave = Trs80WaveVolumeTests.Written(machine.Bus.Cassette, machine.Run, Trs80Timing.ClockHertz);
        machine.Bus.Cassette.Stop();
        Trs80WaveVolumeTests.Check(wave, tape.Bytes);
    }

    /// <summary>
    ///  Level I reaches its READY prompt in 4K.
    /// </summary>
    [TestMethod]
    public void LevelOneBootsToReady()
    {
        Trs80Configuration configuration = new()
        {
            Rom = Trs80Rom.Level1,
            RamKilobytes = 4,
            ExpansionInterface = false
        };

        Trs80Machine machine = new(configuration, new(Chip("level1.rom"), Chip("mcm6670p.z29")));
        Run(machine, seconds: 2);
        Screen(machine).Should().Contain("READY");
    }

    /// <summary>
    ///  NEWDOS/80 boots from drive 0 through the Percom doubler it probes for, and lists the drive.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The image is <c>trs80-disks\NEWDOS_80sssd_jv1.DSK</c> (<see cref="TestMedia"/>). A bare <c>DIR</c>
    ///   answers DEVICE NOT AVAILABLE on MAME too, so the test names the drive.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void NewDosBootsAndListsTheDisk()
    {
        string image = TestMedia.PathOf(
            "trs80-disks",
            "NEWDOS_80sssd_jv1.DSK");

        if (!File.Exists(image)) { Assert.Inconclusive("The NEWDOS/80 image is missing."); }
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { Doubler = Trs80Doubler.Percom }, new(level2, Chip("mcm6670p.z29")));
        machine.Bus.Disks.Insert(0, Media.Trs80.Jv1Format.Read(File.ReadAllBytes(image)));
        RunUntilPrompt(machine, "NEWDOS/80 READY", seconds: 8);
        Screen(machine).Should().Contain("NEWDOS/80 READY");

        Type(machine, "DIR 0\r");
        RunUntilListed(machine, "SUPERZAP/CMD", seconds: 5);
        Screen(machine).Should().Contain("80 TRKS").And.Contain("SUPERZAP/CMD");
    }

    /// <summary>
    ///  NEWDOS/80 uses the files that Retrocore writes on its disk, and Retrocore reads those that it writes.
    /// </summary>
    [TestMethod]
    public void NewDosUsesWhatIsWritten()
    {
        string image = TestMedia.PathOf("trs80-disks", "NEWDOS_80sssd_jv1.DSK");
        if (!File.Exists(image)) { Assert.Inconclusive("The NEWDOS/80 image is missing."); }
        IEditableVolume volume = Open(File.ReadAllBytes(image));
        byte[] text = Encoding.ASCII.GetBytes(string.Concat(Enumerable.Range(1, 60).Select(line => $"LINE {line}\r")));
        byte[] big = new byte[30_000];
        new Random(1).NextBytes(big);
        volume = Open(volume.Write("LETTER/TXT", text));
        volume = Open(volume.Write("BIG/DAT", big));
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { Doubler = Trs80Doubler.Percom }, new(level2, Chip("mcm6670p.z29")));
        Media.Floppy.FloppyDisk disk = Media.Trs80.Jv1Format.Read(volume.Rename("LETTER/TXT", "NOTE/TXT"));
        machine.Bus.Disks.Insert(0, disk);
        RunUntilPrompt(machine, "NEWDOS/80 READY", seconds: 8);
        Type(machine, "DIR 0\r");
        RunUntilListed(machine, "SUPERZAP/CMD", seconds: 5);
        Screen(machine).Should().Contain("NOTE/TXT").And.Contain("BIG/DAT").And.Contain($"{volume.Space?.Free} GRANS");
        Type(machine, "LIST NOTE/TXT:0\r");
        RunUntilListed(machine, "LINE 60", seconds: 10);
        Type(machine, "COPY NOTE/TXT:0 TWO/TXT:0\r");
        RunUntilListed(machine, "TWO/TXT:0", seconds: 40);
        Type(machine, "KILL BIG/DAT:0\r");
        RunUntilListed(machine, "KILL BIG/DAT:0", seconds: 10);

        // Its own check of the directory finds nothing wrong.
        Type(machine, "DIRCHECK\r");
        RunUntilPrompt(machine, "OUTPUT TO PRINTER?", seconds: 10);
        Type(machine, "N\r");
        RunUntilPrompt(machine, "TARGET DISKETTE?", seconds: 10);
        Type(machine, "0\r");
        RunUntilPrompt(machine, "FUNCTION COMPLETED", seconds: 30);
        volume = Open(Media.Trs80.Jv1Format.Write(disk));
        Screen(machine).Should().Contain($"{volume.Space?.Free} FREE GRANULES.     0 LOCKED-OUT GRANULES.");
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.Read("NOTE/TXT").Should().Equal(text);
        volume.Read("TWO/TXT").Should().Equal(text);
        IRecoverableVolume recoverable = (IRecoverableVolume)volume;
        DeletedFile deleted = recoverable.Deleted().Should().ContainSingle().Subject;
        deleted.Path.Should().Be("BIG/DAT");
        Open(recoverable.Recover(deleted)).Read("BIG/DAT").Should().Equal(big);

        static IEditableVolume Open(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image, ".jv1")[0].Volumes[0];
    }

    /// <summary>
    ///  NEWDOS/80 also boots from a JV3 image: the JV1 image written as JV3 and read back.
    /// </summary>
    [TestMethod]
    public void NewDosBootsFromJv3()
    {
        string image = TestMedia.PathOf(
            "trs80-disks",
            "NEWDOS_80sssd_jv1.DSK");

        if (!File.Exists(image)) { Assert.Inconclusive("The NEWDOS/80 image is missing."); }
        byte[] jv3 = Media.Trs80.Jv3Format.Write(Media.Trs80.Jv1Format.Read(File.ReadAllBytes(image)));
        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { Doubler = Trs80Doubler.Percom }, new(level2, Chip("mcm6670p.z29")));
        machine.Bus.Disks.Insert(0, Media.Trs80.Jv3Format.Read(jv3));
        RunUntilPrompt(machine, "NEWDOS/80 READY", seconds: 8);
        Type(machine, "DIR 0\r");
        RunUntilListed(machine, "SUPERZAP/CMD", seconds: 5);
        Screen(machine).Should().Contain("NEWDOS/80 READY").And.Contain("SUPERZAP/CMD");
    }

    /// <summary>
    ///  LDOS 5.3.1 boots on the Model I's FD1771 from an Applesauce A2R flux capture of its disk, read as the sectors
    ///  a Western Digital controller sees: it asks the date, reaches <c>LDOS Ready</c> and lists the disk.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The image is <c>trs80-disks\ldos531-model1\LDOS531-Model1.a2r</c> (<see cref="TestMedia"/>),
    ///   from the Internet Archive's <c>2020-04-ianoid-misc-fluxes</c>: 35 single-density tracks of ten sectors,
    ///   captured on an Apple drive, every sector read with a good CRC. LDOS writes lowercase, so the Model I has the
    ///   lowercase modification.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void LdosBootsFromAnA2rFluxImage()
    {
        string image = TestMedia.PathOf("trs80-disks", "ldos531-model1", "LDOS531-Model1.a2r");
        if (!File.Exists(image)) { Assert.Inconclusive($"{image} is missing."); }

        (Media.Floppy.FloppyDisk disk, IReadOnlyList<Media.Floppy.FluxTrack> tracks) =
            Media.Floppy.A2rFormat.Decode(File.ReadAllBytes(image));

        tracks.Should().Equal(Enumerable.Range(0, 35).Select(cylinder => new Media.Floppy.FluxTrack(cylinder, 0, 10, 0, 0, 0)));
        disk.Tracks().SelectMany(track => track.Sectors).Should().AllSatisfy(sector => sector.DoubleDensity.Should().BeFalse());

        byte[] level2 = [.. Chip("rom-a.z1"), .. Chip("rom-b.z2"), .. Chip("rom-c.z3")];
        Trs80Machine machine = new(new() { LowercaseModification = true }, new(level2, Chip("mcm6670p.z29")));
        machine.Bus.Disks.Insert(0, disk);
        RunUntilPrompt(machine, "Date", seconds: 20);
        Type(machine, "12/21/86\r");
        RunUntilPrompt(machine, "Time", seconds: 5);
        Type(machine, "\r");
        RunUntilPrompt(machine, "LDOS Ready", seconds: 20);
        Type(machine, "DIR\r");
        RunUntilDisk(machine, () => Screen(machine).Contains("TED/CMD", StringComparison.Ordinal), seconds: 10);
        Screen(machine).Should().Contain("LDOS531").And.Contain("PATCH/CMD");
    }

    // A chip's dump, or without it the SDK's byte-identical build of the chip.
    private static byte[] Chip(string name)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_TRS80_ROMS")
            ?? Path.Join(ExternalTestData.Root, "trs80-roms", "extract");

        string path = Path.Join(directory, name);
        return File.Exists(path) ? File.ReadAllBytes(path) : s_sdkChips.GetOrAdd(name, Build);
    }

    // The SDK's build of a chip: Level II's three 4K chips (1.2's, or 1.3's with _alt), Level I or the characters.
    private static byte[] Build(string name)
    {
        if (name.StartsWith("rom-", StringComparison.Ordinal))
        {
            int revision = name.Contains("_alt", StringComparison.Ordinal) ? 13 : 12;
            byte[] level2 = s_sdkChips.GetOrAdd($"Level2.asm {revision}", BuildLevel2);
            return level2.AsSpan((name[4] - 'a') * 0x1000, 0x1000).ToArray();
        }

        return name switch
        {
            "level1.rom" => Trs80SdkModules.AssembleLevel1(Source("Level1.asm")).Sections[0].Bytes.ToArray(),
            "mcm6670p.z29" => Trs80SdkModules.AssembleCharacterGenerator(Source("CharacterGenerator.asm")).Sections[0].Bytes.ToArray(),
            _ => throw new ArgumentException($"The SDK builds no {name}.", nameof(name))
        };
    }

    // Level II's 12K for a key "Level2.asm 12" or "Level2.asm 13".
    private static byte[] BuildLevel2(string key) =>
        Trs80SdkModules.AssembleLevel2(Source("Level2.asm"), int.Parse(key[^2..], CultureInfo.InvariantCulture)).Sections[0].Bytes.ToArray();

    private static string Source(string file) => Path.Join(Trs80SdkModules.RomDirectory, file);

    private static readonly ConcurrentDictionary<string, byte[]> s_sdkChips = new();

    private static void Run(Trs80Machine machine, double seconds) => machine.Run((ulong)(seconds * Trs80Timing.ClockHertz));

    private static void RunUntil(Trs80Machine machine, Func<bool> condition, double seconds)
    {
        MediaRun.Until(new Trs80DebugTarget(machine, revision: null), condition, (ulong)(seconds * Trs80Timing.ClockHertz),
            "Model I cassette motor", tape: MediaSpeed.Normal, checkInterval: Trs80Timing.ClockHertz / 100);
    }

    private static void RunUntilDisk(Trs80Machine machine, Func<bool> condition, double seconds) =>
        MediaRun.Until(new Trs80DebugTarget(machine, revision: null), condition, (ulong)(seconds * Trs80Timing.ClockHertz),
            "Model I disk command", checkInterval: Trs80Timing.ClockHertz / 100);

    // Runs until the listing shows the file and the DOS has printed its prompt again after it.
    private static void RunUntilListed(Trs80Machine machine, string file, double seconds) =>
        RunUntilDisk(machine, () => Screen(machine) is string screen
            && screen.Contains(file, StringComparison.Ordinal)
            && screen.LastIndexOf("NEWDOS/80 READY", StringComparison.Ordinal)
                > screen.IndexOf(file, StringComparison.Ordinal), seconds);

    // Runs until the screen shows the prompt, then half a second more, as a person reads a prompt before typing. A DOS
    // can draw its prompt before it reads the keyboard, as the Model 4's TRSDOS 6 and LS-DOS do.
    private static void RunUntilPrompt(Trs80Machine machine, string prompt, double seconds)
    {
        RunUntilDisk(machine, () => Screen(machine).Contains(prompt, StringComparison.Ordinal), seconds);
        machine.Run(Trs80Timing.ClockHertz / 2);
    }

    // Types each character, running until the keyboard has pressed and released it.
    private static void Type(Trs80Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
        while (machine.Bus.Keyboard.IsTyping) { machine.Run(1000); }
    }

    private static string Screen(Trs80Machine machine)
    {
        char[] screen = new char[Trs80Video.Columns * Trs80Video.Rows];
        for (int index = 0; index < screen.Length; index++)
        {
            byte code = machine.Bus.Video.Read(index);
            screen[index] = code is >= 0x20 and < 0x80 ? (char)code : ' ';
        }

        return new(screen);
    }
}
