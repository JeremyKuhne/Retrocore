// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Raw-format regressions for the shared JV3 and DMK sector patchers.
/// </summary>
[TestClass]
public sealed class FloppyPatchTests
{
    /// <summary>
    ///  Sized free JV3 entries own data before live entries; a trailer after the last live entry stays opaque.
    /// </summary>
    [TestMethod]
    public void Jv3HolesAndTrailerArePreserved()
    {
        (byte[] image, int first, int second, int trailer) = FloppyPatchFixtures.Jv3Sparse();
        FloppyDisk disk = Jv3Format.Read(image);
        disk.Track(0, 0).Select(sector => sector.Sector).Should().Equal(1, 2);
        disk.Track(0, 0)[0].Data[0].Should().Be(0);
        disk.Track(0, 0)[1].Data[0].Should().Be(0);
        FloppySector target = disk.Track(0, 0)[1];
        byte[] data = target.Data.ToArray();
        data[0] = 0xA5;
        disk.Write(target, data, target.DataAddressMark);
        byte[] patched = Jv3Format.Patch(disk, image);
        patched[..3].Should().Equal(0xFF, 0xFF, 0xFF);
        patched[13..15].Should().Equal(0xA5, 0x5A);
        patched.AsSpan(FloppyPatchFixtures.Jv3TableSize, 256).ToArray().Should().OnlyContain(value => value == 0xCC);
        patched.AsSpan(first + 128, 128).ToArray().Should().OnlyContain(value => value == 0xDD);
        patched[first].Should().Be(0);
        patched[second].Should().Be(0xA5);
        patched[trailer..].Should().Equal(image[trailer..]);
    }

    /// <summary>
    ///  A second JV3 table follows all first-table slots, including a free slot's data.
    /// </summary>
    /// <param name="hole">Whether the first table has a free slot.</param>
    /// <param name="count">The number of live sectors across both tables.</param>
    [TestMethod]
    [DataRow(false, 2902)]
    [DataRow(true, 2901)]
    public void Jv3ContinuationFollowsAllFirstTableSlots(bool hole, int count)
    {
        (byte[] image, int data) = FloppyPatchFixtures.Jv3Continuation(hole);
        FloppyDisk disk = Jv3Format.Read(image);
        disk.Tracks().Sum(track => track.Sectors.Count).Should().Be(count);
        FloppySector target = disk.Track(100, 0).Single();
        byte[] changed = target.Data.ToArray();
        changed[0] = 0xA5;
        disk.Write(target, changed, target.DataAddressMark);
        byte[] patched = Jv3Format.Patch(disk, image);
        patched[data].Should().Be(0xA5);
        patched[^3..].Should().Equal(0xA5, 0xA5, 0xA5);
        if (hole) { patched[FloppyPatchFixtures.Jv3TableSize + (1000 * 128)].Should().Be(0xCC); }
    }

    /// <summary>
    ///  Free JV3 flags use their own size encoding before a live sector.
    /// </summary>
    /// <param name="flags">The free entry's flags.</param>
    /// <param name="size">Its data size.</param>
    [TestMethod]
    [DataRow((byte)0xFC, 512)]
    [DataRow((byte)0xFD, 1024)]
    [DataRow((byte)0xFE, 128)]
    [DataRow((byte)0xFF, 256)]
    public void Jv3FreeEntrySizesOffsetTheNextSector(byte flags, int size)
    {
        (byte[] image, int data) = FloppyPatchFixtures.Jv3FreeSize(flags, size);
        FloppyDisk disk = Jv3Format.Read(image);
        FloppySector target = disk.Track(0, 0).Single();
        target.Data[0].Should().Be(0x42);
        byte[] changed = target.Data.ToArray();
        changed[0] = 0xA5;
        disk.Write(target, changed, target.DataAddressMark);
        Jv3Format.Patch(disk, image)[data].Should().Be(0xA5);
    }

    /// <summary>
    ///  Duplicate JV3 sector identities are rejected instead of patching the first match.
    /// </summary>
    [TestMethod]
    public void Jv3DuplicateSectorIsAmbiguous()
    {
        byte[] image = FloppyPatchFixtures.Jv3Duplicate();
        FloppyDisk disk = Jv3Format.Read(image);
        disk.Track(0, 0).Should().HaveCount(2);
        FluentActions.Invoking(() => Jv3Format.Patch(disk, image))
            .Should().Throw<InvalidDataException>().WithMessage("*ambiguous*");
    }

    /// <summary>
    ///  DMK patches only changed fields and preserves gaps and trailers.
    /// </summary>
    [TestMethod]
    public void DmkPatchPreservesRawMetadata()
    {
        (byte[] image, int data, int crc) = FloppyPatchFixtures.Dmk();
        FloppyDisk disk = DmkFormat.Read(image);
        FloppySector target = disk.Track(0, 0).Single();
        byte[] changed = target.Data.ToArray();
        changed[0] = 0xA5;
        disk.Write(target, changed, target.DataAddressMark);
        byte[] patched = DmkFormat.Patch(disk, image);
        patched[data].Should().Be(0xA5);
        patched[crc].Should().Be((byte)(FloppyPatchFixtures.DmkCrc(0xFB, changed) >> 8));
        patched[crc + 1].Should().Be((byte)FloppyPatchFixtures.DmkCrc(0xFB, changed));
        patched[16 + 137].Should().Be(0xA5);
        patched[^3..].Should().Equal(image[^3..]);
    }

    /// <summary>
    ///  DMK rejects a sector whose CRC is cut short, even when its data bytes are present.
    /// </summary>
    [TestMethod]
    public void DmkRejectsTruncatedCrc()
    {
        (byte[] image, _, _) = FloppyPatchFixtures.Dmk(truncatedCrc: true);
        FloppyDisk disk = DmkFormat.Read(image);
        disk.Track(0, 0).Should().ContainSingle();
        FluentActions.Invoking(() => DmkFormat.Patch(disk, image))
            .Should().Throw<InvalidDataException>().WithMessage("*truncated CRC*");
    }

    /// <summary>
    ///  Duplicate DMK sector identities are rejected instead of patching by position.
    /// </summary>
    [TestMethod]
    public void DmkDuplicateSectorIsAmbiguous()
    {
        (byte[] image, _, _) = FloppyPatchFixtures.Dmk(duplicate: true);
        FloppyDisk disk = DmkFormat.Read(image);
        disk.Track(0, 0).Should().HaveCount(2);
        FluentActions.Invoking(() => DmkFormat.Patch(disk, image))
            .Should().Throw<InvalidDataException>().WithMessage("*ambiguous*");
    }
}
