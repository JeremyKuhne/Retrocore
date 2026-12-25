// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Disks of the TRS-80 Model II's TRSDOS 1.2 and 2.0 read and change.
/// </summary>
[TestClass]
public sealed class Model2DiskTests
{
    private const string Older = "trsdos-model2-12";
    private const string Newer = "trsdos-model2";
    private const int PerTrack = 26;
    private const int Directory = 44 * PerTrack;
    private const int Copy = 52 * PerTrack;

    /// <summary>
    ///  Files of every size read back, in pieces too, until the disk is full.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(Older, ".imd")]
    [DataRow(Newer, ".imd")]
    [DataRow(Newer, ".dmk")]
    public void ChangesReadBack(string kind, string extension)
    {
        IEditableVolume volume = Open(Blank(kind, extension), extension);
        int granules = 385 - (kind == Older ? 10 : 15);
        volume.FileSystem.Should().Be(kind == Older ? "TRSDOS 1.2 (Model II)" : "TRSDOS 2.0 (Model II)");
        volume.Name.Should().Be("MADE");
        volume.Space.Should().Be(new VolumeSpace(granules, 385, 1280, "granules"));
        VolumeCheck.Check((IRepairableVolume)volume).Should().BeEmpty();
        Dictionary<string, byte[]> files = [];
        Random random = new(5);
        int[] sizes = [0, 1, 255, 256, 257, 1280, 1281, 32 * 1280, (33 * 1280) + 1];
        for (int file = 0; volume.Space is { Free: > 60 }; file++)
        {
            string name = $"FILE{file}/DAT";
            files[name] = new byte[file < sizes.Length ? sizes[file] : random.Next(20 * 1280)];
            random.NextBytes(files[name]);
            volume = Open(volume.Write(name, files[name]), extension);
            if (file % 3 != 2) { continue; }
            string gone = $"FILE{file - 1}/DAT";
            volume = Open(volume.Delete(gone), extension);
            files.Remove(gone);
        }

        files["LAST/DAT"] = new byte[(volume.Space?.Free ?? 0) * 1280];
        random.NextBytes(files["LAST/DAT"]);
        volume = Open(volume.Write("last.dat", files["LAST/DAT"]), extension);
        volume.Space?.Free.Should().Be(0);
        volume.Invoking(full => full.Write("MORE/DAT", [1])).Should().Throw<IOException>().WithMessage("*does not fit*");
        VolumeCheck.Check((IRepairableVolume)volume).Should().BeEmpty();
        volume.List().Select(file => file.Path).Should().BeEquivalentTo(files.Keys);
        foreach ((string name, byte[] contents) in files)
        {
            volume.Read(name).Should().Equal(contents, name);
        }

        volume = Open(volume.Write("LAST/DAT", [1, 2, 3], overwrite: true), extension);
        volume = Open(volume.Rename("LAST/DAT", "first.txt"), extension);
        volume.Read("FIRST/TXT").Should().Equal(1, 2, 3);
        volume.Invoking(there => there.Rename("FIRST/TXT", "FILE0/DAT")).Should().Throw<IOException>().WithMessage("*already has*");
        VolumeCheck.Check((IRepairableVolume)volume).Should().BeEmpty();
        if (kind == Newer) { Track(volume, Copy).Should().Equal(Track(volume, Directory)); }
    }

    /// <summary>
    ///  Entries are what TRSDOS writes, and records of every kind end where they do.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    [TestMethod]
    [DataRow(Older)]
    [DataRow(Newer)]
    public void EntriesAreTrsdoss(string kind)
    {
        byte[] image = Blank(kind, ".imd");
        ISectorVolume empty = (ISectorVolume)Open(image, ".imd");
        IEditableVolume volume = Open(((IEditableVolume)empty).Write("ONE/TXT", new byte[569]), ".imd");
        int entries = Directory + (kind == Older ? 2 : 1);
        byte[] sector = ((ISectorVolume)volume).ReadSector(entries);
        byte[] entry =
        [
            0, 0, 0, 0x38, 1,
            .. "ONE     TXT"u8,
            0x96, 0x42, 0x96, 0x42,
            2, 0,
            1, 0x00,
            .. Enumerable.Repeat((byte)0xFF, 30),
            0, 0, 0, 0, 0, 0, 0, kind == Older ? (byte)0xFF : (byte)0, 0xFF, 0
        ];

        sector[..64].Should().Equal(entry);

        // CREATE's space for records of 100 bytes, with five written; records with lengths of their own; and no records.
        (sector[0], sector[3], sector[4], sector[20]) = (0x10, 0x90, 100, 1);
        IEditableVolume fixedLength = Open(((ISectorVolume)volume).WriteSector(entries, sector), ".imd");
        fixedLength.List()[0].Length.Should().Be(500);
        byte[] first = ((ISectorVolume)volume).ReadSector(PerTrack);
        (first[0], first[200]) = (200, 0);
        (sector[0], sector[3], sector[4], sector[20]) = (0x12, 200, 0, 0);
        IEditableVolume variable = Open(((ISectorVolume)volume).WriteSector(PerTrack, first), ".imd");
        variable = Open(((ISectorVolume)variable).WriteSector(entries, sector), ".imd");
        byte[] records = variable.Read("ONE/TXT");
        records.Should().HaveCount(456);
        (sector[3], sector[20], sector[21]) = (0xFF, 0xFF, 0xFF);
        Open(((ISectorVolume)volume).WriteSector(entries, sector), ".imd").List()[0].Length.Should().Be(0);

        // A file that is written over keeps its records when they fill it, and else has records of a byte. It has no space
        // left over.
        Entry(fixedLength, new byte[300])[..5].Should().Equal(0, 0, 0, 200, 100);
        Entry(fixedLength, new byte[301])[..5].Should().Equal(0, 0, 0, 44, 1);
        Entry(variable, [2, 9, 3, 9, 9])[..5].Should().Equal(2, 0, 0, 2, 0);
        Entry(variable, [2, 9, 4, 9, 9])[..5].Should().Equal(0, 0, 0, 4, 1);
        Entry(variable, [])[..5].Should().Equal(2, 0, 0, 0xFF, 0);

        // What fills its sectors has records of a sector, as BASIC's programs do, unless it is text.
        foreach ((byte value, byte length) in (IEnumerable<(byte Value, byte Length)>)[(0, 0), (0x20, 1)])
        {
            IEditableVolume whole = Open(((IEditableVolume)empty).Write("WHOLE", [.. Enumerable.Repeat(value, 512)]), ".imd");
            ((ISectorVolume)whole).ReadSector(entries)[4].Should().Be(length);
            whole.List()[0].Length.Should().Be(512);
        }

        // A program is marked, and is whole sectors.
        byte[] program = [0x01, 0x03, 0x00, 0x70, 0xC9, 0x02, 0x02, 0x00, 0x70];
        Entry(fixedLength, program)[..5].Should().Equal(0x20, 0, 0, 0, 0);
        Entry(volume, [0x01, 0x03, 0x00, 0x70, 0xC9, 0xF0, 0x02, 0x00, 0x70])[..5].Should().Equal(0, 0, 0, 8, 1);
        IEditableVolume run = Open(fixedLength.Write("RUN", program), ".imd");
        run.Read("RUN").Should().Equal([.. program, .. new byte[256 - program.Length]]);

        // Text over a program is text, a program over text is one, and data keeps records that fit.
        Entry(run, "TEXT"u8.ToArray(), "RUN")[64..69].Should().Equal(0, 0, 0, 3, 1);
        IEditableVolume tokens = Open(volume.Write("ONE/TXT", new byte[256], overwrite: true), ".imd");
        Entry(tokens, [.. Enumerable.Repeat((byte)'A', 512)])[..5].Should().Equal(0, 0, 0, 0xFF, 1);
        Entry(Open(volume.Write("ONE/TXT", "TEXT"u8, overwrite: true), ".imd"), new byte[256])[..5].Should().Equal(0, 0, 0, 0, 0);

        // A file's own copy is what the file was, a program that is not marked too.
        byte[] module = [0x01, 0x02, 0x00, 0x70, .. new byte[256], 0x02, 0x02, 0x00, 0x70];
        IRepairableVolume unmarked = (IRepairableVolume)Open(volume.Write("ONE/TXT", module, overwrite: true), ".imd");
        byte[] marked = unmarked.ReadSector(entries);
        (marked[0], marked[3], marked[4]) = (0, 7, 1);
        unmarked = (IRepairableVolume)Open(unmarked.WriteSector(entries, marked), ".imd");
        unmarked = (IRepairableVolume)Open(unmarked.Separate("ONE/TXT"), ".imd");
        unmarked.Read("ONE/TXT").Should().Equal(module);
        unmarked.ReadSector(entries).Should().Equal(marked);

        // A password of its owner's locks a file that others need one for too, or may only read.
        byte[] locked = ((ISectorVolume)volume).ReadSector(entries);
        (locked[18], locked[19], locked[57]) = (0xB8, 0x45, 5);
        volume = Open(((ISectorVolume)volume).WriteSector(entries, locked), ".imd");
        volume.List()[0].Locked.Should().BeTrue();
        volume.Invoking(there => there.Delete("ONE/TXT")).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Open(volume.SetLocked("ONE/TXT", locked: false), ".imd");
        ((ISectorVolume)volume).ReadSector(entries)[..64].Should().Equal(entry);

        // Deleting it leaves the directory as it was made.
        volume = Open(volume.Delete("ONE/TXT"), ".imd");
        Track(volume, Directory).Should().Equal(Track(empty, Directory));

        byte[] Entry(IEditableVolume there, byte[] contents, string name = "ONE/TXT")
        {
            IEditableVolume written = Open(there.Write(name, contents, overwrite: true), ".imd");
            VolumeCheck.Check((IRepairableVolume)written).Should().BeEmpty();
            written.Read(name)[..contents.Length].Should().Equal(contents);
            return ((ISectorVolume)written).ReadSector(entries);
        }
    }

    /// <summary>
    ///  Damage is reported, the first track's sectors are their own size, and the system's files stay as they are.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    [TestMethod]
    [DataRow(Older)]
    [DataRow(Newer)]
    public void DamageIsFound(string kind)
    {
        int entries = Directory + (kind == Older ? 2 : 1);
        int granules = kind == Older ? 0 : 0x60;
        int all = 385 - (kind == Older ? 10 : 15);
        ISectorVolume volume = (ISectorVolume)Open(Open(Blank(kind, ".imd"), ".imd").Write("ONE/DAT", new byte[1500]), ".imd");
        SectorMap map = volume.Map();
        (map.PerTrack, map.NameOf(Directory)).Should().Be((PerTrack, "track 44, sector 1"));
        map.Sectors[0].Kind.Should().Be(SectorKind.System);
        map.Sectors[Directory + 25].Kind.Should().Be(SectorKind.Directory);
        map.Sectors[PerTrack].Files.Should().Equal("ONE/DAT");
        map.Sectors[(2 * PerTrack) - 1].Kind.Should().Be(SectorKind.Outside);
        map.Sectors[Copy].Kind.Should().Be(kind == Older ? SectorKind.Free : SectorKind.Directory);

        volume.ReadSector(3).Should().HaveCount(128);
        volume.Invoking(there => there.WriteSector(3, new byte[256])).Should().Throw<ArgumentException>();
        byte[] changed = [.. Enumerable.Range(0, 128).Select(index => (byte)index)];
        ((ISectorVolume)Open(volume.WriteSector(3, changed), ".imd")).ReadSector(3).Should().Equal(changed);

        // A granule that no file has, and one in two files.
        byte[] table = volume.ReadSector(Directory);
        table[granules + 30] |= 1;
        IRepairableVolume lost = (IRepairableVolume)Open(volume.WriteSector(Directory, table), ".imd");
        VolumeCheck.Check(lost).Should().ContainSingle();
        VolumeCheck.Check((IRepairableVolume)Open(lost.Mark([30 * PerTrack], free: true), ".imd")).Should().BeEmpty();
        IEditableVolume two = Open(((IEditableVolume)volume).Write("TWO/DAT", new byte[10]), ".imd");
        byte[] sector = ((ISectorVolume)two).ReadSector(entries);
        sector[64 + 23] = 0;
        two = Open(((ISectorVolume)two).WriteSector(entries, sector), ".imd");
        VolumeCheck.Check((IRepairableVolume)two).Should().NotBeEmpty();
        two = Open(two.Delete("TWO/DAT"), ".imd");
        (((ISectorVolume)two).ReadSector(Directory)[granules + 1] & 3).Should().Be(3);

        // An entry that names the directory's track, which deleting it does not free.
        sector = volume.ReadSector(entries);
        (sector[22], sector[23]) = (44, 1);
        IEditableVolume wrong = Open(volume.WriteSector(entries, sector), ".imd");
        VolumeCheck.Check((IRepairableVolume)wrong).Should().NotBeEmpty();
        wrong = Open(wrong.Delete("ONE/DAT"), ".imd");
        (((ISectorVolume)wrong).ReadSector(Directory)[granules + 44] & 0x1F).Should().Be(0x1F);

        // An extent that is off the disk, a system's file, and a name that its hash does not find.
        (sector[22], sector[23]) = (77, 0);
        IEditableVolume off = Open(volume.WriteSector(entries, sector), ".imd");
        off.List()[0].Problem.Should().Contain("extents end before its bytes");
        off.Invoking(there => there.Read("ONE/DAT")).Should().Throw<InvalidDataException>();
        ((IRepairableVolume)off).KnowsEveryFile(exactly: false).Should().BeFalse();
        sector = volume.ReadSector(entries);
        sector[0] = 0xA0;
        IEditableVolume system = Open(volume.WriteSector(entries, sector), ".imd");
        system.List()[0].Hidden.Should().BeTrue();
        system.Invoking(there => there.Delete("ONE/DAT")).Should().Throw<IOException>().WithMessage("*system's files*");
        IEditableVolume named = Open(((IEditableVolume)volume).Write("TWO/DAT", [2]), ".imd");
        int hashes = Directory + (kind == Older ? 1 : 0);
        byte[] hash = ((ISectorVolume)named).ReadSector(hashes);
        hash[1] ^= 1;
        Open(((ISectorVolume)named).WriteSector(hashes, hash), ".imd").List()[1].Problem.Should().Contain("hash");

        // A copy of the directory that is damaged is still not for files.
        if (kind != Older)
        {
            IEditableVolume copy = Open(volume.WriteSector(Copy, new byte[256]), ".imd");
            VolumeCheck.Check((IRepairableVolume)copy).Should().BeEmpty();
            copy.Space?.Free.Should().Be(all - 2);
            return;
        }

        // TRSDOS 1.2 has granules that it does not use, in a table of their own.
        table = volume.ReadSector(Directory);
        table[77 + 30] = 0xFF;
        IEditableVolume flawed = Open(volume.WriteSector(Directory, table), ".imd");
        flawed.Space?.Free.Should().Be(all - 2 - 5);
        flawed = Open(flawed.Write("ALL/DAT", new byte[(all - 2 - 5) * 1280]), ".imd");
        ((ISectorVolume)flawed).Map().Sectors[30 * PerTrack].Should().BeEquivalentTo(new SectorUse(SectorKind.Outside, []));
        VolumeCheck.Check((IRepairableVolume)flawed).Should().BeEmpty();
    }

    /// <summary>
    ///  The systems' own disks read, and their files' granules are all that is in use.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="fileSystem">Its file system.</param>
    /// <param name="files">The files on it.</param>
    /// <param name="free">The granules that are free.</param>
    [TestMethod]
    [DataRow("M2TRSDOS12.imd", "TRSDOS 1.2 (Model II)", 42, 293)]
    [DataRow("M2TRSDOS20A.imd", "TRSDOS 2.0 (Model II)", 12, 285)]
    [DataRow("M2TRSDOS20B.imd", "TRSDOS 2.0 (Model II)", 24, 268)]
    public void ReadsSystemDisks(string image, string fileSystem, int files, int free)
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        IEditableVolume volume = Open(File.ReadAllBytes(path), ".imd");
        (volume.FileSystem, volume.Name).Should().Be((fileSystem, "TRSDOS"));
        volume.List().Should().HaveCount(files);
        volume.List().Where(file => file.Problem is not null).Should().BeEmpty();
        volume.Space?.Free.Should().Be(free);
        VolumeCheck.Check((IRepairableVolume)volume).Should().BeEmpty();
    }

    private static byte[] Track(IMediaVolume volume, int first) =>
        [.. Enumerable.Range(first, PerTrack).SelectMany(((ISectorVolume)volume).ReadSector)];

    private static byte[] Blank(string kind, string extension) =>
        NewImage.Create(NewImage.Kinds.Single(candidate => candidate.Id == kind), extension, "MADE");

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
