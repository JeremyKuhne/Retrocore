// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of the Pascal area that Apple's Pascal ProFile Manager made on a ProDOS volume. Its layout is that of Apple's
///  ProDOS 8 Technical Note 25.
/// </summary>
[TestClass]
public sealed class ProDosPascalAreaTests
{
    private const int BlockSize = 512;
    private const int Blocks = 1600;
    private const int Area = Blocks - 2 - 600;
    private const int First = Area + 2;
    private const int Second = First + 300;

    /// <summary>
    ///  The area's volumes are beside the ProDOS one. A file changed on one is in the area's blocks, and all else stays.
    /// </summary>
    [TestMethod]
    public void VolumesInTheAreaOpen()
    {
        byte[] image = Image();
        MediaReading reading = MediaRecognizer.Read(image, ".po").Should().ContainSingle().Subject;
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Select(volume => volume.Problems.Count).Should().Equal(0, 0, 1);
        reading.Volumes[2].Problems.Should().ContainSingle().Which.Should().Match("*write-protected*");
        reading.Volumes.Select(volume => (volume.FileSystem, volume.Name))
            .Should().Equal(("ProDOS", "WORK"), ("Apple Pascal", "ONE"), ("Apple Pascal", "TWO"));

        reading.Volumes[2].Should().NotBeAssignableTo<IEditableVolume>();
        byte[] changed = ((IEditableVolume)reading.Volumes[1]).Write("NOTE.DATA", "Hi"u8);
        IMediaVolume volume = MediaRecognizer.Read(changed, ".po").Single().Volumes[1];
        volume.Read("NOTE.DATA").AsSpan(0, 2).ToArray().Should().Equal("Hi"u8.ToArray());
        int[] blocks = [.. Enumerable.Range(0, Blocks).Where(block => !Block(image, block).SequenceEqual(Block(changed, block)))];
        blocks.Should().NotBeEmpty().And.OnlyContain(block => block >= First && block < Second);
    }

    /// <summary>
    ///  Files on the ProDOS volume change, in blocks that are not the area's even where the bitmap has those as free, and
    ///  the area's own entry does not.
    /// </summary>
    [TestMethod]
    public void TheProDosVolumeChangesAroundTheArea()
    {
        byte[] image = Image();
        ProDosVolume volume = ProDosVolume.Read(image);
        MediaFile area = volume.List().Single(file => file.Name == "PASCAL.AREA");
        (area.Problem, area.Length, area.Sectors).Should().Be((null, 602 * BlockSize, 602));
        volume.KnowsEveryFile(exactly: true).Should().BeTrue();
        volume.Map().Sectors.Count(sector => sector.Files.Contains("PASCAL.AREA")).Should().Be(602);

        byte[] fill = new byte[(Area - 60) * BlockSize];
        fill.AsSpan().Fill(0xAA);
        byte[] changed = volume.Write("BIG", fill);
        changed.AsSpan(Area * BlockSize, 602 * BlockSize).SequenceEqual(image.AsSpan(Area * BlockSize, 602 * BlockSize)).Should().BeTrue();
        volume = ProDosVolume.Read(changed);
        FluentActions.Invoking(() => volume.Write("MORE", new byte[100 * BlockSize])).Should().Throw<IOException>();
        ProDosVolume.Read(volume.Delete("BIG")).KnowsEveryFile(exactly: true).Should().BeTrue();

        // Its bytes can be read and compared.
        volume.Read("PASCAL.AREA").Should().Equal(image.AsSpan(Area * BlockSize, 602 * BlockSize).ToArray());
        foreach (Action act in (Action[])
        [
            () => volume.Delete("PASCAL.AREA"),
            () => volume.Rename("PASCAL.AREA", "OTHER"),
            () => volume.Write("PASCAL.AREA", [1], overwrite: true),
            () => volume.SetLocked("PASCAL.AREA", locked: false)
        ])
        {
            act.Should().Throw<NotSupportedException>().WithMessage("*Pascal ProFile Manager*");
        }
    }

    /// <summary>
    ///  Volumes that the area's directory puts outside it, or that have no directory, are said and left out, as is an area
    ///  that has no directory itself.
    /// </summary>
    [TestMethod]
    public void DamagedAreasAreSaid()
    {
        byte[] image = Image();
        Span<byte> directory = Block(image, Area);
        MediaExplorerFixtures.Word(directory, 8, Area + 1);
        MediaExplorerFixtures.Word(directory, 18, 299);
        MediaReading reading = MediaRecognizer.Read(image, ".po").Single();
        reading.Volumes.Should().ContainSingle();
        reading.Notes.Should().Equal("Pascal volume 1 is not in the Pascal area.", "Pascal volume 2 has no Pascal directory of its size.");

        directory[5] = (byte)'X';
        reading = MediaRecognizer.Read(image, ".po").Single();
        reading.Volumes.Should().ContainSingle();
        reading.Notes.Should().ContainSingle().Which.Should().Match("*does not open*without*directory*");
        FluentActions.Invoking(() => ProDosVolume.Read(image).Write("NEW", [1])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A volume whose blocks are another's too, or a file's, is only read. One whose directory says a smaller size opens.
    /// </summary>
    [TestMethod]
    public void SharedBlocksAreNotChanged()
    {
        byte[] image = Image();
        Span<byte> directory = Block(image, Area);
        directory[(2 * 8) + 5] = 0;
        MediaExplorerFixtures.Word(Block(image, Second + 2), 14, 280);
        MediaReading reading = MediaRecognizer.Read(image, ".po").Single();
        reading.Notes.Should().BeEmpty();
        reading.Volumes[2].Should().BeAssignableTo<IEditableVolume>().Which.Space?.Total.Should().Be(280);

        MediaExplorerFixtures.Word(directory, 10, 301);
        MediaExplorerFixtures.Word(Block(image, First + 2), 14, 301);
        ReadOnly("*another Pascal volume*");

        image = Image();
        MediaExplorerFixtures.Word(Block(image, 2).Slice(4 + (2 * 0x27), 0x27), 0x11, First + 100);
        ReadOnly($"*{First + 100}*shared*another file*");

        void ReadOnly(string problem)
        {
            foreach (IMediaVolume volume in MediaRecognizer.Read(image, ".po").Single().Volumes.Skip(1))
            {
                volume.Should().NotBeAssignableTo<IEditableVolume>();
                if (volume.Name == "ONE") { volume.Problems.Should().ContainSingle().Which.Should().Match(problem); }
            }
        }
    }

    // A ProDOS volume whose last 602 blocks are an area: its directory's two, and two volumes of 300, the second
    // write-protected.
    private static byte[] Image()
    {
        byte[] image = MediaExplorerFixtures.ProDos(Blocks);
        Span<byte> root = Block(image, 2);
        MediaExplorerFixtures.Entry(root.Slice(4 + (3 * 0x27), 0x27), "PASCAL.AREA", 4, Area, 602, 0, 0xEF, 0, 0);
        root.Slice(4 + (3 * 0x27) + 0x15, 3).Clear();
        MediaExplorerFixtures.Word(root, 0x25, 3);
        Span<byte> directory = Block(image, Area);
        MediaExplorerFixtures.Word(directory, 0, 602);
        MediaExplorerFixtures.Word(directory, 2, 2);
        "\u0003PPM"u8.CopyTo(directory[4..]);
        Volume(1, First, "ONE");
        Volume(2, Second, "TWO");
        directory[(2 * 8) + 5] = 0x80;
        return image;

        void Volume(int number, int start, string name)
        {
            Span<byte> entry = Block(image, Area).Slice(number * 8, 8);
            MediaExplorerFixtures.Word(entry, 0, start);
            MediaExplorerFixtures.Word(entry, 2, 300);
            byte[] own = new byte[300 * BlockSize];
            PascalVolume.Format(own, name, proDosOrder: true, mostFirst: false);
            own.CopyTo(image, start * BlockSize);
        }
    }

    private static Span<byte> Block(byte[] image, int block) => image.AsSpan(block * BlockSize, BlockSize);
}
