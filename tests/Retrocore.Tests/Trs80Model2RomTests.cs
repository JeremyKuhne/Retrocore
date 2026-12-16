// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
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
    private const string LsDosReady = "LS-DOS Ready";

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
    ///  Each DOS writes a new file on its own disk: TRSDOS copies a file to <c>SAVED</c>, asking in 2.0 for the source
    ///  and destination disks in turn, which a key answers each, and LS-DOS 6.3.1 dumps memory to <c>SAVED/CMD</c>,
    ///  with its manual's <c>X'...'</c> addresses. The host saves the disk to its image, which keeps its format and its
    ///  layout: an IMD image its comment, a DMK image its length, header and IDAM pointers. The image boots in a new
    ///  machine and lists the file. TRSDOS checks each sector it writes by reading it back through a DMA search; while
    ///  the DMA wrote what it searched, that overwrote TRSDOS's seek routine and the copy stopped with <c>ERROR 128</c>
    ///  (<c>Z80PeripheralBusTests.DmaSearchWritesNothing</c>). The images are copied before they change; the test is
    ///  inconclusive without one.
    /// </summary>
    /// <param name="image">The image's file name.</param>
    /// <param name="ready">The DOS's prompt.</param>
    /// <param name="command">The command that writes the file.</param>
    [TestMethod]
    [DataRow("M2TRSDOS12.imd", "TRSDOS READY", "COPY HERZ50:0 TO SAVED:0")]
    [DataRow("M2TRSDOS20A.imd", "TRSDOS READY", "COPY LPII:0 TO SAVED:0")]
    [DataRow("M2TRSDOS20B.imd", "TRSDOS READY", "COPY LPII:0 TO SAVED:0")]
    [DataRow("M2LSDOS631.dmk", LsDosReady, "DUMP SAVED/CMD (START=X'7000',END=X'70FF',TRA=X'7000')")]
    public void DosSavesAFile(string image, string ready, string command)
    {
        string fixture = Path.Join(ExternalTestData.Root, "trs80-disks", image);
        if (!File.Exists(fixture)) { Assert.Inconclusive($"{fixture} is missing."); }

        string extension = Path.GetExtension(image);
        string path = Path.Join(Path.GetTempPath(), $"retrocore-model2-{Guid.NewGuid():N}{extension}");
        File.Copy(fixture, path);
        try
        {
            Trs80Model2Machine machine = Create();
            FloppyDrive drive = machine.Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            string format = drive.Media?.Format ?? throw new InvalidOperationException("The drive is empty.");
            Boot(machine, ready);

            Write(machine, command, ready);

            ShowsNoError(machine);
            drive.Media?.Changed.Should().BeTrue();
            machine.Run(Trs80Model2Timing.ClockHertz);
            Type(machine, "DIR\r");
            string verb = command.Split(' ')[0];
            ListsWithin(machine, "SAVED", verb, seconds: 20);

            JsonObject answer = MediaActions.Save(drive, new() { ["supportsRetrocoreMedia"] = true });
            answer.String("outcome").Should().Be("saved");
            byte[] before = File.ReadAllBytes(fixture);
            byte[] after = File.ReadAllBytes(path);
            Trs80DiskImage.Read(after, extension); // The saved image reads; a damaged one throws.
            if (format == "DMK")
            {
                // A DMK image is a 16-byte header and its tracks, each the header's length and starting with its 64
                // IDAM pointers, which place its sectors; written in place, they stay as they were.
                after.Length.Should().Be(before.Length, "the image keeps its length");
                after.AsSpan(0, 16).SequenceEqual(before.AsSpan(0, 16)).Should().BeTrue("the image keeps its header");
                int length = before[2] | (before[3] << 8);
                for (int track = 16; track < DmkFormat.ImageLength(before); track += length)
                {
                    after.AsSpan(track, 128).SequenceEqual(before.AsSpan(track, 128))
                        .Should().BeTrue("the track at {0} keeps its sectors' places", track);
                }
            }

            if (format == "IMD")
            {
                int comment = Array.IndexOf(before, (byte)0x1A) + 1;
                after.AsSpan(0, comment).SequenceEqual(before.AsSpan(0, comment))
                    .Should().BeTrue("the image keeps its comment");
            }

            Trs80Model2Machine again = Create();
            FloppyMedia.Insert(again.Drives[0], path, FloppyFamily.Trs80);
            Boot(again, ready);
            Type(again, "DIR\r");
            ListsWithin(again, "SAVED", verb, seconds: 20);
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
        ShowsNoError(machine);
    }

    /// <summary>
    ///  TRSDOS-II 4.2 for the Model 16 boots from its Teledisk image with 512K: it puts its stack in bank 15, the
    ///  last 32K bank, so with 64K, where bank 15 reads <c>$FF</c>, its first return from that stack goes to
    ///  <c>$FFFF</c> after <c>Loading</c>. It takes the date and time, runs <c>BOOT16</c>, which loads and then stops with
    ///  <c>68000 Memory Fault</c> for want of the Model 16's 68000 board, and lists its directory. The test is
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

        BootTrsdosII(machine);
        Type(machine, "DIR\r");
        ShowsWithin(machine, "BIGBEN", seconds: 20);
    }

    /// <summary>
    ///  TRSDOS-II 4.2 copies a file to a new one, <c>SAVED</c>, on its own disk, asking for the source and destination
    ///  disks in turn as TRSDOS 2.0 does, and MAME 0.289's does the same with the same keys. A Teledisk image is only
    ///  read: saving the disk to it answers <c>readOnly</c>, so the host saves it as IMD, and that image boots in a
    ///  new machine and lists the file. The image is copied before it is opened; the test is inconclusive without it.
    /// </summary>
    [TestMethod]
    public void TrsdosIISavesAFile()
    {
        string fixture = Path.Join(ExternalTestData.Root, "trs80-disks", "M16TRSDOS42.td0");
        if (!File.Exists(fixture)) { Assert.Inconclusive($"{fixture} is missing."); }

        DirectoryInfo work = Directory.CreateTempSubdirectory("retrocore-model2");
        string path = Path.Join(work.FullName, "M16TRSDOS42.td0");
        string saved = Path.Join(work.FullName, "M16TRSDOS42.imd");
        try
        {
            File.Copy(fixture, path);
            Trs80Model2Machine machine = Create(ramKilobytes: 512);
            FloppyDrive drive = machine.Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            BootTrsdosII(machine);

            Write(machine, "COPY BIGBEN:0 TO SAVED:0", "TRSDOS-II Ready");

            ShowsNoError(machine);
            drive.Media?.Changed.Should().BeTrue();
            machine.Run(Trs80Model2Timing.ClockHertz);
            Type(machine, "DIR\r");
            ShowsWithin(machine, "SAVED ", seconds: 20);

            JsonObject refused = MediaActions.Save(drive, new() { ["supportsRetrocoreMedia"] = true });
            refused.String("outcome").Should().Be("readOnly", "Teledisk images are only read");
            JsonObject saveAs = new() { ["supportsRetrocoreMedia"] = true };
            saveAs["path"] = saved;
            JsonObject answer = MediaActions.Save(drive, saveAs);
            answer.String("outcome").Should().Be("saved");
            File.ReadAllBytes(path).Should().Equal(File.ReadAllBytes(fixture), "the Teledisk image is left as it was");
            Trs80DiskImage.Read(File.ReadAllBytes(saved), ".imd").Format.Should().Be("IMD");

            Trs80Model2Machine again = Create(ramKilobytes: 512);
            FloppyMedia.Insert(again.Drives[0], saved, FloppyFamily.Trs80);
            BootTrsdosII(again);
            Type(again, "DIR\r");
            ShowsWithin(again, "SAVED ", seconds: 20);
        }
        finally
        {
            work.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  The screen these tests read is the one the 6845 shows, from its start address (R12 and R13), as a DOS that
    ///  scrolls by moving it would leave it: an error on the bottom row, running from the last 128 bytes of video RAM
    ///  past its end, where the 6845 wraps to its start, is seen. Read from offset 0, those rows were shifted and the
    ///  error missed.
    /// </summary>
    [TestMethod]
    public void ScreenFollowsTheStartAddress()
    {
        Trs80Model2Machine machine = Create();
        const int Start = 2 * Columns;
        machine.Bus.Out(0xFC, 12);
        machine.Bus.Out(0xFD, Start >> 8);
        machine.Bus.Out(0xFC, 13);
        machine.Bus.Out(0xFD, Start & 0xFF);
        int bottom = Start + ((Rows - 1) * Columns);
        const int Column = 40;
        foreach ((char character, int index) in "** ERROR 24 **".Select((character, index) => (character, index)))
        {
            machine.Bus.Video.Write(bottom + Column + index, (byte)(character | 0x80));
        }

        machine.Bus.Video.Write(Start, (byte)'T');
        Screen(machine).Should().StartWith("T", "row 0 is at the start address");
        Action check = () => ShowsNoError(machine);
        check.Should().Throw<Exception>("the bottom row shows an error in inverse video")
            .Which.Message.Should().Contain("** ERROR 24 **");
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

    // Boots TRSDOS from drive 0 to its prompt.
    private static void Boot(Trs80Model2Machine machine) => Boot(machine, "TRSDOS READY");

    // Boots a DOS from drive 0 to its prompt, then waits a second, as TRSDOS 1.2 drops the keys typed as it shows its
    // prompt. TRSDOS asks for the date and the time, 1.2 in capitals and 2.0 not; LS-DOS asks for the date and takes
    // the time's default with ENTER.
    private static void Boot(Trs80Model2Machine machine, string ready)
    {
        if (ready == LsDosReady)
        {
            ShowsWithin(machine, "Date", seconds: 30);
            Type(machine, "11/14/86\r");
            machine.Run(Trs80Model2Timing.ClockHertz);
            Type(machine, "\r");
        }
        else
        {
            ShowsWithin(machine, "ENTER DATE", seconds: 30);
            Type(machine, "11/14/1986\r");
            ShowsWithin(machine, "ENTER TIME", seconds: 10);
            Type(machine, "12.00.00\r");
        }

        ShowsWithin(machine, ready, seconds: 20);
        machine.Run(Trs80Model2Timing.ClockHertz);
    }

    // Runs until a line shows the text, skipping lines with the command's verb, such as the command's own echo.
    private static void ListsWithin(Trs80Model2Machine machine, string text, string verb, int seconds)
    {
        Trs80Model2DebugTarget target = new(machine);
        MediaRun.Until(
            target,
            () => Screen(machine).Split('\n').Any(line => line.Contains(text, StringComparison.Ordinal)
                && !line.Contains(verb, StringComparison.OrdinalIgnoreCase)),
            (ulong)target.ClockHertz * (ulong)seconds,
            $"Model II listing '{text}'");
    }

    // Types a command that writes a file on drive 0, answering each "Press ANY key" with a key, until the DOS shows
    // its prompt again. TRSDOS 2.0 and TRSDOS-II ask for the source and destination disks in turn as they copy. A
    // prompt is answered once, when it is the last line and the keyboard is idle: a screen read as it scrolls can show
    // a line twice, and a key too many would start the next command. Rows never written read as dots.
    private static void Write(Trs80Model2Machine machine, string command, string ready)
    {
        Type(machine, command + "\r");
        ShowsWithin(machine, command, seconds: 5);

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

                return last == ready;
            },
            (ulong)target.ClockHertz * 60UL,
            $"{ready} after {command}",
            disk: MediaSpeed.Normal);
    }

    // Boots TRSDOS-II from drive 0 to its prompt, giving it the date and time. BOOT16 loads the Model 16's 68000
    // program and then stops with "68000 Memory Fault", as there is no 68000 board, here or in MAME's trs80m2. Then
    // it waits a second, as Boot does, before anything is typed at the prompt.
    private static void BootTrsdosII(Trs80Model2Machine machine)
    {
        ShowsWithin(machine, "Enter date", seconds: 40);
        Type(machine, "11/14/1986\r");
        ShowsWithin(machine, "Enter time", seconds: 10);
        Type(machine, "12.00.00\r");
        ShowsWithin(machine, "Program Loaded", seconds: 30);
        ShowsWithin(machine, "TRSDOS-II Ready", seconds: 30);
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

    // Fails if the screen shows an error, in any case, reading inverse characters as their plain ones:
    // TRSDOS-II shows its errors in inverse video, such as "** ERROR 24 **" for a file it can't find, which Screen
    // shows as dots.
    private static void ShowsNoError(Trs80Model2Machine machine)
    {
        Trs80Model2Video video = machine.Bus.Video;
        char[] shown = new char[video.Rows * (video.Columns + 1)];
        for (int row = 0; row < video.Rows; row++)
        {
            for (int column = 0; column < video.Columns; column++)
            {
                shown[(row * (video.Columns + 1)) + column] = (char)(video.Displayed(row, column) & 0x7F);
            }

            shown[(row * (video.Columns + 1)) + video.Columns] = '\n';
        }

        new string(shown).Should().NotContainEquivalentOf("error");
    }

    // The screen as shown, from the 6845's start address, as text, a line to a row, with control codes and graphics
    // as dots.
    private static string Screen(Trs80Model2Machine machine)
    {
        Trs80Model2Video video = machine.Bus.Video;
        char[] screen = new char[video.Rows * (video.Columns + 1)];
        for (int row = 0; row < video.Rows; row++)
        {
            for (int column = 0; column < video.Columns; column++)
            {
                byte code = video.Displayed(row, column);
                screen[(row * (video.Columns + 1)) + column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            screen[(row * (video.Columns + 1)) + video.Columns] = '\n';
        }

        return new string(screen);
    }
}
