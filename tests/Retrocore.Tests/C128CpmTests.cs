// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  CP/M 3.0 from MAME's <c>c128_flop</c> list boots on a 1571 and runs its commands in 40 and 80 columns: the Z80
///  on the 128's bus, its interrupt, its view of the colour RAM, and the BIOS in the kernal chip.
/// </summary>
/// <remarks>
///  <para>
///   The disks are the list's <c>cpm</c> set (the 8 DEC 85 system disk and its utilities disk) from the plans
///   repository's <c>c128-media</c> folder (<see cref="TestMedia"/>); without them the tests are
///   inconclusive. The 128 and the 1571 run on their dumps or the SDK's builds. The kernal's boot finds the system
///   disk's boot sector and hands the bus to the Z80, which loads <c>CPM+.SYS</c> over the fast serial bus.
///  </para>
/// </remarks>
[TestClass]
public class C128CpmTests
{
    private const ulong Second = 1_022_727;

    /// <summary>
    ///  CP/M boots in 40 columns, and the CCP's <c>DIR</c> lists the system disk.
    /// </summary>
    [TestMethod]
    public void BootsAndListsTheSystemDisk()
    {
        C128Machine machine = CpmMachine(eightyColumns: false, out _);

        Type(machine, "DIR\r");
        Assert.IsTrue(
            RunUntilShown(machine, eightyColumns: false, "A: CPM+     SYS : CCP      COM"),
            Screen(machine, eightyColumns: false));
    }

    /// <summary>
    ///  CP/M boots in 80 columns with the 40/80 key down, and <c>HELP.COM</c> runs on the VDC's screen.
    /// </summary>
    [TestMethod]
    public void RunsHelpInEightyColumns()
    {
        C128Machine machine = CpmMachine(eightyColumns: true, out _);

        Type(machine, "HELP\r");
        // The prompt at the start of a line, after the topics (the help text quotes it first).
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "\nHELP>"), Screen(machine, eightyColumns: true));
        string screen = Screen(machine, eightyColumns: true);
        Assert.Contains("HELP UTILITY V1.1", screen);
        Assert.Contains("PIP (COPY)", screen);
    }

    /// <summary>
    ///  With the utilities disk swapped in, <c>SHOW.COM</c> loads from it and reports its free space.
    /// </summary>
    [TestMethod]
    public void RunsAUtilityFromTheUtilitiesDisk()
    {
        C128Machine machine = CpmMachine(eightyColumns: false, out Cbm1571 drive);
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(Image("cpm.utilities.d64"));
        drive.Drive.Insert(disk, "cpm.utilities", codec.Format);
        machine.RunUntil(static _ => false, Second);

        Type(machine, "SHOW\r");
        Assert.IsTrue(
            RunUntilShown(machine, eightyColumns: false, "A: RW, Space:        11k"),
            Screen(machine, eightyColumns: false));
    }

    /// <summary>
    ///  A new disk of one side or two, with the system disk's system and a file, starts CP/M, which lists the file and
    ///  shows its text.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">Its image's extension.</param>
    [TestMethod]
    [DataRow("cpm-c128", ".d64")]
    [DataRow("cpm-c128", ".g64")]
    [DataRow("cpm-c128-ds", ".d71")]
    public void StartsFromANewDisk(string kind, string extension)
    {
        const string From = "d64";
        IMediaVolume system = MediaRecognizer.Read(Image("cpm.system.622-580745.d64"), From)[0].Volumes[0];
        byte[] image = NewImage.Create(NewImage.Kinds.Single(made => made.Id == kind), extension, system: system);
        image = Write(image, extension, "HELLO.TXT", "FROM OUTSIDE THE MACHINE\r\n"u8);
        image = Write(image, extension, "BIG.BIN", new byte[50_000]);
        C128Machine machine = CpmMachine(eightyColumns: true, out _, image);

        Type(machine, "DIR\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "HELLO    TXT : BIG      BIN"), Screen(machine, eightyColumns: true));
        Type(machine, "TYPE HELLO.TXT\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "FROM OUTSIDE THE MACHINE"), Screen(machine, eightyColumns: true));
    }

    /// <summary>
    ///  CP/M takes every key of lines typed at different moments: it reads the keyboard less often than the kernal, so
    ///  the keyboard types more slowly for it.
    /// </summary>
    [TestMethod]
    public void TakesEveryTypedKey()
    {
        C128Machine machine = CpmMachine(eightyColumns: true, out _);
        for (int line = 0; line < 20; line++)
        {
            Type(machine, $"TYPE HELLO.{line:000}\r");
            Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, $"A>type hello.{line:000}"), Screen(machine, eightyColumns: true));
            machine.RunUntil(static _ => false, Second + (ulong)(7919 * line));
        }
    }

    /// <summary>
    ///  CP/M makes a RAM expansion unit's memory drive M, which holds a file.
    /// </summary>
    [TestMethod]
    public void ARamExpansionIsDriveM()
    {
        C128Machine machine = CpmMachine(eightyColumns: true, out _, expansion: 512);
        Type(machine, "PIP M:=A:PIP.COM\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "\nA>  "), Screen(machine, eightyColumns: true));
        Type(machine, "DIR M:\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "M: PIP      COM"), Screen(machine, eightyColumns: true));
        Type(machine, "M:PIP\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "PIP VERSION"), Screen(machine, eightyColumns: true));
    }

    /// <summary>
    ///  The CP/M that came with the 1581 reads its disk in one as drive B, over the fast bus's burst commands. The disk
    ///  has no boot sector, so its system file goes on the first CP/M's disk.
    /// </summary>
    [TestMethod]
    public void A1581IsDriveB()
    {
        byte[] files = Image("cpm.622-5002336.d81", "cpm1581");
        IMediaVolume newer = MediaRecognizer.Read(files, ".d81")[0].Volumes[0];
        IMediaVolume older = MediaRecognizer.Read(Image("cpm.system.622-580745.d64"), ".d64")[0].Volumes[0];
        byte[] system = NewImage.Create(NewImage.Kinds.Single(made => made.Id == "cpm-c128"), ".d64", system: older);
        system = Write(system, ".d64", "CPM+.SYS", newer.Read("CPM+.SYS"));
        system = Write(system, ".d64", "CCP.COM", newer.Read("CCP.COM"));
        FloppyDisk second = D81Format.Read(files);
        C128Machine machine = CpmMachine(eightyColumns: true, out _, system, second: second);

        // This CP/M drops a key typed as its prompt shows.
        machine.RunUntil(static _ => false, Second);
        Type(machine, "B:PIP B:NEW.ME=B:READ.ME\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "\nA>  "), Screen(machine, eightyColumns: true));
        Type(machine, "DIR B:NEW.ME\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "B: NEW      ME"), Screen(machine, eightyColumns: true));
        IMediaVolume written = MediaRecognizer.Read(D81Format.Encode(second).Bytes, ".d81")[0].Volumes[0];
        CollectionAssert.AreEqual(written.Read("READ.ME"), written.Read("NEW.ME"));
    }

    /// <summary>
    ///  CP/M reads and writes a Kaypro II's disk in a second 1571, whose MFM sectors its WD1770 finds.
    /// </summary>
    [TestMethod]
    public void AKayproDiskIsDriveB()
    {
        byte[] image = NewImage.Create(NewImage.Kinds.Single(made => made.Id == "cpm-kaypro2"), ".img");
        image = Write(image, ".img", "HELLO.TXT", "FROM A KAYPRO\r\n"u8);
        FloppyDisk second = KayproFormat.Read(image);
        C128Machine machine = CpmMachine(eightyColumns: true, out _);
        machine.AddDisk(Cbm1571Tests.Roms(), 9).Drive.Insert(second, "second", "IMG");

        // CP/M can't tell the Kaypro II's disks from an IV's, so it asks: an arrow key of the top row steps through them, and RETURN takes one.
        Type(machine, "DIR B:\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "KayPro IV"), Screen(machine, eightyColumns: true));
        machine.Bus.Keyboard.Set(C128Key.Right, pressed: true);
        machine.RunUntil(static _ => false, Second / 10);
        machine.Bus.Keyboard.Set(C128Key.Right, pressed: false);
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "KayPro II "), Screen(machine, eightyColumns: true));
        Type(machine, "\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "HELLO    TXT"), Screen(machine, eightyColumns: true));
        Type(machine, "TYPE B:HELLO.TXT\r");
        Assert.IsTrue(RunUntilShown(machine, eightyColumns: true, "FROM A KAYPRO"), Screen(machine, eightyColumns: true));
        Type(machine, "REN B:NEW.TXT=B:HELLO.TXT\r");
        Assert.IsTrue(machine.RunUntil(_ => second.IsDirty, 20 * Second), Screen(machine, eightyColumns: true));
        machine.RunUntil(static _ => false, 3 * Second);
        IMediaVolume written = MediaRecognizer.Read(KayproFormat.Encode(second).Bytes, ".img")[0].Volumes[0];
        CollectionAssert.AreEqual("FROM A KAYPRO\r\n"u8.ToArray(), written.Read("NEW.TXT")[..15]);
    }

    private static byte[] Write(byte[] image, string extension, string name, ReadOnlySpan<byte> contents) =>
        ((IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0]).Write(name, contents, overwrite: true);

    // A 128 with a 1571 holding the system disk, or another, and a 1581 with the second disk, run until CP/M's prompt.
    private static C128Machine CpmMachine(
        bool eightyColumns,
        out Cbm1571 drive,
        byte[]? image = null,
        int expansion = 0,
        FloppyDisk? second = null)
    {
        image ??= Image("cpm.system.622-580745.d64");
        C128Machine machine = C128MachineTests.Machine();
        machine.Mmu.Key4080Down = eightyColumns;
        if (expansion != 0) { machine.Bus.InsertRamExpansion(new(expansion)); }
        drive = machine.AddDisk(Cbm1571Tests.Roms());
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(image);
        drive.Drive.Insert(disk, "cpm.system", codec.Format);
        if (second is not null)
        {
            machine.AddDisk(Cbm1581Tests.Roms(), 9).Drive.Insert(second, "second", D81Format.Name);
        }

        string banner = eightyColumns ? "80 column display" : "40 column display";
        Assert.IsTrue(RunUntilShown(machine, eightyColumns, banner), Screen(machine, eightyColumns));
        Assert.IsTrue(RunUntilShown(machine, eightyColumns, "A>"), Screen(machine, eightyColumns));
        Assert.IsTrue(machine.Mmu.Z80Enabled, "the Z80 has the bus");

        return machine;
    }

    // Types a line and runs until the keyboard queue drains.
    private static void Type(C128Machine machine, string text)
    {
        foreach (char c in text)
        {
            Assert.IsTrue(machine.Bus.Keyboard.Main.Type((byte)c), $"No key for {c}.");
        }

        Assert.IsTrue(machine.RunUntil(static m => !m.Bus.Keyboard.Main.IsTyping, 30_000_000), "Typing never ended.");
    }

    // Runs, a tenth of a second at a time for up to a minute, until the screen shows the text.
    private static bool RunUntilShown(C128Machine machine, bool eightyColumns, string text)
    {
        for (int tenth = 0; tenth < 600; tenth++)
        {
            if (Screen(machine, eightyColumns).Contains(text, StringComparison.Ordinal))
            {
                return true;
            }

            machine.RunUntil(static _ => false, Second / 10);
        }

        return false;
    }

    // The 40-column screen or the VDC's, read in the sets CP/M draws them with.
    private static string Screen(C128Machine machine, bool eightyColumns) => string.Join(
        "\n",
        eightyColumns ? machine.Bus.Vdc.ReadTextScreen() : machine.ReadTextScreen());

    /// <summary>
    ///  Reads a disk image from MAME's c128_flop list, or makes the test inconclusive without it.
    /// </summary>
    /// <param name="entry">The image's name in the software's zip file.</param>
    /// <param name="software">The software's name in the list.</param>
    /// <returns>The image.</returns>
    internal static byte[] Image(string entry, string software = "cpm")
    {
        string zip = TestMedia.PathOf("c128-media", "extract", "c128_flop", "c128_flop", software + ".zip");
        if (!File.Exists(zip))
        {
            Assert.Inconclusive("MAME's c128_flop list is missing; see c128-media's README.");
        }

        using ZipArchive archive = ZipFile.OpenRead(zip);
        ZipArchiveEntry? file = archive.GetEntry(entry);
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
}
