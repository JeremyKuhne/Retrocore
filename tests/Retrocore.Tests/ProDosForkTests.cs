// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of <see cref="ProDosVolume"/>'s extended files, GS/OS's with a data fork and a resource fork. Their layout is
///  that of the files on Apple's System 6.0.1 disk, which <see cref="Apple2gsSystemDiskTests"/> starts from.
/// </summary>
[TestClass]
public sealed class ProDosForkTests
{
    private const int EntrySize = 0x27;

    /// <summary>
    ///  Forks of each size read back, the key block has an entry for each, and a file replaced or deleted gives every
    ///  block back.
    /// </summary>
    /// <param name="data">The data fork's length.</param>
    /// <param name="resources">The resource fork's length.</param>
    /// <param name="blocks">The blocks of the file, its key block among them.</param>
    [TestMethod]
    [DataRow(0, 1, 3)]
    [DataRow(512, 513, 5)]
    [DataRow(3000, 1, 9)]
    [DataRow(131072, 131073, 518)]
    public void ForksReadBack(int data, int resources, int blocks)
    {
        ProDosVolume empty = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        int free = Free(empty);
        (byte[] first, byte[] second) = (Bytes(data, seed: 1), Bytes(resources, seed: 2));
        byte[] image = empty.Write("DIR/FORKED", first, Forks(second));
        ProDosVolume volume = ProDosVolume.Read(image);
        MediaFile file = volume.List("DIR").Single(file => file.Name == "FORKED");
        (file.Length, file.ResourceLength, file.Sectors).Should().Be((data, resources, blocks));
        (file.TypeCode, file.Address, file.Problem).Should().Be((0xB3, 0x1234L, null));
        volume.Read("DIR/FORKED").Should().Equal(first);
        ResourcesOf(volume, "DIR/FORKED").Should().Equal(second);
        Free(volume).Should().Be(free - blocks);
        volume.KnowsEveryFile(exactly: true).Should().BeTrue();
        volume.Map().Sectors.Count(sector => sector.Files.Contains("DIR/FORKED")).Should().Be(blocks);

        // A standard file in its place, and the other way.
        volume = ProDosVolume.Read(volume.Delete("DIR/FORKED"));
        Free(volume).Should().Be(free);
        volume = ProDosVolume.Read(volume.Write("OLD", first, Forks(second), overwrite: true));
        volume.Read("OLD").Should().Equal(first);
        volume.List().Single(file => file.Name == "OLD").ResourceLength.Should().Be(resources);
        Free(volume).Should().Be(free - blocks + 1);
    }

    /// <summary>
    ///  An extended file whose contents are replaced keeps its resource fork, in the same blocks, and what else its key
    ///  block has.
    /// </summary>
    [TestMethod]
    public void NewContentsKeepTheResourceFork()
    {
        byte[] resources = Bytes(2000, seed: 3);
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        int free = Free(volume);
        byte[] image = volume.Write("FORKED", Bytes(600, seed: 4), Forks(resources));
        int key = KeyOf(image, "FORKED");
        MediaExplorerFixtures.Block(image, key)[20] = 0x5A;
        byte[] resourceEntry = MediaExplorerFixtures.Block(image, key)[256..264].ToArray();
        foreach (int length in (int[])[5000, 0, 140000, 600])
        {
            byte[] contents = Bytes(length, seed: length);
            volume = ProDosVolume.Read(image);
            image = volume.Write("FORKED", contents, overwrite: true);
            volume = ProDosVolume.Read(image);
            volume.Read("FORKED").Should().Equal(contents);
            ResourcesOf(volume, "FORKED").Should().Equal(resources);
            Span<byte> block = MediaExplorerFixtures.Block(image, KeyOf(image, "FORKED"));
            block[20].Should().Be(0x5A);
            block[256..264].ToArray().Should().Equal(resourceEntry);
            volume.KnowsEveryFile(exactly: true).Should().BeTrue();
        }

        Free(volume).Should().Be(free - 1 - 3 - 5);
        Free(ProDosVolume.Read(volume.Delete("FORKED"))).Should().Be(free);
    }

    /// <summary>
    ///  A deleted extended file comes back whole.
    /// </summary>
    [TestMethod]
    public void ADeletedExtendedFileComesBack()
    {
        (byte[] data, byte[] resources) = (Bytes(140000, seed: 5), Bytes(3000, seed: 6));
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        volume = ProDosVolume.Read(volume.Write("FORKED", data, Forks(resources)));
        int free = Free(volume);
        volume = ProDosVolume.Read(volume.Delete("FORKED"));
        DeletedFile deleted = volume.Deleted().Should().ContainSingle(file => file.Name == "FORKED").Subject;
        deleted.Length.Should().Be(data.Length);
        volume = ProDosVolume.Read(volume.Recover(deleted));
        volume.Read("FORKED").Should().Equal(data);
        ResourcesOf(volume, "FORKED").Should().Equal(resources);
        Free(volume).Should().Be(free);
    }

    /// <summary>
    ///  An extended file that shares a fork's block with another gets one of its own.
    /// </summary>
    [TestMethod]
    public void SharedForksSeparate()
    {
        (byte[] data, byte[] resources) = (Bytes(3000, seed: 7), Bytes(300, seed: 8));
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        byte[] image = volume.Write("FORKED", data, Forks(resources));

        // OLD's one block is made the resource fork's.
        Span<byte> fork = MediaExplorerFixtures.Block(image, KeyOf(image, "FORKED")).Slice(256, 8);
        MediaExplorerFixtures.Block(image, KeyOf(image, "OLD")).CopyTo(MediaExplorerFixtures.Block(image, fork[1] | (fork[2] << 8)));
        MediaExplorerFixtures.Word(fork, 1, KeyOf(image, "OLD"));
        volume = ProDosVolume.Read(image);
        FluentActions.Invoking(() => volume.Write("NEW", [1])).Should().Throw<InvalidDataException>().WithMessage("*shared*");
        volume.CanSeparate("FORKED").Should().BeTrue();
        volume = ProDosVolume.Read(volume.Separate("FORKED"));
        ResourcesOf(volume, "FORKED")[..3].Should().Equal("OLD"u8.ToArray());
        volume.Read("FORKED").Should().Equal(data);
        ProDosVolume.Read(volume.Write("NEW", [1])).Read("NEW").Should().Equal(1);
    }

    /// <summary>
    ///  A key block that is not one, and a Pascal area, are said, read as nothing, and keep the volume from changes.
    /// </summary>
    /// <param name="storage">The storage type.</param>
    /// <param name="problem">What the listing says.</param>
    [TestMethod]
    [DataRow(4, "*Pascal area*")]
    [DataRow(5, "*data fork*unknown storage type*")]
    public void DamagedAndOtherStorageIsRefused(int storage, string problem)
    {
        byte[] raw = MediaExplorerFixtures.ProDos(280);
        Span<byte> entry = MediaExplorerFixtures.Block(raw, 2).Slice(4 + (3 * EntrySize), EntrySize);
        MediaExplorerFixtures.Entry(entry, "EXT", storage, 10, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(raw, 2), 0x25, 3);
        ProDosVolume volume = ProDosVolume.Read(raw);
        volume.List().Single(file => file.Name == "EXT").Problem.Should().Match(problem);
        FluentActions.Invoking(() => volume.Read("EXT")).Should().Throw<Exception>();
        FluentActions.Invoking(() => volume.Export("EXT")).Should().Throw<Exception>();
        byte[] original = (byte[])raw.Clone();
        FluentActions.Invoking(() => volume.Write("NEW", [1])).Should().Throw<Exception>();
        volume.KnowsEveryFile(exactly: false).Should().BeFalse();
        raw.Should().Equal(original);
    }

    /// <summary>
    ///  A file with a resource fork goes whole to a local file and back, to another ProDOS volume, and to a Macintosh's
    ///  and back; and to a disk with no forks as its MacBinary file.
    /// </summary>
    [TestMethod]
    public void ForksGoBetweenVolumes()
    {
        (byte[] data, byte[] resources) = (Bytes(700, seed: 9), Bytes(900, seed: 10));
        ProDosVolume source = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        source = ProDosVolume.Read(source.Write("FORKED", data, Forks(resources)));
        HostFile copy = source.Export("FORKED");
        copy.Name.Should().Be("FORKED.bin");
        string folder = Directory.CreateTempSubdirectory("retrocore-forks-").FullName;
        try
        {
            string local = Path.Join(folder, copy.Name);
            File.WriteAllBytes(local, copy.Contents);
            VolumeEditor fromLocal = Editor("d1.po", MediaExplorerFixtures.ProDos(1600));
            new VolumeImport(fromLocal, _ => NameTaken.Refuse).Files([local], "");
            Check(fromLocal.Volume);

            string disk = Path.Join(folder, "command.po");
            File.WriteAllBytes(disk, MediaExplorerFixtures.ProDos(1600));
            using StringWriter output = new();
            MediaCommand.Run(["put", disk, local], output, output).Should().Be(0, output.ToString());
            Check(ProDosVolume.Read(File.ReadAllBytes(disk)));
            MediaCommand.Run(["ls", disk], output, output).Should().Be(0, output.ToString());
            output.ToString().Should().Contain("FORKED  (and a resource fork of 900 bytes)");

            VolumeEditor proDos = Editor("d2.po", MediaExplorerFixtures.ProDos(1600));
            new VolumeImport(proDos, _ => NameTaken.Refuse).Files(source, [Entry(source)], "");
            Check(proDos.Volume);

            VolumeEditor macintosh = Editor("macintosh.dsk", Blank("mac800", ".dsk"));
            new VolumeImport(macintosh, _ => NameTaken.Refuse).Files(source, [Entry(source)], "");
            ResourcesOf(macintosh.Volume, "FORKED").Should().Equal(resources);
            VolumeEditor back = Editor("d3.po", MediaExplorerFixtures.ProDos(1600));
            new VolumeImport(back, _ => NameTaken.Refuse).Files(macintosh.Volume, [Entry(macintosh.Volume)], "");
            Check(back.Volume);

            VolumeEditor dos = Editor("dos.do", Blank("dos33", ".do"));
            new VolumeImport(dos, _ => NameTaken.Refuse).Files(source, [Entry(source)], "");
            dos.Volume.Read("FORKED").AsSpan(0, copy.Contents.Length).ToArray().Should().Equal(copy.Contents);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        VolumeEditor Editor(string name, byte[] image)
        {
            string file = Path.Join(folder, name);
            File.WriteAllBytes(file, image);
            return new(new ImageEdit(file, image), 1);
        }

        static byte[] Blank(string kind, string extension) => NewImage.Create(NewImage.Kinds.First(each => each.Id == kind), extension);

        void Check(IMediaVolume volume)
        {
            MediaFile file = Entry(volume);
            (file.TypeCode, file.Address, file.ResourceLength).Should().Be((0xB3, 0x1234L, resources.Length));
            volume.Read("FORKED").Should().Equal(data);
            ResourcesOf(volume, "FORKED").Should().Equal(resources);
        }

        static MediaFile Entry(IMediaVolume volume) => volume.List().Single(file => file.Name == "FORKED");
    }

    /// <summary>
    ///  The Finder's information that GS/OS keeps for a file from a Macintosh goes with it to another ProDOS volume, where
    ///  it stays the file of the type that it was, and back to a Macintosh's, whose program's file it is again.
    /// </summary>
    /// <param name="resources">The resource fork's length.</param>
    [TestMethod]
    [DataRow(700)]
    [DataRow(0)]
    public void TheFindersInformationGoesAlong(int resources)
    {
        byte[] first = [.. "TEXTttxt"u8, 0x40, 0x00, 0, 10, 0, 20, 0, 0];
        byte[] second = [0, 128, 0, 0, 0, 0, 0, 0, 1, 2, 0, 5, 0, 0, 0, 99];

        // The icon's place, and a directory in the last four bytes, are of its own volume.
        byte[] placeless = [.. first[..10], 0, 0, 0, 0, 0, 0];
        byte[] kept = [.. second[..12], 0, 0, 0, 0];
        ProDosVolume source = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        byte[] image = source.Write("LETTER", Bytes(600, seed: 11), Forks(Bytes(Math.Max(1, resources), seed: 12)));
        Span<byte> key = MediaExplorerFixtures.Block(image, KeyOf(image, "LETTER"));
        key[8..44].ContainsAnyExcept((byte)0).Should().BeFalse("only GS/OS knows more of it");

        // As GS/OS writes them, and in the Macintosh's ProDOS's way, with the second alone.
        (key[8], key[9], key[26], key[27]) = (18, 1, 18, 2);
        first.CopyTo(key[10..]);
        second.CopyTo(key[28..]);
        if (resources == 0) { key[261..264].Clear(); }
        source = ProDosVolume.Read(image);
        MacFileAttributes known = Attributes(source);
        known.FinderInfo.ToArray().Should().Equal(placeless);
        known.ExtendedFinderInfo.ToArray().Should().Equal(kept);
        known.ProDosType.Should().Be((0xB3, 0x1234));

        ProDosVolume copy = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        copy = ProDosVolume.Read(copy.Write("LETTER", source.Read("LETTER"), new(Macintosh: known)));
        Attributes(copy).ProDosType.Should().Be(known.ProDosType);
        MacBinaryFile.From(copy, "LETTER")?.IsFor(source).Should().BeTrue();
        Attributes(copy).Resources.Length.Should().Be(resources);
        Attributes(copy).FinderInfo.ToArray().Should().Equal(placeless);
        Attributes(copy).ExtendedFinderInfo.ToArray().Should().Equal(known.ExtendedFinderInfo.ToArray());
        MediaFile file = copy.List().Single(file => file.Name == "LETTER");
        (file.TypeCode, file.Address, file.ResourceLength).Should().Be((0xB3, 0x1234L, resources));

        // Its own again when the type was a Macintosh's, and ProDOS's in a local copy, which is to come back the same.
        HostFile local = copy.Export("LETTER");
        if (resources != 0)
        {
            MacBinaryFile whole = MacBinaryFile.Read(local.Contents) ?? throw new AssertFailedException("The copy is no MacBinary file.");
            whole.Attributes?.FinderInfo.ToArray()[..8].Should().Equal(ProDosFinderInfo.Write(0xB3, 0x1234)[..8]);
        }

        copy = ProDosVolume.Read(copy.Write("LETTER", [1, 2, 3], overwrite: true));
        Attributes(copy).FinderInfo.ToArray().Should().Equal(placeless);

        // On a Macintosh's volume it is the program's own.
        string disk = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.dsk");
        byte[] blank = NewImage.Create(NewImage.Kinds.First(each => each.Id == "mac800"), ".dsk");
        VolumeEditor macintosh = new(new ImageEdit(disk, blank), 1);
        new VolumeImport(macintosh, _ => NameTaken.Refuse).Files(source, [source.List().Single(each => each.Name == "LETTER")], "");
        Attributes(macintosh.Volume).FinderInfo.ToArray().Should().Equal(placeless);
        macintosh.Volume.Read("LETTER").Should().Equal(source.Read("LETTER"));

        // Contents of another type are no longer that program's.
        copy = ProDosVolume.Read(copy.Write("LETTER", [4], new("BIN"), overwrite: true));
        Attributes(copy).FinderInfo.ToArray().Should().Equal([.. ProDosFinderInfo.Write(0x06, 0x1234)[..8], .. placeless[8..]]);

        // Types that ProDOS changed after the Finder saw the file are the directory's.
        key = MediaExplorerFixtures.Block(image, KeyOf(image, "LETTER"));
        ProDosFinderInfo.Write(0x04, 0)[..8].CopyTo(key[10..]);
        Attributes(ProDosVolume.Read(image)).FinderInfo.ToArray()[..8].Should().Equal(ProDosFinderInfo.Write(0xB3, 0x1234)[..8]);
        (key[9], key[26]) = (2, 0);
        known = Attributes(ProDosVolume.Read(image));
        known.ExtendedFinderInfo.ToArray()[..4].Should().Equal(ProDosFinderInfo.Write(0x04, 0)[..4]);
        known.FinderInfo.ToArray().Should().Equal(ProDosFinderInfo.Write(0xB3, 0x1234));

        static MacFileAttributes Attributes(IMediaVolume volume) =>
            MacBinaryFile.From(volume, "LETTER")?.Attributes ?? throw new AssertFailedException("The file is not an extended one.");
    }

    /// <summary>
    ///  Any run of changes to standard and extended files leaves each as it was last written, and no block lost.
    /// </summary>
    [TestMethod]
    public void RandomChangesKeepBothForks()
    {
        Random random = new(23);
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        int free = Free(volume);
        Dictionary<string, (byte[] Data, byte[]? Resources)> expected = [];
        for (int step = 0; step < 300; step++)
        {
            string name = $"F{random.Next(20)}";
            if (random.Next(4) == 0 && expected.Remove(name))
            {
                volume = ProDosVolume.Read(volume.Delete(name));
                continue;
            }

            byte[] data = Bytes(random.Next(random.Next(8) == 0 ? 150000 : 5000), step);
            byte[]? resources = random.Next(2) == 0 ? null : Bytes(random.Next(random.Next(8) == 0 ? 150000 : 5000), step + 1);
            if (((data.Length + (resources?.Length ?? 0)) / 512) + 9 >= Free(volume)) { continue; }
            volume = ProDosVolume.Read(volume.Write(name, data, resources is null ? null : Forks(resources), overwrite: true));
            byte[]? kept = resources ?? (expected.TryGetValue(name, out (byte[], byte[]? Resources) old) ? old.Resources : null);
            expected[name] = (data, kept);
        }

        volume.KnowsEveryFile(exactly: true).Should().BeTrue();
        foreach ((string name, (byte[] data, byte[]? resources)) in expected)
        {
            volume.Read(name).Should().Equal(data);
            if (resources is not null) { ResourcesOf(volume, name).Should().Equal(resources); }
            volume.List().Single(file => file.Name == name).ResourceLength.Should().Be(resources?.Length);
        }

        foreach (string name in expected.Keys) { volume = ProDosVolume.Read(volume.Delete(name)); }
        Free(volume).Should().Be(free);
    }

    /// <summary>
    ///  Text and a program with a resource fork convert as those without one do, which is said to be left out.
    /// </summary>
    [TestMethod]
    public void TheDataForkConverts()
    {
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(1600));
        MacFileAttributes text = new(ProDosFinderInfo.Write(0x04, 0), Bytes(300, seed: 11));
        volume = ProDosVolume.Read(volume.Write("NOTE", "HELLO\rTHERE\r"u8, new(Macintosh: text)));
        byte[] program = [0x07, 0x08, 0x0A, 0x00, 0x80, 0x00, 0x00, 0x00];
        MacFileAttributes basic = new(ProDosFinderInfo.Write(0xFC, 0x0801), Bytes(300, seed: 12));
        volume = ProDosVolume.Read(volume.Write("PROGRAM", program, new(Macintosh: basic)));
        Readable("NOTE").Should().Be(("NOTE.txt", "HELLO|THERE|"));
        (string name, string listing) = Readable("PROGRAM");
        name.Should().Be("PROGRAM.bas");
        listing.Should().Contain("10 END");

        (string Name, string Text) Readable(string path)
        {
            HostFile copy = TextConversion.Readable(volume, volume.List().Single(file => file.Name == path));
            copy.Problem.Should().Contain("resource fork is left out");
            return (copy.Name, Encoding.UTF8.GetString(copy.Contents).ReplaceLineEndings("|"));
        }
    }

    /// <summary>
    ///  The Finder's bytes give the types of Inside AppleTalk's table, and an auxiliary type only where it has one.
    /// </summary>
    /// <param name="type">The Macintosh's type.</param>
    /// <param name="expected">The ProDOS type, or null for none.</param>
    /// <param name="aux">The auxiliary type, or null for none.</param>
    [TestMethod]
    [DataRow("TEXT", 0x04, 0)]
    [DataRow("PSYS", 0xFF, null)]
    [DataRow("PS16", 0xB3, null)]
    [DataRow("BINA", 0x00, null)]
    [DataRow("p2Wu", 0x32, 0x5775)]
    [DataRow("B3  ", 0xB3, null)]
    [DataRow("0F  ", null, null)]
    [DataRow("p\u000F  ", null, null)]
    [DataRow("APPL", null, null)]
    public void MacintoshTypesAreProDosOnes(string type, int? expected, int? aux)
    {
        (int Type, int? Aux)? types = ProDosFinderInfo.Read(Encoding.ASCII.GetBytes($"{type}pdos"));
        (types?.Type, types?.Aux).Should().Be((expected, aux));
        ProDosFinderInfo.Read(Encoding.ASCII.GetBytes($"{type}ttxt")).Should().BeNull();
    }

    /// <summary>
    ///  A resource fork whose blocks the bitmap has as free is not written over, and an empty one makes no extended file.
    /// </summary>
    [TestMethod]
    public void AKeptForkIsNotWrittenOver()
    {
        byte[] resources = Bytes(300, seed: 13);
        ProDosVolume volume = ProDosVolume.Read(MediaExplorerFixtures.ProDos(280));
        byte[] image = volume.Write("FORKED", [1], Forks(resources));
        Span<byte> fork = MediaExplorerFixtures.Block(image, KeyOf(image, "FORKED")).Slice(256, 8);
        MediaExplorerFixtures.Mark(image, fork[1] | (fork[2] << 8), free: true);
        volume = ProDosVolume.Read(ProDosVolume.Read(image).Write("FORKED", Bytes(5000, seed: 14), overwrite: true));
        ResourcesOf(volume, "FORKED").Should().Equal(resources);
        volume = ProDosVolume.Read(volume.Write("PLAIN", [1], Forks([])));
        volume.List().Single(file => file.Name == "PLAIN").ResourceLength.Should().BeNull();
    }

    private static MediaFileOptions Forks(byte[] resources) =>
        new(Macintosh: new(ProDosFinderInfo.Write(0xB3, 0x1234), resources));

    private static byte[] ResourcesOf(IMediaVolume volume, string path) =>
        MacBinaryFile.From(volume, path)?.Attributes?.Resources.ToArray() ?? throw new AssertFailedException($"{path} has no forks.");

    private static byte[] Bytes(int length, int seed)
    {
        byte[] bytes = new byte[length];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static int Free(ProDosVolume volume) => volume.Space?.Free ?? throw new AssertFailedException("The volume has no space.");

    private static int KeyOf(byte[] image, string name)
    {
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        for (int at = 4 + EntrySize; at + EntrySize < root.Length; at += EntrySize)
        {
            Span<byte> entry = root.Slice(at, EntrySize);
            string own = Encoding.ASCII.GetString(entry.Slice(1, entry[0] & 15));
            if (own == name) { return entry[0x11] | (entry[0x12] << 8); }
        }

        throw new AssertFailedException($"The first directory block has no {name}.");
    }
}
