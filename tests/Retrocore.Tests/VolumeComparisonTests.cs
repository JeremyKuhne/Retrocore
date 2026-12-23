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
            (string one, string two, string three) = (made.FitName("ONE"), made.FitName("TWO"), made.FitName("THREE"));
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
    ///  A sector that no file has shows as whose it is, and one of a file that differs does not show again.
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
        (comparison.Same, comparison.Limit, comparison.IsSame).Should().Be((1, null, false));

        // The end of a file's last sector is not the file's.
        int last = map.Sectors.Index().Last(use => use.Item.Files.Count == 1 && sectors.ReadSector(use.Index)[255] == 0 && sectors.ReadSector(use.Index)[0] != 0).Index;
        byte[] contents = sectors.ReadSector(last);
        contents[255] = 1;
        comparison = VolumeComparison.Compare(made, Open(sectors.WriteSector(last, contents), ".dsk"));
        comparison.Files.Should().BeEmpty();
        comparison.Rest.Should().ContainSingle().Which.Should().Contain("of files that read the same");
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
            comparison.Limit.Should().Contain("laid out differently");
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
