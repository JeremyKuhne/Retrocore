// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Deleted files are found while all of them is still there, and come back as they were.
/// </summary>
[TestClass]
public sealed class DeletedFileTests
{
    private static readonly string[] s_kinds = ["dos33", "dos32", "prodos", "ldos", "trsdos6"];

    /// <summary>
    ///  Deleting a file and recovering it gives the disk back as it was, and what is in its place is not recovered.
    /// </summary>
    [TestMethod]
    public void ADeletedFileComesBack()
    {
        int kinds = 0;
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            string extension = kind.Extensions[0];
            IEditableVolume made = Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
            if (made is not IRecoverableVolume)
            {
                s_kinds.Should().NotContain(kind.Id);
                continue;
            }

            // What a Macintosh leaves is in MacDeletedFileTests: Retrocore's own deletion leaves nothing on these images,
            // which have no tags.
            if (kind.Id.StartsWith("mac", StringComparison.Ordinal)) { continue; }

            kinds++;
            string gone = made.FitName("GONE");
            byte[] contents = Contents(kind.Id == "prodos" ? 132_000 : 40_000, seed: 3);
            made = Open(made.Write(made.FitName("ONE"), Contents(3000, seed: 1)), extension);
            IRecoverableVolume before = Recoverable(made.Write(gone, contents), extension);
            before.Deleted().Should().BeEmpty(kind.Id);

            IRecoverableVolume after = Recoverable(before.Delete(gone), extension);
            DeletedFile file = after.Deleted().Should().ContainSingle(kind.Id).Subject;
            MediaFile listed = before.List().Single(other => other.Path == gone);

            // OS-9 takes away the first letter of the name.
            bool hasName = !kind.Id.StartsWith("os9", StringComparison.Ordinal);
            string path = hasName ? gone : $"?{gone[1..]}";
            (file.Path, file.Name, file.Type).Should().Be((path, hasName ? gone : $"X{gone[1..]}", listed.Type));

            // A CP/M file this long has several entries, and a Commodore's type is lost.
            bool hasDoubt = kind.Id.StartsWith("commodore", StringComparison.Ordinal) || kind.Id.StartsWith("cpm", StringComparison.Ordinal);
            (file.Doubt is not null).Should().Be(hasDoubt || !hasName, kind.Id);
            (file.Length ?? listed.Length).Should().Be(listed.Length);
            file.Sectors.Should().Be(before.Map().Sectors.Count(use => use.Files.Contains(gone)));

            IRecoverableVolume back = Recoverable(after.Recover(file, hasName ? null : gone), extension);
            back.Read(gone).Should().Equal(before.Read(gone), kind.Id);
            VolumeCheck.Check(back).Should().BeEmpty(kind.Id);
            back.Deleted().Should().BeEmpty();

            // The Lisa counts how often a file's number was used, which stays.
            if (!kind.Id.StartsWith("lisa", StringComparison.Ordinal)) { SameSectors(back, before); }

            back.Invoking(volume => volume.Recover(file)).Should().Throw<IOException>("it is there again");

            // Another file takes its room, but on an Adam's disks only once there is no other.
            if (kind.Id is "adam" or "adam-320") { continue; }
            IRecoverableVolume taken = Recoverable(after.Write(after.FitName("NEXT"), Contents(2000, seed: 4)), extension);
            taken.Deleted().Should().BeEmpty(kind.Id);
            taken.Invoking(volume => volume.Recover(file)).Should().Throw<IOException>();
        }

        kinds.Should().BeGreaterThanOrEqualTo(8);
    }

    /// <summary>
    ///  A file whose name another has now comes back with the nearest name that is free, or with the one it is given.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk")]
    [DataRow("prodos", ".po")]
    [DataRow("ldos", ".dmk")]
    [DataRow("cpm-softcard", ".dsk")]
    public void ATakenNameChanges(string id, string extension)
    {
        IEditableVolume made = Made(id, extension);
        string name = made.FitName("GAME.TXT");
        byte[] first = Contents(5120, seed: 5);
        made = Open(made.Write(made.FitName("PAD"), first), extension);
        made = Open(made.Write(name, first), extension);

        // Written under another name while the first is there, so that it takes other sectors.
        made = Open(made.Write(made.FitName("NEW"), Contents(2560, seed: 6)), extension);
        made = Open(made.Delete(name), extension);
        IRecoverableVolume volume = Recoverable(made.Rename(made.FitName("NEW"), name), extension);
        DeletedFile file = volume.Deleted().Should().ContainSingle().Subject;
        file.Path.Should().Be(volume.Listed(name));
        file.Name.Should().Be(volume.FitName(name, 2));

        IRecoverableVolume next = Recoverable(volume.Recover(file), extension);
        next.Read(next.FitName(name, 2)).Should().Equal(first);
        next.List().Should().HaveCount(volume.List().Count + 1);
        VolumeCheck.Check(next).Should().BeEmpty();

        next = Recoverable(volume.Recover(file, next.FitName("OTHER")), extension);
        next.Read(next.FitName("OTHER")).Should().Equal(first);
        volume.Invoking(disk => disk.Recover(file, name)).Should().Throw<IOException>().WithMessage("*already has*");
        volume.Invoking(disk => disk.Recover(file, new string('X', 40))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Two deleted files that had the same sectors, one after the other, are both found, each with that doubt, and when one
    ///  is back the other is not found.
    /// </summary>
    [TestMethod]
    public void FilesOfTheSameSectorsAreDoubtful()
    {
        IEditableVolume made = Made("cpm-softcard", ".dsk");
        made = Open(made.Write("OLD.TXT", Contents(5000, seed: 7)), ".dsk");
        made = Open(made.Write("KEEP.TXT", Contents(500, seed: 8)), ".dsk");
        made = Open(made.Delete("OLD.TXT"), ".dsk");

        // The new file's entry goes in the first place, so the old one's is moved out of its way.
        ISectorVolume moved = (ISectorVolume)made;
        int at = moved.Map().Sectors.Index().First(use => use.Item.Kind == SectorKind.Directory).Index;
        byte[] directory = moved.ReadSector(at);
        directory.AsSpan(0, 32).CopyTo(directory.AsSpan(96));
        made = Open(moved.WriteSector(at, directory), ".dsk");
        made = Open(made.Write("NEW.TXT", Contents(3000, seed: 9)), ".dsk");
        IRecoverableVolume volume = Recoverable(made.Delete("NEW.TXT"), ".dsk");

        IReadOnlyList<DeletedFile> files = volume.Deleted();
        files.Select(file => file.Path).Should().Equal("NEW.TXT", "OLD.TXT");
        files.All(file => file.Doubt?.Contains("another deleted file", StringComparison.OrdinalIgnoreCase) == true).Should().BeTrue();
        volume = Recoverable(volume.Recover(files[0]), ".dsk");
        volume.Read("NEW.TXT").AsSpan(0, 3000).SequenceEqual(Contents(3000, seed: 9)).Should().BeTrue();
        volume.Deleted().Should().BeEmpty();
    }

    /// <summary>
    ///  Whatever a damaged directory says, finding deleted files does not fail, and each one found comes back, reads, and
    ///  leaves nothing more wrong with the disk than there was.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk")]
    [DataRow("prodos", ".po")]
    [DataRow("ldos", ".dmk")]
    [DataRow("cpm-softcard", ".dsk")]
    [DataRow("mac400", ".dc42")]
    [DataRow("mac800", ".dc42")]
    public void DamageIsNotRecovered(string id, string extension)
    {
        IEditableVolume made = Made(id, extension);
        if (made is IDirectoryVolume directories)
        {
            made = Open(directories.MakeDirectory("INNER"), extension);
        }

        string inner = made is IDirectoryVolume ? "INNER/" : "";
        foreach (string name in (string[])["ONE", $"{inner}TWO", "THREE", $"{inner}FOUR", "FIVE"])
        {
            made = Open(made.Write(name, Contents(700 * name.Length, seed: name.Length)), extension);
        }

        foreach (string name in (string[])["ONE", $"{inner}TWO", "FIVE"])
        {
            made = Open(made.Delete(name), extension);
        }

        ISectorVolume whole = (ISectorVolume)made;
        SectorMap map = whole.Map();
        int[] used =
        [
            .. map.Sectors.Index()
                .Where(use => (use.Item.Kind == SectorKind.Directory || use.Item.Files.Count != 0 || use.Item.Kind == SectorKind.Free)
                    && whole.ReadSector(use.Index).AsSpan().ContainsAnyExcept((byte)0, (byte)0xE5))
                .Select(use => use.Index)
        ];

        Random random = new(12);
        int found = 0;
        for (int damage = 0; damage < 150; damage++)
        {
            int index = used[random.Next(Math.Min(used.Length, 24))];
            byte[] sector = whole.ReadSector(index);
            int[] filled = [.. sector.Index().Where(value => value.Item is not (0 or 0xE5)).Select(value => value.Index)];
            for (int change = 0; change < 3; change++)
            {
                sector[filled[random.Next(filled.Length)]] = (byte)random.Next(256);
            }

            IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(whole.WriteSector(index, sector), extension);
            if (readings.FirstOrDefault()?.Volumes.FirstOrDefault() is not IRecoverableVolume volume)
            {
                continue;
            }

            int faults = VolumeCheck.Check(volume).Count;
            foreach (DeletedFile file in volume.Deleted())
            {
                found++;
                IRecoverableVolume back = Recoverable(volume.Recover(file), extension);
                string directory = file.Path[..(file.Path.LastIndexOf('/') + 1)];
                back.Read(back is IDirectoryVolume ? directory + file.Name : file.Name).Should().NotBeNull();
                VolumeCheck.Check(back).Count.Should().BeLessThanOrEqualTo(faults, $"damage {damage} to sector {index}");
            }
        }

        found.Should().BeGreaterThan(50);
    }

    /// <summary>
    ///  A file is doubtful too when the later file that had its sectors is not whole itself.
    /// </summary>
    [TestMethod]
    public void AFileThatIsGoneLeavesADoubt()
    {
        IRecoverableVolume volume = Recoverable(Made("cpm-softcard", ".dsk").Write("OLD.TXT", Contents(2000, seed: 1)), ".dsk");
        volume = Recoverable(volume.Delete("OLD.TXT"), ".dsk");
        int at = volume.Map().Sectors.Index().First(use => use.Item.Kind == SectorKind.Directory).Index;
        byte[] directory = volume.ReadSector(at);

        // Another file's second part, which had one of the blocks.
        directory.AsSpan(0, 32).CopyTo(directory.AsSpan(32));
        "LATER   "u8.CopyTo(directory.AsSpan(33));
        directory[32 + 12] = 1;
        directory[32 + 16] = 100;
        volume = Recoverable(volume.WriteSector(at, directory), ".dsk");
        DeletedFile file = volume.Deleted().Should().ContainSingle().Subject;
        file.Path.Should().Be("OLD.TXT");
        file.Doubt.Should().StartWith("Another deleted file");
    }

    /// <summary>
    ///  A CP/M file of one entry is found though an older one with its name left its second entry, and one whose entry the
    ///  disk could not have is not, as the disk would no longer read with it.
    /// </summary>
    [TestMethod]
    public void ACpmEntryIsOneFilesOrNone()
    {
        IEditableVolume made = Made("cpm-softcard", ".dsk");
        made = Open(made.Write("X.TXT", Contents(20_000, seed: 1)), ".dsk");
        made = Open(made.Delete("X.TXT"), ".dsk");
        made = Open(made.Write("X.TXT", Contents(2048, seed: 2)), ".dsk");
        IRecoverableVolume volume = Recoverable(made.Delete("X.TXT"), ".dsk");
        DeletedFile file = volume.Deleted().Should().ContainSingle().Subject;
        file.Length.Should().Be(2048);
        Open(volume.Recover(file), ".dsk").Read("X.TXT").Should().Equal(Contents(2048, seed: 2));

        int at = volume.Map().Sectors.Index().First(use => use.Item.Kind == SectorKind.Directory).Index;
        byte[] directory = volume.ReadSector(at);
        directory[15] = 0xC8;
        Recoverable(volume.WriteSector(at, directory), ".dsk").Deleted().Should().BeEmpty();
    }

    /// <summary>
    ///  On a hard disk an index block can be read with its halves exchanged and not, so a file whose blocks do not follow
    ///  each other is doubtful, and one whose blocks do is found either way.
    /// </summary>
    /// <param name="apart">How far apart the file's blocks are.</param>
    /// <param name="system">The system that deleted it: ProDOS exchanges the halves.</param>
    [TestMethod]
    [DataRow(1, "ProDOS")]
    [DataRow(1, "SOS")]
    [DataRow(512, "ProDOS")]
    [DataRow(512, "SOS")]
    public void AnUncertainListIsDoubtful(int apart, string system)
    {
        const int Index = 0x2000;
        bool exchange = system == "ProDOS";
        byte[] image = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "prodos"), ".hdv", "WORK", kilobytes: 16_384);
        ProDosVolume volume = ProDosVolume.Read(image);
        byte[] entry = volume.ReadSector(2);
        Span<byte> file = entry.AsSpan(4 + 0x27, 0x27);
        "GONE"u8.CopyTo(file[1..]);
        file[0x10] = 6;
        (file[0x11], file[0x12]) = (Index & 0xFF, Index >> 8);
        file[0x13] = 3;
        (file[0x15], file[0x16]) = (0, 4);
        file[0x1E] = 0xE3;
        volume = ProDosVolume.Read(volume.WriteSector(2, entry));
        byte[] list = new byte[512];
        int[] blocks = [Index + 1, Index + 1 + apart];
        foreach ((int at, int block) in blocks.Index())
        {
            (list[at + (exchange ? 256 : 0)], list[at + (exchange ? 0 : 256)]) = ((byte)block, (byte)(block >> 8));
            byte[] data = new byte[512];
            data.AsSpan().Fill((byte)(at + 1));
            volume = ProDosVolume.Read(volume.WriteSector(block, data));
        }

        volume = ProDosVolume.Read(volume.WriteSector(Index, list));
        DeletedFile found = volume.Deleted().Should().ContainSingle().Subject;
        (found.Doubt is null).Should().Be(apart == 1);
        if (apart != 1) { return; }
        volume = ProDosVolume.Read(volume.Recover(found));
        volume.Read("GONE").Should().Equal([.. Enumerable.Repeat((byte)1, 512), .. Enumerable.Repeat((byte)2, 512)]);
        VolumeCheck.Check(volume).Should().BeEmpty();
    }

    /// <summary>
    ///  Where a later file has one of the blocks, the other reading of the index block can be all free, and is doubtful.
    /// </summary>
    [TestMethod]
    public void ATakenListIsDoubtful()
    {
        const int Index = 0x0121;
        byte[] image = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "prodos"), ".hdv", "WORK", kilobytes: 16_384);
        ProDosVolume empty = ProDosVolume.Read(image);

        // Another file has all the blocks before the index block, the first one of the list among them.
        ProDosVolume volume = Enumerable.Range(200, 100)
            .Select(blocks => ProDosVolume.Read(empty.Write("LATER", Contents(blocks * 512, seed: 1))))
            .First(volume => volume.Map().Sectors[Index - 1].Kind != SectorKind.Free);

        volume.Map().Sectors[Index].Kind.Should().Be(SectorKind.Free);
        byte[] entry = volume.ReadSector(2);
        Span<byte> file = entry.AsSpan(4 + (2 * 0x27), 0x27);
        "GONE"u8.CopyTo(file[1..]);
        file[0x10] = 6;
        (file[0x11], file[0x12]) = (Index & 0xFF, Index >> 8);
        file[0x13] = 3;
        file[0x16] = 4;
        file[0x1E] = 0xE3;
        volume = ProDosVolume.Read(volume.WriteSector(2, entry));
        byte[] list = new byte[512];
        (list[0], list[256]) = (0x01, 0x20);
        (list[1], list[257]) = (0x01, 0x22);
        volume = ProDosVolume.Read(volume.WriteSector(Index, list));
        volume.Deleted().Should().ContainSingle().Which.Doubt.Should().StartWith("Its list of blocks");
    }

    /// <summary>
    ///  What is left of two CP/M files with one name can look like a single file, so one of several entries is doubtful.
    /// </summary>
    [TestMethod]
    public void ACpmFileOfTwoEntriesIsDoubtful()
    {
        IEditableVolume made = Made("cpm-softcard", ".dsk");
        foreach (int length in (int[])[20_000, 16_384])
        {
            made = Open(made.Write("X.TXT", Contents(length, seed: length)), ".dsk");
            made = Open(made.Delete("X.TXT"), ".dsk");
        }

        ((IRecoverableVolume)made).Deleted().Should().ContainSingle().Which.Doubt.Should().StartWith("It has several entries");
    }

    private static IEditableVolume Made(string id, string extension)
    {
        NewImageKind kind = NewImage.Kinds.First(kind => kind.Id == id);
        return Open(NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK"), extension);
    }

    private static byte[] Contents(int length, int seed)
    {
        byte[] contents = new byte[length];
        new Random(seed).NextBytes(contents);
        return contents;
    }

    private static void SameSectors(ISectorVolume volume, ISectorVolume other)
    {
        for (int index = 0; index < volume.Map().Sectors.Count; index++)
        {
            volume.ReadSector(index).Should().Equal(other.ReadSector(index));
        }
    }

    private static IRecoverableVolume Recoverable(byte[] image, string extension) => (IRecoverableVolume)Open(image, extension);

    private static IEditableVolume Open(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
