// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media;
using Retrocore.Media.Tpdd;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy Portable Disk Drives: their disks' files, and the drive's protocol.
/// </summary>
/// <remarks>
///  <para>
///   The disks Tandy and Traveling Software shipped (the <c>trs80m100-tpdd</c> folder of the external test data, from
///   bkw777's pdd.sh, which dumps them from real drives) are the independent check of how a file's sectors chain: a
///   tokenized BASIC program's lines each start with the address of the next, so a program read across its sectors in
///   the wrong order, or cut short, breaks that chain. Without the disks those tests are inconclusive.
///  </para>
/// </remarks>
[TestClass]
public sealed class TpddTests
{
    private const string TsDos1 = "TS-DOS_200_2.02.pdd1";
    private const string TsDos2 = "TS-DOS_200_3.02.pdd2";
    private const string Utility1 = "TPDD1_26-3808_Utility_Disk.pdd1";
    private const string Utility2 = "TPDD2_26-3814_Utility_Disk.pdd2";

    /// <summary>
    ///  The shipped disks' directories list their files, and the space management table counts the sectors they use,
    ///  not the directory's.
    /// </summary>
    [TestMethod]
    public void ShippedDisksListTheirFiles()
    {
        TpddDirectory tsDos = new(Load(TsDos1));
        tsDos.Model.Should().Be(TpddModel.Tpdd1);
        (string, int)[] files = [(" Boot", 2560), ("DOS200.CO", 5359), ("SAMPLE.BA", 3972), ("TSLOAD.CO", 532)];
        tsDos.List(0).Select(e => (e.Text, e.Size)).Should().Equal(files);
        tsDos.FreeSectors(0).Should().Be(80 - 1 - 12);
        tsDos.Disk.Data(0)[1260].Should().Be(12);

        TpddDirectory tsDos2 = new(Load(TsDos2));
        tsDos2.Banks.Should().Be(2);
        tsDos2.List(0).Select(e => e.Text).Should().Equal("\u0001Boot2", "DOS200.CO", "SAMPLE.BA", "TSLOAD.CO");
        tsDos2.List(1).Should().BeEmpty();
        tsDos2.FreeSectors(0).Should().Be(160 - 2 - 12);
    }

    /// <summary>
    ///  A file reads by its sectors' chain: the BASIC programs on the shipped disks, which cross sectors, come back
    ///  with every line's link to the next intact, ending at the directory's size, from both kinds of disk.
    /// </summary>
    [TestMethod]
    public void FilesReadAcrossTheirChains()
    {
        foreach ((string image, string name, int lines) in new[]
        {
            (TsDos1, "SAMPLE.BA", 163),
            (TsDos2, "SAMPLE.BA", 170),
            (Utility2, "BACKUP.BA", 77),
            (Utility1, "SETRAM.BA", 8)
        })
        {
            TpddDirectory directory = new(Load(image));
            directory.Read(0, TpddNames.FromText(name), out byte[] data).Should().Be(TpddError.None);
            TpddEntry entry = directory.Find(0, TpddNames.FromText(name)) ?? throw new InvalidOperationException(name);
            data.Length.Should().Be(entry.Size);
            BasicLines(data).Should().Be(lines, "{0}'s {1} links each line to the next", image, name);
        }

        // The utility disks' system files were written by sector, not chained: their first sector says it is the last,
        // and the file goes on through the sectors after it to the block's last.
        TpddDisk disk = Load(Utility1);
        TpddDirectory utility = new(disk);
        utility.Read(0, TpddNames.FromText("Floppy_SYS"), out byte[] system).Should().Be(TpddError.None);
        system.Length.Should().Be(11520);
        system.AsSpan(TpddDisk.SectorSize * 8).SequenceEqual(disk.Data(9)).Should().BeTrue();

        // Deleting it frees all nine.
        utility.Delete(0, TpddNames.FromText("Floppy_SYS")).Should().Be(TpddError.None);
        utility.FreeSectors(0).Should().Be(80 - 1 - 1);
        disk.Data(0)[1260].Should().Be(1);
    }

    /// <summary>
    ///  A file's sectors follow their chain wherever it goes, not their numbers.
    /// </summary>
    [TestMethod]
    public void FilesFollowTheirChain()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        byte[] entry = new byte[TpddDirectory.EntrySize];
        TpddNames.FromText("HAND.DO").CopyTo(entry, 0);
        entry[24] = (byte)'F';
        BinaryPrimitives.WriteUInt16BigEndian(entry.AsSpan(25), 3000);
        entry[29] = 5;
        entry[30] = 9;
        disk.WriteData(0, 0, entry);
        foreach ((int sector, int next) in new[] { (5, 2), (2, 9), (9, 0xFF) })
        {
            disk.WriteId(sector, 0, [(byte)next]);
            disk.WriteData(sector, 0, Pattern(TpddDisk.SectorSize, sector));
        }

        // Sectors 0, 2, 5 and 9 in use (bit 7-2*(n%4) of byte n/4), and the count of the files' three.
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0x88, 0x20, 0x20]);
        disk.WriteData(0, 1260, [3]);

        TpddDirectory directory = new(disk);
        directory.Read(0, TpddNames.FromText("HAND.DO"), out byte[] read).Should().Be(TpddError.None);
        read.Should().Equal([.. Pattern(TpddDisk.SectorSize, 5), .. Pattern(TpddDisk.SectorSize, 2), .. Pattern(440, 9)]);
        directory.FreeSectors(0).Should().Be(76);
        directory.Delete(0, TpddNames.FromText("HAND.DO")).Should().Be(TpddError.None);
        directory.FreeSectors(0).Should().Be(79);
    }

    /// <summary>
    ///  Disk Power's disk for the KC-85 lists its two files, whose sectors the table counts.
    /// </summary>
    [TestMethod]
    public void DiskPowerListsItsFiles()
    {
        TpddDirectory directory = new(Load("Disk_Power_KC-85.pdd1"));
        (string, int)[] files = [("INSTAL.CO", 3888), ("SP-DOS.SY", 2903)];
        directory.List(0).Select(e => (e.Text, e.Size)).Should().Equal(files);
        directory.FreeSectors(0).Should().Be(80 - 1 - 7);
        directory.Read(0, TpddNames.FromText("SP-DOS.SY"), out byte[] data).Should().Be(TpddError.None);
        data.Length.Should().Be(2903);
    }

    /// <summary>
    ///  A disk saves as the image it came from, byte for byte, and a new one is formatted as the drives format theirs.
    /// </summary>
    [TestMethod]
    public void DisksSaveAsTheirImages()
    {
        foreach (string image in new[] { TsDos1, TsDos2, Utility1, Utility2 })
        {
            byte[] bytes = File.ReadAllBytes(Fixture(image));
            TpddDisk.Load(bytes).ToImage().Should().Equal(bytes, image);
        }

        TpddDisk tpdd = TpddDisk.Create(TpddModel.Tpdd1);
        tpdd.SectorCount.Should().Be(80);
        tpdd.Extra(0).Should().Be(0);
        tpdd.Extra(1).Should().Be(1);
        tpdd.Data(0)[TpddDirectory.SpaceMapOffset].Should().Be(0x80);
        tpdd.IsDirty.Should().BeFalse();
        tpdd.Snapshot().Kind.Should().Be("pdd1");

        TpddDisk tpdd2 = TpddDisk.Create(TpddModel.Tpdd2);
        tpdd2.SectorCount.Should().Be(160);
        tpdd2.Id(1)[..2].ToArray().Should().Equal(0x16, 0xFF);
        tpdd2.Id(2)[..2].ToArray().Should().Equal(0x16, 0x00);
        tpdd2.Data(1)[TpddDirectory.SpaceMapOffset].Should().Be(0xC0);
        Codec(".pdd2").Encode(tpdd2.Snapshot()).Bytes.Should().Equal(tpdd2.ToImage());
        FluentActions.Invoking(() => Codec("pdd1").Encode(tpdd2.Snapshot())).Should().Throw<ArgumentException>();
        TpddDiskCodec.For(".atr").Should().BeNull();
        FluentActions.Invoking(() => TpddDisk.Load(new byte[100])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A disk counts its changes as a medium does: a write raises its version and marks it changed, a save clears that,
    ///  its lock is part of its version but not a change to save (its images keep none), a refused write changes
    ///  nothing, and a snapshot does not follow later writes.
    /// </summary>
    [TestMethod]
    public void DisksTrackTheirChanges()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        long version = disk.Version;
        Write(directory, 0, "A.DO", [1, 2, 3]);
        disk.Version.Should().BeGreaterThan(version);
        disk.IsDirty.Should().BeTrue();
        MediumSnapshot snapshot = disk.Snapshot();
        disk.MarkSaved();
        disk.IsDirty.Should().BeFalse();

        version = disk.Version;
        disk.IsWriteProtected = true;
        disk.Version.Should().Be(version + 1);
        disk.IsDirty.Should().BeFalse();
        version = disk.Version;
        directory.Delete(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.WriteProtected);
        FluentActions.Invoking(() => disk.WriteData(1, 0, [0])).Should().Throw<InvalidOperationException>();
        disk.Version.Should().Be(version);
        disk.IsDirty.Should().BeFalse();
        snapshot.WriteProtected.Should().BeFalse();

        disk.IsWriteProtected = false;
        Write(directory, 0, "B.DO", [4]);
        new TpddDirectory(TpddDisk.Load(snapshot.Image.Span)).List(0).Select(e => e.Text).Should().Equal("A.DO");
        disk.MarkChanged();
        disk.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  A file written to a disk takes the lowest free sectors, chained through their ID sections, so after a delete a
    ///  new file fills the gap and goes on past the next file; it reads back whole, and deleting it frees its sectors.
    /// </summary>
    [TestMethod]
    public void WritesChainFreeSectors()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        Write(directory, 0, "A.DO", Pattern(2000, 1));
        Write(directory, 0, "B.DO", Pattern(100, 2));
        directory.Delete(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        byte[] c = Pattern(3000, 3);
        Write(directory, 0, "C.DO", c);

        // C takes 1 and 2, which A left, then 4, past B's 3.
        disk.Id(1)[0].Should().Be(2);
        disk.Id(2)[0].Should().Be(4);
        disk.Id(4)[0].Should().Be(0xFF);
        disk.Extra(4).Should().Be(0, "a sector a file takes has logical sector size code 0");
        directory.Read(0, TpddNames.FromText("C.DO"), out byte[] read).Should().Be(TpddError.None);
        read.Should().Equal(c);
        disk.Data(0)[TpddDirectory.SpaceMapOffset].Should().Be(0xAA);
        disk.Data(0)[TpddDirectory.SpaceMapOffset + 1].Should().Be(0x80);
        disk.Data(0)[1260].Should().Be(4);
        directory.FreeSectors(0).Should().Be(75);

        directory.Delete(0, TpddNames.FromText("C.DO")).Should().Be(TpddError.None);
        directory.FreeSectors(0).Should().Be(78);
        directory.List(0).Select(e => e.Text).Should().Equal("B.DO");
    }

    /// <summary>
    ///  Appending fills the last sector before taking another, and a file written to a shipped disk leaves its files
    ///  as they were.
    /// </summary>
    [TestMethod]
    public void AppendsAndKeepsOtherFiles()
    {
        TpddDisk disk = Load(TsDos1);
        TpddDirectory directory = new(disk);
        directory.Read(0, TpddNames.FromText("SAMPLE.BA"), out byte[] sample);
        byte[] first = Pattern(1000, 4);
        byte[] second = Pattern(600, 5);
        Write(directory, 0, "NEW.DO", first);

        // A sector filled exactly takes another only for the next byte.
        Write(directory, 0, "EXACT.DO", Pattern(TpddDisk.SectorSize, 6));
        disk.Id(14)[0].Should().Be(0xFF);
        directory.BeginAppend(0, TpddNames.FromText("EXACT.DO")).Should().Be(TpddError.None);
        directory.Append(Pattern(10, 7)).Should().Be(TpddError.None);
        disk.Id(14)[0].Should().Be(15);
        directory.Read(0, TpddNames.FromText("EXACT.DO"), out byte[] exact);
        exact.Should().Equal([.. Pattern(TpddDisk.SectorSize, 6), .. Pattern(10, 7)]);
        directory.Delete(0, TpddNames.FromText("EXACT.DO")).Should().Be(TpddError.None);

        directory.BeginAppend(0, TpddNames.FromText("NEW.DO")).Should().Be(TpddError.None);
        directory.Append(second).Should().Be(TpddError.None);
        directory.EndWrite();

        directory.Read(0, TpddNames.FromText("NEW.DO"), out byte[] read);
        read.Should().Equal([.. first, .. second]);
        disk.Id(13)[0].Should().Be(14);
        disk.Data(0)[1260].Should().Be(14);
        directory.Read(0, TpddNames.FromText("SAMPLE.BA"), out byte[] after);
        after.Should().Equal(sample);
    }

    /// <summary>
    ///  A TPDD-2 disk's banks have their own directories in sectors 0 and 1 and share the sectors, whose table both
    ///  keep; the chain is the ID section's second byte, and a sector a file takes has its first byte's bit 7 set.
    /// </summary>
    [TestMethod]
    public void Tpdd2BanksShareTheSectors()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd2);
        TpddDirectory directory = new(disk);
        Write(directory, 1, "BANK1.DO", Pattern(1500, 6));
        Write(directory, 0, "BANK0.DO", Pattern(10, 7));
        directory.List(1).Select(e => e.Text).Should().Equal("BANK1.DO");
        directory.List(0).Select(e => e.Text).Should().Equal("BANK0.DO");
        disk.Id(2)[..2].ToArray().Should().Equal(0x96, 3);
        disk.Id(3)[..2].ToArray().Should().Equal(0x96, 0xFF);
        disk.Id(5)[0].Should().Be(0x16, "a sector no file has taken keeps its format");
        byte[] copy = disk.Data(1).Slice(TpddDirectory.SpaceMapOffset, 21).ToArray();
        disk.Data(0).Slice(TpddDirectory.SpaceMapOffset, 21).ToArray().Should().Equal(copy);
        disk.Data(0)[TpddDirectory.SpaceMapOffset].Should().Be(0xF8);
        disk.Data(0)[1260].Should().Be(3);
        directory.Read(1, TpddNames.FromText("BANK1.DO"), out byte[] read);
        read.Should().Equal(Pattern(1500, 6));
    }

    /// <summary>
    ///  A write that would not fit changes nothing: past the disk's space, past 65,534 bytes, past 40 files, or to a
    ///  protected disk.
    /// </summary>
    [TestMethod]
    public void FullDisksRefuseWrites()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        directory.Create(0, TpddNames.FromText("BIG"), (byte)'F').Should().Be(TpddError.None);
        directory.Append(Pattern(TpddEntry.MaxSize, 0)).Should().Be(TpddError.None);
        directory.FreeSectors(0).Should().Be(79 - 52);
        directory.Create(0, TpddNames.FromText("MORE"), (byte)'F').Should().Be(TpddError.None);
        byte[] before = disk.ToImage();
        directory.Append(new byte[(TpddDisk.SectorSize * 27) + 1]).Should().Be(TpddError.DiskFull);
        disk.ToImage().Should().Equal(before);
        directory.Append(new byte[TpddDisk.SectorSize * 27]).Should().Be(TpddError.None);
        directory.FreeSectors(0).Should().Be(0);

        TpddDirectory fresh = new(TpddDisk.Create(TpddModel.Tpdd1));
        fresh.Create(0, TpddNames.FromText("LONG"), (byte)'F');
        fresh.Append(new byte[TpddEntry.MaxSize]).Should().Be(TpddError.None);
        before = fresh.Disk.ToImage();
        fresh.Append([0]).Should().Be(TpddError.FileTooLong);
        fresh.Disk.ToImage().Should().Equal(before);
        for (int i = 1; i < TpddVolume.DirectorySize; i++)
        {
            fresh.Create(0, TpddNames.FromText($"F{i}"), (byte)'F').Should().Be(TpddError.None);
        }

        before = fresh.Disk.ToImage();
        fresh.Create(0, TpddNames.FromText("F40"), (byte)'F').Should().Be(TpddError.DirectoryFull);
        fresh.Create(0, TpddNames.FromText("F1"), (byte)'F').Should().Be(TpddError.FileExists);
        fresh.Disk.ToImage().Should().Equal(before);

        TpddDisk locked = Load(TsDos1);
        before = locked.ToImage();
        locked.IsWriteProtected = true;
        TpddDirectory protectedDirectory = new(locked);
        protectedDirectory.Create(0, TpddNames.FromText("X"), (byte)'F').Should().Be(TpddError.WriteProtected);
        protectedDirectory.Format().Should().Be(TpddError.WriteProtected);
        protectedDirectory.Delete(0, TpddNames.FromText("TSLOAD.CO")).Should().Be(TpddError.WriteProtected);
        byte[] tsload = TpddNames.FromText("TSLOAD.CO");
        protectedDirectory.Rename(0, tsload, TpddNames.FromText("Y"), (byte)'F').Should().Be(TpddError.WriteProtected);
        protectedDirectory.BeginAppend(0, TpddNames.FromText("TSLOAD.CO")).Should().Be(TpddError.WriteProtected);
        locked.ToImage().Should().Equal(before);
    }

    /// <summary>
    ///  A name whose first byte is zero, or that is all padding, would read as an empty control block, so it is
    ///  refused; renaming onto another file's name is too.
    /// </summary>
    [TestMethod]
    public void BlankNamesAreRefused()
    {
        TpddDirectory directory = new(TpddDisk.Create(TpddModel.Tpdd1));
        directory.Create(0, new byte[24], (byte)'F').Should().Be(TpddError.Parameter);
        directory.Create(0, TpddNames.FromText(""), (byte)'F').Should().Be(TpddError.Parameter);
        Write(directory, 0, "ONE.DO", Pattern(100, 1));
        Write(directory, 0, "TWO.DO", Pattern(100, 2));
        byte[] one = TpddNames.FromText("ONE.DO");
        directory.Rename(0, one, [0, .. TpddNames.FromText("X")[1..]], (byte)'F').Should().Be(TpddError.Parameter);
        directory.Rename(0, one, TpddNames.FromText("TWO.DO"), (byte)'F').Should().Be(TpddError.FileExists);
        directory.Rename(0, one, TpddNames.FromText("THREE.DO"), (byte)'F').Should().Be(TpddError.None);
        directory.List(0).Select(e => e.Text).Should().Equal("THREE.DO", "TWO.DO");
        directory.Read(0, TpddNames.FromText("THREE.DO"), out byte[] read);
        read.Should().Equal(Pattern(100, 1));
    }

    /// <summary>
    ///  A control block whose sectors are not the disk's files', as on a data disk read as files, is not written
    ///  through.
    /// </summary>
    [TestMethod]
    public void BrokenBlocksAreNotWrittenThrough()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        Write(directory, 0, "A.DO", Pattern(100, 1));
        disk.WriteData(0, 30, [0]);
        byte[] before = disk.ToImage();
        directory.BeginAppend(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.Append([1, 2, 3]).Should().Be(TpddError.SectorNumber);
        disk.ToImage().Should().Equal(before);
        FluentActions.Invoking(() => directory.List(1)).Should().Throw<ArgumentOutOfRangeException>();

        // A block whose last sector is another file's is not appended to either.
        disk.WriteData(0, 30, [1]);
        Write(directory, 0, "B.DO", Pattern(100, 2));
        disk.WriteData(0, 30, [2]);
        before = disk.ToImage();
        directory.BeginAppend(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.Append([1, 2, 3]).Should().Be(TpddError.SectorNumber);
        disk.ToImage().Should().Equal(before);

        // Nor one whose sector the table says is free, nor one whose sector is on another file's chain, even past that
        // file's size.
        disk.WriteData(0, 30, [1]);
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0x88]);
        before = disk.ToImage();
        directory.BeginAppend(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.Append([1]).Should().Be(TpddError.SectorNumber);
        disk.ToImage().Should().Equal(before);
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0xA8]);
        disk.WriteData(0, 31 + 29, [1]);
        before = disk.ToImage();
        directory.BeginAppend(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.Append([1]).Should().Be(TpddError.SectorNumber);
        disk.ToImage().Should().Equal(before);

        // B is one sector long, but its chain runs on from sector 2 to A's sector 1.
        disk.WriteData(0, 31 + 29, [2]);
        disk.WriteId(2, 0, [1]);
        before = disk.ToImage();
        directory.BeginAppend(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.Append([1]).Should().Be(TpddError.SectorNumber);
        disk.ToImage().Should().Equal(before);
    }

    /// <summary>
    ///  A file whose chain ends short goes on only through sectors in use that no other file's chain holds, so a
    ///  broken block neither reads nor frees another file's sectors.
    /// </summary>
    [TestMethod]
    public void ShortChainsStopAtOtherFiles()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        Write(directory, 0, "A.DO", Pattern(100, 1));
        Write(directory, 0, "B.DO", Pattern(2000, 2));

        // A claims 3,000 bytes to sector 3, but its chain is sector 1 alone; sectors 2 and 3 are B's.
        byte[] update = new byte[6];
        BinaryPrimitives.WriteUInt16BigEndian(update, 3000);
        update[4] = 1;
        update[5] = 3;
        disk.WriteData(0, 25, update);
        directory.Read(0, TpddNames.FromText("A.DO"), out byte[] read).Should().Be(TpddError.None);
        read.Length.Should().Be(TpddDisk.SectorSize);
        directory.Delete(0, TpddNames.FromText("A.DO")).Should().Be(TpddError.None);
        directory.FreeSectors(0).Should().Be(79 - 2);
        directory.Read(0, TpddNames.FromText("B.DO"), out byte[] b);
        b.Should().Equal(Pattern(2000, 2));
    }

    /// <summary>
    ///  A file saved and loaded through the operation mode's requests: the directory reference, open, write in blocks of
    ///  up to 128 bytes, close, and the reads back, the last short and then one with no data.
    /// </summary>
    [TestMethod]
    public void SavesAndLoadsThroughRequests()
    {
        TpddHarness drive = new(new TpddDirectory(TpddDisk.Create(TpddModel.Tpdd1)));
        byte[] name = TpddNames.FromText("HELLO.DO");
        byte[] reference = Reference(name, 0);
        byte[] entry = drive.Request(0x00, reference);
        entry[0].Should().Be(0x11);
        entry[2].Should().Be(0, "no such file yet: the name comes back zero");
        entry[29].Should().Be(79, "the free sectors");

        drive.Request(0x01, [1]).Should().Equal(Normal(0));
        byte[] text = Pattern(300, 8);
        foreach (byte[] block in text.Chunk(128)) { drive.Request(0x04, block).Should().Equal(Normal(0)); }
        drive.Request(0x02, []).Should().Equal(Normal(0));

        entry = drive.Request(0x00, reference);
        Encoding.ASCII.GetString(entry, 2, 8).Should().Be("HELLO.DO");
        entry[26].Should().Be((byte)'F');
        BinaryPrimitives.ReadUInt16BigEndian(entry.AsSpan(27)).Should().Be(300);
        entry[29].Should().Be(79 - 1);

        drive.Request(0x01, [3]).Should().Equal(Normal(0));
        List<byte> read = [];
        int[] lengths = [128, 128, 44, 0];
        foreach (int length in lengths)
        {
            byte[] block = drive.Request(0x03, []);
            block[0].Should().Be(0x10);
            block[1].Should().Be((byte)length);
            read.AddRange(block.AsSpan(2, length).ToArray());
        }

        read.Should().Equal(text);
        drive.Request(0x04, [1]).Should().Equal(Normal(TpddError.OpenFormatMismatch));
        drive.Request(0x02, []).Should().Equal(Normal(0));

        drive.Request(0x00, Reference(TpddNames.FromText("LENGTH.DO"), 0));
        drive.Request(0x01, [1]).Should().Equal(Normal(0));
        drive.Request(0x04, []).Should().Equal(Normal(TpddError.Parameter));
        drive.Request(0x04, new byte[129]).Should().Equal(Normal(TpddError.Parameter));
        drive.Request(0x02, []).Should().Equal(Normal(0));
        drive.Request(0x05, []).Should().Equal(Normal(TpddError.NoFileName), "a close ends the reference ($FB60)");
        drive.Request(0x00, Reference(TpddNames.FromText("LENGTH.DO"), 0));
        drive.Request(0x05, []).Should().Equal(Normal(0));
        drive.Request(0x00, reference);

        // The directory: the first entry, then past the end, a name of zeros.
        byte[] first = drive.Request(0x00, Reference(new byte[24], 1));
        Encoding.ASCII.GetString(first, 2, 8).Should().Be("HELLO.DO");
        drive.Request(0x00, Reference(new byte[24], 2))[2].Should().Be(0);

        // A listing replaces the reference, as the firmware keeps one state for both ($D9).
        drive.Request(0x05, []).Should().Equal(Normal(TpddError.NoFileName), "the listing ended the reference");
        drive.Request(0x00, reference);
        drive.Request(0x00, Reference(new byte[24], 2)).Should().Equal(Normal(TpddError.NoFileName), "a reference ends the listing");
        drive.Request(0x05, []).Should().Equal(Normal(0), "the reference is HELLO.DO");
        drive.Request(0x00, reference)[2].Should().Be(0);
    }

    /// <summary>
    ///  The TPDD lists as its firmware does: first the files whose attribute is the request's, then, from the top, the
    ///  others, each "next" by its own request's attribute; so TS-DOS, which asks for the first with 'F' and the rest
    ///  with $F6, gets the first file twice. Its directory is sorted and packed, as the firmware keeps it.
    /// </summary>
    [TestMethod]
    public void TpddListsByAttribute()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        foreach ((string name, char attribute) in new[] { ("C.DO", 'F'), ("A.DO", 'F'), ("B.DO", 'X') })
        {
            directory.Create(0, TpddNames.FromText(name), (byte)attribute).Should().Be(TpddError.None);
            directory.Append([1]);
            directory.EndWrite();
        }

        directory.List(0).Select(e => e.Text).Should().Equal("A.DO", "B.DO", "C.DO");
        Encoding.ASCII.GetString(disk.Data(0)[..4]).Should().Be("A.DO", "the blocks are packed in order");

        TpddHarness drive = new(directory);
        drive.Request(0x00, Reference(new byte[24], 2)).Should().Equal(Normal(TpddError.NoFileName), "no listing yet");
        string Listed(byte form, char attribute)
        {
            byte[] answer = drive.Request(0x00, [.. new byte[24], (byte)attribute, form]);
            return answer[2] == 0 ? "" : Encoding.ASCII.GetString(answer, 2, 4);
        }

        string[] byF = [Listed(1, 'F'), Listed(2, 'F'), Listed(2, 'F'), Listed(2, 'F')];
        byF.Should().Equal("A.DO", "C.DO", "B.DO", "");
        string[] tsDos = [Listed(1, 'F'), Listed(2, '\u00F6'), Listed(2, '\u00F6'), Listed(2, '\u00F6'), Listed(2, '\u00F6')];
        tsDos.Should().Equal("A.DO", "A.DO", "B.DO", "C.DO", "");

        directory.Delete(0, TpddNames.FromText("B.DO")).Should().Be(TpddError.None);
        Encoding.ASCII.GetString(disk.Data(0).Slice(TpddDirectory.EntrySize, 4)).Should().Be("C.DO", "a deleted block closes up");
        disk.Data(0)[2 * TpddDirectory.EntrySize].Should().Be(0);
    }

    /// <summary>
    ///  The operation mode's errors: no reference to open, nothing open to read or write, no disk, and a request whose
    ///  checksum is wrong, which gets no answer at all.
    /// </summary>
    [TestMethod]
    public void RequestsOutOfTurnFail()
    {
        TpddHarness drive = new(new TpddDirectory(TpddDisk.Create(TpddModel.Tpdd1)));
        drive.Request(0x01, [3]).Should().Equal(Normal(TpddError.NoFileName));
        drive.Request(0x03, []).Should().Equal(Normal(TpddError.NoFileName));
        drive.Request(0x04, [1]).Should().Equal(Normal(TpddError.NoFileName));
        drive.Request(0x00, Reference(TpddNames.FromText("NONE.DO"), 0));
        drive.Request(0x01, [3]).Should().Equal(Normal(TpddError.FileNotFound));
        drive.Request(0x01, [9]).Should().Equal(Normal(TpddError.Parameter));
        drive.Request(0x07, []).Should().Equal(Normal(0));

        drive.Send([.. "ZZ"u8, 0x07, 0x00, 0x00]).Should().BeEmpty("the checksum should be $F8");
        drive.Send([.. "ZZZZ"u8, 0x07, 0x00, 0xF8]).Should().Equal(Normal(0), "more than two Z's still start a request");

        drive.Drive.Eject();
        drive.Request(0x07, []).Should().Equal(Normal(TpddError.NoDisk));
        drive.Request(0x00, Reference(new byte[24], 1)).Should().Equal(Normal(TpddError.NoDisk));
    }

    /// <summary>
    ///  Each drive answers only its own requests: the TPDD ignores the TPDD-2's, and the TPDD-2 reports its version,
    ///  system, condition, takes bank 1 by bit 6, renames, and has no FDC-emulation mode.
    /// </summary>
    [TestMethod]
    public void EachModelAnswersItsOwnRequests()
    {
        TpddHarness tpdd = new(new TpddDirectory(TpddDisk.Create(TpddModel.Tpdd1)));
        tpdd.Request(0x23, []).Should().BeEmpty();
        tpdd.Request(0x0C, []).Should().BeEmpty();
        tpdd.Request(0x41, [3]).Should().BeEmpty("the TPDD has no bank 1");

        TpddHarness tpdd2 = new(new TpddDirectory(TpddDisk.Create(TpddModel.Tpdd2)));
        byte[] version = [0x41, 0x10, 0x01, 0x00, 0x50, 0x05, 0x00, 0x02, 0x00, 0x28, 0x00, 0xE1, 0x00, 0x00, 0x00];
        tpdd2.Request(0x23, []).Should().Equal(Return(0x14, version));
        tpdd2.Request(0x33, []).Should().Equal(Return(0x3A, [0x80, 0x13, 0x05, 0x00, 0x10, 0xE1]));
        tpdd2.Request(0x0C, []).Should().Equal(Return(0x15, [0]));
        tpdd2.Request(0x47, []).Should().Equal(Normal(0), "pdd.sh asks bank 1's status");
        tpdd2.Request(0x08, []).Should().Equal(Normal(TpddError.Parameter), "TS-DOS tells the drives apart by it");
        tpdd2.Drive.InFdcMode.Should().BeFalse();

        byte[] name = TpddNames.FromText("ONE.DO");
        tpdd2.Request(0x40, Reference(name, 0))[2].Should().Be(0);
        tpdd2.Request(0x41, [1]).Should().Equal(Normal(0));
        tpdd2.Request(0x44, [.. "BANK 1"u8]).Should().Equal(Normal(0));
        tpdd2.Request(0x02, []).Should().Equal(Normal(0));
        tpdd2.Request(0x01, [3]).Should().Equal(Normal(TpddError.NoFileName), "the reference is bank 1's");
        tpdd2.Request(0x4D, [.. TpddNames.FromText("TWO.DO"), (byte)'F']).Should().Equal(Normal(0));
        (tpdd2.Drive.Volume as TpddDirectory ?? throw new InvalidOperationException()).List(1).Select(e => e.Text).Should().Equal("TWO.DO");
        tpdd2.Request(0x00, Reference(new byte[24], 1))[2].Should().Be(0, "bank 0 is empty");
        tpdd2.Request(0x4D, [.. new byte[24], (byte)'F']).Should().Equal(Normal(TpddError.Parameter));

        // Each bank keeps its own place in its listing: next and previous, and the close answered with an empty entry.
        TpddVolume volume2 = tpdd2.Drive.Volume ?? throw new InvalidOperationException();
        Write(volume2, 0, "A.DO", [1]);
        Write(volume2, 0, "B.DO", [2]);
        Encoding.ASCII.GetString(tpdd2.Request(0x00, Reference(new byte[24], 1)), 2, 4).Should().Be("A.DO");
        Encoding.ASCII.GetString(tpdd2.Request(0x40, Reference(new byte[24], 2)), 2, 6).Should().Be("TWO.DO");
        Encoding.ASCII.GetString(tpdd2.Request(0x00, Reference(new byte[24], 2)), 2, 4).Should().Be("B.DO");
        Encoding.ASCII.GetString(tpdd2.Request(0x00, Reference(new byte[24], 3)), 2, 4).Should().Be("A.DO");
        byte[] closed = tpdd2.Request(0x00, Reference(new byte[24], 4));
        closed[0].Should().Be(0x11);
        closed[2].Should().Be(0);
        tpdd.Request(0x00, Reference(new byte[24], 4)).Should().Equal(Normal(TpddError.NoFileName), "the TPDD has no close");

        tpdd2.Drive.Eject();
        tpdd2.Request(0x0C, []).Should().Equal(Return(0x15, [0x04]));
    }

    /// <summary>
    ///  The TPDD's FDC-emulation mode reads and writes a disk's sectors by their logical sectors, and its ID sections,
    ///  finds an ID section, reports the drive's condition, and returns to operation mode with M1.
    /// </summary>
    [TestMethod]
    public void FdcModeReachesTheSectors()
    {
        TpddDisk disk = Load(TsDos1);
        TpddHarness drive = new(new TpddDirectory(disk));
        drive.Request(0x08, []).Should().BeEmpty();
        drive.Drive.InFdcMode.Should().BeTrue();

        drive.Line("D").Should().Be("00000000");
        drive.Line("").Should().Be("C1000000", "a line with no command");
        drive.Line("R 1").Should().Be("00010500", "sector 1's logical sectors are 1,280 bytes");
        drive.Send([0x0D]).Should().Equal(disk.Data(1).ToArray());
        drive.Line("R1,2").Should().Be("12010500");
        drive.Line("R80").Should().Be("13FF0000");
        drive.Line("A3").Should().Be("00030500");
        drive.Send([0x0D]).Should().Equal(disk.Id(3).ToArray());
        drive.Line("A3").Should().Be("00030500");
        drive.Send([(byte)'N']).Should().BeEmpty("anything but a carriage return drops the data");

        byte[] sector = Pattern(TpddDisk.SectorSize, 9);
        drive.Line("W20").Should().Be("00140500");
        drive.Send(sector).Should().Equal(Encoding.ASCII.GetBytes("00140500"));
        disk.Data(20).ToArray().Should().Equal(sector);

        byte[] id = [0x99, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
        drive.Line("B21").Should().Be("00150500");
        drive.Send(id).Should().Equal(Encoding.ASCII.GetBytes("00150500"));
        disk.Id(21).ToArray().Should().Equal(id);
        drive.Line("S").Should().Be("00000000");
        drive.Send(id).Should().Equal(Encoding.ASCII.GetBytes("00150500"));
        drive.Line("S").Should().Be("00000000");
        drive.Send(new byte[12].Select(_ => (byte)0x77).ToArray()).Should().Equal(Encoding.ASCII.GetBytes("3CFF0500"));

        drive.Line("G2").Should().Be("00000000");
        disk.LogicalSize(5).Should().Be(128);
        drive.Line("G").Should().Be("00000000");
        disk.LogicalSize(5).Should().Be(256, "F and G's size code is 3 by default");
        drive.Line("R5,5").Should().Be("00050100");
        drive.Send([0x0D]).Should().Equal(disk.Data(5)[1024..].ToArray());
        drive.Line("R5,6").Should().Be("12050100");

        drive.Line("R-1").Should().Be("21FF0000");
        drive.Line("F-1").Should().Be("21FF0000");
        drive.Line("R5,-2").Should().Be("21FF0000");

        // Protected between a write's command and its data.
        drive.Line("W6,1").Should().Be("00060100");
        byte[] beforeWrite = disk.ToImage();
        disk.IsWriteProtected = true;
        drive.Send(new byte[256]).Should().Equal(Encoding.ASCII.GetBytes("B0060100"));
        disk.ToImage().Should().Equal(beforeWrite);
        disk.IsWriteProtected = false;

        // A disk changed in FDC-emulation mode leaves the drive in it, and drops a command waiting for its data, which
        // then reads as a line with no command.
        drive.Line("W7,1").Should().Be("00070100");
        TpddDisk other = TpddDisk.Create(TpddModel.Tpdd1);
        drive.Drive.Insert(new TpddDirectory(other));
        drive.Drive.InFdcMode.Should().BeTrue();
        byte[] otherBefore = other.ToImage();
        drive.Send(new byte[256]);
        other.ToImage().Should().Equal(otherBefore);
        drive.Line("D-1").Should().Be("00000000", "D takes no parameter");
        drive.Line("M-1").Should().BeEmpty("M is not M1");
        drive.Line("F1000").Should().Be("33000000");
        drive.Line("G300,0").Should().Be("11FF0000", "a sector past two digits replies as $FF");
        drive.Line("R300").Should().Be("13FF0000");
        drive.Line("D" + new string('x', 40)).Should().Be("C1000000", "a line keeps its last 32 characters");
        drive.Drive.Insert(new TpddDirectory(disk));

        drive.Line("M1").Should().BeEmpty();
        drive.Drive.InFdcMode.Should().BeFalse();
        drive.Request(0x07, []).Should().Equal(Normal(0));

        disk.IsWriteProtected = true;
        drive.Request(0x08, []);
        drive.Line("D").Should().Be("00200000");
        drive.Line("W1").Should().Be("B0010100");
    }

    /// <summary>
    ///  The TPDD-2's sector buffer: a sector loads into it, its data and the drive's RAM around it read and write, and
    ///  it commits back to the disk.
    /// </summary>
    [TestMethod]
    public void Tpdd2BufferReachesTheSectors()
    {
        TpddDisk disk = Load(TsDos2);
        TpddHarness drive = new(new TpddDirectory(disk));
        drive.Request(0x30, [0, 0, 0, 0, 0]).Should().Equal(Return(0x38, [0]));
        byte[] map = [0, 0x04, 0xD8, .. disk.Data(0).Slice(TpddDirectory.SpaceMapOffset, 21)];
        drive.Request(0x32, [0, 0x04, 0xD8, 21]).Should().Equal(Return(0x39, map));
        drive.Request(0x32, [1, 0x80, 0x04, 12]).Should().Equal(Return(0x39, [1, 0x80, 0x04, .. disk.Id(0)]));
        drive.Request(0x32, [1, 0x00, 0x84, 1]).Should().Equal(Return(0x39, [1, 0x00, 0x84, 0]), "memory not kept reads zero");

        drive.Request(0x30, [0, 0, 7, 0, 1]).Should().Equal(Return(0x38, [0]));
        drive.Request(0x31, [0, 0, 0, 0xAB, 0xCD]).Should().Equal(Return(0x38, [0]));
        drive.Request(0x30, [1, 0, 7, 0, 1]).Should().Equal(Return(0x38, [0]));
        disk.Data(15)[..2].ToArray().Should().Equal(0xAB, 0xCD);
        drive.Request(0x30, [0, 0, 80, 0, 0]).Should().Equal(Return(0x38, [TpddError.Parameter]));
        drive.Request(0x32, [0, 0x05, 0x00, 1]).Should().Equal(Return(0x38, [TpddError.Parameter]));
        drive.Request(0x32, [1, 0x7F, 0xFF, 2]).Should().Equal(Return(0x38, [TpddError.Parameter]), "it straddles the RAM");

        byte[] before = disk.ToImage();
        disk.IsWriteProtected = true;
        drive.Request(0x30, [1, 0, 7, 0, 1]).Should().Equal(Return(0x38, [TpddError.WriteProtected]));
        disk.ToImage().Should().Equal(before);
    }

    /// <summary>
    ///  A folder serves its files: those with names the drive can carry, in order; a file saved through the requests
    ///  is in the folder at once, a name the host cannot take is refused, a name matches in any case, and the folder
    ///  is never formatted.
    /// </summary>
    [TestMethod]
    public void FoldersServeTheirFiles()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tpdd").FullName;
        try
        {
            File.WriteAllBytes(Path.Join(folder, "B.DO"), Pattern(1300, 1));
            File.WriteAllBytes(Path.Join(folder, "A.BA"), Pattern(10, 2));
            File.WriteAllBytes(Path.Join(folder, "A NAME LONGER THAN 24 BYTES.DO"), [1]);
            File.WriteAllBytes(Path.Join(folder, "HUGE.DO"), new byte[TpddEntry.MaxSize + 1]);
            Directory.CreateDirectory(Path.Join(folder, "SUB"));

            TpddFolder volume = new(folder);
            volume.List(0).Select(e => (e.Text, e.Size)).Should().Equal(("A     .BA", 10), ("B     .DO", 1300));
            volume.FreeSectors(0).Should().Be(79 - 3);
            volume.Read(0, TpddNames.FromText("b.do"), out byte[] read).Should().Be(TpddError.None);
            read.Should().Equal(Pattern(1300, 1));

            TpddHarness drive = new(volume);
            drive.Request(0x00, Reference(TpddNames.FromText("NEW.DO"), 0));
            drive.Request(0x01, [1]).Should().Equal(Normal(0));
            drive.Request(0x04, [.. "SAVED"u8]).Should().Equal(Normal(0));

            // The drive still has the file open to write, which Windows lets only a reader that shares writing see.
            using (FileStream saved = new(Path.Join(folder, "NEW.DO"), FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                byte[] written = new byte[saved.Length];
                saved.ReadExactly(written);
                written.Should().Equal("SAVED"u8.ToArray(), "a write is in the folder at once");
            }

            drive.Request(0x02, []).Should().Equal(Normal(0));

            drive.Request(0x00, Reference(TpddNames.FromText("BAD:NAME"), 0));
            drive.Request(0x01, [1]).Should().Equal(Normal(TpddError.Parameter));
            drive.Request(0x00, Reference(TpddNames.FromText("A.BA"), 0));
            drive.Request(0x05, []).Should().Equal(Normal(0));
            File.Exists(Path.Join(folder, "A.BA")).Should().BeFalse();
            drive.Request(0x06, []).Should().Equal(Normal(TpddError.WriteProtected));
            File.Exists(Path.Join(folder, "B.DO")).Should().BeTrue();

            // Renaming onto a name a file the folder does not serve already has (one too long for a disk) is refused.
            drive.Request(0x00, Reference(TpddNames.FromText("B.DO"), 0));
            volume.Rename(0, TpddNames.FromText("B.DO"), TpddNames.FromText("HUGE.DO"), (byte)'F').Should().Be(TpddError.FileExists);
            File.Exists(Path.Join(folder, "B.DO")).Should().BeTrue();

            // Names the host cannot take, or would take as something else, are refused.
            foreach (string bad in new[] { "..", "NAME.", "CON", "nul.do", "LPT1.TXT", "A/B", "A\\B" })
            {
                drive.Request(0x00, Reference(TpddNames.FromText(bad), 0));
                drive.Request(0x01, [1]).Should().Equal(Normal(TpddError.Parameter), bad);
            }

            drive.Request(0x08, []);
            drive.Line("R1").Should().Be("A0000000", "a folder has no sectors");

            // A folder is a TPDD's disk, so a TPDD-2 given one answers as a TPDD.
            TpddHarness tpdd2 = new(new TpddDirectory(TpddDisk.Create(TpddModel.Tpdd2)));
            tpdd2.Drive.Insert(volume);
            tpdd2.Drive.Model.Should().Be(TpddModel.Tpdd1);
            tpdd2.Request(0x30, [0, 0, 0, 0, 0]).Should().BeEmpty();

            TpddHarness locked = new(new TpddFolder(folder, writeProtected: true));
            locked.Request(0x00, Reference(TpddNames.FromText("X.DO"), 0));
            locked.Request(0x01, [1]).Should().Equal(Normal(TpddError.WriteProtected));
            File.Exists(Path.Join(folder, "X.DO")).Should().BeFalse();

            // Its tab can be moved while it is in the drive, as a disk's can.
            locked.Drive.Volume.Should().NotBeNull();
            locked.Drive.Volume?.IsWriteProtected = false;
            locked.Request(0x01, [1]).Should().Equal(Normal(TpddError.None));
            locked.Request(0x02, []).Should().Equal(Normal(TpddError.None));
            File.Exists(Path.Join(folder, "X.DO")).Should().BeTrue();

            // Protected mid-write, it refuses the next write.
            locked.Request(0x00, Reference(TpddNames.FromText("X.DO"), 0));
            locked.Request(0x01, [2]).Should().Equal(Normal(TpddError.None));
            locked.Request(0x04, [1, 2]).Should().Equal(Normal(TpddError.None));
            locked.Drive.Volume?.IsWriteProtected = true;
            locked.Request(0x04, [3]).Should().Equal(Normal(TpddError.WriteProtected));
            locked.Request(0x02, []).Should().Equal(Normal(TpddError.None));
            File.ReadAllBytes(Path.Join(folder, "X.DO")).Should().Equal(1, 2);
            File.Delete(Path.Join(folder, "X.DO"));

            // A file the drive cannot carry is not served, and one past the first 40 cannot be opened. Where the host
            // tells case apart, an exact name wins over one that differs only in case.
            File.WriteAllBytes(Path.Join(folder, "\u00C4.DO"), [1]);
            volume.List(0).Select(e => e.Text).Should().NotContain("\u00C4.DO");
            if (OperatingSystem.IsLinux())
            {
                File.WriteAllBytes(Path.Join(folder, "b.do"), [9]);
                volume.Read(0, TpddNames.FromText("b.do"), out byte[] lower);
                lower.Should().Equal([9]);
                volume.Read(0, TpddNames.FromText("B.DO"), out byte[] upper);
                upper.Should().Equal(Pattern(1300, 1));
            }

            for (int i = 0; i < 40; i++) { File.WriteAllBytes(Path.Join(folder, $"F{i:D2}"), [1]); }
            volume.List(0).Count.Should().Be(TpddVolume.DirectorySize);
            volume.Read(0, TpddNames.FromText("NEW.DO"), out _).Should().Be(TpddError.FileNotFound, "it is the 41st");

            // A link is not served, so a write cannot follow it out of the folder.
            if (OperatingSystem.IsLinux())
            {
                string outside = Directory.CreateTempSubdirectory("retrocore-tpdd-outside").FullName;
                try
                {
                    File.WriteAllBytes(Path.Join(outside, "T.DO"), [5]);
                    File.CreateSymbolicLink(Path.Join(folder, "LINK.DO"), Path.Join(outside, "T.DO"));
                    new TpddFolder(folder).Find(0, TpddNames.FromText("LINK.DO")).Should().BeNull();
                }
                finally
                {
                    Directory.Delete(outside, recursive: true);
                }
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static string Fixture(string image)
    {
        string path = Path.Join(ExternalTestData.Root, "trs80m100-tpdd", "disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"The TPDD disk image ({path}) is missing."); }
        return path;
    }

    private static TpddDiskCodec Codec(string extension) =>
        TpddDiskCodec.For(extension) ?? throw new InvalidOperationException(extension);

    private static TpddDisk Load(string image) => TpddDisk.Load(File.ReadAllBytes(Fixture(image)));

    private static void Write(TpddVolume volume, int bank, string name, byte[] data)
    {
        volume.Create(bank, TpddNames.FromText(name), (byte)'F').Should().Be(TpddError.None);
        foreach (byte[] block in data.Chunk(128)) { volume.Append(block).Should().Be(TpddError.None); }
        volume.EndWrite();
    }

    private static byte[] Pattern(int length, int seed)
    {
        byte[] data = new byte[length];
        for (int i = 0; i < length; i++) { data[i] = (byte)((i * 7) + seed); }
        return data;
    }

    // Counts a tokenized BASIC program's lines, checking each line's link (the address of the next line) is this line's
    // own address plus its length, and that the lines end exactly at the file's end.
    private static int BasicLines(byte[] data)
    {
        int position = 0;
        int lines = 0;
        int previousLink = -1;
        while (position + 4 <= data.Length)
        {
            int link = data[position] | (data[position + 1] << 8);
            int end = Array.IndexOf(data, (byte)0, position + 4);
            end.Should().BeGreaterThan(0, "line {0} ends", lines);
            int length = end + 1 - position;
            if (previousLink >= 0)
            {
                (link - previousLink).Should().Be(length, "line {0} follows line {1}", lines, lines - 1);
            }

            previousLink = link;
            position = end + 1;
            lines++;
        }

        position.Should().Be(data.Length);
        return lines;
    }

    private static byte[] Reference(byte[] name, byte form) => [.. name, (byte)'F', form];

    private static byte[] Normal(byte error) => Return(0x12, [error]);

    private static byte[] Return(byte format, byte[] data)
    {
        byte sum = (byte)(format + data.Length);
        foreach (byte b in data) { sum += b; }
        return [format, (byte)data.Length, .. data, (byte)~sum];
    }
}
