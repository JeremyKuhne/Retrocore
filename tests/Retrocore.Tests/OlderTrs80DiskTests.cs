// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Disks of the Model I's TRSDOS 2 and NEWDOS/80 read and change, whatever the size of their lumps.
/// </summary>
[TestClass]
public sealed class OlderTrs80DiskTests
{
    /// <summary>
    ///  Files that are written read back, on tracks that are not whole lumps too, until the disk is full.
    /// </summary>
    /// <param name="cylinders">The disk's tracks.</param>
    /// <param name="sectors">The sectors on each.</param>
    /// <param name="granules">The granules in a lump.</param>
    /// <param name="directory">The directory's lump.</param>
    /// <param name="length">The directory's granules.</param>
    [TestMethod]
    [DataRow(35, 10, 2, 17, 2)]
    [DataRow(40, 18, 2, 17, 2)]
    [DataRow(80, 18, 2, 50, 4)]
    [DataRow(40, 18, 8, 9, 6)]
    [DataRow(35, 18, 8, 9, 2)]
    [DataRow(77, 17, 3, 17, 6)]
    public void ChangesReadBack(int cylinders, int sectors, int granules, int directory, int length)
    {
        IEditableVolume volume = Open(Make(cylinders, sectors, granules, directory, length));
        volume.FileSystem.Should().Be("TRSDOS 2 or NEWDOS/80");
        volume.Name.Should().Be("OLDER");
        int total = cylinders * sectors / 5;
        volume.Space.Should().Be(new VolumeSpace(total - length - 1, total, 5 * 256, "granules"));
        VolumeCheck.Check(volume).Should().BeEmpty();
        Dictionary<string, byte[]> files = [];
        Random random = new(5);
        for (int file = 0; volume.Space is { Free: > 12 }; file++)
        {
            string name = $"FILE{file}/DAT";
            files[name] = new byte[random.Next(12 * 5 * 256)];
            random.NextBytes(files[name]);
            volume = Open(volume.Write(name, files[name]));
            if (file % 3 != 2) { continue; }
            string gone = $"FILE{file - 1}/DAT";
            volume = Open(volume.Delete(gone));
            files.Remove(gone);
        }

        // What is left is in pieces, which takes more than one entry.
        files["LAST/DAT"] = new byte[(volume.Space?.Free ?? 0) * 5 * 256];
        random.NextBytes(files["LAST/DAT"]);
        volume = Open(volume.Write("LAST/DAT", files["LAST/DAT"]));
        volume.Space?.Free.Should().Be(0);
        volume.Invoking(full => full.Write("MORE/DAT", [1])).Should().Throw<IOException>().WithMessage("*does not fit*");
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.List().Select(file => file.Path).Except(["BOOT/SYS", "DIR/SYS"]).Should().BeEquivalentTo(files.Keys);
        foreach ((string name, byte[] contents) in files)
        {
            volume.Read(name).Should().Equal(contents, name);
        }

        SectorMap map = ((ISectorVolume)volume).Map();
        (map.PerTrack, map.NameOf(directory * granules * 5)).Should().Be((sectors, $"track {directory * granules * 5 / sectors}, sector {directory * granules * 5 % sectors}"));
    }

    /// <summary>
    ///  An entry has no date there, so a changed file keeps the two flags that are in its place, and a disk's old hash of
    ///  <c>DIR/SYS</c> is no fault.
    /// </summary>
    [TestMethod]
    public void EntriesHaveNoDates()
    {
        FloppyDisk disk = DmkFormat.Read(Make(35, 10, 2, 17, 2));
        LdosLayout layout = LdosLayout.OfOlder(disk) ?? throw new InvalidOperationException("The disk is an older one.");
        LdosChanges.Add(layout, "ONE", "DAT", new byte[3000]);
        LdosFile file = LdosDisk.Entries(layout)[^1];
        byte[] entry = layout.Entry(file.Position);
        (entry[1], entry[2]).Should().Be((0x20, 0));

        // It keeps its room when it is told to.
        entry[1] = 0xC0;
        layout.WriteEntry(file.Position, entry);
        LdosChanges.Replace(layout, file, new byte[10]);
        LdosFile changed = LdosDisk.Entries(layout)[^1];
        layout.Entry(changed.Position)[1].Should().Be(0xE0);
        LdosDisk.Granules(layout, changed).Should().HaveCount(3);

        // A disk with dates there is another system's, and is only read.
        FloppyDisk dated = DmkFormat.Read(DmkFormat.Write(disk));
        entry = layout.Entry(changed.Position);
        (entry[1], entry[2]) = (0x01, 0x51);
        LdosLayout.OfOlder(dated)?.WriteEntry(changed.Position, entry);
        IMediaVolume other = MediaRecognizer.Read(DmkFormat.Write(dated), ".dmk")[0].Volumes[0];
        other.FileSystem.Should().Be("TRS-80 DOS");
        other.Should().NotBeAssignableTo<IEditableVolume>();

        byte[] hit = layout.Read(17, 1);
        hit[1] = 0x2C;
        layout.Write(17, 1, hit);
        Open(DmkFormat.Write(disk)).List().Should().AllSatisfy(listed => listed.Problem.Should().BeNull());
    }

    private static IEditableVolume Open(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image, ".dmk")[0].Volumes[0];

    // A data disk as NEWDOS/80's manual describes one, sections 5.6 to 5.8.
    private static byte[] Make(int cylinders, int sectors, int granules, int directory, int length)
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            disk.Format(cylinder, 0, [.. Enumerable.Range(0, sectors).Select(number => new FloppySector((byte)cylinder, 0, (byte)number, new byte[256], sectors > 10, 0xFB))]);
        }

        byte[] boot = new byte[256];
        boot[2] = (byte)directory;
        Put(0, boot);
        int start = directory * granules * 5;
        int total = cylinders * sectors / 5;
        int lumps = total / granules;
        byte none = (byte)(0xFF << granules);
        byte[] table = new byte[256];
        table.AsSpan(0, 0xC0).Fill(0xFF);
        table.AsSpan(0, lumps).Fill(none);
        if (lumps <= 0x60) { table.AsSpan(0x60, lumps).Fill(none); }
        if (total % granules != 0) { table[lumps] = (byte)(0xFF << (total % granules)); }
        table[0] |= 1;
        for (int granule = 0; granule < length; granule++)
        {
            table[directory + (granule / granules)] |= (byte)(1 << (granule % granules));
        }

        "OLDER   01/02/80\r"u8.CopyTo(table.AsSpan(0xD0));
        Put(start, table);
        byte[] hashes = new byte[256];
        hashes[0] = LdosDisk.Hash("BOOT    SYS"u8);
        hashes[1] = LdosDisk.Hash("DIR     SYS"u8);
        hashes[0x1F] = (byte)((length - 2) * 5);
        Put(start + 1, hashes);
        Put(start + 2, Entry("BOOT    SYS"u8, 5, 0, 1));
        Put(start + 3, Entry("DIR     SYS"u8, length * 5, directory, length));
        disk.MarkSaved();
        return DmkFormat.Write(disk);

        void Put(int sector, byte[] data)
        {
            FloppySector at = disk.Track(sector / sectors, 0).Single(found => found.Sector == sector % sectors);
            disk.Write(at, data, 0xFB);
        }

        static byte[] Entry(ReadOnlySpan<byte> name, int sectors, int lump, int granules)
        {
            byte[] sector = new byte[256];
            sector[0] = 0x5E;
            name.CopyTo(sector.AsSpan(5));
            sector[20] = (byte)sectors;
            (sector[22], sector[23]) = ((byte)lump, (byte)(granules - 1));
            sector.AsSpan(24, 8).Fill(0xFF);
            return sector;
        }
    }
}
