// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on the Atari ST's disks list, read and change: on floppy disks in each format that holds them, and in
///  the partitions of a hard disk.
/// </summary>
[TestClass]
public class FatVolumeTests
{
    private const int SectorSize = 512;
    private const int ClusterSize = 1024;
    private const int Clusters = 711;
    private const int Table = 512;
    private const int SecondTable = 6 * 512;
    private const int Root = 11 * 512;
    private const int Data = 18 * 512;

    private static readonly byte[] s_long =
        [.. Enumerable.Range(0, (3 * ClusterSize) + 100).Select(index => (byte)(index * 7))];

    /// <summary>
    ///  A floppy disk lists its files, and reads them through the table.
    /// </summary>
    [TestMethod]
    public void FloppyReads()
    {
        IMediaVolume volume = Single(Disk(), "st", "ST");
        volume.FileSystem.Should().Be("FAT12");
        volume.Name.Should().BeEmpty();
        volume.Space.Should().Be(new VolumeSpace(Clusters - 5, Clusters, ClusterSize, "clusters"));
        volume.Problems.Should().BeEmpty();
        volume.List().Should().Equal(
            new MediaFile("LONG.PRG", "LONG.PRG", "", s_long.Length, Sectors: 4),
            new MediaFile("README", "README", "", 2, Sectors: 1),
            new MediaFile("EMPTY.TXT", "EMPTY.TXT", "", 0, Sectors: 0));

        volume.Read("long.prg").Should().Equal(s_long);
        volume.Read("EMPTY.TXT").Should().BeEmpty();
        volume.Export("README").Contents.Should().Equal("Hi"u8.ToArray());
        Throws<FileNotFoundException>(() => volume.Read("NONE"));
        Throws<FileNotFoundException>(() => volume.List("README"));
    }

    /// <summary>
    ///  Files and directories are made, replaced, renamed, locked and deleted, in each format, whose other sectors
    ///  stay as they were.
    /// </summary>
    /// <param name="format">The format.</param>
    /// <param name="extension">Its extension.</param>
    [TestMethod]
    [DataRow("ST", "st")]
    [DataRow("MSA", "msa")]
    [DataRow("DMK", "dmk")]
    [DataRow("IMD", "imd")]
    public void FilesChange(string format, string extension)
    {
        FloppyDisk disk = StDiskFormat.Read(Disk());
        byte[] image = format switch
        {
            "MSA" => MsaFormat.Encode(disk).Bytes,
            "DMK" => DmkFormat.Write(disk),
            "IMD" => ImdFormat.Encode(disk).Bytes,
            _ => StDiskFormat.Encode(disk).Bytes
        };

        Change(volume => volume.MakeDirectory("AUTO"));
        Change(volume => volume.Write(@"auto\clock.prg", s_long));
        Change(volume => volume.Write("AUTO/CLOCK.PRG", "New"u8, overwrite: true));
        Change(volume => volume.MakeDirectory("AUTO/SUB"));
        Change(volume => volume.Write("AUTO/SUB/DEEP", s_long, new(Locked: true)));
        Change(volume => volume.Rename("AUTO/SUB", "INNER"));
        Change(volume => volume.Delete("LONG.PRG"));

        IDirectoryVolume last = Open();
        last.List().Select(file => file.Path).Should().Equal("README", "EMPTY.TXT", "AUTO");
        last.List("AUTO").Select(file => file.Path).Should().Equal("AUTO/CLOCK.PRG", "AUTO/INNER");
        last.Read("AUTO/CLOCK.PRG").Should().Equal("New"u8.ToArray());
        MediaFile deep = last.List("AUTO/INNER").Single();
        deep.Locked.Should().BeTrue();
        deep.Modified.Should().BeCloseTo(DateTime.Now, TimeSpan.FromMinutes(5));
        last.Read(deep.Path).Should().Equal(s_long);
        last.Space?.Free.Should().Be(Clusters - 8);

        Throws<IOException>(() => last.Delete(deep.Path));
        Throws<IOException>(() => last.Write(deep.Path, "x"u8, overwrite: true));
        Throws<IOException>(() => last.Delete("AUTO"));
        Throws<IOException>(() => last.Write("README", "x"u8));
        Throws<IOException>(() => last.MakeDirectory("readme"));
        Throws<IOException>(() => last.Rename("README", "Empty.txt"));
        Throws<ArgumentException>(() => last.Write("A long name", "x"u8));
        Throws<ArgumentException>(() => last.Rename("README", "A.B.C"));
        Throws<IOException>(() => last.Write("BIG", new byte[(Clusters - 7) * ClusterSize]));

        Change(volume => volume.SetLocked("AUTO/INNER/DEEP", locked: false));
        Change(volume => volume.Delete("AUTO/INNER/DEEP"));
        Change(volume => volume.Delete("AUTO/INNER"));
        Change(volume => volume.Delete("AUTO/CLOCK.PRG"));
        Change(volume => volume.Delete("AUTO"));
        Open().Space?.Free.Should().Be(Clusters - 1);

        IDirectoryVolume Open() => (IDirectoryVolume)Single(image, extension, format);

        void Change(Func<IDirectoryVolume, byte[]> change) => image = change(Open());
    }

    /// <summary>
    ///  A deleted entry is taken again, a directory grows by a cluster when it is full, and the root doesn't.
    /// </summary>
    [TestMethod]
    public void DirectoriesFill()
    {
        byte[] image = Open(Disk()).MakeDirectory("D");
        const int Room = (ClusterSize / 32) - 2;
        for (int i = 0; i <= Room; i++) { image = Open(image).Write($"D/{i}", ""u8); }
        IDirectoryVolume volume = Open(image);
        volume.List("D").Should().HaveCount(Room + 1);
        volume.List().Single(file => file.Name == "D").Sectors.Should().Be(2);
        volume.Read($"D/{Room}").Should().BeEmpty();
        image = volume.Delete("D/3");
        Open(Open(image).Write("D/NEW", ""u8)).List("D")[3].Name.Should().Be("NEW");

        image = Disk();
        for (int i = 3; i < 112; i++) { image = Open(image).Write($"F{i}", ""u8); }
        Throws<IOException>(() => Open(image).Write("LAST", ""u8));
        Open(image).List().Should().HaveCount(112);
    }

    /// <summary>
    ///  The volume's label, a long name's parts and a deleted file are not files, a hidden one is marked, and what an
    ///  entry never used is followed by is not read.
    /// </summary>
    [TestMethod]
    public void OtherEntries()
    {
        byte[] image = Disk();
        Entry(image, 1)[11] = 0x06;
        Put(3, "MY FLOPPY  ", 0x08);
        Put(4, "Al.o.n.g.  ", 0x0F);
        Put(5, "\u00E5ONE     ", 0);
        Put(6, "\u009Aber    TXT", 0x21);
        Put(8, "NEVER      ", 0);
        IMediaVolume volume = Open(image);
        volume.Name.Should().Be("MY FLOPPY");
        volume.List().Select(file => (file.Name, file.Hidden, file.Locked)).Should().Equal(
            ("LONG.PRG", false, false), ("README", true, false), ("EMPTY.TXT", false, false), ("Über.TXT", false, true));

        // The first unused one is taken, and what follows it stays unread.
        image = Open(Open(image).Write("A", ""u8)).Write("B", ""u8);
        Open(image).List().Select(file => file.Name).Should().Equal("LONG.PRG", "README", "EMPTY.TXT", "A", "Über.TXT", "B");

        void Put(int index, string name, byte attributes)
        {
            Span<byte> entry = Entry(image, index);
            entry.Clear();
            for (int i = 0; i < name.Length; i++) { entry[i] = (byte)name[i]; }
            entry[11] = attributes;
        }
    }

    /// <summary>
    ///  A damaged file lists with its problem, and one that shares a cluster isn't deleted. A directory that leads to
    ///  its own is not followed, and a volume whose tables differ isn't changed.
    /// </summary>
    [TestMethod]
    public void DamageIsFound()
    {
        // LONG.PRG's second cluster leads to its first.
        byte[] image = Disk();
        SetEntry(image, 3, 2);
        Problem(image, "LONG.PRG").Should().Be("Its clusters lead back to cluster 2.");
        SetEntry(image, 3, 0xFFF);
        Problem(image, "LONG.PRG").Should().Be("Its length needs 4 clusters, and it has 2.");
        SetEntry(image, 3, 0);
        Problem(image, "LONG.PRG").Should().Be("Its cluster 3 is marked free.");
        SetEntry(image, 3, 0xFF7);
        Problem(image, "LONG.PRG").Should().Be("Its cluster 3 is marked bad.");
        SetEntry(image, 3, 1000);
        Problem(image, "LONG.PRG").Should().Be("Its clusters lead to 1000, which the volume doesn't have.");
        Throws<InvalidDataException>(() => Open(image).Read("LONG.PRG"));

        // A new file isn't given the cluster that the damaged one leads to, though it is marked free.
        SetEntry(image, 3, 0);
        byte[] added = Open(image).Write("NEW", s_long);
        added.AsSpan(Data + ClusterSize, ClusterSize).SequenceEqual(s_long.AsSpan(ClusterSize, ClusterSize)).Should().BeTrue();
        Problem(added, "LONG.PRG").Should().Be("Its cluster 3 is marked free.");
        Open(added).Read("NEW").Should().Equal(s_long);

        image = Disk();
        BinaryPrimitives.WriteUInt16LittleEndian(Entry(image, 1)[26..], 3);
        Throws<InvalidDataException>(() => Open(image).Delete("LONG.PRG"));
        ((ISectorVolume)Open(image)).Map().Sectors.Count(sector => sector.Problem is not null).Should().Be(6);

        image = Open(Open(Disk()).MakeDirectory("A")).MakeDirectory("A/B");
        int first = BinaryPrimitives.ReadUInt16LittleEndian(Entry(image, 3)[26..]);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(Data + ((first - 2) * ClusterSize) + 64 + 26), (ushort)first);
        Open(image).List("A").Single().Problem.Should().Be("It leads to a directory that is already another's.");
        Throws<InvalidDataException>(() => Open(image).List("A/B"));
        ((ISectorVolume)Open(image)).Map().Sectors.Should().HaveCount(1440);

        // The second table is the one read, as TOS does.
        image = Disk();
        image[Table + 3] ^= 1;
        Open(image).Problems.Should().ContainSingle();
        Open(image).Read("LONG.PRG").Should().Equal(s_long);
        Throws<InvalidDataException>(() => Open(image).Delete("LONG.PRG"));

        static string? Problem(byte[] image, string path) => Open(image).List().Single(file => file.Path == path).Problem;
    }

    /// <summary>
    ///  A directory with no cluster, or with one that is a file's too, isn't changed, nor what is in it.
    /// </summary>
    [TestMethod]
    public void DamagedDirectoriesStay()
    {
        byte[] image = Open(Open(Disk()).MakeDirectory("D")).Write("D/X", "x"u8);
        BinaryPrimitives.WriteUInt16LittleEndian(Entry(image, 1)[26..], (ushort)Cluster(3));
        IDirectoryVolume shared = Open(image);
        shared.List("D").Should().ContainSingle();
        Throws<InvalidDataException>(() => shared.Write("D/Y", ""u8));
        Throws<InvalidDataException>(() => shared.MakeDirectory("D/Y"));
        Throws<InvalidDataException>(() => shared.Rename("D/X", "Y"));
        Throws<InvalidDataException>(() => shared.SetLocked("D/X", locked: true));
        Throws<InvalidDataException>(() => shared.Delete("D/X"));

        BinaryPrimitives.WriteUInt16LittleEndian(Entry(image, 3)[26..], 0);
        IDirectoryVolume none = Open(image);
        none.List().Single(file => file.IsDirectory).Problem.Should().Be("It has no cluster for its entries.");
        Throws<InvalidDataException>(() => none.Write("D/Y", ""u8));

        int Cluster(int index) => BinaryPrimitives.ReadUInt16LittleEndian(Entry(image, index)[26..]);
    }

    /// <summary>
    ///  The boot sector says how a volume's sectors are laid out, where the disk has a longer track or another side, and
    ///  a change leaves those as they are.
    /// </summary>
    [TestMethod]
    public void BootSectorLaysOutTheVolume()
    {
        // Side 0 alone has the volume, of 80 tracks of 9 sectors.
        StGeometry single = new(80, Sides: 1, SectorsPerTrack: 9);
        byte[] half = Disk()[..single.Length];
        BinaryPrimitives.WriteUInt16LittleEndian(half.AsSpan(0x13), 720);
        half[0x1A] = 1;
        FloppyDisk disk = single.Read(half);
        byte[] other = new byte[9 * SectorSize];
        other.AsSpan().Fill(0xAA);
        for (int cylinder = 0; cylinder < 80; cylinder++) { single.AddTrack(disk, cylinder, side: 1, other); }

        // One track has a tenth sector.
        FloppyDisk longer = StDiskFormat.Read(Disk());
        longer.Add(40, 0, new(40, 0, 10, other.AsSpan(0, SectorSize), doubleDensity: true));

        Check(StDiskFormat.Encode(disk).Bytes, "st", image => image.AsSpan(9 * SectorSize, other.Length).SequenceEqual(other));
        Check(DmkFormat.Write(disk), "dmk", image => DmkFormat.Read(image).Track(79, 1).All(sector => sector.Data[0] == 0xAA));
        Check(DmkFormat.Write(longer), "dmk", image => DmkFormat.Read(image).Track(40, 0).Any(sector => sector.Sector == 10));

        static void Check(byte[] image, string extension, Func<byte[], bool> isKept)
        {
            IDirectoryVolume volume = (IDirectoryVolume)MediaRecognizer.Read(image, extension).Single().Volumes.Single();
            volume.Read("LONG.PRG").Should().Equal(s_long);
            image = volume.Write("NEW", s_long);
            isKept(image).Should().BeTrue();
            volume = (IDirectoryVolume)MediaRecognizer.Read(image, extension).Single().Volumes.Single();
            volume.Read("NEW").Should().Equal(s_long);
            volume.Read("README").Should().Equal("Hi"u8.ToArray());
        }
    }

    /// <summary>
    ///  A file or directory with a sector that the disk doesn't have doesn't read, the others do, and nothing changes.
    /// </summary>
    [TestMethod]
    public void MissingSectorsAreReported()
    {
        // LONG.PRG's third cluster is the volume's sectors 22 and 23, and D's starts at 28.
        byte[] image = Open(Open(Disk()).MakeDirectory("D")).Write("D/X", "x"u8);
        FloppyDisk whole = StDiskFormat.Read(image);
        FloppyDisk disk = new();
        int[] missing = [22, 28];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> track) in whole.Tracks())
        {
            foreach (FloppySector sector in track)
            {
                int place = (((cylinder * 2) + side) * 9) + sector.Sector - 1;
                if (!missing.Contains(place)) { disk.Add(cylinder, side, sector); }
            }
        }

        IDirectoryVolume volume = (IDirectoryVolume)Single(DmkFormat.Write(disk), "dmk", "DMK");
        volume.Problems.Should().Equal("The disk lacks sectors of the volume, which read as zeros: 2.");
        MediaFile[] files = [.. volume.List()];
        files.Select(file => file.Problem).Should().Equal(
            "Its cluster 4 has a sector that is not on the disk.",
            null,
            null,
            "Its cluster 7 has a sector that is not on the disk.");

        volume.Read("README").Should().Equal("Hi"u8.ToArray());
        Throws<InvalidDataException>(() => volume.Read("LONG.PRG"));
        Throws<InvalidDataException>(() => volume.List("D"));
        Throws<InvalidDataException>(() => volume.Delete("D"));
        Throws<InvalidDataException>(() => volume.Write("NEW", ""u8));
    }

    /// <summary>
    ///  A floppy whose tables don't start with the kind of disk reads, as the one of Atari's AHDI 2.0 does.
    /// </summary>
    [TestMethod]
    public void TablesNeedNoKind()
    {
        byte[] image = Disk();
        foreach (int table in (int[])[Table, SecondTable]) { image.AsSpan(table, 3).Clear(); }
        Open(image).Read("LONG.PRG").Should().Equal(s_long);
        image[Table + 3] ^= 1;
        MediaRecognizer.Read(image, "st").SelectMany(reading => reading.Volumes).Should().BeEmpty();
    }

    /// <summary>
    ///  The map gives each sector to the boot sector, the tables and root directory, or its file.
    /// </summary>
    [TestMethod]
    public void SectorsMap()
    {
        ISectorVolume volume = (ISectorVolume)Open(Disk());
        SectorMap map = volume.Map();
        map.Sectors.Should().HaveCount(1440);
        map.Sectors[0].Kind.Should().Be(SectorKind.System);
        map.Sectors.Take(18).Skip(1).Should().OnlyContain(sector => sector.Kind == SectorKind.Directory);
        map.Sectors[18].Files.Should().Equal("LONG.PRG");
        map.Sectors[27].Files.Should().Equal("README");
        map.Sectors[28].Kind.Should().Be(SectorKind.Free);
        byte[] sector = volume.ReadSector(26);
        sector[..2].Should().Equal("Hi"u8.ToArray());
        "Ho"u8.CopyTo(sector);
        Open(volume.WriteSector(26, sector)).Read("README").Should().Equal("Ho"u8.ToArray());
    }

    /// <summary>
    ///  A hard disk's partitions are volumes with tables of 16-bit entries, those in an extended partition among them,
    ///  and a change to one leaves the others.
    /// </summary>
    [TestMethod]
    public void HardDiskPartitions()
    {
        // Two partitions, of which the second is extended and has two volumes, each behind a root sector of its own.
        const int Length = 600;
        byte[] disk = new byte[2000 * SectorSize];
        Describe(disk, 0, 0, "GEM", 2, Length);
        Describe(disk, 0, 1, "XGM", 602, 1398);
        Describe(disk, 602, 0, "GEM", 1, Length);
        Describe(disk, 602, 1, "XGM", 601, 601);
        Describe(disk, 1203, 0, "GEM", 1, Length);
        foreach (int start in (int[])[2, 603, 1204]) { Format(disk.AsSpan(start * SectorSize)); }

        MediaReading reading = MediaRecognizer.Read(disk, "img").Single();
        reading.Format.Should().Be("Atari hard disk");
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().HaveCount(3).And.OnlyContain(volume => volume.FileSystem == "FAT16");
        byte[] changed = ((IEditableVolume)reading.Volumes[2]).Write("LAST.TXT", s_long);
        changed.AsSpan(0, 1204 * SectorSize).SequenceEqual(disk.AsSpan(0, 1204 * SectorSize)).Should().BeTrue();
        reading = MediaRecognizer.Read(changed, "img").Single();
        reading.Volumes[0].List().Should().BeEmpty();
        reading.Volumes[2].Read("LAST.TXT").Should().Equal(s_long);

        Describe(disk, 1203, 1, "XGM", 0, 601);
        MediaRecognizer.Read(disk, "img").Single().Notes.Should().ContainSingle();

        static void Describe(byte[] disk, int root, int index, string id, uint start, uint length)
        {
            Span<byte> part = disk.AsSpan((root * SectorSize) + 0x1C6 + (index * 12), 12);
            part[0] = 1;
            for (int i = 0; i < 3; i++) { part[i + 1] = (byte)id[i]; }
            BinaryPrimitives.WriteUInt32BigEndian(part[4..], start);
            BinaryPrimitives.WriteUInt32BigEndian(part[8..], length);
        }

        static void Format(Span<byte> volume)
        {
            ReadOnlySpan<byte> boot = [0, 2, 2, 1, 0, 2, 64, 0, Length & 0xFF, Length >> 8, 0xF8, 2, 0];
            boot.CopyTo(volume[0x0B..]);
            foreach (int table in (int[])[1, 3])
            {
                BinaryPrimitives.WriteUInt32BigEndian(volume[(table * SectorSize)..], 0xF8FF_FFFF);
            }
        }
    }

    /// <summary>
    ///  A hard disk that Atari's own utilities partitioned and made to start reads whole.
    /// </summary>
    [TestMethod]
    public void AtarisDisksRead()
    {
        MediaReading reading = MediaRecognizer.Read(StRoms.LoadHardDiskOrSkip(), "img").Single();
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().HaveCount(4).And.OnlyContain(volume => volume.FileSystem == "FAT16" && volume.Problems.Count == 0);
        reading.Volumes[0].List().Select(file => file.Name).Should().Equal("SHDRIVER.SYS");
        reading.Volumes[0].Read("SHDRIVER.SYS").Should().NotBeEmpty();
    }

    // A disk of three files: one of four clusters from the first, one of one, and an empty one.
    private static byte[] Disk() =>
        StFileDisk.Build([("LONG.PRG", s_long), ("README", "Hi"u8.ToArray()), ("EMPTY.TXT", [])]);

    private static IDirectoryVolume Open(byte[] image) => (IDirectoryVolume)Single(image, "st", "ST");

    private static IMediaVolume Single(byte[] image, string extension, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension).Single();
        reading.Format.Should().Be(format);
        return reading.Volumes.Single();
    }

    private static Span<byte> Entry(byte[] image, int index) => image.AsSpan(Root + (index * 32), 32);

    private static void SetEntry(byte[] image, int cluster, int value)
    {
        foreach (int table in (int[])[Table, SecondTable])
        {
            Span<byte> pair = image.AsSpan(table + (cluster * 3 / 2), 2);
            int word = BinaryPrimitives.ReadUInt16LittleEndian(pair);
            word = (cluster & 1) != 0 ? (word & 0x000F) | (value << 4) : (word & 0xF000) | value;
            BinaryPrimitives.WriteUInt16LittleEndian(pair, (ushort)word);
        }
    }

    private static void Throws<T>(Action action) where T : Exception => action.Should().Throw<T>();
}
