// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Tpdd;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  What the host keeps of a disk that leaves its drive, as the media persistence plan's third phase has it: a revert
///  reads the image again and a discard lets a changed disk go, each keeping the disk for Undo; a disk the machine
///  ejects with changes is kept until it is saved, put back or let go; and a drive says what its disk changed.
/// </summary>
[TestClass]
public sealed class MediaUndoTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-undo-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Revert reads the image as it is now in place of the changed disk, which Undo puts back, the reverted disk going.
    /// </summary>
    [TestMethod]
    public void RevertReadsTheImageAndUndoPutsTheDiskBack()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("revert.po");
        IMedium changed = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 7, 0x42);
        drive.Media?.Changed.Should().BeTrue();

        JsonObject answer = MediaActions.Device(drive, "revert", [], Machine(drive)) ?? throw new InvalidOperationException("No answer.");
        answer.String("outcome").Should().Be("reverted");
        drive.Media?.Changed.Should().BeFalse("the disk is the image again");
        drive.Medium.Should().NotBeSameAs(changed);
        string undo = answer.String("undo") ?? throw new InvalidOperationException("Nothing to undo.");
        DeviceJson.Write(drive)["undo"]?["id"]?.GetValue<string>().Should().Be(undo);
        DeviceJson.Write(drive)["undo"]?["why"]?.GetValue<string>().Should().Be("reverted");

        JsonObject args = [];
        args["medium"] = undo;
        MediaActions.Device(drive, "undo", args)?.String("outcome").Should().Be("undone");
        drive.Medium.Should().BeSameAs(changed, "Undo puts back the disk the revert dropped");
        drive.Media?.Changed.Should().BeTrue();
        drive.Media?.Label.Should().Be(image);
        MediaActions.Undoable(drive).Should().BeNull();
        DeviceJson.Write(drive)["undo"].Should().BeNull();
    }

    /// <summary>
    ///  A disk changed outside the machine goes in its drive in place of the one there, still the disk of its own image, and
    ///  not when the machine wrote to the drive's since.
    /// </summary>
    [TestMethod]
    public void RewriteChangesTheDiskInItsDrive()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("rewrite.po");
        byte[] before = File.ReadAllBytes(image);
        DriveImage read = MediaActions.ImageOf(drive)?.Invoke() ?? throw new InvalidOperationException("No image.");
        read.IsWhole.Should().BeTrue();
        read.Bytes.Should().Equal(before);
        MediaActions.CanBrowse(drive).Should().BeTrue();
        byte[] changed = [.. before];
        changed[1000] ^= 0xFF;
        JsonObject answer = MediaActions.Rewrite(drive, changed, read.Extension, read.Stamp, image, Machine(drive));
        answer.String("outcome").Should().Be("rewritten");
        answer.String("undo").Should().BeNull("the disk replaced is its image");
        drive.Media.Should().Match<MediaState>(media => media.Label == image && media.Changed);
        MediaActions.Source(drive.Medium ?? throw new InvalidOperationException("The drive is empty."))?.Path.Should().Be(image);
        MediaActions.ImageOf(drive)?.Invoke()?.Bytes.Should().Equal(changed);
        File.ReadAllBytes(image).Should().Equal(before, "nothing is saved yet");

        // The machine writes after the copy was made.
        IMedium written = drive.Medium;
        DriveImage copy = MediaActions.ImageOf(drive)?.Invoke() ?? throw new InvalidOperationException("No image.");
        Write(drive, block: 7, 0x42);
        MediaActions.Rewrite(drive, before, copy.Extension, copy.Stamp, image, Machine(drive)).String("outcome").Should().Be("conflict");
        drive.Medium.Should().BeSameAs(written);
        MediaActions.Rewrite(drive, before, copy.Extension, DiskStamp.Of(written), image, Machine(drive)).String("undo").Should().NotBeNull();
        MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(written);

        // An image the drive does not take leaves the disk where it was, as does a lock.
        IMedium now = drive.Medium;
        Action bad = () => MediaActions.Rewrite(drive, [1, 2, 3], copy.Extension, DiskStamp.Of(now), image, Machine(drive));
        bad.Should().Throw<Exception>().Which.Should().Match(exception => exception is InvalidDataException || exception is ArgumentException);
        drive.Medium.Should().BeSameAs(now);
        now.IsWriteProtected = true;
        Action locked = () => MediaActions.Rewrite(drive, changed, copy.Extension, DiskStamp.Of(now), image, Machine(drive));
        locked.Should().Throw<IOException>().WithMessage("*locked*");
        now.IsWriteProtected = false;

        // A failure once the machine has the changed disk puts the one it had back too.
        Action<string, JsonObject> insert = Machine(drive);
        Action failed = () => MediaActions.Rewrite(drive, changed, copy.Extension, DiskStamp.Of(now), image, InsertAndFail);
        failed.Should().Throw<IOException>().WithMessage("Failed.");
        drive.Medium.Should().BeSameAs(now);
        drive.Media?.Label.Should().Be(image);

        // Another image's disk is never replaced.
        Action other = () => MediaActions.Rewrite(drive, changed, copy.Extension, copy.Stamp, "/other/first.po", insert);
        other.Should().Throw<IOException>().WithMessage("*has rewrite-*.po now. Put first.po back*");
        drive.Medium.Should().BeSameAs(now);

        // A save writes it to the image it is of.
        MediaActions.Device(drive, "save", [])?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(image).Should().Equal(before);

        void InsertAndFail(string action, JsonObject args)
        {
            insert(action, args);
            throw new IOException("Failed.");
        }
    }

    /// <summary>
    ///  A change to the disk of a 2MG file keeps what the file has besides blocks, though its name says it has none.
    /// </summary>
    [TestMethod]
    public void RewriteKeepsATwoImgComment()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("comment.po");
        byte[] file = [.. ProDosChangeTests.TwoImg(File.ReadAllBytes(image)), .. "Mine"u8];
        BinaryPrimitives.WriteInt32LittleEndian(file.AsSpan(0x20), file.Length - 4);
        BinaryPrimitives.WriteInt32LittleEndian(file.AsSpan(0x24), 4);
        File.WriteAllBytes(image, file);
        DeviceAction(drive, image);
        drive.Medium?.IsWriteProtected = false;
        DriveImage read = MediaActions.ImageOf(drive)?.Invoke() ?? throw new InvalidOperationException("No image.");
        read.Extension.Should().Be("2mg");
        byte[] changed = [.. read.Bytes];
        changed[1000] ^= 0xFF;
        MediaActions.Rewrite(drive, changed, read.Extension, read.Stamp, image, Machine(drive)).String("outcome").Should().Be("rewritten");
        MediaActions.Device(drive, "save", [])?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(image).Should().Equal(changed);
        changed[^4..].Should().Equal("Mine"u8.ToArray());
    }

    /// <summary>
    ///  A changed disk let go of by an eject is kept for Undo, which puts it back in the empty drive.
    /// </summary>
    [TestMethod]
    public void DiscardKeepsTheDiskForUndo()
    {
        (Apple2SimpleDisk35Drive drive, _) = Drive("discard.po");
        IMedium changed = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 3, 0x11);

        JsonObject discard = [];
        JsonObject mount = new() { ["device"] = drive.Id, ["generation"] = drive.MountGeneration };
        discard["discards"] = new JsonArray(mount);
        JsonObject ejected = MediaActions.Device(drive, "eject", discard, Machine(drive)) ?? throw new InvalidOperationException("No answer.");
        ejected.String("outcome").Should().Be("discarded");
        drive.Medium.Should().BeNull("the machine ejected the disk let go of");
        KeptDisk kept = MediaActions.Undoable(drive) ?? throw new InvalidOperationException("Nothing kept.");
        kept.Why.Should().Be("discarded");
        ejected.String("undo").Should().Be(kept.Id);

        JsonObject args = [];
        args["medium"] = kept.Id;
        MediaActions.Device(drive, "undo", args)?.String("outcome").Should().Be("undone");
        drive.Medium.Should().BeSameAs(changed);
        drive.Media?.Changed.Should().BeTrue();

        // An old Undo puts back nothing.
        Action again = () => MediaActions.Device(drive, "undo", args);
        again.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Undo over a changed disk asks first, as an eject does.
    /// </summary>
    [TestMethod]
    public void UndoOverAChangedDiskAsks()
    {
        (Apple2SimpleDisk35Drive drive, _) = Drive("over.po");
        Write(drive, block: 1, 0x22);
        string undo = MediaActions.Device(drive, "revert", [], Machine(drive))?.String("undo") ?? "";
        Write(drive, block: 2, 0x33);

        JsonObject args = [];
        args["medium"] = undo;
        MediaActions.Device(drive, "undo", args)?.String("outcome").Should().Be("changed");

        // Let go of, the disk Undo replaces is the one the next Undo puts back.
        IMedium replaced = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        JsonObject mount = new() { ["device"] = drive.Id, ["generation"] = drive.MountGeneration };
        args["discards"] = new JsonArray(mount);
        JsonObject undone = MediaActions.Device(drive, "undo", args) ?? throw new InvalidOperationException("No answer.");
        undone.String("outcome").Should().Be("undone");
        KeptDisk next = MediaActions.Undoable(drive) ?? throw new InvalidOperationException("Nothing kept.");
        next.Medium.Should().BeSameAs(replaced);
        undone.String("undo").Should().Be(next.Id);
    }

    /// <summary>
    ///  An insert over a changed disk let go of that fails, as for an image that cannot be read, leaves the disk and
    ///  the Undo there was.
    /// </summary>
    [TestMethod]
    public void FailedInsertKeepsTheUndoThereWas()
    {
        (Apple2SimpleDisk35Drive drive, _) = Drive("failed.po");
        Write(drive, block: 1, 0x22);
        string undo = MediaActions.Device(drive, "revert", [], Machine(drive))?.String("undo") ?? "";
        Write(drive, block: 2, 0x33);
        IMedium current = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");

        string bad = Path.Join(s_root, $"bad-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(bad, new byte[100]);
        JsonObject insert = [];
        insert["path"] = bad;
        JsonObject mount = new() { ["device"] = drive.Id, ["generation"] = drive.MountGeneration };
        insert["discards"] = new JsonArray(mount);
        Action failing = () => MediaActions.Device(drive, "insert", insert, Machine(drive));
        failing.Should().Throw<Exception>();
        drive.Medium.Should().BeSameAs(current);
        MediaActions.Undoable(drive)?.Id.Should().Be(undo, "the Undo there was stays");
    }

    /// <summary>
    ///  The Kaypro's legacy media request keeps changed disks for revert and discard Undo, without acting twice or
    ///  dropping the disk when a replacement cannot be read.
    /// </summary>
    [TestMethod]
    public void KayproLegacyMediaKeepsRevertAndDiscardUndo()
    {
        KayproDebugTarget target = new(KayproTests.Create());
        FloppyDrive drive = target.Machine.Drives[1];
        string path = Path.Join(s_root, $"kaypro-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, new byte[KayproFormat.SingleSidedLength]);
        JsonObject insert = Legacy("disk", "insert", path);
        insert["drive"] = 1;
        JsonObject inserted = target.Requests["retro/media"](insert);
        JsonObject diskState = RequiredState(inserted["disks"]?[1], "disk");
        RequiredField(diskState, "mounted").GetValue<bool>().Should().BeTrue();

        FloppyDisk changed = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        changed.Write(changed.Track(0, 0)[0], Enumerable.Repeat((byte)0x5A, 512).ToArray(), 0xFB, crcError: false);
        JsonObject bad = Legacy("disk", "insert", Path.Join(s_root, $"missing-{Guid.NewGuid():N}.img"));
        bad["drive"] = 1;
        bad["discard"] = true;
        Action failing = () => target.Requests["retro/media"](bad);
        failing.Should().Throw<FileNotFoundException>();
        drive.Disk.Should().BeSameAs(changed);
        MediaActions.Undoable(drive).Should().BeNull();

        JsonObject revert = Legacy("disk", "revert");
        revert["drive"] = 1;
        string undo = target.Requests["retro/media"](revert).String("undo") ?? throw new InvalidOperationException("No Undo.");
        drive.Disk.Should().NotBeSameAs(changed).And.NotBeNull();
        (drive.Media ?? throw new AssertFailedException("The drive has no media.")).Changed.Should().BeFalse();
        JsonObject putBack = Legacy("disk", "undo");
        putBack["drive"] = 1;
        putBack["medium"] = undo;
        target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
        drive.Disk.Should().BeSameAs(changed);

        JsonObject eject = Legacy("disk", "eject");
        eject["drive"] = 1;
        int generation = drive.MountGeneration;
        target.Requests["retro/media"](eject).String("outcome").Should().Be("changed");
        eject["discards"] = new JsonArray(new JsonObject { ["device"] = drive.Id, ["generation"] = generation });
        JsonObject discarded = target.Requests["retro/media"](eject);
        discarded.String("outcome").Should().Be("discarded");
        discarded.String("undo").Should().NotBeNull();
        diskState = RequiredState(discarded["disks"]?[1], "disk");
        RequiredField(diskState, "mounted").GetValue<bool>().Should().BeFalse("legacy callers still get the drive state");
        putBack["medium"] = discarded.String("undo");
        target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
        drive.Disk.Should().BeSameAs(changed);
    }

    /// <summary>
    ///  The Lisa's legacy floppy and ProFile both retain their own disk for revert and discard Undo.
    /// </summary>
    /// <param name="device">The legacy device name.</param>
    [TestMethod]
    [DataRow("disk")]
    [DataRow("profile")]
    public void LisaLegacyMediaKeepsRevertAndDiscardUndo(string device)
    {
        string roms = LisaDebugTargetTests.RomFolder();
        try
        {
            LisaDebugTarget target = LisaDebugTarget.Launch(new JsonObject { ["romDirectory"] = roms });
            string path = Path.Join(s_root, $"lisa-{Guid.NewGuid():N}.image");
            byte[] original = device == "disk"
                ? DiskCopyImage.Create("Work", new byte[409_600], [], formatByte: 2).ToImage()
                : ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize));

            File.WriteAllBytes(path, original);
            target.Requests["retro/media"](Legacy(device, "insert", path));
            IMediumSlot drive = device == "disk" ? target.Machine.Bus.Floppy.Drive : target.Machine.Bus.ProFile.Drive;
            IMedium changed = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
            switch (changed)
            {
                case DiskCopyImage disk:
                    disk.WriteSector(1, 0, 2, new byte[DiskCopyImage.TagSize], Enumerable.Repeat((byte)0x5A, 512).ToArray());
                    break;
                case TaggedBlockDevice blocks:
                    blocks.WriteBlock(2, Enumerable.Repeat((byte)0x5A, 512).ToArray());
                    break;
            }

            string bad = Path.Join(s_root, $"bad-lisa-{Guid.NewGuid():N}.image");
            File.WriteAllBytes(bad, [1, 2, 3]);
            JsonObject invalid = Legacy(device, "insert", bad);
            invalid["discard"] = true;
            Action failing = () => target.Requests["retro/media"](invalid);
            failing.Should().Throw<InvalidDataException>();
            drive.Medium.Should().BeSameAs(changed);
            IDevice actual = target.Devices.Installed.Single(candidate => candidate.Id == (device == "disk" ? "floppy" : "profile"));
            MediaActions.Undoable(actual).Should().BeNull();

            string undo = target.Requests["retro/media"](Legacy(device, "revert")).String("undo")
                ?? throw new InvalidOperationException("No Undo.");

            IMedium reverted = drive.Medium ?? throw new AssertFailedException("The drive has no medium.");
            reverted.Should().NotBeSameAs(changed);
            changed.IsDirty.Should().BeTrue();
            reverted.IsDirty.Should().BeFalse();
            JsonObject putBack = Legacy(device, "undo");
            putBack["medium"] = undo;
            target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
            drive.Medium.Should().BeSameAs(changed);

            JsonObject eject = Legacy(device, "eject");
            target.Requests["retro/media"](eject).String("outcome").Should().Be("changed");
            eject["discard"] = true;
            JsonObject discarded = target.Requests["retro/media"](eject);
            discarded.String("outcome").Should().Be("discarded");
            discarded.String("undo").Should().NotBeNull();
            JsonObject mounted = RequiredState(device == "disk" ? discarded["disks"]?[0] : discarded["profile"], device);
            RequiredField(mounted, "mounted").GetValue<bool>().Should().BeFalse();
            putBack["medium"] = discarded.String("undo");
            target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
            drive.Medium.Should().BeSameAs(changed);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  Both TPDD models work through legacy media requests: insert, save, revert, discard and Undo use the same disk
    ///  as the modern device, and a failed replacement keeps it.
    /// </summary>
    /// <param name="model">The disk's drive model.</param>
    /// <param name="extension">Its image's extension.</param>
    [TestMethod]
    [DataRow(TpddModel.Tpdd1, "pdd1")]
    [DataRow(TpddModel.Tpdd2, "pdd2")]
    public void Model100LegacyTpddKeepsItsDisk(TpddModel model, string extension)
    {
        Trs80Model100DebugTarget target = new(new(new(), new(new byte[Trs80Model100Roms.RomSize])));
        Trs80Model100DiskDrive drive = target.Machine.Bus.Serial.DiskDrive;
        string path = Path.Join(s_root, $"tpdd-{Guid.NewGuid():N}.{extension}");
        File.WriteAllBytes(path, TpddDisk.Create(model).ToImage());
        JsonObject state = target.Requests["retro/media"](Legacy("tpdd", "insert", path));
        JsonObject tpdd = RequiredState(state["tpdd"], "tpdd");
        RequiredField(tpdd, "path").GetValue<string>().Should().Be(path);
        RequiredField(tpdd, "format").GetValue<string>().Should().Be(extension.ToUpperInvariant());
        state["cassette"].Should().NotBeNull();

        TpddDisk changed = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        JsonObject protection = Legacy("tpdd", "writeProtect");
        protection["writeProtected"] = true;
        tpdd = RequiredState(target.Requests["retro/media"](protection)["tpdd"], "tpdd");
        RequiredField(tpdd, "writeProtected").GetValue<bool>().Should().BeTrue();
        protection["writeProtected"] = false;
        tpdd = RequiredState(target.Requests["retro/media"](protection)["tpdd"], "tpdd");
        RequiredField(tpdd, "writeProtected").GetValue<bool>().Should().BeFalse();
        changed.WriteData(2, 0, [0x5A]);
        JsonObject bad = Legacy("tpdd", "insert", Path.Join(s_root, $"missing-{Guid.NewGuid():N}.{extension}"));
        bad["discard"] = true;
        Action failing = () => target.Requests["retro/media"](bad);
        failing.Should().Throw<ArgumentException>().WithMessage("*does not exist*");
        drive.Disk.Should().BeSameAs(changed);
        MediaActions.Undoable(drive).Should().BeNull();

        target.Requests["retro/media"](Legacy("tpdd", "save")).String("outcome").Should().Be("saved");
        (drive.Media ?? throw new AssertFailedException("The TPDD has no media.")).Changed.Should().BeFalse();
        TpddDisk.Load(File.ReadAllBytes(path)).Data(2)[0].Should().Be(0x5A);
        changed.WriteData(2, 0, [0x6B]);
        string undo = target.Requests["retro/media"](Legacy("tpdd", "revert")).String("undo")
            ?? throw new InvalidOperationException("No Undo.");

        TpddDisk reverted = drive.Disk ?? throw new AssertFailedException("The TPDD has no disk.");
        reverted.Should().NotBeSameAs(changed);
        reverted.Data(2)[0].Should().Be(0x5A);
        JsonObject putBack = Legacy("tpdd", "undo");
        putBack["medium"] = undo;
        target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
        drive.Disk.Should().BeSameAs(changed);

        JsonObject eject = Legacy("tpdd", "eject");
        target.Requests["retro/media"](eject).String("outcome").Should().Be("changed");
        eject["discard"] = true;
        JsonObject discarded = target.Requests["retro/media"](eject);
        discarded.String("outcome").Should().Be("discarded");
        discarded.String("undo").Should().NotBeNull();
        tpdd = RequiredState(discarded["tpdd"], "tpdd");
        tpdd.ContainsKey("path").Should().BeTrue("the empty drive still reports its path");
        tpdd["path"].Should().BeNull();
        putBack["medium"] = discarded.String("undo");
        target.Requests["retro/media"](putBack).String("outcome").Should().Be("undone");
        drive.Disk.Should().BeSameAs(changed);
    }

    /// <summary>
    ///  The TPDD's legacy disk alias also takes a folder; replacing a dirty disk asks first and Undo restores it, and
    ///  the cassette remains the default legacy device.
    /// </summary>
    [TestMethod]
    public void Model100LegacyTpddTakesFoldersWithoutTouchingTheCassette()
    {
        Trs80Model100DebugTarget target = new(new(new(), new(new byte[Trs80Model100Roms.RomSize])));
        Trs80Model100DiskDrive drive = target.Machine.Bus.Serial.DiskDrive;
        string folder = Path.Join(s_root, $"tpdd-folder-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string tape = Path.Join(s_root, $"tpdd-cassette-{Guid.NewGuid():N}.wav");
        JsonObject cassette = [];
        cassette["action"] = "record";
        cassette["path"] = tape;
        target.Requests["retro/media"](cassette)["cassette"]?["path"]?.GetValue<string>().Should().Be(tape);

        string image = Path.Join(s_root, $"tpdd-folder-disk-{Guid.NewGuid():N}.pdd1");
        File.WriteAllBytes(image, TpddDisk.Create(TpddModel.Tpdd1).ToImage());
        target.Requests["retro/media"](Legacy("tpdd", "insert", image));
        TpddDisk changed = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        changed.WriteData(2, 0, [0x5A]);
        JsonObject insert = Legacy("disk", "insert", folder);
        target.Requests["retro/media"](insert).String("outcome").Should().Be("changed");
        insert["discard"] = true;
        JsonObject discarded = target.Requests["retro/media"](insert);
        discarded.String("outcome").Should().Be("discarded");
        discarded["tpdd"]?["format"]?.GetValue<string>().Should().Be("Folder");
        discarded["cassette"]?["path"]?.GetValue<string>().Should().Be(tape);
        drive.Folder?.Path.Should().Be(folder);
        JsonObject undo = Legacy("tpdd", "undo");
        undo["medium"] = discarded.String("undo");
        target.Requests["retro/media"](undo).String("outcome").Should().Be("undone");
        drive.Disk.Should().BeSameAs(changed);
        Directory.Exists(folder).Should().BeTrue();
        Action wrong = () => target.Requests["retro/media"](Legacy("other", "eject"));
        wrong.Should().Throw<ArgumentException>().WithMessage("*cassette or tpdd*");
    }

    /// <summary>
    ///  Before the host puts a disk in a drive in place of a changed one, as a project launch does with its built
    ///  image, the changed one is kept as an ejected one is, with why it went; an unchanged one is its image and is not.
    /// </summary>
    [TestMethod]
    public void ReplacedChangedDisksAreKept()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("replaced.po");
        DeviceAction(drive, image);
        MediaActions.KeepReplaced(drive, "the build's disk took its place");
        MediaActions.Ejected(drive).Should().BeEmpty("an unchanged disk is its image");

        IMedium changed = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 3, 0x66);
        MediaActions.KeepReplaced(drive, "the build's disk took its place");
        KeptDisk kept = MediaActions.Ejected(drive).Single();
        (kept.Medium, kept.Label, kept.Why).Should().Be((changed, image, "the build's disk took its place"));
    }

    /// <summary>
    ///  A changed disk the machine ejects is kept under its drive until it is saved, put back or let go; an unchanged
    ///  one is its image and goes.
    /// </summary>
    [TestMethod]
    public void MachineEjectedDisksAreKept()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("ejected.po");
        drive.EjectByProgram();
        MediaActions.Ejected(drive).Should().BeEmpty("an unchanged disk is its image");

        DeviceAction(drive, image);
        IMedium first = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 9, 0x44);
        drive.EjectByProgram();
        KeptDisk kept = MediaActions.Ejected(drive).Single();
        kept.Medium.Should().BeSameAs(first);
        kept.Label.Should().Be(image);
        JsonObject listed = DeviceJson.Write(drive);
        listed["ejected"]?[0]?["changed"]?.GetValue<bool>().Should().BeTrue();
        listed["ejected"]?[0]?["why"]?.GetValue<string>().Should().Be("ejected");

        // Saved where it came from, it is the image and goes from the list.
        JsonObject save = [];
        save["ejected"] = kept.Id;
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(image).AsSpan(9 * 512, 512).ToArray().Should().AllBeEquivalentTo((byte)0x44);
        MediaActions.Ejected(drive).Should().BeEmpty();

        // Another, put back in the drive.
        DeviceAction(drive, image);
        Write(drive, block: 10, 0x55);
        IMedium second = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        drive.EjectByProgram();
        JsonObject again = [];
        again["ejected"] = MediaActions.Ejected(drive).Single().Id;
        MediaActions.Device(drive, "insertAgain", again)?.String("outcome").Should().Be("inserted");
        drive.Medium.Should().BeSameAs(second);
        MediaActions.Ejected(drive).Should().BeEmpty();

        // And one let go, which Undo puts back among the ejected.
        drive.EjectByProgram();
        JsonObject discard = [];
        discard["ejected"] = MediaActions.Ejected(drive).Single().Id;
        string undo = MediaActions.Device(drive, "discard", discard)?.String("undo") ?? "";
        MediaActions.Ejected(drive).Should().BeEmpty();
        JsonObject args = [];
        args["medium"] = undo;
        MediaActions.Device(drive, "undo", args)?.String("outcome").Should().Be("undone");
        MediaActions.Ejected(drive).Single().Medium.Should().BeSameAs(second);

        // A card with a changed ejected disk asks about it, as it would go with the card: let go by its id, the card
        // comes out.
        KeptDisk held = MediaActions.Ejected(drive).Single();
        JsonObject asked = MediaActions.Hardware([drive.Id], [drive], "removeCard", []) ?? throw new InvalidOperationException("No answer.");
        asked.String("outcome").Should().Be("changed");
        asked.String("ejected").Should().Be(held.Id);
        asked["generation"].Should().BeNull("letting go of an ejected disk says nothing about the one in the drive");
        JsonObject release = [];
        JsonObject entry = new() { ["device"] = drive.Id, ["ejected"] = held.Id };
        release["discards"] = new JsonArray(entry);
        MediaActions.Hardware([drive.Id], [drive], "removeCard", release).Should().BeNull();

        // Put back while another ejected disk is let go of: that one's Undo stays.
        DeviceAction(drive, image);
        Write(drive, block: 11, 0x66);
        drive.EjectByProgram();
        KeptDisk third = MediaActions.Ejected(drive).Last();
        JsonObject letGo = [];
        letGo["ejected"] = third.Id;
        MediaActions.Device(drive, "discard", letGo);
        JsonObject back = [];
        back["ejected"] = MediaActions.Ejected(drive).Single().Id;
        MediaActions.Device(drive, "insertAgain", back)?.String("outcome").Should().Be("inserted");
        MediaActions.Undoable(drive)?.Id.Should().Be(third.Id, "Insert Again leaves another disk's Undo");
    }

    /// <summary>
    ///  A kept disk its drive refuses, a Model 44 pack while the Alto's other drive holds a Model 31's, stays kept, and
    ///  the drive keeps the disk it has.
    /// </summary>
    [TestMethod]
    public void ARefusedDiskLeavesTheDrivesOwn()
    {
        AltoDiskController disk = new();
        DiabloDrive drive = disk.Drives[0];
        drive.Insert(new DiabloPack(DiabloModel.Model44), "large", DiabloPackCodec.Name, changed: true);
        MediaActions.KeepReplaced(drive, "replaced");
        DiabloPack small = new();
        drive.Insert(small, "small", DiabloPackCodec.Name);
        disk.Drives[1].Insert(new DiabloPack(), "other", DiabloPackCodec.Name);

        JsonObject again = new() { ["ejected"] = MediaActions.Ejected(drive).Single().Id };
        Action insert = () => MediaActions.Device(drive, "insertAgain", again);
        insert.Should().Throw<ArgumentException>().WithMessage("*Model 44*other pack*");
        drive.Pack.Should().BeSameAs(small);
        drive.Media?.Label.Should().Be("small");
        MediaActions.Ejected(drive).Should().ContainSingle();

        disk.Drives[1].Eject();
        MediaActions.Device(drive, "insertAgain", again)?.String("outcome").Should().Be("inserted");
        disk.Model.Should().Be(DiabloModel.Model44);
    }

    /// <summary>
    ///  A drive says how its disk differs from its image, by the image's own unit: blocks of a block image, sectors on
    ///  their tracks for a sector image.
    /// </summary>
    [TestMethod]
    public void DifferencesAreByTheImagesUnit()
    {
        (Apple2SimpleDisk35Drive drive, _) = Drive("differences.po");
        Differences(drive)?["count"]?.GetValue<int>().Should().Be(0);
        Write(drive, block: 7, 0x42);
        Write(drive, block: 8, 0x42);
        Write(drive, block: 200, 0x42);
        JsonObject differences = Differences(drive) ?? throw new InvalidOperationException("No differences.");
        differences.String("unit").Should().Be("block");
        differences["count"]?.GetValue<int>().Should().Be(3);
        differences.String("summary").Should().Be("blocks 7-8, 200");

        // A 2MG's blocks, not the bytes after them: only a changed block counts.
        byte[] data = new byte[1600 * 512];
        byte[] twoImg = [.. TwoImgContainer.Create(1600).Wrap(data, locked: false), .. new byte[512]];
        string container = Path.Join(s_root, $"container-{Guid.NewGuid():N}.2mg");
        File.WriteAllBytes(container, twoImg);
        (Apple2SimpleDisk35Drive wrapped, _) = Drive("wrapped.po");
        DeviceAction(wrapped, container);
        twoImg[^1] = 0x77;
        Rebase(wrapped, container, twoImg);
        Differences(wrapped)?["count"]?.GetValue<int>().Should().Be(0, "the bytes after the blocks are not blocks");
        Write(wrapped, block: 5, 0x42);
        Differences(wrapped)?.String("summary").Should().Be("block 5");

        // A Disk II .dsk: 256-byte sectors, 16 to a track.
        string dsk = Path.Join(s_root, $"sectors-{Guid.NewGuid():N}.dsk");
        byte[] bytes = new byte[35 * 4096];
        File.WriteAllBytes(dsk, bytes);
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive floppy = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        LoadedDisk loaded = DiskIIImage.Load(bytes, ".dsk", writable: true);
        MediaActions.Register(loaded.Disk, dsk, loaded.Codec, bytes);
        floppy.Insert(loaded.Disk, dsk, "DSK");
        bytes[((17 * 16) + 3) * 256] = 1;
        bytes[(18 * 16) * 256] = 1;
        Rebase(floppy, dsk, bytes);
        JsonObject sectors = Differences(floppy) ?? throw new InvalidOperationException("No differences.");
        sectors.String("unit").Should().Be("sector");
        sectors["count"]?.GetValue<int>().Should().Be(2);
        sectors.String("summary").Should().Be("tracks 17-18");

        // A JVC: the sectors its header gives, and none counted against a file whose header gives another geometry.
        string jvc = Path.Join(s_root, $"coco-{Guid.NewGuid():N}.dsk");
        byte[] body = new byte[JvcFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize];
        File.WriteAllBytes(jvc, [18, 1, .. body]);
        CocoMachine coco = CocoDiskTests.Create(CocoModel.Coco2);
        FloppyDrive cocoDrive = coco.Bus.DiskController?.Drives[0] ?? throw new InvalidOperationException("No disk controller.");
        FloppyMedia.Insert(cocoDrive, jvc, FloppyFamily.Coco);
        body[(((5 * JvcFormat.SectorsPerTrack) + 2) * JvcFormat.SectorSize) + 9] = 1;
        Rebase(cocoDrive, jvc, [18, 1, .. body]);
        JsonObject jvcSectors = Differences(cocoDrive) ?? throw new InvalidOperationException("No differences.");
        jvcSectors["count"]?.GetValue<int>().Should().Be(1);
        jvcSectors.String("summary").Should().Be("track 5");
        Rebase(cocoDrive, jvc, [9, 2, .. body]);
        Differences(cocoDrive).Should().BeNull("the file's sectors are not where the disk's header puts them");

        // An Alto pack: a track is a cylinder, both heads' twelve sectors.
        string pack = Path.Join(s_root, $"alto-{Guid.NewGuid():N}.dsk");
        byte[] image = new DiabloPack().ToImage();
        File.WriteAllBytes(pack, image);
        DiabloDrive diablo = new AltoDiskController().Drives[0];
        (DiabloPack diabloPack, DiabloPackCodec diabloCodec) = DiabloPackCodec.Load(image);
        diablo.Insert(diabloPack, pack, diabloCodec.Format);
        MediaActions.Register(diabloPack, pack, diabloCodec, image);
        image[(DiabloPack.Index(40, 1, 3) * DiabloPack.ImageSectorWords * 2) + 20] = 1;
        Rebase(diablo, pack, image);
        JsonObject packSectors = Differences(diablo) ?? throw new InvalidOperationException("No differences.");
        packSectors["count"]?.GetValue<int>().Should().Be(1);
        packSectors.String("summary").Should().Be("track 40");

        // A Trident pack the same, its five heads' nine sectors each.
        string hard = Path.Join(s_root, $"alto-{Guid.NewGuid():N}.dsk80");
        image = new TridentPack(TridentModel.T80).ToImage();
        File.WriteAllBytes(hard, image);
        TridentDrive tridentDrive = new TridentController(1).Drives[0];
        (TridentPack tridentPack, TridentPackCodec tridentCodec) = TridentPackCodec.Load(image);
        tridentDrive.Insert(tridentPack, hard, tridentCodec.Format);
        MediaActions.Register(tridentPack, hard, tridentCodec, image);
        image[(tridentPack.Index(40, 3, 3) * TridentPack.ImageSectorWords * 2) + 40] = 1;
        Rebase(tridentDrive, hard, image);
        JsonObject hardSectors = Differences(tridentDrive) ?? throw new InvalidOperationException("No differences.");
        hardSectors.String("summary").Should().Be("track 40");
    }

    /// <summary>
    ///  A file changed outside Retrocore is not counted as the machine's changes: with the bytes the disk was read
    ///  from gone, nothing tells the two apart, so no differences are given until they match again.
    /// </summary>
    [TestMethod]
    public void AnOutsideEditIsNotTheMachinesChange()
    {
        (Apple2SimpleDisk35Drive drive, string image) = Drive("outside.po");
        Write(drive, block: 100, 0x42);
        byte[] read = File.ReadAllBytes(image);
        byte[] edited = [.. read];
        edited[1171 * 512] ^= 0xFF;
        File.WriteAllBytes(image, edited);
        Differences(drive).Should().BeNull("the file is not the one the disk was read from");
        File.WriteAllBytes(image, read);
        Differences(drive)?.String("summary").Should().Be("block 100");
    }

    // Writes a drive's image and takes it as the file its disk was read from, so the disk differs from it.
    private static void Rebase(IMediumSlot drive, string path, byte[] bytes)
    {
        IMedium disk = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        File.WriteAllBytes(path, bytes);
        MediaActions.Register(disk, path, MediaActions.Source(disk)?.Codec, bytes);
    }

    // A 3.5 drive on a IIe with a block image in it, inserted as the debug host inserts one.
    private static (Apple2SimpleDisk35Drive Drive, string Image) Drive(string name)
    {
        byte[] bytes = new byte[1600 * 512];
        new Random(name.Length).NextBytes(bytes);
        string image = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}{Path.GetExtension(name)}");
        File.WriteAllBytes(image, bytes);
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2SimpleDisk35Drive drive = machine.Bus.Disk35.Drives[0];
        DeviceAction(drive, image);
        return (drive, image);
    }

    // Inserts an image as the debug host does.
    private static void DeviceAction(Apple2SimpleDisk35Drive drive, string path) => Apple2Loader.Insert(drive, path);

    // The machine's own action on the drive, as the debug host passes it: an insert reads the image; an eject ejects.
    private static Action<string, JsonObject> Machine(Apple2SimpleDisk35Drive drive) => (action, args) =>
    {
        if (action == "eject")
        {
            drive.Eject();
            return;
        }

        DeviceAction(drive, args.String("path") ?? throw new ArgumentException($"{action} needs a path."));
    };

    // Writes a block of one byte, as the machine would, unlocking the disk first.
    private static void Write(Apple2SimpleDisk35Drive drive, uint block, byte value)
    {
        Disk35Disk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.IsWriteProtected = false;
        byte[] bytes = new byte[512];
        bytes.AsSpan().Fill(value);
        disk.WriteBlock(block, bytes);
    }

    // What a drive says its disk changed.
    private static JsonObject? Differences(IDevice device) =>
        MediaActions.Device(device, "differences", [])?["differences"]?.AsObject();

    private static JsonObject RequiredState(JsonNode? node, string name) =>
        node as JsonObject ?? throw new AssertFailedException($"No {name} state.");

    private static JsonNode RequiredField(JsonObject state, string name) =>
        state[name] ?? throw new AssertFailedException($"No {name} field.");

    private static JsonObject Legacy(string device, string action, string? path = null)
    {
        JsonObject args = [];
        args["device"] = device;
        args["action"] = action;
        if (path is not null) { args["path"] = path; }
        return args;
    }
}
