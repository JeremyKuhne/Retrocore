// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoDiskController"/>, <see cref="DiabloDrive"/>, <see cref="DiabloPack"/> and
///  <see cref="DiabloTrack"/> under ROM0's disk tasks, against the <i>Alto Hardware Manual</i>'s section 6 and the
///  disk control board's schematics, and booting the Executive from a Bitsavers pack.
/// </summary>
[TestClass]
public class AltoDiskTests
{
    // Page 1 (section 6.0): KBLK, its status and disk address words.
    private const int Kblk = 0x151;
    private const int KblkAddress = 0x153;

    // A command block and its records.
    private const int Dcb = 0x1000;
    private const int Header = 0x1100;
    private const int Label = 0x1110;
    private const int Data = 0x1200;

    // Command words: the 110B seal and each record's action (section 6.0).
    private const ushort ReadAll = 0x4800;
    private const ushort WriteAll = 0x4800 | (2 << 6) | (2 << 4) | (2 << 2);
    private const ushort CheckHeaderReadRest = 0x4800 | (1 << 6);

    // Status bits (section 6.0).
    private const int SeekFailed = 0x0080;
    private const int NotReadyToSeekReadWrite = 0x0040;
    private const int NotReady = 0x0020;
    private const int ChecksumError = 0x0004;

    /// <summary>
    ///  A pack's image loads and saves back byte for byte, its first word of each sector being the sector's index.
    /// </summary>
    [TestMethod]
    public void ImageRoundTrips()
    {
        byte[] image = new byte[DiabloModel.Model31.ImageBytes];
        for (int sector = 0; sector < DiabloModel.Model31.SectorCount; sector++)
        {
            int start = sector * DiabloPack.ImageSectorWords * 2;
            image[start] = (byte)sector;
            image[start + 1] = (byte)(sector >> 8);
            for (int i = 2; i < DiabloPack.ImageSectorWords * 2; i++)
            {
                image[start + i] = (byte)((sector * 7) + i);
            }
        }

        DiabloPack pack = DiabloPack.FromImage(image);
        pack.ToImage().Should().Equal(image);
        int index = DiabloPack.Index(1, 1, 2);
        index.Should().Be(38);
        int first = (index * DiabloPack.ImageSectorWords * 2) + 2;
        pack.Words(index)[0].Should().Be((ushort)(image[first] | (image[first + 1] << 8)));
        FluentActions.Invoking(() => DiabloPack.FromImage(new byte[100])).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A formatted sector holds each record after a 1 bit, last word first, high-order bit first, with its checksum,
    ///  and decodes back; a changed bit fails the checksum.
    /// </summary>
    [TestMethod]
    public void TrackFormatsAndDecodes()
    {
        ushort[] words = SectorWords(5);
        DiabloTrack track = DiabloTrack.Format(DiabloModel.Model31, words);
        track.Written.Should().BeFalse();
        track[DiabloModel.Model31.HeaderSync].Should().Be(1);
        Enumerable.Range(0, DiabloModel.Model31.HeaderSync).Should().OnlyContain(cell => track[cell] == 0);

        // The header's second word comes first.
        ReadWord(track, DiabloModel.Model31.HeaderSync + 1).Should().Be(words[1]);
        ReadWord(track, DiabloModel.Model31.HeaderSync + 17).Should().Be(words[0]);
        ReadWord(track, DiabloModel.Model31.HeaderSync + 33).Should().Be(DiabloTrack.Checksum(words.AsSpan(0, 2)));
        DiabloTrack.Checksum([]).Should().Be(0x151, "521B");

        ushort[] decoded = new ushort[words.Length];
        track.TryDecode(decoded).Should().BeTrue();
        decoded.Should().Equal(words);

        track[DiabloModel.Model31.DataSync + 100] ^= 1;
        track.Written.Should().BeTrue();
        Array.Clear(decoded);
        track.TryDecode(decoded).Should().BeFalse();
        decoded.Should().OnlyContain(word => word == 0);
    }

    /// <summary>
    ///  ROM0 writes a whole sector exactly as <see cref="DiabloTrack.Format"/> lays it out, which pins the sync
    ///  positions, and the pack's words then hold what was written. The write fits in either model's sector, the
    ///  status good at the next mark.
    /// </summary>
    /// <param name="modelName">The drive's model.</param>
    [TestMethod]
    [DataRow("Model 31")]
    [DataRow("Model 44")]
    public void Rom0WritesTheFormat(string modelName)
    {
        DiabloModel model = modelName == DiabloModel.Model44.Name ? DiabloModel.Model44 : DiabloModel.Model31;
        DiabloPack pack = new(model);
        AltoMachine alto = StartWithPack(pack);
        ushort[] words = SectorWords(9);
        int address = DiskAddress(sector: 3, cylinder: 0, head: 0);
        LoadRecords(alto, words);

        Run(alto, WriteAll, address).Should().Be(0x4F00, "sector 4 is next, no errors, completion 0");

        int index = DiabloPack.Index(0, 0, 3);
        DiabloTrack written = pack.Track(index);
        DiabloTrack expected = DiabloTrack.Format(model, words);

        // The write gate opens with the disk address KSEC left in KDATA, which goes out in the preamble ahead of
        // the header's zeros; from there on the bits are the format's.
        int[] differences = [.. Enumerable.Range(0, model.SectorBits).Where(cell => written[cell] != expected[cell])];
        differences.Should().OnlyContain(cell => cell < model.HeaderSync - 400);
        pack.Words(index).ToArray().Should().Equal(words);
    }

    /// <summary>
    ///  A write marks the pack changed and moves its version on; a write-protected pack keeps its bits, as the Diablo's
    ///  write protect option inhibits write current, and the command still completes.
    /// </summary>
    [TestMethod]
    public void WritesChangeThePackUnlessProtected()
    {
        DiabloPack pack = new();
        pack.IsDirty.Should().BeFalse();
        AltoMachine alto = StartWithPack(pack);
        alto.Disk.Drives[0].Media?.Changed.Should().BeFalse("a pack loaded from its image has no changes");
        ushort[] words = SectorWords(4);
        int address = DiskAddress(sector: 2, cylinder: 3, head: 1);
        LoadRecords(alto, words);
        long version = pack.Version;
        (Run(alto, WriteAll, address) & 0x00FF).Should().Be(0);
        pack.IsDirty.Should().BeTrue();
        pack.Version.Should().BeGreaterThan(version);
        alto.Disk.Drives[0].Media?.Changed.Should().BeTrue();

        DiabloPack locked = new() { IsWriteProtected = true };
        alto.Disk.Drives[0].Insert(locked, "locked", DiabloPackCodec.Name);
        alto.Disk.Drives[0].Media?.WriteProtected.Should().BeTrue();
        version = locked.Version;
        LoadRecords(alto, words);
        (Run(alto, WriteAll, address) & 0x00FF).Should().Be(0);
        locked.IsDirty.Should().BeFalse();
        locked.Version.Should().Be(version);
        locked.Words(DiabloPack.Index(3, 1, 2)).ToArray().Should().OnlyContain(word => word == 0);
    }

    /// <summary>
    ///  A sector written on another cylinder and head after a seek reads back into memory, and KBLK+2 keeps the
    ///  command's address.
    /// </summary>
    [TestMethod]
    public void ReadsBackAfterASeek()
    {
        AltoMachine alto = StartWithPack(new DiabloPack());
        ushort[] words = SectorWords(2);
        int address = DiskAddress(sector: 5, cylinder: 7, head: 1);
        LoadRecords(alto, words);
        (Run(alto, WriteAll, address) & 0x00FF).Should().Be(0);
        alto.Disk.Drives[0].Cylinder.Should().Be(7);
        alto.Memory.Bank(0)[KblkAddress].Should().Be((ushort)address);

        LoadRecords(alto, new ushort[words.Length]);
        (Run(alto, ReadAll, address) & 0x00FF).Should().Be(0);
        ReadRecords(alto).Should().Equal(words);
    }

    /// <summary>
    ///  A check compares the header with memory, taking the disk's word where memory holds 0; a mismatch ends the
    ///  command with completion 2 at once (section 6.0).
    /// </summary>
    [TestMethod]
    public void ChecksTheHeader()
    {
        DiabloPack pack = new();
        int index = DiabloPack.Index(0, 0, 1);
        ushort[] words = SectorWords(4);
        pack.SetWords(index, words);
        AltoMachine alto = StartWithPack(pack);
        int address = DiskAddress(sector: 1, cylinder: 0, head: 0);

        Span<ushort> memory = alto.Memory.Bank(0);
        memory[Header] = 0;
        memory[Header + 1] = words[1];
        (Run(alto, CheckHeaderReadRest, address) & 0x00FF).Should().Be(0);
        memory[Header].Should().Be(words[0], "a memory word of 0 takes the disk's");
        memory[Data + 255].Should().Be(words[^1]);

        memory[Header] = 0x1234;
        (Run(alto, CheckHeaderReadRest, address) & 0x0003).Should().Be(2, "check error");
        memory[Kblk].Should().Be(0, "an error abandons the chain");
    }

    /// <summary>
    ///  A data bit changed on the disk shows as S[13], a checksum error, which ends the chain.
    /// </summary>
    [TestMethod]
    public void ReportsAChecksumError()
    {
        DiabloPack pack = new();
        int index = DiabloPack.Index(0, 0, 2);
        pack.SetWords(index, SectorWords(1));
        pack.Track(index)[DiabloModel.Model31.DataSync + 40] ^= 1;
        AltoMachine alto = StartWithPack(pack);

        int status = Run(alto, ReadAll, DiskAddress(sector: 2, cylinder: 0, head: 0));
        (status & ChecksumError).Should().NotBe(0);
        alto.Memory.Bank(0)[Kblk].Should().Be(0);
    }

    /// <summary>
    ///  The drive takes an 8-bit track address: 256 and up alias 0-255, 203-255 interlock, and a restore always
    ///  goes to 0.
    /// </summary>
    [TestMethod]
    public void SeeksWithAnEightBitAddress()
    {
        DiabloDrive drive = new AltoDiskController().Drives[0];
        drive.Insert(new DiabloPack(), "pack", DiabloPackCodec.Name);
        drive.Seek(300, restore: false).Should().BeTrue();
        drive.Cylinder.Should().Be(44);
        drive.Seek(250, restore: false).Should().BeFalse();
        drive.Cylinder.Should().Be(44);
        drive.Seek(250, restore: true).Should().BeTrue();
        drive.Cylinder.Should().Be(0);
        drive.Seek(202, restore: false).Should().BeTrue();
        drive.Seek(203, restore: false).Should().BeFalse();
        drive.Seek(256, restore: false).Should().BeTrue();
        drive.Cylinder.Should().Be(0);
    }

    /// <summary>
    ///  A Model 44 takes a 9-bit track address and refuses one past 407; its packs share the arm, and the fixed pack is
    ///  ready only with the removable one loaded.
    /// </summary>
    [TestMethod]
    public void TheModel44SharesItsArm()
    {
        AltoDiskController disk = new(DiabloModel.Model44);
        DiabloDrive removable = disk.Drives[0];
        DiabloDrive fixedPack = disk.Drives[1];
        fixedPack.Insert(new DiabloPack(DiabloModel.Model44), "fixed", DiabloPackCodec.Name);
        fixedPack.Ready.Should().BeFalse();
        removable.Insert(new DiabloPack(DiabloModel.Model44), "removable", DiabloPackCodec.Name);
        fixedPack.Ready.Should().BeTrue();

        removable.Seek(405, restore: false).Should().BeTrue();
        fixedPack.Cylinder.Should().Be(405);
        fixedPack.Seeking.Should().BeTrue();

        // 8 + 3 x 405^0.5 ms, in 170 ns cycles.
        int cycles = 0;
        while (fixedPack.Seeking)
        {
            disk.Step();
            cycles++;
        }

        cycles.Should().Be(402_199);
        fixedPack.Seek(407, restore: false).Should().BeTrue();
        fixedPack.Seek(408, restore: false).Should().BeFalse();
        removable.Cylinder.Should().Be(407);

        Action wrong = () => removable.Insert(new DiabloPack(), "a Model 31 pack", DiabloPackCodec.Name);
        wrong.Should().Throw<ArgumentException>().WithMessage("*Model 31*Model 44*");
        removable.Pack?.Model.Should().Be(DiabloModel.Model44);
    }

    /// <summary>
    ///  Drives of no given model are the packs': a pack of the other model changes empty drives, or takes the place of the
    ///  only pack, but is refused while the other drive has one. The blanks offered are of the models that go in.
    /// </summary>
    [TestMethod]
    public void TheDrivesFollowThePacks()
    {
        AltoDiskController disk = new();
        DiabloDrive first = disk.Drives[0];
        DiabloDrive second = disk.Drives[1];
        disk.Model.Should().Be(DiabloModel.Model31);
        first.Insert(new DiabloPack(), "31", DiabloPackCodec.Name);
        first.Info.Blanks.Select(blank => blank.Id).Should().Equal("31", "44");
        second.Info.Blanks.Select(blank => blank.Id).Should().Equal("31");

        DiabloPack large = new(DiabloModel.Model44);
        Action mixed = () => second.Mount(large, "44", DiabloPackCodec.Name);
        mixed.Should().Throw<ArgumentException>();
        disk.Model.Should().Be(DiabloModel.Model31);

        // Past the last cell of a Model 44's sector, which is shorter in cells.
        while (disk.Cell < DiabloModel.Model44.SectorBits + 10)
        {
            disk.Step();
        }

        first.Mount(large, "44", DiabloPackCodec.Name);
        disk.Model.Should().Be(DiabloModel.Model44);
        second.IsFixed.Should().BeTrue();
        int sector = disk.Sector;
        for (int cycle = 0; cycle < 13_000; cycle++)
        {
            disk.Step();
        }

        disk.Sector.Should().Be((sector + 1) % DiabloPack.Sectors, "sectors go on, 2.2 ms each");

        first.Eject();
        second.Mount(new DiabloPack(), "31", DiabloPackCodec.Name);
        disk.Model.Should().Be(DiabloModel.Model31);
    }

    /// <summary>
    ///  ROM0 writes the second drive's sector, or a Model 44's fixed pack's, for a disk address with bit 14, on the
    ///  pack's last cylinder, reads it back, and leaves the first drive's pack alone.
    /// </summary>
    /// <param name="modelName">The drive's model.</param>
    [TestMethod]
    [DataRow("Model 31")]
    [DataRow("Model 44")]
    public void TheSecondDriveTransfers(string modelName)
    {
        DiabloModel model = modelName == DiabloModel.Model44.Name ? DiabloModel.Model44 : DiabloModel.Model31;
        DiabloPack first = new(model);
        DiabloPack second = new(model);
        AltoMachine alto = StartWithPack(first);
        alto.Disk.Drives[1].Insert(second, "second", DiabloPackCodec.Name);
        ushort[] words = SectorWords(7);
        LoadRecords(alto, words);

        int cylinder = model.Cylinders - 1;
        int address = DiskAddress(sector: 11, cylinder, head: 1) | 2;
        (Run(alto, WriteAll, address) & 0x00FF).Should().Be(0);
        first.IsDirty.Should().BeFalse();
        second.Words(model.SectorCount - 1).ToArray().Should().Equal(words);

        LoadRecords(alto, new ushort[words.Length]);
        (Run(alto, ReadAll, address) & 0x00FF).Should().Be(0);
        ReadRecords(alto).Should().Equal(words);

        byte[] image = second.ToImage();
        image.Length.Should().Be(model.ImageBytes);
        DiabloPack.FromImage(image).Model.Should().Be(model);
    }

    /// <summary>
    ///  A seek past cylinder 202 fails (S[8], Logical Address Interlock), and an empty drive isn't ready (S[10]).
    /// </summary>
    [TestMethod]
    public void ReportsSeekFailureAndNotReady()
    {
        AltoMachine alto = StartWithPack(new DiabloPack());
        int status = Run(alto, ReadAll, DiskAddress(sector: 0, cylinder: 250, head: 0));
        (status & SeekFailed).Should().NotBe(0);
        (status & 0x0003).Should().Be(1, "a hardware error");
        alto.Disk.Drives[0].Cylinder.Should().Be(0);

        alto.Disk.Drives[0].Eject();
        status = Run(alto, ReadAll, DiskAddress(sector: 0, cylinder: 0, head: 0));
        (status & NotReady).Should().NotBe(0);
        (status & NotReadyToSeekReadWrite).Should().NotBe(0, "S[9] follows the drive's Ready to Seek, Read or Write");
    }

    /// <summary>
    ///  The not ready latch wakes KSEC about 2 ms after CLRSTAT while the missing drive is selected, but at once when
    ///  a ready drive is selected with the latch still set, or when the missing drive is selected after a ready one (the
    ///  disk control board's sheets 11 and 16).
    /// </summary>
    [TestMethod]
    public void NotReadyLatchWakesAtOnceForAReadyDrive()
    {
        AltoDiskController disk = new();
        disk.Drives[0].Insert(new DiabloPack(), "pack", DiabloPackCodec.Name);

        Select(drive: 1);
        SectorTask(0xC);
        WakesAfterBlock().Should().BeFalse("the one-shot CLRSTAT started is running");

        Select(drive: 0);
        WakesAfterBlock().Should().BeTrue();
        WakesAfterBlock().Should().BeTrue("the latch is still set");
        (disk.Status & NotReady).Should().NotBe(0);

        SectorTask(0xC);
        WakesAfterBlock().Should().BeFalse();
        (disk.Status & NotReady).Should().Be(0);

        Select(drive: 1);
        WakesAfterBlock().Should().BeTrue("the ready drive held the one-shot clear");

        // KDATA[14] is the drive; KADR<- takes it.
        void Select(int drive)
        {
            SectorTask(0xF, (ushort)(drive << 1));
            SectorTask(0xE);
        }

        bool WakesAfterBlock()
        {
            SectorTask(AltoFunction1.Block);
            disk.Step();
            return (disk.Wakeups & (1 << AltoTasks.DiskSector)) != 0;
        }

        void SectorTask(int function1, ushort bus = 0) =>
            disk.Execute(new AltoTaskFunctions(AltoTasks.DiskSector, 0, function1, 0), bus);
    }

    /// <summary>
    ///  The Bitsavers Alto II XM pack boots: section 3.3's boot reads its sector 0's data into 1-400B and label into
    ///  402B-411B, and the Executive it loads turns the display on with text.
    /// </summary>
    [TestMethod]
    public void BootsTheExecutive()
    {
        DiabloPack pack = DiabloPack.FromImage(File.ReadAllBytes(MediaFile("xmsmall.dsk")));
        ushort[] sector0 = pack.Words(0).ToArray();
        AltoMachine alto = new();
        alto.Disk.Drives[0].Insert(pack, "pack", DiabloPackCodec.Name);
        alto.Boot();

        // ROM0's boot builds its command block at 1B, so the status lands in 2B (section 3.3).
        Span<ushort> memory = alto.Memory.Bank(0);
        for (int i = 0; i < 1_000_000 && memory[2] != 0x1F00; i++)
        {
            alto.Step();
        }

        memory[2].Should().Be(0x1F00, "the read of sector 0 completes at sector 1 with good status");
        memory.Slice(0x102, 8).ToArray().Should().Equal(sector0[2..10]);
        memory[1].Should().Be(sector0[10]);
        memory.Slice(3, 254).ToArray().Should().Equal(sector0[12..]);

        AltoDisplayTests.RunFor(alto, 60_000_000);
        memory[0x110].Should().NotBe(0, "DASTART points at a display list");
        int black = 0;
        foreach (byte point in alto.Display.Frame)
        {
            black += point;
        }

        black.Should().BeGreaterThan(1000, "the Executive has drawn on the screen");
    }

    /// <summary>
    ///  The path of a pack in <c>RETROCORE_ALTO_MEDIA</c>; the test is inconclusive without it.
    /// </summary>
    /// <param name="name">The pack's file name.</param>
    /// <returns>The path.</returns>
    internal static string MediaFile(string name)
    {
        string? configured = Environment.GetEnvironmentVariable("RETROCORE_ALTO_MEDIA");
        string path = configured is { Length: > 0 } ? Path.Join(configured, name) : "";
        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_ALTO_MEDIA to the Alto packs (the plans repository's alto-media).");
        }

        return path;
    }

    private static AltoMachine StartWithPack(DiabloPack pack)
    {
        AltoMachine alto = AltoDisplayTests.StartIdle(pack.Model);
        alto.Disk.Drives[0].Insert(pack, "pack", DiabloPackCodec.Name);
        AltoDisplayTests.RunFor(alto, 20_000);
        return alto;
    }

    private static int DiskAddress(int sector, int cylinder, int head) =>
        (sector << 12) | (cylinder << 3) | (head << 2);

    private static ushort[] SectorWords(int seed)
    {
        ushort[] words = new ushort[DiabloPack.ImageSectorWords - 1];
        for (int i = 0; i < words.Length; i++)
        {
            words[i] = (ushort)((i * 0x9E37) ^ (seed * 0x1234) ^ (i << 9));
        }

        return words;
    }

    private static void LoadRecords(AltoMachine alto, ushort[] words)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        words.AsSpan(0, 2).CopyTo(memory[Header..]);
        words.AsSpan(2, 8).CopyTo(memory[Label..]);
        words.AsSpan(10).CopyTo(memory[Data..]);
    }

    private static ushort[] ReadRecords(AltoMachine alto)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        return [.. memory.Slice(Header, 2), .. memory.Slice(Label, 8), .. memory.Slice(Data, 256)];
    }

    // Runs one command block to its end and returns its status.
    private static int Run(AltoMachine alto, ushort command, int address)
    {
        Span<ushort> memory = alto.Memory.Bank(0);
        memory.Slice(Dcb, 10).Clear();
        memory[Dcb + 2] = command;
        memory[Dcb + 3] = Header;
        memory[Dcb + 4] = Label;
        memory[Dcb + 5] = Data;
        memory[Dcb + 9] = (ushort)address;
        memory[Kblk] = Dcb;
        for (int i = 0; i < 3_000_000 && memory[Dcb + 1] == 0; i++)
        {
            alto.Step();
        }

        memory[Dcb + 1].Should().NotBe(0, "the command completes");

        // Let KSEC finish with the block: it stores the status before it moves KBLK on.
        AltoDisplayTests.RunFor(alto, 2_000);
        return memory[Dcb + 1];
    }

    private static ushort ReadWord(DiabloTrack track, int cell)
    {
        int word = 0;
        for (int i = 0; i < 16; i++)
        {
            word = (word << 1) | track[cell + i];
        }

        return (ushort)word;
    }
}
