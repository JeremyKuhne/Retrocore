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

            kinds++;
            string gone = made.FitName("GONE");
            byte[] contents = Contents(kind.Id == "prodos" ? 132_000 : 40_000, seed: 3);
            made = Open(made.Write(made.FitName("ONE"), Contents(3000, seed: 1)), extension);
            IRecoverableVolume before = Recoverable(made.Write(gone, contents), extension);
            before.Deleted().Should().BeEmpty(kind.Id);

            IRecoverableVolume after = Recoverable(before.Delete(gone), extension);
            DeletedFile file = after.Deleted().Should().ContainSingle(kind.Id).Subject;
            MediaFile listed = before.List().Single(other => other.Path == gone);
            (file.Path, file.Name, file.Type, file.Doubt).Should().Be((gone, gone, listed.Type, null));
            (file.Length ?? listed.Length).Should().Be(listed.Length);
            file.Sectors.Should().Be(before.Map().Sectors.Count(use => use.Files.Contains(gone)));

            IRecoverableVolume back = Recoverable(after.Recover(file), extension);
            back.Read(gone).Should().Equal(before.Read(gone), kind.Id);
            VolumeCheck.Check(back).Should().BeEmpty(kind.Id);
            back.Deleted().Should().BeEmpty();
            SameSectors(back, before);
            back.Invoking(volume => volume.Recover(file)).Should().Throw<IOException>("it is there again");

            // Another file takes its room.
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
        IEditableVolume made = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == id), extension, id is "cpm-softcard" or "dos33" ? null : "WORK"), extension);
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
        IEditableVolume made = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "cpm-softcard"), ".dsk", name: null), ".dsk");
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
