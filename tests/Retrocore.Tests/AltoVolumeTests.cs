// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Alto;
using Retrocore.Media.Alto;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's file system reads from its packs and is changed as the Alto's own programs change it.
/// </summary>
[TestClass]
public class AltoVolumeTests
{
    /// <summary>
    ///  Files of every length around a page's go on a new pack of either size, read back, and leave
    ///  it as it was when they are deleted.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="format">The pack.</param>
    /// <param name="free">A new pack's free pages.</param>
    [TestMethod]
    [DataRow(".dsk", "Diablo 31", 4872 - 1 - 13 - 3)]
    [DataRow(".dsk44", "Diablo 44", 9744 - 1 - 13 - 4)]
    public void FilesGoOnANewPack(string extension, string format, int free)
    {
        byte[] image = New(extension);
        MediaRecognizer.Read(image, extension).Should().ContainSingle().Which.Format.Should().Be(format);
        IEditableVolume volume = Open(image);
        volume.Problems.Should().BeEmpty();
        volume.Space?.Free.Should().Be(free);
        volume.List().Select(file => file.Name).Should().Equal("SysDir", "DiskDescriptor");

        int[] lengths = [0, 1, 2, 511, 512, 513, 1024, 70_001];
        foreach (int length in lengths)
        {
            volume = Open(volume.Write($"File-{length}.bin", Contents(length)));
        }

        foreach (int length in lengths)
        {
            volume.Read($"file-{length}.BIN").Should().Equal(Contents(length));
            volume.Read($"File-{length}.bin.").Should().Equal(Contents(length), "a name can have the period the pack ends it with");
            free -= (length / 512) + 2;
        }

        volume.Space?.Free.Should().Be(free);
        CheckTable(volume.Write("Last", []), free - 2);
        foreach (int length in lengths)
        {
            volume = Open(volume.Delete($"File-{length}.bin"));
            free += (length / 512) + 2;
        }

        volume.List().Should().HaveCount(2);
        CheckTable(volume.Write("Last", []), free - 2);
    }

    /// <summary>
    ///  A replaced file keeps its identifier, its leader page and what pages it needs, and the boot sector follows the
    ///  file it starts.
    /// </summary>
    [TestMethod]
    public void AReplacedFileStaysWhereItIs()
    {
        IEditableVolume volume = Open(New(".dsk"));
        volume = Open(volume.Write("Sys.Boot", Contents(3000)));
        byte[] image = volume.Write("Other", Contents(600));
        DiabloPages pages = new(image);
        AltoFile before = Files(image).Files[2];
        pages.Copy(before.Pages[1], 0);

        foreach (int length in new int[] { 5000, 100, 3000 })
        {
            image = Open(image).Write("sys.boot", Contents(length, seed: length), overwrite: true);
            AltoFileSystem files = Files(image);
            AltoFile after = files.Files[2];
            after.Name.Should().Be("Sys.Boot", "a replaced file keeps its name");
            after.Id.Should().Be(before.Id);
            after.Leader.Should().Be(before.Leader);
            after.Pages[1].Should().Be(before.Pages[1]);
            files.Read(after).Should().Equal(Contents(length, seed: length));
            files.Boots(after).Should().BeTrue("the boot sector's label is the first data page's");
            byte[] boot = new byte[DiabloPages.Bytes];
            new DiabloPages(image).Read(0, boot);
            boot.AsSpan(0, 100).ToArray().Should().Equal(Contents(100, seed: length), "and so is its data");
        }

        Action delete = () => Open(image).Delete("Sys.Boot");
        delete.Should().Throw<IOException>().WithMessage("*starts 'Sys.Boot'*");
        Open(image).Read("Other").Should().Equal(Contents(600));
    }

    /// <summary>
    ///  A renamed file has the new name in the directory and on its leader page, whatever their lengths.
    /// </summary>
    [TestMethod]
    public void RenamesAFile()
    {
        IEditableVolume volume = Open(New(".dsk"));
        volume = Open(volume.Write("A", [1]));
        volume = Open(volume.Write("B", [2]));
        string longest = new('x', AltoFileSystem.LongestName);
        foreach (string name in new string[] { longest, "Short.$", "SHORT.$" })
        {
            byte[] image = volume.Rename(volume.List().First(file => file.Name is not ("SysDir" or "DiskDescriptor" or "B")).Name, name);
            volume = Open(image);
            volume.Read(name).Should().Equal(1);
            volume.Read("B").Should().Equal(2);
            volume.List().Should().HaveCount(4);
            AltoFile file = Files(image).Files.First(file => file.Name == name);
            byte[] leader = new byte[DiabloPages.Bytes];
            new DiabloPages(image).Read(file.Leader, leader);
            leader[12].Should().Be((byte)(name.Length + 1));
            Encoding.Latin1.GetString(leader, 13, name.Length + 1).Should().Be($"{name}.");
        }

        Action taken = () => volume.Rename("B", "short.$");
        taken.Should().Throw<IOException>().WithMessage("*already has*");
    }

    /// <summary>
    ///  A directory with no room grows, and a pack with none refuses the file and stays as it was.
    /// </summary>
    [TestMethod]
    public void ADirectoryGrows()
    {
        // The directory's 3,000 words take entries of 26 words in their free runs of 100, so fewer than 115 of them.
        AltoFileSystem files = Files(New(".dsk"));
        string stem = new('n', 34);
        for (int file = 0; file < 130; file++)
        {
            files.Add($"{stem}{file:D3}", [(byte)file]);
        }

        IEditableVolume volume = Open(files.Image);
        volume.Problems.Should().BeEmpty();
        volume.List().Should().HaveCount(132);
        volume.List()[0].Length.Should().BeGreaterThan(6000);
        volume.Read($"{stem}129").Should().Equal(129);

        int pages = volume.Space?.Free ?? 0;
        byte[] full = volume.Write("Full", new byte[(pages - 2) * 512]);
        Open(full).Space?.Free.Should().Be(0);
        Action more = () => Open(full).Write("More", []);
        more.Should().Throw<IOException>().WithMessage("*0 free pages*");
        Action large = () => volume.Write("Large", new byte[(pages - 1) * 512]);
        large.Should().Throw<IOException>();
    }

    /// <summary>
    ///  What the file system does not take is refused, and a name is made one that it does.
    /// </summary>
    [TestMethod]
    public void RefusesWhatItCannotDo()
    {
        IEditableVolume volume = Open(New(".dsk"));
        volume.FitName("my file (1).txt").Should().Be("my-file--1-.txt");
        foreach (string odd in new string[] { "x..", "x...", "x. .", "x." }) { volume.FitName(odd).Should().Be("x"); }
        volume.FitName("..").Should().Be("A");
        volume.FitName("Fine.Name+1").Should().Be("Fine.Name+1");
        volume.FitName($"{new string('q', 60)}.run", 2).Should().Be($"{new string('q', 33)}2.run");
        string tooLong = new('x', AltoFileSystem.LongestName + 1);
        foreach (string name in new string[] { "a b", "a/b", "", tooLong, "x.." })
        {
            Action write = () => volume.Write(name, [1]);
            write.Should().Throw<ArgumentException>($"'{name}' is not a name");
        }

        Action type = () => volume.Write("x", [1], new("TXT"));
        type.Should().Throw<ArgumentException>();

        // A copy from a system with locks catches this, and copies the file without one.
        Action locked = () => volume.Write("x", [1], new(Locked: true));
        locked.Should().Throw<NotSupportedException>();
        foreach (string own in new string[] { "SysDir", "diskdescriptor" })
        {
            Action replace = () => volume.Write(own, [1], overwrite: true);
            replace.Should().Throw<IOException>().WithMessage("*the file system's own*");
            Action delete = () => volume.Delete(own);
            delete.Should().Throw<IOException>().WithMessage("*the file system's own*");
            Action rename = () => volume.Rename(own, "x");
            rename.Should().Throw<IOException>().WithMessage("*the file system's own*");
        }

        Action locks = () => volume.SetLocked("x", locked: true);
        locks.Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  A file with a page that is another's is listed with its problem and is not changed, and the others are. A pack
    ///  whose descriptor does not read is only read, and one with no main directory has no volume.
    /// </summary>
    [TestMethod]
    public void ADamagedFileDoesNotStopTheOthers()
    {
        IEditableVolume volume = Open(New(".dsk"));
        volume = Open(volume.Write("Bad", Contents(2000)));
        byte[] image = volume.Write("Good", Contents(2000));
        AltoFile bad = Files(image).Files[2];
        DiabloPages pages = new(image);
        pages.SetLabel(bad.Pages[3], pages.Label(bad.Pages[3]) with { Number = 9 });
        volume = Open(image);
        volume.List()[2].Problem.Should().Contain("page 3");
        volume.Read("Good").Should().Equal(Contents(2000));
        Action read = () => volume.Read("Bad");
        read.Should().Throw<InvalidDataException>();
        Action delete = () => volume.Delete("Bad");
        delete.Should().Throw<InvalidDataException>();
        Open(volume.Delete("Good")).List().Should().HaveCount(3);

        AltoFile descriptor = Files(image).Files[1];
        pages.SetWord(descriptor.Pages[1], 0, 2);
        volume = Open(image);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("2 packs");
        volume.Read("Good").Should().Equal(Contents(2000));
        Action write = () => volume.Write("New", [1]);
        write.Should().Throw<InvalidDataException>();

        pages.SetLabel(1, pages.Label(1) with { Id = AltoFileId.Free });
        MediaRecognizer.Read(image, ".dsk").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
        MediaRecognizer.Read(new DiabloPack().ToImage(), ".dsk").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  Every file on Xerox's packs reads whole, and each pack takes a file and gives its room back.
    /// </summary>
    /// <param name="pack">The pack.</param>
    /// <param name="count">Its files.</param>
    /// <param name="free">Its free pages, by their labels.</param>
    [TestMethod]
    [DataRow("allgames.dsk", 71, 35)]
    [DataRow("bcpl.dsk", 164, 719)]
    [DataRow("bravox.dsk", 126, 1356)]
    [DataRow("diags.dsk", 66, 1335)]
    [DataRow("games.dsk", 54, 844)]
    [DataRow("xmsmall.dsk", 11, 1167)]
    public void XeroxsPacksRead(string pack, int count, int free)
    {
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile(pack));
        IEditableVolume volume = Open(image);
        volume.Problems.Should().BeEmpty();
        volume.Space.Should().Be(new VolumeSpace(free, 4872, 512, "pages"));
        volume.List().Should().HaveCount(count);
        volume.List().Should().AllSatisfy(file => file.Problem.Should().BeNull());
        AltoFileSystem files = Files(image);
        files.Files.Single(files.Boots).Name.Should().BeEquivalentTo("Sys.Boot");
        IEditableVolume changed = Open(volume.Write("Retrocore.Test", Contents(5000)));
        changed.Read("Retrocore.Test").Should().Equal(Contents(5000));
        changed.Space?.Free.Should().Be(free - 11);
        IEditableVolume restored = Open(changed.Delete("Retrocore.Test"));
        restored.Space?.Free.Should().Be(free);
        foreach (AltoFile file in files.Files.Where(file => !AltoFileSystem.IsOwn(file)))
        {
            restored.Read(file.Name).Should().Equal(files.Read(file));
        }
    }

    /// <summary>
    ///  Xerox's Scavenger, which checks every page of a pack, its directory and its descriptor, finds nothing wrong with a
    ///  new pack whose files were written, replaced, renamed and deleted here: it says so in a file it leaves for the
    ///  Executive.
    /// </summary>
    [TestMethod]
    public void TheScavengerFindsNothingWrong()
    {
        AltoMachine alto = new();
        DiabloDrive drive = alto.Disk.Drives[0];
        drive.Insert(DiabloPack.FromImage(File.ReadAllBytes(AltoDiskTests.MediaFile("bcpl.dsk"))), "bcpl.dsk", DiabloPackCodec.Name);

        IEditableVolume volume = Open(New(".dsk"));
        volume = Open(volume.Write("First.txt", Contents(700)));
        volume = Open(volume.Write("Large.bin", Contents(70_000)));
        volume = Open(volume.Write("Even.bin", Contents(1024)));
        volume = Open(volume.Write("First.txt", Contents(4000), overwrite: true));
        volume = Open(volume.Write("Even.bin", Contents(10), overwrite: true));
        volume = Open(volume.Rename("Even.bin", "A.Much.Longer.Name.Than.Before"));
        DiabloPack pack = DiabloPack.FromImage(volume.Delete("Large.bin"));

        alto.Boot();
        AltoDisplayTests.RunFor(alto, 60_000_000);
        AltoDiagnosticsTests.Type(alto, "scavenger~");
        AltoDisplayTests.RunFor(alto, 60_000_000);

        // Do you want to change disks? Is the new disk ready? May I alter your disk to correct errors?
        AltoDiagnosticsTests.Type(alto, "y");
        AltoDisplayTests.RunFor(alto, 20_000_000);
        drive.Eject();
        drive.Insert(pack, "new.dsk", DiabloPackCodec.Name);
        AltoDisplayTests.RunFor(alto, 3_000_000);
        AltoDiagnosticsTests.Type(alto, "y");
        AltoDisplayTests.RunFor(alto, 40_000_000);
        AltoDiagnosticsTests.Type(alto, "y");

        string said = "";
        for (int wait = 0; wait < 50 && said.Length == 0; wait++)
        {
            AltoDisplayTests.RunFor(alto, 10_000_000);
            IEditableVolume scavenged = Open(pack.ToImage());
            if (scavenged.List().Any(file => file.Name == "Rem.Cm" && file is { Problem: null, Length: > 0 }))
            {
                said = Encoding.Latin1.GetString(scavenged.Read("Rem.Cm"));
                scavenged.Read("First.txt").Should().Equal(Contents(4000));
                scavenged.Read("A.Much.Longer.Name.Than.Before").Should().Equal(Contents(10));
            }
        }

        said.Should().Be("// You have a beautiful disk!\r");
    }

    // Checks the descriptor's hints: a bit for each page in use, the count of the others, and the last serial number.
    private static void CheckTable(byte[] image, int free)
    {
        AltoFileSystem files = Files(image);
        DiabloPages pages = new(image);
        AltoFile descriptor = files.Files[1];
        for (int page = 0; page < pages.Count; page++)
        {
            int word = 16 + (page / 16);
            bool used = (pages.Word(descriptor.Pages[(word / 256) + 1], word % 256) & (0x8000 >> (page % 16))) != 0;
            used.Should().Be(page == 0 || pages.Label(page).Id != AltoFileId.Free, $"page {page}");
        }

        pages.Word(descriptor.Pages[1], 9).Should().Be((ushort)free);
        files.FreePages.Should().Be(free);
        pages.Word(descriptor.Pages[1], 5).Should().Be(files.Files.Max(file => file.Id.SerialLow));
    }

    private static byte[] New(string extension) => NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "alto"), extension);

    private static AltoFileSystem Files(byte[] image) =>
        AltoFileSystem.Open(image) ?? throw new AssertFailedException("The image has no Alto file system.");

    private static IEditableVolume Open(byte[] image) =>
        (IEditableVolume)MediaRecognizer.Read(image, ".dsk").Should().ContainSingle().Which.Volumes.Should().ContainSingle().Subject;

    private static byte[] Contents(int length, int seed = 1)
    {
        byte[] contents = new byte[length];
        new Random(seed).NextBytes(contents);
        return contents;
    }
}
