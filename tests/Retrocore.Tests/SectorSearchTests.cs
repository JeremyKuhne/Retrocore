// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Text and bytes are found in all of a disk's sectors, and where a file goes on from one sector into its next.
/// </summary>
[TestClass]
public sealed class SectorSearchTests
{
    /// <summary>
    ///  Text is found in either case and with top bits set, and as an Apple II's screen has it only where asked for.
    /// </summary>
    [TestMethod]
    public void TextIsFoundAsItIsStored()
    {
        SectorSearch search = Text("Cat 1");
        byte[] bytes = [.. "..cat 1"u8, .. "CAT 1"u8.ToArray().Select(value => (byte)(value | 0x80)), 3, 1, 20, 0x20, 0x31, 0x43, 0x41, 0x54, 0x60, 0x71];
        search.Find(bytes, hasScreenCodes: false).Should().Equal(2, 7);
        search.Find(bytes, hasScreenCodes: true).Should().Equal(2, 7, 12, 17);
        SectorSearch.ForText("é").Should().BeNull();
    }

    /// <summary>
    ///  Bytes are found as they are, and none within the one before.
    /// </summary>
    [TestMethod]
    public void BytesAreFoundOnceEach()
    {
        SectorSearch.ForBytes([0x41, 0x41]).Find([0x41, 0x41, 0x41, 0x61, 0xC1, 0x41, 0x41], hasScreenCodes: true).Should().Equal(0, 5);
        SectorSearch.ForBytes([1, 2]).Find([1], hasScreenCodes: false).Should().BeEmpty();
    }

    /// <summary>
    ///  What goes on into a file's next sector is found once, in both, without the links that some disks have between.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">Its image's extension.</param>
    /// <param name="first">How many of the file's bytes its first sector has.</param>
    /// <param name="end">Where in a sector they end.</param>
    /// <param name="next">Where in the next sector they go on.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk", 252, 256, 0)]
    [DataRow("prodos", ".po", 512, 512, 0)]
    [DataRow("commodore", ".d64", 254, 256, 2)]
    [DataRow("atari", ".atr", 125, 125, 0)]
    public void AMatchGoesOnIntoTheNextSector(string id, string extension, int first, int end, int next)
    {
        byte[] contents = Encoding.ASCII.GetBytes(new string('.', 1200));
        "NEEDLE"u8.CopyTo(contents.AsSpan(first - 2));
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == id);
        IEditableVolume blank = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
        ISectorVolume volume = (ISectorVolume)Open(blank.Write(blank.FitName("FILE"), contents), extension);
        IReadOnlyList<SectorPart> parts = Text("needle")
            .FindOn(volume, volume.Map(), hasScreenCodes: false, most: 10)
            .Should().ContainSingle().Subject.Parts;

        parts.Select(part => part.Length).Should().Equal(2, 4);
        parts.Select(part => part.Offset).Should().Equal(end - 2, next);
        parts[0].Sector.Should().NotBe(parts[1].Sector);
    }

    /// <summary>
    ///  A deleted file's sectors are looked in too, no more are found than asked for, and it can be stopped.
    /// </summary>
    [TestMethod]
    public void EverySectorIsLookedIn()
    {
        IEditableVolume disk = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk"), ".dsk");
        disk = Open(disk.Write("FILE", Encoding.ASCII.GetBytes(string.Concat(Enumerable.Repeat("LOST....", 100)))), ".dsk");
        ISectorVolume volume = (ISectorVolume)Open(disk.Delete("FILE"), ".dsk");
        volume.List().Should().BeEmpty();
        Text("LOST").FindOn(volume, volume.Map(), hasScreenCodes: false, most: 1000).Should().HaveCount(100);
        Text("LOST").FindOn(volume, volume.Map(), hasScreenCodes: false, most: 7).Should().HaveCount(7);
        FluentActions.Invoking(() => Text("LOST").FindOn(volume, volume.Map(), hasScreenCodes: false, most: 7, new(canceled: true)))
            .Should().Throw<OperationCanceledException>();
    }

    private static SectorSearch Text(string text) =>
        SectorSearch.ForText(text) ?? throw new ArgumentException("Not ASCII.", nameof(text));

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
