// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Damage planted on a volume is found, and its repair leaves the volume whole.
/// </summary>
[TestClass]
public sealed class VolumeCheckTests
{
    /// <summary>
    ///  Nothing is wrong with a disk of any kind that Retrocore made and put files on, or took them from.
    /// </summary>
    [TestMethod]
    public void AWholeVolumeHasNoFaults()
    {
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            IEditableVolume volume = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
            VolumeCheck.Check(volume).Should().BeEmpty(kind.Id);
            VolumeCheck.Check(WithFiles(kind, extension)).Should().BeEmpty(kind.Id);
        }
    }

    /// <summary>
    ///  Sectors said to be in use that no file has are found, and marking them free gives the disk back as it was.
    /// </summary>
    [TestMethod]
    public void LostSectorsAreFreed()
    {
        int kinds = 0;
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            if (WithFiles(kind, extension) is not IRepairableVolume volume || !volume.CanMark(free: false))
            {
                continue;
            }

            kinds++;
            SectorMap map = volume.Map();
            int[] unit = [Enumerable.Range(0, map.Sectors.Count).Last(index => map.Sectors[index].Kind == SectorKind.Free)];
            IEditableVolume damaged = Open(volume.Mark(unit, free: false), extension);
            VolumeFault fault = VolumeCheck.Check(damaged).Should().ContainSingle(kind.Id).Subject;
            fault.Text.Should().Contain("no file has");
            VolumeRepair repair = fault.Repair.Should().BeOfType<VolumeRepair>().Subject;
            repair.Kind.Should().Be(VolumeRepairKind.MarkFree);
            IEditableVolume mended = Open(repair.Apply(damaged), extension);
            VolumeCheck.Check(mended).Should().BeEmpty(kind.Id);
            SameSectors(mended, volume);
            mended.Invoking(whole => repair.Apply(whole)).Should().Throw<IOException>("it is mended already");
        }

        kinds.Should().BeGreaterThanOrEqualTo(4);
    }

    /// <summary>
    ///  A file's sectors that the disk says are free are found, and marking them in use gives the disk back as it was.
    /// </summary>
    [TestMethod]
    public void FilesSectorsAreMarkedInUse()
    {
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            // MFS has where a file goes on in the same table, so only its last block can be marked, which its own test does.
            if (kind.Id == "mac400" || WithFiles(kind, extension) is not IRepairableVolume volume || !volume.CanMark(free: false))
            {
                continue;
            }

            SectorMap map = volume.Map();
            string file = volume.List().First(file => !file.Locked).Path;
            int[] own = [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains(file))];
            IEditableVolume damaged = Open(volume.Mark(own, free: true), extension);
            VolumeFault fault = VolumeCheck.Check(damaged).Should().ContainSingle(kind.Id).Subject;
            fault.Text.Should().StartWith(file).And.Contain("free");
            VolumeRepair repair = fault.Repair.Should().BeOfType<VolumeRepair>().Subject;
            repair.Kind.Should().Be(VolumeRepairKind.MarkUsed);
            SameSectors(Open(repair.Apply(damaged), extension), volume);
        }
    }

    /// <summary>
    ///  Two files that have the same sectors are told apart: the second gets its own copy, each reads as it did, and then
    ///  only the sectors that the second had before are left. They are offered as free unless the second now has more than
    ///  the directory counts for it.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="pattern">How the second file names the place of its data, before it names the first file's.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk", "list")]
    [DataRow("dos33", ".dsk", "entry")]
    [DataRow("prodos", ".po", "list")]
    [DataRow("prodos", ".po", "entry")]
    [DataRow("ldos", ".dmk", "entry")]
    [DataRow("trsdos6", ".dmk", "entry")]
    [DataRow("rsdos", ".dsk", "entry")]
    [DataRow("cpm-softcard", ".dsk", "entry")]
    public void SharedSectorsAreCopied(string id, string extension, string pattern)
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == id);
        IRepairableVolume volume = (IRepairableVolume)WithFiles(kind, extension);
        string one = volume.FitName("ONE");
        string two = volume.FitName("TWO");
        IRepairableVolume damaged = (IRepairableVolume)Open(Share(volume, pattern), extension);
        byte[] first = damaged.Read(one);
        byte[] second = damaged.Read(two);
        IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(damaged);
        faults.Skip(1).All(fault => fault.Repair is null).Should().BeTrue("nothing is freed while files share");
        VolumeRepair repair = faults[0].Repair.Should().BeOfType<VolumeRepair>().Subject;
        repair.Should().Be(new VolumeRepair($"Give {two} Its Own Copy", VolumeRepairKind.Separate, two));
        faults[0].Text.Should().StartWith($"{one} and {two} both have ");

        IRepairableVolume mended = (IRepairableVolume)Open(repair.Apply(damaged), extension);
        mended.Read(one).Should().Equal(first);
        mended.Read(two).Should().Equal(second);
        mended.Map().Sectors.Count(use => use.Problem is not null).Should().Be(0);
        foreach (VolumeFault fault in VolumeCheck.Check(mended))
        {
            fault.Text.Should().Contain("no file has");
            if (pattern == "entry" && id == "dos33")
            {
                fault.Repair.Should().BeNull();
                return;
            }

            VolumeRepair free = fault.Repair.Should().BeOfType<VolumeRepair>().Subject;
            free.Kind.Should().Be(VolumeRepairKind.MarkFree);
            mended = (IRepairableVolume)Open(free.Apply(mended), extension);
        }

        VolumeCheck.Check(mended).Should().BeEmpty();
        mended.Read(one).Should().Equal(first);
        mended.Read(two).Should().Equal(second);
    }

    /// <summary>
    ///  A ProDOS file whose index names another's block past its own end, as on Apple's own Business BASIC disk, loses
    ///  that and takes no block for it.
    /// </summary>
    [TestMethod]
    public void ASharedBlockPastTheEndGoes()
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "prodos");
        IRepairableVolume volume = (IRepairableVolume)WithFiles(kind, ".po");
        SectorMap map = volume.Map();
        int[] ones = [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains("ONE"))];
        int index = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("TWO") && IsIndex(volume.ReadSector(index)));
        byte[] bytes = volume.ReadSector(index);
        bytes[177] = (byte)ones[^1];
        IEditableVolume damaged = Open(volume.WriteSector(index, bytes), ".po");
        VolumeRepair repair = VolumeCheck.Check(damaged).Should().ContainSingle().Which.Repair.Should().BeOfType<VolumeRepair>().Subject;
        repair.Path.Should().Be("TWO");
        SameSectors(Open(repair.Apply(damaged), ".po"), volume);
    }

    /// <summary>
    ///  While a file is damaged, sectors that no file has are not offered as free, since they may be the file's.
    /// </summary>
    [TestMethod]
    public void ADamagedFileKeepsLostSectors()
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "dos33");
        IRepairableVolume volume = (IRepairableVolume)WithFiles(kind, ".dsk");
        SectorMap map = volume.Map();

        // The file's list leads off the disk, so its data's sectors are no file's.
        int list = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("TWO") && IsList(volume.ReadSector(index)));
        byte[] bytes = volume.ReadSector(list);
        bytes.AsSpan(12).Clear();
        bytes[12] = 0x7F;
        IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(Open(volume.WriteSector(list, bytes), ".dsk"));
        faults.Should().Contain(fault => fault.Text.StartsWith("TWO: ", StringComparison.Ordinal));
        faults.Should().ContainSingle(fault => fault.Text.Contains("no file has", StringComparison.Ordinal)).Which.Repair.Should().BeNull();
    }

    /// <summary>
    ///  A text file whose list of sectors was cleared reads as an empty one, but the catalog counts what it had, so that
    ///  is not offered as free.
    /// </summary>
    [TestMethod]
    public void AClearedListKeepsLostSectors()
    {
        IEditableVolume disk = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk"), ".dsk");
        IRepairableVolume volume = (IRepairableVolume)Open(disk.Write("TEXT", [.. Enumerable.Repeat((byte)0xC1, 1000)], new("TXT")), ".dsk");
        int list = Enumerable.Range(0, 560).First(index => volume.Map().Sectors[index].Files.Contains("TEXT") && IsList(volume.ReadSector(index)));
        IEditableVolume damaged = Open(volume.WriteSector(list, new byte[256]), ".dsk");
        damaged.List()[0].Problem.Should().BeNull();
        VolumeFault fault = VolumeCheck.Check(damaged).Should().ContainSingle().Subject;
        fault.Text.Should().Contain("3 more").And.Contain("damaged file");
        fault.Repair.Should().BeNull();
    }

    /// <summary>
    ///  An LDOS file whose place in the hash table was cleared is not listed, but its granules are not offered as free;
    ///  nor is the boot sector's when no file has it.
    /// </summary>
    /// <param name="file">The file whose place is cleared.</param>
    [TestMethod]
    [DataRow("ONE     TXT")]
    [DataRow("BOOT    SYS")]
    public void AnUnlistedLdosFileKeepsItsGranules(string file)
    {
        IEditableVolume disk = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "ldos"), ".dmk", "WORK"), ".dmk");
        IRepairableVolume volume = (IRepairableVolume)Open(disk.Write("ONE/TXT", new byte[3000]), ".dmk");
        SectorMap map = volume.Map();
        int table = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("DIR/SYS"));
        (int entries, int at) = Enumerable.Range(table + 2, 16)
            .Select(index => (index, volume.ReadSector(index).AsSpan().IndexOf(System.Text.Encoding.ASCII.GetBytes(file))))
            .First(found => found.Item2 >= 0);

        // The hash table is the directory's second sector: entry N of its sector S is at N * 32 + S.
        byte[] hashes = volume.ReadSector(table + 1);
        hashes[(at / 32 * 32) + entries - table - 2] = 0;
        IRepairableVolume damaged = (IRepairableVolume)Open(volume.WriteSector(table + 1, hashes), ".dmk");
        damaged.KnowsEveryFile(exactly: false).Should().BeFalse();
        VolumeCheck.Check(damaged).All(fault => fault.Repair is null).Should().BeTrue();
        bool isBoot = file.StartsWith("BOOT", StringComparison.Ordinal);
        damaged.Map().Sectors.Take(map.PerTrack / 3).All(use => use.Kind == SectorKind.System).Should().Be(isBoot);
    }

    /// <summary>
    ///  An LS-DOS file's date stays when it gets its own copy.
    /// </summary>
    [TestMethod]
    public void ACopyKeepsItsDate()
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "lsdos");
        IRepairableVolume volume = (IRepairableVolume)WithFiles(kind, ".dmk");
        volume = (IRepairableVolume)Open(Share(volume, "entry"), ".dmk");
        (int sector, int at) = Entry(volume, "TWO");
        byte[] entry = volume.ReadSector(sector);
        entry[at - 5 + 1] = 0x05;
        entry[at - 5 + 2] = 0x4B;
        entry[at - 5 + 18] = 0x12;
        entry[at - 5 + 19] = 0x34;
        IEditableVolume dated = Open(volume.WriteSector(sector, entry), ".dmk");
        VolumeFault shared = VolumeCheck.Check(dated)[0];
        IRepairableVolume mended = (IRepairableVolume)Open((shared.Repair ?? throw new InvalidOperationException()).Apply(dated), ".dmk");
        mended.ReadSector(sector).AsSpan(at - 5, 21).ToArray().Should().Equal(entry.AsSpan(at - 5, 21).ToArray());
    }

    /// <summary>
    ///  Of a file and a later directory that share a block, the file is the one copied.
    /// </summary>
    [TestMethod]
    public void ADirectoryIsNotCopied()
    {
        IEditableVolume disk = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "prodos"), ".po", "WORK"), ".po");
        disk = Open(disk.Write("ONE", new byte[1000]), ".po");
        IRepairableVolume volume = (IRepairableVolume)Open(((IDirectoryVolume)disk).MakeDirectory("SUB"), ".po");
        SectorMap map = volume.Map();
        int[] ones = [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains("ONE"))];
        int sub = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("SUB"));
        byte[] index = volume.ReadSector(ones[0]);
        index[1] = (byte)sub;
        IEditableVolume damaged = Open(volume.WriteSector(ones[0], index), ".po");
        VolumeRepair repair = VolumeCheck.Check(damaged)[0].Repair.Should().BeOfType<VolumeRepair>().Subject;
        repair.Path.Should().Be("ONE");
        VolumeCheck.Check(Open(repair.Apply(damaged), ".po")).Should().ContainSingle().Which.Repair.Should().Be(
            new VolumeRepair("Mark What No File Has as Free", VolumeRepairKind.MarkFree));
    }

    /// <summary>
    ///  A sector of the directory that was cleared takes files off the list, but what they had is not offered as free.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk")]
    [DataRow("prodos", ".po")]
    [DataRow("ldos", ".dmk")]
    [DataRow("rsdos", ".dsk")]
    public void AClearedDirectoryKeepsLostSectors(string id, string extension)
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == id);
        IRepairableVolume volume = (IRepairableVolume)Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
        for (int file = 0; file < 30; file++)
        {
            volume = (IRepairableVolume)Open(volume.Write(volume.FitName($"FILE{file:D2}"), new byte[100]), extension);
        }

        // The last file's sector, though the links of a ProDOS directory's block stay.
        (int sector, _) = Entry(volume, "FILE29");
        byte[] cleared = volume.ReadSector(sector);
        cleared.AsSpan(id == "prodos" ? 4 : 0).Clear();
        IRepairableVolume damaged = (IRepairableVolume)Open(volume.WriteSector(sector, cleared), extension);
        damaged.List().Count.Should().BeLessThan(volume.List().Count);
        IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(damaged);
        faults.Should().Contain(fault => fault.Text.Contains("no file has", StringComparison.Ordinal));
        faults.All(fault => fault.Repair is null).Should().BeTrue();
    }

    /// <summary>
    ///  A place in a ProDOS file's index that changed to a free block, or to another of the file's own, leaves the block that
    ///  it had, which is not offered as free.
    /// </summary>
    /// <param name="isOwn">Whether it changed to the file's own.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void AChangedPlaceKeepsTheLostBlock(bool isOwn)
    {
        IRepairableVolume volume = (IRepairableVolume)WithFiles(NewImage.Kinds.First(kind => kind.Id == "prodos"), ".po");
        SectorMap map = volume.Map();
        int index = Enumerable.Range(0, map.Sectors.Count).First(at => map.Sectors[at].Files.Contains("TWO") && IsIndex(volume.ReadSector(at)));
        byte[] bytes = volume.ReadSector(index);
        int free = Enumerable.Range(0, map.Sectors.Count).Last(at => map.Sectors[at].Kind == SectorKind.Free);
        (bytes[2], bytes[256 + 2]) = isOwn ? (bytes[1], bytes[256 + 1]) : ((byte)free, (byte)(free >> 8));
        IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(Open(volume.WriteSector(index, bytes), ".po"));
        faults[^1].Text.Should().Contain("no file has");
        faults[^1].Repair.Should().BeNull();
        faults.Should().HaveCount(isOwn ? 1 : 2);
    }

    /// <summary>
    ///  Granules that an LDOS disk was formatted without are not lost, and are not offered as free.
    /// </summary>
    [TestMethod]
    public void LockedOutGranulesAreNotLost()
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "ldos");
        IRepairableVolume volume = (IRepairableVolume)WithFiles(kind, ".dmk");
        SectorMap map = volume.Map();
        int table = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("DIR/SYS"));
        byte[] bytes = volume.ReadSector(table);
        bytes[39] |= 1;
        bytes[0x60 + 39] |= 1;
        IRepairableVolume locked = (IRepairableVolume)Open(volume.WriteSector(table, bytes), ".dmk");
        VolumeCheck.Check(locked).Should().BeEmpty();
        locked.Map().Sectors[39 * map.PerTrack].Kind.Should().Be(SectorKind.Outside);
    }

    /// <summary>
    ///  A volume without a map has its files checked.
    /// </summary>
    [TestMethod]
    public void AVolumeWithoutAMapHasItsFilesChecked()
    {
        FlatVolume volume = new("Test", "", space: null);
        volume.Report("The directory breaks off.");
        volume.Add(new("GOOD", "GOOD", "BIN", 1), [1]);
        volume.Add(new("BAD", "BAD", "BIN", 1, Problem: "It breaks off."), contents: null);
        VolumeCheck.Check(volume).Select(fault => fault.Text).Should().Equal("The directory breaks off.", "BAD: It breaks off.");
    }

    // A disk with ONE and TWO, of sizes that end in different places, and one deleted.
    private static IEditableVolume WithFiles(NewImageKind kind, string extension)
    {
        IEditableVolume volume = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
        Random random = new(11);
        foreach ((string name, int length) in ((string, int)[])[("ONE", 9000), ("GONE", 3000), ("TWO", 7000)])
        {
            byte[] contents = new byte[length];
            random.NextBytes(contents);
            volume = Open(volume.Write(volume.FitName(name), contents), extension);
        }

        return Open(volume.Delete(volume.FitName("GONE")), extension);
    }

    // Has TWO name the place of data of ONE's.
    private static byte[] Share(IRepairableVolume volume, string pattern)
    {
        SectorMap map = volume.Map();
        int[] Of(string file) => [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains(volume.FitName(file)))];

        if (pattern == "list")
        {
            // DOS's list of sectors, or ProDOS's index: its second and third places for data.
            int one = Of("ONE").First(index => IsIndex(volume.ReadSector(index)));
            int two = Of("TWO").First(index => IsIndex(volume.ReadSector(index)));
            byte[] from = volume.ReadSector(one);
            byte[] to = volume.ReadSector(two);
            if (map.Size == 256) { from.AsSpan(14, 4).CopyTo(to.AsSpan(14)); }
            else
            {
                from.AsSpan(1, 2).CopyTo(to.AsSpan(1));
                from.AsSpan(257, 2).CopyTo(to.AsSpan(257));
            }

            return volume.WriteSector(two, to);
        }

        // The place that each file's directory entry has for its start.
        (int at, int length) = volume.FileSystem switch
        {
            string name when name.StartsWith("DOS", StringComparison.Ordinal) => (-3, 2),
            string name when name.StartsWith("ProDOS", StringComparison.Ordinal) => (0x10, 2),
            string name when name.StartsWith("CP/M", StringComparison.Ordinal) => (15, 1),
            string name when name.StartsWith("RS-DOS", StringComparison.Ordinal) => (13, 1),
            _ => (17, 2)
        };

        (int Sector, int At) first = Entry(volume, "ONE");
        (int Sector, int At) second = Entry(volume, "TWO");
        byte[] source = volume.ReadSector(first.Sector);
        byte[] changed = volume.ReadSector(second.Sector);
        source.AsSpan(first.At + at, length).CopyTo(changed.AsSpan(second.At + at));
        return volume.WriteSector(second.Sector, changed);
    }

    // Where a file's name is in the directory.
    private static (int Sector, int At) Entry(ISectorVolume volume, string file)
    {
        SectorMap map = volume.Map();
        for (int sector = 0; sector < map.Sectors.Count; sector++)
        {
            if (map.Sectors[sector].Kind != SectorKind.Directory && !map.Sectors[sector].Files.Contains("DIR/SYS"))
            {
                continue;
            }

            byte[] bytes = volume.ReadSector(sector);
            for (int from = 0; from + file.Length <= bytes.Length; from++)
            {
                if (Enumerable.Range(0, file.Length).All(index => (bytes[from + index] & 0x7F) == file[index]))
                {
                    return (sector, from);
                }
            }
        }

        throw new InvalidOperationException($"No entry for {file}.");
    }

    private static bool IsList(byte[] sector) => sector[0] == 0 && sector[5] == 0 && sector[12] != 0 && sector[^1] == 0 && sector[^2] == 0;

    private static bool IsIndex(byte[] sector) => sector.Length == 256 ? IsList(sector) : sector[0] != 0 && sector.AsSpan(20, 200).IndexOfAnyExcept((byte)0) < 0;

    private static void SameSectors(IEditableVolume volume, ISectorVolume other)
    {
        int count = other.Map().Sectors.Count;
        for (int index = 0; index < count; index++)
        {
            byte[] sector = ((ISectorVolume)volume).ReadSector(index);
            byte[] expected = other.ReadSector(index);

            // The ADFS gives a disk another identifier, and so a checksum, each time its map is written.
            if (volume.FileSystem == "Acorn ADFS" && index == 1)
            {
                sector.AsSpan(251).Clear();
                expected.AsSpan(251).Clear();
            }

            sector.Should().Equal(expected);
        }
    }

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
