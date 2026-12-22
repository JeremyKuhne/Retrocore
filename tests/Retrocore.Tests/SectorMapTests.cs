// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  A volume's map gives each sector to the file that has it, and a sector changes alone.
/// </summary>
[TestClass]
public sealed class SectorMapTests
{
    /// <summary>
    ///  On every kind of disk, the sectors that no file has are as many as the volume's free room, a file's sectors hold
    ///  its contents, and one written changes nothing else.
    /// </summary>
    [TestMethod]
    public void EveryKindIsMapped()
    {
        byte[] contents = new byte[9000];
        new Random(7).NextBytes(contents);
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            IEditableVolume volume = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
            string other = volume.FitName("OTHER");
            string name = volume.FitName("HELLO");
            volume = Open(volume.Write(other, contents.AsSpan(0, 5000)), extension);
            volume = Open(volume.Write(name, contents), extension);
            volume = Open(volume.Delete(other), extension);

            ISectorVolume sectors = volume.Should().BeAssignableTo<ISectorVolume>(kind.Id).Subject;
            SectorMap map = sectors.Map();
            map.Sectors.Where(use => use.Problem is not null).Should().BeEmpty(kind.Id);
            map.Sectors.Count(use => use.Kind == SectorKind.Free).Should().Be(FreeSectors(volume, map), kind.Id);
            map.Sectors.Should().Contain(use => use.Kind == SectorKind.Directory || use.Files.Contains("DIR/SYS"), kind.Id);

            int[] places = [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains(name))];
            places.Length.Should().BeGreaterThanOrEqualTo(contents.Length / map.Size, kind.Id);
            int place = places.First(index => Holds(contents, sectors.ReadSector(index)));
            byte[] changed = [.. sectors.ReadSector(place).Select(value => (byte)~value)];
            IEditableVolume after = Open(sectors.WriteSector(place, changed), extension);
            ((ISectorVolume)after).ReadSector(place).Should().Equal(changed, kind.Id);
            after.Read(name).Zip(volume.Read(name)).Count(pair => pair.First != pair.Second).Should().Be(map.Size, kind.Id);
            for (int index = 0; index < map.Sectors.Count; index++)
            {
                if (index != place)
                {
                    ((ISectorVolume)after).ReadSector(index).Should().Equal(sectors.ReadSector(index));
                }
            }
        }
    }

    /// <summary>
    ///  A directory's blocks and its files' are given to their paths, and an index block to its file.
    /// </summary>
    [TestMethod]
    public void ProDosDirectoriesHaveTheirBlocks()
    {
        ProDosVolume volume = (ProDosVolume)Open(NewImage.Create(Kind("prodos"), ".po", "WORK"), ".po");
        volume = (ProDosVolume)Open(volume.MakeDirectory("SUB"), ".po");
        volume = (ProDosVolume)Open(volume.Write("SUB/FILE", [.. Enumerable.Repeat((byte)1, 1000)]), ".po");
        SectorMap map = volume.Map();
        map.Sectors.Count(use => use.Files.Contains("SUB")).Should().Be(1);
        map.Sectors.Count(use => use.Files.Contains("SUB/FILE")).Should().Be(3);
        map.NameOf(7).Should().Be("block 7");
        map.Sectors[0].Kind.Should().Be(SectorKind.System);
    }

    /// <summary>
    ///  Damage shows where it is, and the sector can be mended.
    /// </summary>
    [TestMethod]
    public void DamageShows()
    {
        IEditableVolume volume = Open(NewImage.Create(Kind("dos33"), ".dsk"), ".dsk");
        volume = Open(volume.Write("ONE", [1]), ".dsk");
        volume = Open(volume.Write("TWO", [2]), ".dsk");
        ISectorVolume sectors = (ISectorVolume)volume;
        SectorMap map = sectors.Map();
        int one = List("ONE");
        int two = List("TWO");

        // TWO's list names ONE's sector.
        byte[] list = sectors.ReadSector(two);
        sectors.ReadSector(one).AsSpan(12, 2).CopyTo(list.AsSpan(12));
        ISectorVolume damaged = (ISectorVolume)Open(sectors.WriteSector(two, list), ".dsk");
        SectorMap shown = damaged.Map();
        SectorUse use = shown.Sectors.Should().ContainSingle(use => use.Files.Count > 1).Subject;
        use.Files.Should().Equal("ONE", "TWO");
        shown.Sectors.Count(sector => sector is { Kind: SectorKind.Used, Files.Count: 0 }).Should().Be(1);
        damaged.WriteSector(two, sectors.ReadSector(two)).Should().Equal(sectors.WriteSector(one, sectors.ReadSector(one)));

        // The catalog's own list of what is free says that the file's sector is.
        int table = 17 * 16;
        byte[] free = sectors.ReadSector(table);
        free.AsSpan(0x38).Fill(0xFF);
        ((ISectorVolume)Open(sectors.WriteSector(table, free), ".dsk")).Map().Sectors[one].Problem.Should().Contain("free");

        int List(string file) => Enumerable.Range(0, map.Sectors.Count)
            .First(index => map.Sectors[index].Files.Contains(file) && sectors.ReadSector(index)[12] != 0);
    }

    /// <summary>
    ///  Only a whole sector that the volume has is written.
    /// </summary>
    [TestMethod]
    public void OtherSectorsAreRefused()
    {
        ISectorVolume volume = (ISectorVolume)Open(NewImage.Create(Kind("dos33"), ".dsk"), ".dsk");
        volume.Invoking(sectors => sectors.WriteSector(0, [1])).Should().Throw<ArgumentException>();
        volume.Invoking(sectors => sectors.WriteSector(560, new byte[256])).Should().Throw<ArgumentOutOfRangeException>();
        volume.Invoking(sectors => sectors.ReadSector(-1)).Should().Throw<ArgumentOutOfRangeException>();
    }

    // The volume's free room in its sectors.
    private static int FreeSectors(IEditableVolume volume, SectorMap map) =>
        volume.Space is { } space ? (int)((long)space.Free * space.UnitBytes / map.Size) : -1;

    private static bool Holds(ReadOnlySpan<byte> contents, ReadOnlySpan<byte> sector) => contents.IndexOf(sector) >= 0;

    private static NewImageKind Kind(string id) => NewImage.Kinds.First(kind => kind.Id == id);

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
