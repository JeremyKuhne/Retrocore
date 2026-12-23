// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Comparing two volumes finds each thing that differs, and nothing else.
/// </summary>
[TestClass]
public sealed class VolumeComparisonTests
{
    /// <summary>
    ///  Each change to a disk of each system shows as what it is.
    /// </summary>
    [TestMethod]
    public void EachChangeShows()
    {
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            IEditableVolume made = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);

            // An Acorn's path has the directory too.
            string root = kind.Id == "acorn" ? "$." : "";
            (string one, string two, string three) = (root + made.FitName("ONE"), root + made.FitName("TWO"), root + made.FitName("THREE"));
            made = Open(made.Write(one, Contents(600, seed: 1)), extension);
            made = Open(made.Write(two, Contents(700, seed: 2)), extension);
            VolumeComparison same = VolumeComparison.Compare(made, Open(made.Write(one, made.Read(one), overwrite: true), extension));
            same.Files.Should().BeEmpty(kind.Id);
            VolumeComparison.Compare(made, made).IsSame.Should().BeTrue(kind.Id);

            byte[] changed = made.Read(two);
            changed[0x21] ^= 1;
            changed[0x30] ^= 1;
            FileDifference difference = Only(made, Open(made.Write(two, changed, overwrite: true), extension));
            difference.Kind.Should().Be(FileDifferenceKind.Changed, kind.Id);
            difference.Path.Should().Be(two);
            difference.Text.Should().StartWith("2 of its ").And.Contain("the first at $0021.");

            IEditableVolume gone = Open(made.Delete(one), extension);
            Only(made, gone).Kind.Should().Be(FileDifferenceKind.OnlyFirst);
            difference = Only(gone, made);
            (difference.Kind, difference.Path).Should().Be((FileDifferenceKind.OnlySecond, one));

            difference = Only(made, Open(made.Rename(two, three), extension));
            (difference.Kind, difference.First?.Path, difference.Second?.Path).Should().Be((FileDifferenceKind.Renamed, two, three), kind.Id);
        }

        static FileDifference Only(IMediaVolume first, IMediaVolume second) =>
            VolumeComparison.Compare(first, second).Files.Should().ContainSingle(first.FileSystem).Subject;
    }

    /// <summary>
    ///  A sector that no file has shows as whose it is, and so does one of a file that reads the same.
    /// </summary>
    [TestMethod]
    public void SectorsBesidesTheFilesShow()
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == "dos33");
        IEditableVolume made = Open(NewImage.Create(kind, ".dsk"), ".dsk");
        made = Open(made.Write("ONE", Contents(600, seed: 1)), ".dsk");
        ISectorVolume sectors = (ISectorVolume)made;
        SectorMap map = sectors.Map();
        int free = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Kind == SectorKind.Free);
        VolumeComparison comparison = VolumeComparison.Compare(made, Open(sectors.WriteSector(free, Contents(256, seed: 3)), ".dsk"));
        comparison.Files.Should().BeEmpty();
        comparison.Rest.Should().Equal($"1 sector with no file, free on both, differs: {map.NameOf(free)}.");
        (comparison.Same, comparison.NotCompared.Count, comparison.IsSame).Should().Be((1, 0, false));

        // The end of a file's last sector is not the file's.
        int last = map.Sectors.Index().Last(use => use.Item.Files.Count == 1 && sectors.ReadSector(use.Index)[255] == 0 && sectors.ReadSector(use.Index)[0] != 0).Index;
        byte[] contents = sectors.ReadSector(last);
        contents[255] = 1;
        comparison = VolumeComparison.Compare(made, Open(sectors.WriteSector(last, contents), ".dsk"));
        comparison.Files.Should().BeEmpty();
        comparison.Rest.Should().ContainSingle().Which.Should().Contain("of files that read the same");
    }

    /// <summary>
    ///  The files of a subdirectory are compared, and its own blocks are the directory's.
    /// </summary>
    [TestMethod]
    public void SubdirectoriesAreCompared()
    {
        IEditableVolume made = Made("prodos");
        made = Open(((IDirectoryVolume)made).MakeDirectory("SUB"), ".po");
        IEditableVolume more = Open(made.Write("SUB/ONE", Contents(600, seed: 1)), ".po");
        VolumeComparison comparison = VolumeComparison.Compare(made, more);
        FileDifference difference = comparison.Files.Should().ContainSingle().Subject;
        difference.Path.Should().Be("SUB/ONE");
        comparison.Rest.Should().ContainSingle().Which.Should().Contain("of the directory");
        comparison.NotCompared.Should().BeEmpty();

        // The files of a directory that does not read say nothing on the other disk, and nor do its blocks.
        byte[] damaged = more.Write("TWO", Contents(600, seed: 2));
        IEditableVolume whole = Open(damaged, ".po");
        ISectorVolume sectors = (ISectorVolume)whole;
        int key = sectors.Map().Sectors.Index().First(use => use.Item.Files.Contains("SUB")).Index;
        byte[] header = sectors.ReadSector(key);
        header[0x23] = 0;
        IEditableVolume closed = Open(sectors.WriteSector(key, header), ".po");
        comparison = VolumeComparison.Compare(closed, whole);
        difference = comparison.Files.Should().ContainSingle().Subject;
        (difference.Path, difference.Kind).Should().Be(("SUB", FileDifferenceKind.Changed));
        difference.Text.Should().StartWith("What is in it does not read on the first.");
        comparison.NotCompared.Should().ContainSingle().Which.Should().StartWith("What is in SUB is not compared");
        VolumeComparison.Compare(closed, closed).IsSame.Should().BeTrue();

        // A block of a file there that differs is not said to be of one that reads the same.
        ISectorVolume changed = (ISectorVolume)Open(whole.Write("SUB/ONE", Contents(600, seed: 4), overwrite: true), ".po");
        VolumeComparison.Compare(closed, changed).Rest.Should().NotContain(text => text.Contains("read the same", StringComparison.Ordinal));
    }

    /// <summary>
    ///  What is wrong with a file that still reads differs too, and a file that reads on neither disk is not compared.
    /// </summary>
    [TestMethod]
    public void ProblemsAreCompared()
    {
        byte[] image = MediaExplorerFixtures.D64(errors: false);
        IMediaVolume whole = MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
        Span<byte> type = MediaExplorerFixtures.D64Sector(image, 18, 1).Slice(2, 1);
        type[0] &= 0x7F;
        IMediaVolume unclosed = MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
        VolumeComparison comparison = VolumeComparison.Compare(whole, unclosed);
        FileDifference difference = comparison.Files.Should().ContainSingle().Subject;
        (difference.Path, difference.Kind).Should().Be(("OLD", FileDifferenceKind.Changed));
        difference.Text.Should().StartWith("On the second: It was never closed");

        // A chain that goes off the disk does not read.
        MediaExplorerFixtures.D64Sector(image, 17, 0)[0] = 99;
        IMediaVolume damaged = MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
        VolumeComparison.Compare(whole, damaged).Files.Should().ContainSingle().Which.Text.Should().StartWith("It does not read on the second.");
        comparison = VolumeComparison.Compare(damaged, damaged);
        (comparison.IsSame, comparison.Same).Should().Be((true, 1));
        comparison.NotCompared.Should().Contain("OLD reads on neither.");
        MediaExplorerFixtures.D64Sector(image, 17, 0)[1] = 5;
        IMediaVolume other = MediaRecognizer.Read(image, ".d64")[0].Volumes[0];
        VolumeComparison.Compare(damaged, other).IsSame.Should().BeTrue();
        comparison.Summary.Should().StartWith("1 file is the same. OLD reads on neither.");
    }

    /// <summary>
    ///  Two systems' files are compared by what is in them, under the names that each system takes.
    /// </summary>
    [TestMethod]
    public void SystemsAreCompared()
    {
        IEditableVolume ldos = Made("ldos");
        IEditableVolume cpm = Made("cpm-softcard");
        byte[] text = Contents(256, seed: 1);
        ldos = Open(ldos.Write("READ/TXT", text), ".jv3");
        cpm = Open(cpm.Write("READ.TXT", text), ".dsk");
        foreach (VolumeComparison comparison in (VolumeComparison[])[VolumeComparison.Compare(ldos, cpm), VolumeComparison.Compare(cpm, ldos)])
        {
            comparison.Files.Select(file => file.Path).Should().Equal("BOOT/SYS");
            comparison.Same.Should().Be(1);
            comparison.NotCompared.Should().ContainSingle().Which.Should().Contain("of two systems");
        }
    }

    private static IEditableVolume Made(string id)
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == id);
        return Open(NewImage.Create(kind, kind.Extensions[0], kind.LongestName == 0 ? null : "WORK"), kind.Extensions[0]);
    }

    private static IEditableVolume Open(byte[] image, string extension) => (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];

    private static byte[] Contents(int length, int seed)
    {
        byte[] contents = new byte[length];
        new Random(seed).NextBytes(contents);
        return contents;
    }
}
