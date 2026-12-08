// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Model II with its boot ROM, built from <c>Model2Boot.asm</c>, booting its DOSes from the images in
///  <c>trs80-disks</c> under <see cref="ExternalTestData.Root"/>.
/// </summary>
[TestClass]
public class Trs80Model2RomTests
{
    private const int Columns = 80;
    private const int Rows = 24;

    /// <summary>
    ///  Each TRSDOS boots from drive 0: its boot code's diagnostics pass, including the DMA's (which stopped at
    ///  <c>BOOT ERROR DM 23</c> while the DMA's end-of-block vector was wrong), it takes the date and time and lists
    ///  its directory. The test is inconclusive without the image; see <c>docs/Trs80Model3And2.md</c>.
    /// </summary>
    /// <param name="image">The image's file name.</param>
    /// <param name="listed">A file its directory lists.</param>
    [TestMethod]
    [DataRow("M2TRSDOS12.imd", "HERZ50")]
    [DataRow("M2TRSDOS20A.imd", "PRTBKSP")]
    [DataRow("M2TRSDOS20B.imd", "BASCOM64")]
    public void BootsItsDos(string image, string listed)
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model2Machine machine = Create();
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, image, format);

        Boot(machine);
        Type(machine, "DIR\r");
        ShowsWithin(machine, listed, seconds: 20);
    }

    /// <summary>
    ///  Each TRSDOS copies a file to a new one, <c>SAVED</c>, on its own disk: TRSDOS 2.0 asks for the source and
    ///  destination disks in turn, and a key answers each. The host saves the disk to its image, which keeps its format
    ///  and comment, and the image boots in a new machine and lists the file. TRSDOS checks each sector it writes by
    ///  reading it back through a DMA search; while the DMA wrote what it searched, that overwrote TRSDOS's seek
    ///  routine and the copy stopped with <c>ERROR 128</c> (<c>Z80PeripheralBusTests.DmaSearchWritesNothing</c>). The
    ///  images are copied before they change; the test is inconclusive without one.
    /// </summary>
    /// <param name="image">The image's file name.</param>
    /// <param name="source">The file it copies.</param>
    [TestMethod]
    [DataRow("M2TRSDOS12.imd", "HERZ50")]
    [DataRow("M2TRSDOS20A.imd", "LPII")]
    [DataRow("M2TRSDOS20B.imd", "LPII")]
    public void DosSavesAFile(string image, string source)
    {
        string fixture = Path.Join(ExternalTestData.Root, "trs80-disks", image);
        if (!File.Exists(fixture)) { Assert.Inconclusive($"{fixture} is missing."); }

        string path = Path.Join(Path.GetTempPath(), $"retrocore-model2-{Guid.NewGuid():N}.imd");
        File.Copy(fixture, path);
        try
        {
            Trs80Model2Machine machine = Create();
            FloppyDrive drive = machine.Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            Boot(machine);

            string command = $"COPY {source}:0 TO SAVED:0";
            Type(machine, command + "\r");
            ShowsWithin(machine, command, seconds: 5);

            // TRSDOS 2.0 asks for each disk, and every TRSDOS shows its prompt again when the copy is done. A prompt is
            // answered once, when it is the last line and the keyboard is idle: a screen read as it scrolls can show
            // a line twice, and a key too many would start the next command. Rows never written read as dots.
            bool answered = false;
            Trs80Model2DebugTarget target = new(machine);
            MediaRun.Until(
                target,
                () =>
                {
                    string screen = Screen(machine);
                    string after = screen[(screen.LastIndexOf(command, StringComparison.Ordinal) + command.Length)..];
                    string last = after.Split('\n').Select(line => line.Trim(' ', '.')).LastOrDefault(IsWritten, "");
                    if (!last.StartsWith("Press ANY key", StringComparison.Ordinal))
                    {
                        answered = false;
                    }
                    else if (!answered && !machine.Bus.Keyboard.IsTyping)
                    {
                        answered = true;
                        Type(machine, " ");
                    }

                    return last == "TRSDOS READY";
                },
                (ulong)target.ClockHertz * 60UL,
                $"TRSDOS READY after {command}",
                disk: MediaSpeed.Normal);

            Screen(machine).Should().NotContain("ERROR");
            drive.Media?.Changed.Should().BeTrue();
            machine.Run(Trs80Model2Timing.ClockHertz);
            Type(machine, "DIR\r");
            ShowsWithin(machine, "SAVED ", seconds: 20);

            JsonObject answer = MediaActions.Save(drive, new() { ["supportsRetrocoreMedia"] = true });
            answer.String("outcome").Should().Be("saved");
            byte[] before = File.ReadAllBytes(fixture);
            byte[] after = File.ReadAllBytes(path);
            Trs80DiskImage.Read(after, ".imd").Format.Should().Be("IMD");
            int comment = Array.IndexOf(before, (byte)0x1A) + 1;
            after.AsSpan(0, comment).SequenceEqual(before.AsSpan(0, comment))
                .Should().BeTrue("the image keeps its comment");

            Trs80Model2Machine again = Create();
            FloppyMedia.Insert(again.Drives[0], path, FloppyFamily.Trs80);
            Boot(again);
            Type(again, "DIR\r");
            ShowsWithin(again, "SAVED ", seconds: 20);
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  TRSDOS 1.2 notices a disk swapped in drive 1 between two listings of its directory, by the drive's disk change
    ///  signal (port <c>$E0</c> bit 2): it restores the drive and reads the new disk's description from track 0 before
    ///  going back to the directory on cylinder 44, where with the same disk left in it goes straight to the directory.
    ///  While the signal read 0, it took the new disk for the old one. TRSDOS 2.0a and 2.0b restore before each
    ///  listing either way, so only 1.2 shows it. The disk swapped in is a second copy of the image. The test is
    ///  inconclusive without the image.
    /// </summary>
    /// <param name="swap">Whether drive 1's disk is swapped between the listings.</param>
    /// <param name="restores">Whether TRSDOS restores drive 1 for the second listing.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, true)]
    public void NoticesASwappedDisk(bool swap, bool restores)
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", "M2TRSDOS12.imd");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model2Machine machine = Create();
        FloppyMedia.Insert(machine.Drives[0], path, FloppyFamily.Trs80);
        FloppyMedia.Insert(machine.Drives[1], path, FloppyFamily.Trs80);
        Boot(machine);
        Type(machine, "DIR :1\r");
        ShowsWithin(machine, "HERZ50", seconds: 20);
        machine.Run(Trs80Model2Timing.ClockHertz);
        const int DirectoryCylinder = 44;
        machine.Bus.Disks.Cylinder(1).Should().Be(DirectoryCylinder, "the listing left the head on the directory");

        if (swap) { FloppyMedia.Insert(machine.Drives[1], path, FloppyFamily.Trs80); }
        Type(machine, "DIR :1\r");

        // The head's lowest cylinder over the second listing, a millisecond at a time.
        int lowest = int.MaxValue;
        for (int millisecond = 0; millisecond < 6000; millisecond++)
        {
            machine.Run(Trs80Model2Timing.ClockHertz / 1000);
            lowest = Math.Min(lowest, machine.Bus.Disks.Cylinder(1));
        }

        lowest.Should().Be(restores ? 0 : DirectoryCylinder);
        machine.Bus.Disks.Cylinder(1).Should().Be(DirectoryCylinder, "the second listing read the directory");
        Screen(machine).Should().NotContain("ERROR");
    }

    /// <summary>
    ///  TRSDOS-II 4.2 for the Model 16 boots from its Teledisk image with 512K: it puts its stack in bank 15, the
    ///  last 32K bank, so with 64K, where bank 15 reads <c>$FF</c>, its first return from that stack goes to
    ///  <c>$FFFF</c> after <c>Loading</c>. It takes the date and time, runs <c>BOOT16</c> and lists its directory. The test is
    ///  inconclusive without the image; see <c>docs/backlog/Trs80Model3AndModel2.md</c>.
    /// </summary>
    [TestMethod]
    public void BootsTrsdosII()
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", "M16TRSDOS42.td0");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model2Machine machine = Create(ramKilobytes: 512);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        format.Should().Be("TD0");
        machine.Drives[0].Insert(disk, "M16TRSDOS42.td0", format);

        ShowsWithin(machine, "Enter date", seconds: 40);
        Type(machine, "11/14/1986\r");
        ShowsWithin(machine, "Enter time", seconds: 10);
        Type(machine, "12.00.00\r");
        ShowsWithin(machine, "Program Loaded", seconds: 30);
        ShowsWithin(machine, "TRSDOS-II Ready", seconds: 30);
        Type(machine, "DIR\r");
        ShowsWithin(machine, "BIGBEN", seconds: 20);
    }

    /// <summary>
    ///  Creates a Model II with version 5 of its boot ROM, as MAME's default BIOS.
    /// </summary>
    /// <returns>The machine.</returns>
    internal static Trs80Model2Machine Create() => Create(ramKilobytes: 64);

    /// <summary>
    ///  Creates a Model II with version 5 of its boot ROM and the RAM given.
    /// </summary>
    /// <param name="ramKilobytes">The RAM, 32K to 512K.</param>
    /// <returns>The machine.</returns>
    internal static Trs80Model2Machine Create(int ramKilobytes)
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] boot = Trs80SdkModules.AssembleModel2Boot(Path.Join(roms, "Model2Boot.asm"), 5).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules.AssembleModel2CharacterGenerator(Path.Join(roms, "Model2CharacterGenerator.asm"))
            .Sections[0].Bytes.ToArray();

        return new(new Trs80Model2Configuration { RamKilobytes = ramKilobytes }, new Trs80Model2Roms(boot, characters));
    }

    // Boots TRSDOS from drive 0 to its prompt, giving it the date and time, then waits a second, as TRSDOS 1.2 drops
    // the keys typed as it shows its prompt. TRSDOS 1.2 asks in capitals and 2.0 does not.
    private static void Boot(Trs80Model2Machine machine)
    {
        ShowsWithin(machine, "ENTER DATE", seconds: 30);
        Type(machine, "11/14/1986\r");
        ShowsWithin(machine, "ENTER TIME", seconds: 10);
        Type(machine, "12.00.00\r");
        ShowsWithin(machine, "TRSDOS READY", seconds: 20);
        machine.Run(Trs80Model2Timing.ClockHertz);
    }

    private static bool IsWritten(string line) => line.Length > 0;

    private static void Type(Trs80Model2Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
    }

    // Runs until the screen shows the text, ignoring case, then half a second more: a DOS can draw its prompt
    // before it reads the keyboard.
    private static void ShowsWithin(Trs80Model2Machine machine, string text, int seconds)
    {
        Trs80Model2DebugTarget target = new(machine);
        MediaRun.Until(target, () => Screen(machine).Contains(text, StringComparison.OrdinalIgnoreCase),
            (ulong)target.ClockHertz * (ulong)seconds, $"Model II screen containing '{text}'");

        machine.Run(Trs80Model2Timing.ClockHertz / 2);
    }

    // Video RAM as text, a line to a row, with control codes and graphics as dots.
    private static string Screen(Trs80Model2Machine machine)
    {
        char[] screen = new char[Rows * (Columns + 1)];
        for (int row = 0; row < Rows; row++)
        {
            for (int column = 0; column < Columns; column++)
            {
                byte code = machine.Bus.Video.Read((row * Columns) + column);
                screen[(row * (Columns + 1)) + column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            screen[(row * (Columns + 1)) + Columns] = '\n';
        }

        return new string(screen);
    }
}
