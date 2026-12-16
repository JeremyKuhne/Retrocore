// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's floppy disk and ProFile save to their images: the floppy as the DiskCopy 4.2 image it came from, the
///  ProFile as the raw or DiskCopy image it held, whatever its file is named; and a disk the controller ejects is kept
///  for the host.
/// </summary>
[TestClass]
public sealed class LisaMediaTests
{
    private const int Strobe = 8;
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-lisa-media-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A floppy disk a launch inserts saves to its own image, keeping a backup, with what the controller wrote; Save
    ///  As writes a <c>.dc42</c>, and a format the drive does not save is refused.
    /// </summary>
    [TestMethod]
    public void TheFloppySavesItsDiskCopyImage()
    {
        string path = Path.Join(s_root, $"work-{Guid.NewGuid():N}.image");
        byte[] tags = new byte[800 * DiskCopyImage.TagSize];
        byte[] original = DiskCopyImage.Create("Work", new byte[409_600], tags, formatByte: 2).ToImage();
        File.WriteAllBytes(path, original);
        string roms = LisaDebugTargetTests.RomFolder();
        try
        {
            JsonObject arguments = new() { ["romDirectory"] = roms, ["disks"] = new JsonArray(path) };
            LisaDebugTarget target = LisaDebugTarget.Launch(arguments);
            LisaSonyDrive drive = target.Devices.OfType<LisaSonyDrive>().Single();
            drive.Info.Operations.HasFlag(MediaOperations.Save).Should().BeTrue();
            drive.Media?.Format.Should().Be("IMAGE");
            DiskCopyImage disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
            MediaActions.Source(disk)?.Codec.Should().BeOfType<DiskCopyCodec>();

            byte[] sectorTags = Enumerable.Repeat((byte)0x11, DiskCopyImage.TagSize).ToArray();
            disk.WriteSector(3, 0, 2, sectorTags, Enumerable.Repeat((byte)0x5A, 512).ToArray());
            MediaActions.HasUnsaved(drive).Should().BeTrue();

            JsonObject answer = MediaActions.Device(drive, "save", Speaking()) ?? [];
            answer.String("outcome").Should().Be("saved");
            File.ReadAllBytes(answer.String("backup") ?? "").Should().Equal(original);
            drive.Media?.Changed.Should().BeFalse();
            DiskCopyImage saved = DiskCopyImage.Load(File.ReadAllBytes(path));
            saved.SectorData(3, 0, 2).ToArray().Should().AllBeEquivalentTo((byte)0x5A);
            saved.SectorTags(3, 0, 2).ToArray().Should().AllBeEquivalentTo((byte)0x11);
            saved.Name.Should().Be("Work");

            string copy = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.dc42");
            JsonObject saveAs = Speaking();
            saveAs["path"] = copy;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            drive.Media?.Format.Should().Be("DC42");
            DiskCopyImage.Load(File.ReadAllBytes(copy)).SectorData(3, 0, 2).ToArray().Should().AllBeEquivalentTo((byte)0x5A);

            JsonObject asWoz = Speaking();
            asWoz["path"] = Path.Join(s_root, "work.woz");
            Action wrong = () => MediaActions.Save(drive, asWoz);
            wrong.Should().Throw<ArgumentException>().WithMessage("*.image, .dc42*");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  A ProFile's image saves back as the kind it held, whatever its name: a raw <c>.image</c> raw, and LisaEm's
    ///  DiskCopy image, even named <c>.image</c>, as DiskCopy with its name; Save As <c>.dc42</c> writes DiskCopy, with
    ///  the name the disk's image had.
    /// </summary>
    [TestMethod]
    public void TheProFileSavesAsWhatItHeld()
    {
        TaggedBlockDevice blank = new(blockCount: 32, ProFileImage.TagSize);
        string raw = Path.Join(s_root, $"raw-{Guid.NewGuid():N}.image");
        File.WriteAllBytes(raw, ProFileImage.ToRawImage(blank));
        string lisaEm = Path.Join(s_root, $"lisaem-{Guid.NewGuid():N}.image");
        File.WriteAllBytes(lisaEm, ProFileImage.ToDiskCopyImage(blank, "Mine"));
        string roms = LisaDebugTargetTests.RomFolder();
        try
        {
            ProFileDrive drive = Launch(roms, raw);
            drive.Info.Operations.HasFlag(MediaOperations.Save).Should().BeTrue();
            drive.Media?.Format.Should().Be("IMAGE");
            WriteBlock(drive, 5, 0x6B);
            MediaActions.Device(drive, "save", Speaking())?.String("outcome").Should().Be("saved");
            byte[] saved = File.ReadAllBytes(raw);
            ProFileImage.IsDiskCopy(saved).Should().BeFalse("a raw image saves raw");
            ReadBlock(ProFileImage.LoadRaw(saved), 5).Should().AllBeEquivalentTo((byte)0x6B);

            string copy = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.dc42");
            JsonObject saveAs = Speaking();
            saveAs["path"] = copy;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            drive.Media?.Format.Should().Be("DC42");
            ReadBlock(ProFileImage.LoadDiskCopy(File.ReadAllBytes(copy)), 5).Should().AllBeEquivalentTo((byte)0x6B);

            ProFileDrive other = Launch(roms, lisaEm);
            other.Media?.Format.Should().Be("DC42", "the image holds a DiskCopy image, whatever its name");
            WriteBlock(other, 7, 0x3C);
            MediaActions.Device(other, "save", Speaking())?.String("outcome").Should().Be("saved");
            byte[] kept = File.ReadAllBytes(lisaEm);
            ProFileImage.IsDiskCopy(kept).Should().BeTrue();
            kept[0].Should().Be(4);
            System.Text.Encoding.Latin1.GetString(kept, 1, 4).Should().Be("Mine", "the image keeps its name");
            ReadBlock(ProFileImage.LoadDiskCopy(kept), 7).Should().AllBeEquivalentTo((byte)0x3C);

            string named = Path.Join(s_root, $"named-{Guid.NewGuid():N}.dc42");
            JsonObject saveNamed = Speaking();
            saveNamed["path"] = named;
            MediaActions.Save(other, saveNamed).String("outcome").Should().Be("saved");
            System.Text.Encoding.Latin1.GetString(File.ReadAllBytes(named), 1, 4).Should().Be("Mine", "Save As keeps it");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  The controller's eject command takes the disk out and the drive keeps it, with its name and format, until the
    ///  host takes it, once; the host's own eject keeps nothing.
    /// </summary>
    [TestMethod]
    public void AControllerEjectKeepsTheDiskForTheHost()
    {
        LisaSonyDrive drive = new();
        DiskCopyImage disk = DiskCopyImage.Create("Kept", new byte[409_600], [], formatByte: 2);
        drive.Insert(disk, "kept.image", "IMAGE");
        drive.HasEjected.Should().BeFalse();

        drive.SetLines(0x7, select: false);
        drive.SetLines(0x7 | Strobe, select: false);
        drive.Disk.Should().BeNull("command 7 ejects");
        drive.HasEjected.Should().BeTrue();
        drive.TakeEjected().Should().Equal(new EjectedMedium(disk, "kept.image", "IMAGE"));
        drive.HasEjected.Should().BeFalse();
        drive.TakeEjected().Should().BeEmpty();

        drive.Insert(disk, "kept.image", "IMAGE");
        drive.Eject().Should().BeSameAs(disk);
        drive.HasEjected.Should().BeFalse("the host's eject hands the disk back itself");
    }

    /// <summary>
    ///  A changed floppy disk and ProFile kept as the machine stops come back in the next machine's drives, still
    ///  changed and with their images' codecs, so each saves to its image as it was: the floppy DiskCopy, the LisaEm
    ///  ProFile image DiskCopy with its name.
    /// </summary>
    [TestMethod]
    public void KeptDisksComeBackWithTheirImagesCodecs()
    {
        string id = $"test-{Guid.NewGuid():N}";
        string floppyPath = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.image");
        File.WriteAllBytes(floppyPath, DiskCopyImage.Create("Kept", new byte[409_600], [], formatByte: 2).ToImage());
        string profilePath = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.image");
        TaggedBlockDevice blank = new(blockCount: 32, ProFileImage.TagSize);
        File.WriteAllBytes(profilePath, ProFileImage.ToDiskCopyImage(blank, "Mine"));

        (LisaSonyDrive floppy, ProFileDrive profile) = Drives(floppyPath, profilePath);
        DiskCopyImage disk = floppy.Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.WriteSector(1, 0, 4, new byte[DiskCopyImage.TagSize], Enumerable.Repeat((byte)0x77, 512).ToArray());
        WriteBlock(profile, 9, 0x2D);
        RecoveryJournal first = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        first.Commit(MediaActions.Journal([floppy, profile], first), close: true);

        (LisaSonyDrive nextFloppy, ProFileDrive nextProfile) = Drives(floppyPath, profilePath);
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        MediaActions.Recover([nextFloppy, nextProfile], journal).Should().BeEmpty();
        nextFloppy.Media?.Changed.Should().BeTrue();
        nextProfile.Media?.Changed.Should().BeTrue();
        DiskCopyImage back = nextFloppy.Disk ?? throw new InvalidOperationException("The drive is empty.");
        MediaActions.Source(back)?.Codec.Should().BeOfType<DiskCopyCodec>().Which.Format.Should().Be("IMAGE");
        IBlockDevice blocks = nextProfile.Image ?? throw new InvalidOperationException("The ProFile is empty.");
        ProFileImageCodec? codec = MediaActions.Source((TaggedBlockDevice)blocks)?.Codec as ProFileImageCodec;
        codec.Should().NotBeNull();
        codec?.Name.Should().Be("Mine");

        MediaActions.Device(nextFloppy, "save", Speaking())?.String("outcome").Should().Be("saved");
        MediaActions.Device(nextProfile, "save", Speaking())?.String("outcome").Should().Be("saved");
        DiskCopyImage saved = DiskCopyImage.Load(File.ReadAllBytes(floppyPath));
        saved.SectorData(1, 0, 4).ToArray().Should().AllBeEquivalentTo((byte)0x77);
        byte[] kept = File.ReadAllBytes(profilePath);
        System.Text.Encoding.Latin1.GetString(kept, 1, 4).Should().Be("Mine");
        ReadBlock(ProFileImage.LoadDiskCopy(kept), 9).Should().AllBeEquivalentTo((byte)0x2D);
        journal.Commit(MediaActions.Journal([nextFloppy, nextProfile], journal), close: true);
    }

    // A Lisa floppy drive and ProFile with the images in them, inserted as a launch inserts them.
    private static (LisaSonyDrive Floppy, ProFileDrive ProFile) Drives(string floppyPath, string profilePath)
    {
        LisaSonyDrive floppy = new();
        byte[] floppyBytes = File.ReadAllBytes(floppyPath);
        (DiskCopyImage disk, DiskCopyCodec diskCodec) = DiskCopyCodec.Load(floppyBytes, Path.GetExtension(floppyPath));
        floppy.Insert(disk, floppyPath, diskCodec.Format);
        MediaActions.Register(disk, floppyPath, diskCodec, floppyBytes);

        string[] formats = ["image", "dc42"];
        ProFileDrive profile = new("profile", "ProFile", "Parallel port", () => 0, 1, tagsFirst: true, formats, formats);
        byte[] profileBytes = File.ReadAllBytes(profilePath);
        (TaggedBlockDevice blocks, ProFileImageCodec blockCodec) = ProFileImageCodec.Load(profileBytes);
        profile.Insert(blocks, profilePath, blockCodec.Format);
        MediaActions.Register(blocks, profilePath, blockCodec, profileBytes);
        return (floppy, profile);
    }

    // Launches a Lisa with a ProFile image on its parallel port, and gets the drive.
    private static ProFileDrive Launch(string roms, string profile) =>
        LisaDebugTarget.Launch(new JsonObject { ["romDirectory"] = roms, ["profile"] = profile })
            .Devices.OfType<ProFileDrive>().Single();

    private static void WriteBlock(ProFileDrive drive, uint block, byte value)
    {
        IBlockDevice image = drive.Image ?? throw new InvalidOperationException("The ProFile is empty.");
        image.WriteBlock(block, Enumerable.Repeat(value, 512).ToArray());
    }

    private static byte[] ReadBlock(TaggedBlockDevice device, uint block)
    {
        byte[] data = new byte[512];
        device.ReadBlock(block, data);
        return data;
    }

    // Arguments from a client that speaks the answers.
    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = true };
}
