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
    ///  Free JV3 entries do not consume data, and a nonfull table ends before a trailer that looks like a table.
    /// </summary>
    [TestMethod]
    public void Jv3HolesAndTrailerArePreserved()
    {
        (byte[] image, int first, int second, int trailer) = FloppyPatchFixtures.Jv3Sparse();
        FloppyDisk disk = Jv3Format.Read(image);
        disk.Track(0, 0).Select(sector => sector.Sector).Should().Equal(1, 2);
        FloppySector target = disk.Track(0, 0)[1];
        byte[] data = target.Data.ToArray();
        data[0] = 0xA5;
        disk.Write(target, data, target.DataAddressMark);
        byte[] patched = Jv3Format.Patch(disk, image);
        patched[1..3].Should().Equal(0xA5, 0x5A);
        patched[first].Should().Be(0);
        patched[second].Should().Be(0xA5);
        patched[trailer..].Should().Equal(image[trailer..]);
    }

    /// <summary>
    ///  A second JV3 table is read only after a full first table, and its data offset is correct.
    /// </summary>
    [TestMethod]
    public void Jv3ContinuationRequiresAFullTable()
    {
        (byte[] image, int data) = FloppyPatchFixtures.Jv3Continuation();
        FloppyDisk disk = Jv3Format.Read(image);
        disk.Tracks().Sum(track => track.Sectors.Count).Should().Be(2902);
        FloppySector target = disk.Track(100, 0).Single();
        byte[] changed = target.Data.ToArray();
        changed[0] = 0xA5;
        disk.Write(target, changed, target.DataAddressMark);
        byte[] patched = Jv3Format.Patch(disk, image);
        patched[data].Should().Be(0xA5);
        patched[^3..].Should().Equal(0xA5, 0xA5, 0xA5);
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
