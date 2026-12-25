// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Lisa;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files of the disks of the Lisa's operating system: Apple's own, and those made here.
/// </summary>
[TestClass]
public sealed class LisaDiskTests
{
    private const int Page = LisaDisk.PageSize;
    private const int Mddf = 28;
    private const int FloppyPages = 772;
    private const int FloppyFree = 761;

    /// <summary>
    ///  Every file of Apple's disks reads, each block has one use, and a file is written, replaced and deleted on a copy.
    /// </summary>
    [TestMethod]
    public void ApplesDisksRead()
    {
        int disks = 0;
        List<string> all = [];
        foreach (string path in Directory.GetFiles(LisaDiskController.DiskDirectory(), "*.image"))
        {
            byte[] image = File.ReadAllBytes(path);
            MediaReading reading = MediaRecognizer.Read(image, ".image")[0];

            // The hardware test's disks have no file system.
            if (reading.Volumes.Count == 0) { continue; }
            disks++;
            LisaFiles volume = (LisaFiles)reading.Volumes[0];
            string name = Path.GetFileName(path);
            volume.Problems.Should().BeEmpty(name);

            string[] faults = [.. VolumeCheck.Check(volume).Select(fault => fault.Text)];
            all.AddRange(faults.Select(fault => $"{name}: {fault}"));
            foreach (MediaFile file in volume.List().Where(file => file.Problem is null))
            {
                volume.Read(file.Path).Should().HaveCount((int)file.Length.GetValueOrDefault());
            }

            if (Free(volume) < 8) { continue; }
            string[] names = [.. volume.List().Select(file => file.Name)];
            LisaFiles changed = Open(volume.Write("Added.Text", Bytes(1000)));
            changed = Open(changed.Write("Added.Text", Bytes(1500), overwrite: true));
            changed.Read("added.text").Should().Equal(Bytes(1500));
            VolumeCheck.Check(changed).Should().HaveCount(faults.Length, name);
            changed.Delete("Added.Text");
            changed = Open(changed.Delete("Added.Text"));
            changed.List().Select(file => file.Name).Should().Equal(names, name);
            Free(changed).Should().Be(Free(volume), name);
        }

        disks.Should().Be(28);
        all.Should().Equal("LisaGuide (1984)(Apple).image: Block 289 and 11 more blocks are in use, but no file has them.");
    }

    /// <summary>
    ///  Files are written until the disk is full, read back, deleted and recovered, and nothing is ever wrong with it.
    /// </summary>
    [TestMethod]
    public void FilesFillTheDisk()
    {
        LisaFiles volume = Blank();
        volume.Name.Should().Be("Work");
        volume.Space.Should().Be(new VolumeSpace(FloppyFree, FloppyPages, Page, "blocks"));
        byte[] large = Bytes((300 * Page) + 7);
        volume = Reopen(volume.Write("Large.Obj", large));
        volume = Reopen(volume.Write("empty", []));

        // Each has a hint page.
        int left = FloppyFree - 302 - 1 - 1;
        volume.Invoking(each => each.Write("rest", Bytes((left * Page) + 1)))
            .Should().Throw<IOException>().WithMessage("*full*");

        byte[] rest = Bytes((left * Page) - 100);
        volume = Reopen(volume.Write("rest", rest));
        volume.Space?.Free.Should().Be(0);
        volume.List().Select(file => (file.Name, file.Type)).Should().Equal(("empty", ""), ("Large.Obj", "OBJ"), ("rest", ""));
        volume.Read("LARGE.OBJ").Should().Equal(large);
        volume.Read("empty").Should().BeEmpty();
        volume.Read("rest").Should().Equal(rest);

        volume = Reopen(volume.Delete("rest"));
        volume.Space?.Free.Should().Be(left + 1);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        (deleted.Path, deleted.Name, deleted.Length, deleted.Doubt).Should().Be(("rest", "rest", rest.Length, null));
        volume = Reopen(volume.Recover(deleted));
        volume.Read("rest").Should().Equal(rest);
        volume.Deleted().Should().BeEmpty();
    }

    /// <summary>
    ///  Catalogs hold files and other catalogs, the tree of names grows as they fill and shrinks again, and a catalog is
    ///  deleted once it is empty.
    /// </summary>
    [TestMethod]
    public void CatalogsGrow()
    {
        LisaFiles volume = Blank();
        volume = Reopen(volume.MakeDirectory("Sub"));
        volume = Reopen(volume.MakeDirectory("sub/Inner"));
        const int Most = 98;
        for (int number = 0; number < Most; number++)
        {
            volume = Reopen(volume.Write($"SUB/Inner/f{number}", [(byte)number]));
        }

        volume.List("Sub/Inner").Should().HaveCount(Most);
        volume = Reopen(volume.Rename("sub/inner/f7", "A/B".Replace('/', ':')));
        volume = Reopen(volume.Rename("sub/inner", "Other"));
        volume.List("sub/other")[0].Path.Should().Be("Sub/Other/A:B");
        volume.Read("sub/OTHER/a:b").Should().Equal(7);
        volume.Invoking(each => each.Delete("Sub")).Should().Throw<IOException>().WithMessage("*has files*");
        volume.Invoking(each => each.MakeDirectory("sub/other")).Should().Throw<IOException>().WithMessage("*already has*");
        volume.Invoking(each => each.Write("none/f", [1])).Should().Throw<FileNotFoundException>();
        volume.Map().Sectors.Count(use => use.Kind == SectorKind.Directory).Should().Be(4 * 5);

        foreach (MediaFile file in volume.List("Sub/Other")) { volume = Reopen(volume.Delete(file.Path)); }
        volume = Reopen(volume.Delete("Sub/Other"));
        volume = Reopen(volume.Delete("Sub"));
        volume.List().Should().BeEmpty();
        volume.Space?.Free.Should().Be(FloppyFree);
    }

    /// <summary>
    ///  The disk has as many files as it was made for, and no more.
    /// </summary>
    [TestMethod]
    public void NumbersRunOut()
    {
        LisaFiles volume = Blank();
        for (int number = 5; number <= 107; number++) { volume = Open(volume.Write($"f{number}", [])); }
        volume.Invoking(each => each.Write("more", [])).Should().Throw<IOException>().WithMessage("*as many files*");
        volume = Reopen(volume.Delete("f60"));
        Reopen(volume.Write("more", [1])).Read("more").Should().Equal(1);
    }

    /// <summary>
    ///  A locked file has its safety switch on, and is neither changed nor deleted until it is off.
    /// </summary>
    [TestMethod]
    public void TheSafetySwitchLocks()
    {
        LisaFiles volume = Blank();
        volume = Reopen(volume.Write("kept.text", Bytes(10), new() { Locked = true }));
        volume.List()[0].Locked.Should().BeTrue();
        volume.Invoking(each => each.Delete("kept.text")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("kept.text", "other")).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Reopen(volume.SetLocked("kept.text", locked: false));
        volume.List()[0].Locked.Should().BeFalse();
        Reopen(volume.Delete("kept.text")).List().Should().BeEmpty();
    }

    /// <summary>
    ///  A file takes what is free in several places when no one place is large enough, and up to 41 of them.
    /// </summary>
    [TestMethod]
    public void AFileCanBeInPieces()
    {
        LisaFiles volume = Blank();
        for (int number = 0; number < 90; number++) { volume = Open(volume.Write($"f{number}", Bytes(7 * Page))); }
        int free = Free(volume);
        volume = Open(volume.Write("rest", Bytes((free - 1) * Page)));
        for (int number = 0; number < 90; number += 2) { volume = Open(volume.Delete($"f{number}")); }
        volume = Reopen(volume.Write("pieces", Bytes(200 * Page)));
        volume.Read("pieces").Should().Equal(Bytes(200 * Page));
        volume = Reopen(volume.Delete("pieces"));
        volume.Invoking(each => each.Write("pieces", Bytes(312 * Page))).Should().Throw<IOException>().WithMessage("*too many places*");
    }

    /// <summary>
    ///  Only names that the Lisa takes are written, and a slash in one shows as a colon.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="fits">Whether it is taken.</param>
    /// <param name="near">The nearest that is.</param>
    [TestMethod]
    [DataRow("QP:Make.BackUp.TEXT", true, "QP:Make.BackUp.TEXT")]
    [DataRow("Résumé 1", true, "Résumé 1")]
    [DataRow("A-B.TEXT", false, "A_B.TEXT")]
    [DataRow("漢.TEXT", false, "_.TEXT")]
    [DataRow("A name that is longer than the 32.TEXT", false, "A name that is longer than.TEXT")]
    public void NamesFit(string name, bool fits, string near)
    {
        LisaFiles volume = Blank();
        volume.FitName(name).Should().Be(near);
        if (fits) { Reopen(volume.Write(name, [1])).List()[0].Name.Should().Be(name); }
        else { volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(); }
    }

    /// <summary>
    ///  A file's dates, tags and records are where the Workshop has them.
    /// </summary>
    [TestMethod]
    public void AFileHasTheWorkshopsRecords()
    {
        LisaFiles volume = Blank();
        volume.Clock = new FixedClock(new(1984, 1, 24, 10, 0, 0, TimeSpan.Zero));
        byte[] image = volume.Write("Paper.Text", Bytes(1000));
        DiskCopyImage disk = DiskCopyImage.Load(image);
        LisaFiles after = Reopen(image);
        after.List()[0].Modified.Should().Be(new DateTime(1984, 1, 24, 10, 0, 0));

        // The s-list, on page 2, has file 5's hint page, its first page and its length.
        ReadOnlySpan<byte> record = disk.Data.Slice(((Mddf + 2) * Page) + (5 * 14), 14);
        int hint = BinaryPrimitives.ReadInt32BigEndian(record);
        int first = BinaryPrimitives.ReadInt32BigEndian(record[4..]);
        BinaryPrimitives.ReadInt32BigEndian(record[8..]).Should().Be(1000);
        (hint, first).Should().Be((10, 77));
        Convert.ToHexString(disk.Tags.Slice((Mddf + hint) * 12, 12)).Should().Be("00000100FFFB000007FF07FF");
        Convert.ToHexString(disk.Tags.Slice((Mddf + first) * 12, 12)).Should().Be("0000000000050000804E07FF");
        Convert.ToHexString(disk.Tags.Slice((Mddf + first + 1) * 12, 12)).Should().Be("0000000000050001" + "7FFF404D");
    }

    /// <summary>
    ///  A hard disk's blocks, as the Lisa's driver places them, have tags of 20 bytes, whose checksums stay right.
    /// </summary>
    [TestMethod]
    public void AProFileKeepsItsChecksums()
    {
        TaggedBlockDevice drive = new(ProFileImage.FiveMegabyteBlocks, ProFileImage.TagSize);
        LisaDisk.Create(drive, "Hard", new DateTime(1984, 1, 24));
        LisaFiles volume = Hard(drive);
        volume.Space?.Total.Should().Be(ProFileImage.FiveMegabyteBlocks - 8 - 30);
        volume = Hard(volume.MakeDirectory("Folder"));
        volume = Hard(volume.Write("Folder/large", Bytes(100_000)));
        volume = Hard(volume.Write("Folder/large", Bytes(200_001), overwrite: true));
        volume.Read("folder/LARGE").Should().Equal(Bytes(200_001));
        volume = Hard(volume.WriteSector(5000, Bytes(Page)));
        volume.ReadSector(5000).Should().Equal(Bytes(Page));

        LisaFiles Hard(object from)
        {
            TaggedBlockDevice device = from as TaggedBlockDevice ?? ProFileImage.LoadRaw((byte[])from);
            for (uint block = 0; block < device.BlockCount; block++)
            {
                byte[] tags = new byte[ProFileImage.TagSize];
                byte[] data = new byte[Page];
                device.ReadTags(block, tags);
                device.ReadBlock(block, data);
                if ((tags[6] & 0x80) == 0) { continue; }
                tags.Concat(data).Aggregate((sum, value) => (byte)(sum ^ value)).Should().Be(0, $"block {block}");
            }

            LisaFiles read = LisaFiles.Read(device, "ProFile", ProFileImage.ToRawImage)?.Volumes[0].Should().BeOfType<LisaFiles>().Subject
                ?? throw new InvalidDataException();

            VolumeCheck.Check(read).Should().BeEmpty();
            return read;
        }
    }

    /// <summary>
    ///  Damage is reported, and what is left still reads.
    /// </summary>
    [TestMethod]
    public void DamageIsReported()
    {
        LisaFiles volume = Reopen(Blank().Write("one", Bytes(100)));
        byte[] image = volume.Write("two", Bytes(200));

        // The second file's hint page says that it has more runs than fit.
        const int Runs = 0x86;
        LisaFiles damaged = Open(volume.WriteSector(0, new byte[Page]));
        damaged = Open(Open(image).WriteSector(Mddf + 11, Changed(Open(image).ReadSector(Mddf + 11), Runs, 0xFF)));
        damaged.List().Select(file => file.Problem is null).Should().Equal(true, false);
        damaged.Read("one").Should().Equal(Bytes(100));
        damaged.Invoking(each => each.Read("two")).Should().Throw<InvalidDataException>();
        VolumeCheck.Check(damaged).Should().NotBeEmpty();
        Open(damaged.Delete("two")).List().Should().ContainSingle();

        // The catalog's only leaf says that it is an index.
        damaged = Open(Open(image).WriteSector(Mddf + 9, Changed(Open(image).ReadSector(Mddf + 9), Page - 2, 1)));
        damaged.Problems.Should().ContainMatch("*catalog*");
        damaged.Invoking(each => each.Write("three", [])).Should().Throw<InvalidDataException>();

        // An older version says so.
        byte[] older = Open(image).WriteSector(Mddf, Changed(Open(image).ReadSector(Mddf), 1, 14));
        MediaRecognizer.Read(older, ".dc42")[0].Notes.Should().ContainMatch("*version 14*");
    }

    /// <summary>
    ///  Two files with one number don't read until one is deleted, and a file whose hint page is another's too gets its own
    ///  without a change to the other.
    /// </summary>
    [TestMethod]
    public void WhatFilesShareComesApart()
    {
        LisaFiles whole = Reopen(Reopen(Blank().Write("one", Bytes(100))).Write("two", Bytes(200)));

        // The second file's number is in the catalog's first page, after the catalog's own record and the first file's.
        LisaFiles same = Open(whole.WriteSector(Mddf + 6, Changed(whole.ReadSector(Mddf + 6), 78 + 64 + 39, 5)));
        same.List().Select(file => file.Problem).Should().AllSatisfy(problem => problem.Should().Contain("has its number"));
        LisaFiles left = Open(same.Delete("two"));
        left.Read("one").Should().Equal(Bytes(100));

        // The first file's only page is the second's hint page.
        LisaFiles shared = Open(whole.WriteSector(Mddf + 10, Changed(whole.ReadSector(Mddf + 10), 0x8B, 11)));
        byte[] first = shared.Read("one");
        first.Should().NotEqual(Bytes(100));
        VolumeCheck.Check(shared).Should().Contain(fault => fault.Text.Contains("both have"));
        LisaFiles apart = Open(shared.Separate("two"));
        VolumeCheck.Check(apart).Should().NotContain(fault => fault.Text.Contains("both have"));
        apart.Read("one").Should().Equal(first);
        apart.Read("two").Should().Equal(Bytes(200));
    }

    /// <summary>
    ///  The largest hard disk keeps the MDDF's copy, and refuses a file that is longer than a page's place in it can say.
    /// </summary>
    [TestMethod]
    public void TheLargestDiskIsWhole()
    {
        byte[] image = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "lisa-hd"), ".image", "Large", kilobytes: 64 * 1024);
        LisaFiles volume = Drive(image);
        volume.Problems.Should().BeEmpty();
        const int Copy = 30 + 270;
        volume.ReadSector(Copy).AsSpan(0, 16).ToArray().Should().Equal(volume.ReadSector(30).AsSpan(0, 16).ToArray());
        volume.Map().Sectors[Copy].Kind.Should().Be(SectorKind.System);

        byte[] most = new byte[ushort.MaxValue * Page];
        most[^1] = 1;
        volume = Drive(volume.Write("most", most));
        volume.Read("most").AsSpan().SequenceEqual(most).Should().BeTrue();
        volume.Invoking(each => each.Write("more", new byte[most.Length + 1])).Should().Throw<IOException>().WithMessage("*32 MB*");

        // One whose image is cut short in its last group of blocks is not read as whole.
        MediaRecognizer.Read(image[..^(8 * ProFileImage.RawBlockSize)], ".image")[0].Volumes.Should().BeEmpty();

        static LisaFiles Drive(byte[] image) =>
            MediaRecognizer.Read(image, ".image")[0].Volumes.Should().ContainSingle().Which.Should().BeOfType<LisaFiles>().Subject;
    }

    /// <summary>
    ///  A file goes 32 catalogs deep, and no catalog is made in the last.
    /// </summary>
    [TestMethod]
    public void DeepCatalogsStop()
    {
        LisaFiles volume = Blank();
        string path = "";
        for (int depth = 0; depth < 32; depth++)
        {
            path = $"{path}/c".Trim('/');
            volume = Reopen(volume.MakeDirectory(path));
        }

        volume = Reopen(volume.Write($"{path}/file", [1]));
        volume.Invoking(each => each.MakeDirectory($"{path}/c")).Should().Throw<IOException>().WithMessage("*deep*");
    }

    /// <summary>
    ///  The Workshop's text is ProDOS's Pascal text too, by its type there and by the end of its name here.
    /// </summary>
    [TestMethod]
    public void TextGoesToProDosAndBack()
    {
        byte[] pages = PascalTextFile.Write("A line\n", trim: false);
        LisaFiles volume = Open(Blank().Write("Memo.Text", pages));
        ConvertedFile there = TextConversion.Between("Lisa", volume.List()[0], pages, "ProDOS", "Memo.Text") ?? throw new AssertFailedException("It has no type.");
        (there.Name, there.Type).Should().Be(("Memo.Text", "$03"));
        there.Contents.Should().Equal(pages);

        MediaFile typed = new("NOTES", "NOTES", "PTX", pages.Length, TypeCode: 3);
        ConvertedFile here = TextConversion.Between("ProDOS", typed, pages, "Lisa", "NOTES") ?? throw new AssertFailedException("It has no name.");
        here.Name.Should().Be("NOTES.TEXT");
        LisaFiles both = Open(volume.Write(here.Name, here.Contents));
        both.List().Select(file => file.Type).Should().Equal("TEXT", "TEXT");
        TextConversion.Between("Lisa", volume.List()[0], pages, "Apple Pascal", "Memo.Text").Should().BeNull();
    }

    private static byte[] Changed(byte[] bytes, int place, byte value)
    {
        bytes[place] = value;
        return bytes;
    }

    private static int Free(LisaFiles volume) => volume.Space?.Free ?? -1;

    private static LisaFiles Blank() =>
        Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "lisa"), ".dc42", "Work"));

    private static LisaFiles Open(byte[] image) =>
        MediaRecognizer.Read(image, ".dc42").Should().ContainSingle().Which.Volumes.Should().ContainSingle().Which.Should().BeOfType<LisaFiles>().Subject;

    private static LisaFiles Reopen(byte[] image)
    {
        LisaFiles volume = Open(image);
        VolumeCheck.Check(volume).Should().BeEmpty();
        return volume;
    }

    private static byte[] Bytes(int length)
    {
        byte[] bytes = new byte[length];
        new Random(length).NextBytes(bytes);
        return bytes;
    }
}
