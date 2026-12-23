// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Disks of the Model III's TRSDOS 1.3 read and change.
/// </summary>
[TestClass]
public sealed class Trsdos13DiskTests
{
    private const int Directory = 17;

    /// <summary>
    ///  Files of every size read back, in pieces too, until the disk is full.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".dmk")]
    [DataRow(".jv3")]
    [DataRow(".imd")]
    public void ChangesReadBack(string extension)
    {
        IEditableVolume volume = Open(Blank(extension), extension);
        volume.FileSystem.Should().Be("TRSDOS 1.3");
        volume.Name.Should().Be("DATA1");
        volume.Space.Should().Be(new VolumeSpace(240 - 7, 240, 768, "granules"));
        VolumeCheck.Check(volume).Should().BeEmpty();
        Dictionary<string, byte[]> files = [];
        Random random = new(5);
        int[] sizes = [0, 1, 255, 256, 257, 768, 769, 31 * 768, (32 * 768) + 1];
        for (int file = 0; volume.Space is { Free: > 40 }; file++)
        {
            string name = $"FILE{file}/DAT";
            files[name] = new byte[file < sizes.Length ? sizes[file] : random.Next(20 * 768)];
            random.NextBytes(files[name]);
            volume = Open(volume.Write(name, files[name]), extension);
            if (file % 3 != 2) { continue; }
            string gone = $"FILE{file - 1}/DAT";
            volume = Open(volume.Delete(gone), extension);
            files.Remove(gone);
        }

        files["LAST/DAT"] = new byte[(volume.Space?.Free ?? 0) * 768];
        random.NextBytes(files["LAST/DAT"]);
        volume = Open(volume.Write("last.dat", files["LAST/DAT"]), extension);
        volume.Space?.Free.Should().Be(0);
        volume.Invoking(full => full.Write("MORE/DAT", [1])).Should().Throw<IOException>().WithMessage("*does not fit*");
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.List().Select(file => file.Path).Should().BeEquivalentTo(files.Keys);
        foreach ((string name, byte[] contents) in files)
        {
            volume.Read(name).Should().Equal(contents, name);
        }

        // A file that is replaced keeps its place and its record length.
        byte[] hashes = ((ISectorVolume)volume).ReadSector((Directory * 18) + 1);
        volume = Open(volume.Write("LAST/DAT", [1, 2, 3], overwrite: true), extension);
        volume.Read("LAST/DAT").Should().Equal(1, 2, 3);
        ((ISectorVolume)volume).ReadSector((Directory * 18) + 1).Should().Equal(hashes);
        volume = Open(volume.Rename("LAST/DAT", "first.txt"), extension);
        volume.Read("FIRST/TXT").Should().Equal(1, 2, 3);
        volume.Invoking(there => there.Rename("FIRST/TXT", "FILE0/DAT")).Should().Throw<IOException>().WithMessage("*already has*");
        VolumeCheck.Check(volume).Should().BeEmpty();
        SectorMap map = ((ISectorVolume)volume).Map();
        (map.PerTrack, map.NameOf(Directory * 18)).Should().Be((18, "track 17, sector 1"));
        (map.Sectors[0].Kind, map.Sectors[Directory * 18].Kind).Should().Be((SectorKind.System, SectorKind.Directory));
    }

    /// <summary>
    ///  An entry is what TRSDOS writes, and one that it makes with passwords is locked.
    /// </summary>
    [TestMethod]
    public void EntriesAreTrsdos13s()
    {
        byte[] image = Blank(".dmk");
        IEditableVolume volume = Open(Open(image, ".dmk").Write("ONE/DAT", new byte[1000]), ".dmk");
        const int Entries = (Directory * 18) + 2;
        byte[] sector = ((ISectorVolume)volume).ReadSector(Entries);
        byte[] entry =
        [
            0x10, 0, 0, 0xE8, 0,
            .. "ONE     DAT"u8,
            0xEF, 0x5C, 0xEF, 0x5C,
            3, 0,
            0, 0x22
        ];

        sector[..24].Should().Equal(entry);
        sector[24..48].Should().AllBeEquivalentTo((byte)0xFF);
        ((ISectorVolume)volume).ReadSector((Directory * 18) + 1)[0].Should().Be(0x78);
        ((ISectorVolume)volume).ReadSector(Directory * 18)[0].Should().Be(0x07);

        // ATTRIB with ACC=BLUE,UPD=RED,PROT=READ,I, a record length of 100, and a date.
        (sector[0], sector[1], sector[2], sector[4]) = (0x1D, 11, 86, 100);
        (sector[16], sector[17], sector[18], sector[19]) = (0x91, 0xBB, 0x1C, 0x5D);
        volume = Open(((ISectorVolume)volume).WriteSector(Entries, sector), ".dmk");
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        (file.Locked, file.Hidden).Should().Be((true, true));
        volume.Invoking(there => there.Delete("ONE/DAT")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(there => there.SetLocked("NONE", locked: true)).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Write("ONE/DAT", [5], overwrite: true)).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Open(volume.SetLocked("ONE/DAT", locked: false), ".dmk");
        volume.List()[0].Locked.Should().BeFalse();
        volume = Open(volume.Write("ONE/DAT", [5], overwrite: true), ".dmk");
        sector = ((ISectorVolume)volume).ReadSector(Entries);
        sector[..5].Should().Equal(0x18, 11, 86, 1, 100);
        sector[16..20].Should().Equal(0xEF, 0x5C, 0xEF, 0x5C);
        volume.Invoking(there => there.SetLocked("ONE/DAT", locked: true)).Should().Throw<NotSupportedException>();
        ((ISectorVolume)Open(volume.Delete("ONE/DAT"), ".dmk")).ReadSector(Entries).Should().Equal(((ISectorVolume)Open(image, ".dmk")).ReadSector(Entries));
    }

    /// <summary>
    ///  Damage is reported, and what no file has is found, but on a system disk, whose own files have no entries.
    /// </summary>
    [TestMethod]
    public void DamageIsFound()
    {
        ISectorVolume volume = (ISectorVolume)Open(Open(Blank(".dmk"), ".dmk").Write("ONE/DAT", new byte[1000]), ".dmk");
        byte[] table = volume.ReadSector(Directory * 18);
        table[30] = 1;
        ISectorVolume lost = (ISectorVolume)Open(volume.WriteSector(Directory * 18, table), ".dmk");
        VolumeCheck.Check(lost).Should().ContainSingle();
        byte[] hashes = lost.ReadSector((Directory * 18) + 1);
        (hashes[0xE0], hashes[0xE1]) = (0x01, 30);
        VolumeCheck.Check(Open(lost.WriteSector((Directory * 18) + 1, hashes), ".dmk")).Should().BeEmpty();

        // A track that FORMAT found flawed is not used, whether the table says that it is or not.
        foreach (byte used in (byte[])[0, 0x3F])
        {
            (table[30], table[0x60 + 30]) = (used, 0xFF);
            IEditableVolume flawed = Open(volume.WriteSector(Directory * 18, table), ".dmk");
            flawed.Space?.Free.Should().Be(240 - 7 - 2 - 6);
            VolumeCheck.Check(flawed).Should().BeEmpty();
            flawed = Open(flawed.Write("ALL/DAT", new byte[(240 - 7 - 2 - 6) * 768]), ".dmk");
            ((ISectorVolume)flawed).Map().Sectors[30 * 18].Should().BeEquivalentTo(new SectorUse(SectorKind.Outside, []));
        }

        // A damaged entry that names the directory's track or the boot sector's granule is reported, and deleting it frees
        // neither.
        foreach (byte track in (byte[])[Directory, 0])
        {
            byte[] entries = volume.ReadSector((Directory * 18) + 2);
            (entries[22], entries[23]) = (track, 0x02);
            IEditableVolume wrong = Open(volume.WriteSector((Directory * 18) + 2, entries), ".dmk");
            VolumeCheck.Check(wrong).Should().NotBeEmpty();
            wrong = Open(wrong.Delete("ONE/DAT"), ".dmk");
            byte[] after = ((ISectorVolume)wrong).ReadSector(Directory * 18);
            (after[0] & 1, after[Directory]).Should().Be((1, 0x3F));

            // Nor is either written on when the table has lost them.
            after[0] = 0;
            wrong = Open(((ISectorVolume)wrong).WriteSector(Directory * 18, after), ".dmk");
            wrong.Space?.Free.Should().Be(240 - 7);
            wrong = Open(wrong.Write("NEW/DAT", new byte[(240 - 7) * 768]), ".dmk");
            wrong.Space?.Free.Should().Be(0);
            VolumeCheck.Check(wrong).Should().BeEmpty();
        }

        // An extent that is off the disk, and a name that its hash does not find.
        byte[] sector = volume.ReadSector((Directory * 18) + 2);
        sector[22] = 40;
        IEditableVolume off = Open(volume.WriteSector((Directory * 18) + 2, sector), ".dmk");
        off.List()[0].Problem.Should().Contain("extents end before its bytes");
        off.Invoking(there => there.Read("ONE/DAT")).Should().Throw<InvalidDataException>();
        ((IRepairableVolume)off).KnowsEveryFile(exactly: false).Should().BeFalse();
        IEditableVolume two = Open(((IEditableVolume)volume).Write("TWO/DAT", [2]), ".dmk");
        hashes = ((ISectorVolume)two).ReadSector((Directory * 18) + 1);
        hashes[1] ^= 1;
        Open(((ISectorVolume)two).WriteSector((Directory * 18) + 1, hashes), ".dmk").List()[1].Problem.Should().Contain("hash");
    }

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];

    // A data disk as TRSDOS 1.3's FORMAT leaves one.
    private static byte[] Blank(string extension)
    {
        FloppyDisk disk = new();
        for (int track = 0; track < 40; track++)
        {
            disk.Format(track, 0, [.. Enumerable.Range(1, 18).Select(number => Sector(track, number))]);
        }

        disk.MarkSaved();
        return extension switch
        {
            ".jv3" => Jv3Format.Write(disk),
            ".imd" => ImdFormat.Encode(disk).Bytes,
            _ => DmkFormat.Write(disk)
        };

        static FloppySector Sector(int track, int number)
        {
            byte[] data = new byte[256];
            if (track != Directory) { data.AsSpan().Fill(0xE5); }
            if ((track, number) == (0, 1)) { (data[0], data[1]) = (0xFE, Directory); }
            if ((track, number) == (Directory, 1))
            {
                (data[0], data[Directory], data[0xCE], data[0xCF]) = (1, 0x3F, 0xD3, 0x8F);
                "DATA1   11/14/86"u8.CopyTo(data.AsSpan(0xD0));
            }

            if ((track, number) == (Directory, 2)) { data.AsSpan(0xE0).Fill(0xFF); }
            if (track == Directory && number > 2) { "(c) 1980 Tandy  "u8.CopyTo(data.AsSpan(240)); }
            return new((byte)track, 0, (byte)number, data, doubleDensity: true, track == Directory ? (byte)0xF8 : (byte)0xFB);
        }
    }
}
