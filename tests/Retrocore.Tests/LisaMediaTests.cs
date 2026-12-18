// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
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
            LisaSonyDrive drive = target.Devices.Installed.OfType<LisaSonyDrive>().Single();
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
    ///  Creating a blank ProFile asks before replacing changed media, writes only after the answer, and keeps the
    ///  replaced disk for Undo once the image is inserted.
    /// </summary>
    [TestMethod]
    public void ABlankProFileImageIsCreatedAfterTheChangedDiskIsAnswered()
    {
        string originalPath = Path.Join(s_root, $"original-{Guid.NewGuid():N}.image");
        string createdPath = Path.Join(s_root, $"created-{Guid.NewGuid():N}.dc42");
        File.WriteAllBytes(originalPath, ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize)));
        string roms = LisaDebugTargetTests.RomFolder();
        try
        {
            ProFileDrive drive = Launch(roms, originalPath);
            TaggedBlockDevice original = drive.Image as TaggedBlockDevice
                ?? throw new AssertFailedException("The ProFile is empty.");

            WriteBlock(drive, 4, 0x5A);
            int generation = drive.MountGeneration;
            JsonObject create = Speaking();
            create["path"] = createdPath;
            create["blank"] = "5MB";
            create["generation"] = generation;
            create["mountGeneration"] = generation;

            void Insert(string action, JsonObject args)
            {
                action.Should().Be("insert");
                string path = args.String("path") ?? throw new AssertFailedException("The new image has no path.");
                byte[] bytes = File.ReadAllBytes(path);
                (TaggedBlockDevice blocks, ProFileImageCodec codec) = ProFileImageCodec.Load(bytes);
                drive.Insert(blocks, path, codec.Format);
                MediaActions.Register(blocks, path, codec, bytes);
            }

            JsonObject asked = MediaActions.Device(drive, "createBlank", create, Insert)
                ?? throw new AssertFailedException("The changed medium was not reported.");

            asked.String("outcome").Should().Be("changed");
            File.Exists(createdPath).Should().BeFalse("the file is not written until the old disk is answered");
            drive.Image.Should().BeSameAs(original);

            create["discards"] = new JsonArray(new JsonObject { ["device"] = "profile", ["generation"] = generation });
            JsonObject inserted = MediaActions.Device(drive, "createBlank", create, Insert)
                ?? throw new AssertFailedException("The new image was not inserted.");

            inserted.String("outcome").Should().Be("discarded");
            drive.BlockCount.Should().Be(ProFileImage.FiveMegabyteBlocks);
            byte[] written = File.ReadAllBytes(createdPath);
            ProFileImage.IsDiskCopy(written).Should().BeTrue();
            MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(original);

            JsonObject duplicate = Speaking();
            duplicate["path"] = createdPath;
            duplicate["blank"] = "10MB";
            duplicate["generation"] = drive.MountGeneration;
            duplicate["mountGeneration"] = drive.MountGeneration;
            Action overwrite = () => MediaActions.Device(drive, "createBlank", duplicate, Insert);
            overwrite.Should().Throw<IOException>();
            drive.BlockCount.Should().Be(ProFileImage.FiveMegabyteBlocks);
            File.ReadAllBytes(createdPath).Should().Equal(written);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  A blank ProFile image is not written if the drive changed while the file picker was open.
    /// </summary>
    [TestMethod]
    public void ABlankProFileImageRefusesAStaleEmptyMount()
    {
        string path = Path.Join(s_root, $"stale-{Guid.NewGuid():N}.dc42");
        ProFileDrive drive = new("profile", "ProFile", "Parallel port", () => 0, 1, tagsFirst: true, ["image", "dc42"], ["image", "dc42"], blanks: ProFileDrive.LisaBlanks);
        drive.Insert(new TaggedBlockDevice(32, ProFileImage.TagSize), "old", "IMAGE");
        int generation = drive.MountGeneration;
        DeviceJson.Write(drive).Int("mountGeneration").Should().Be(generation);
        drive.Eject();
        JsonObject args = Speaking();
        args["path"] = path;
        args["blank"] = "5MB";
        args["generation"] = generation;
        args["mountGeneration"] = generation;

        Action create = () => MediaActions.Device(drive, "createBlank", args, (_, _) => { });
        create.Should().Throw<InvalidOperationException>().WithMessage("*changed since you chose a new image*");
        File.Exists(path).Should().BeFalse();
        DeviceJson.Write(drive).Int("mountGeneration").Should().Be(drive.MountGeneration);
    }

    /// <summary>
    ///  The floppy drive makes a blank 400K DiskCopy disk, every sector zeroed for the Lisa to initialize; the 400K
    ///  drive refuses an 800K one, which the double-sided drive makes, and neither writes an image it refuses.
    /// </summary>
    [TestMethod]
    public void TheFloppyMakesABlankDiskOfItsOwnSize()
    {
        LisaSonyDrive drive = new();
        string path = Path.Join(s_root, $"blank-{Guid.NewGuid():N}.dc42");
        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal("400K");
        DeviceJson.Write(drive).Array("blanks")?.OfType<JsonObject>().Select(blank => blank.String("id")).Should().Equal("400K");

        JsonObject wide = Blank(drive, path, "800K");
        Action refused = () => MediaActions.Device(drive, "createBlank", wide, (_, _) => throw new AssertFailedException("Inserted."));
        refused.Should().Throw<ArgumentException>().WithMessage("*makes no 800K blank*");
        File.Exists(path).Should().BeFalse();

        JsonObject created = MediaActions.Device(drive, "createBlank", Blank(drive, path, "400K"), (action, args) =>
        {
            action.Should().Be("insert");
            string file = args.String("path") ?? throw new AssertFailedException("The new image has no path.");
            drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(file)), file, "DC42");
        }) ?? throw new AssertFailedException("The new disk was not inserted.");

        created.String("outcome").Should().Be("inserted");
        DiskCopyImage disk = DiskCopyImage.Load(File.ReadAllBytes(path));
        disk.Sides.Should().Be(1);
        disk.FormatByte.Should().Be(2);
        drive.Disk.Should().NotBeNull();

        drive.Eject();
        drive.IsDoubleSided = true;
        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal("400K", "800K");
        ((DiskCopyImage)drive.CreateBlank("800K", size: null)).Sides.Should().Be(2);
    }

    /// <summary>
    ///  A ProFile of a chosen size is that many megabytes, from 1 to the most a raw image holds; a size out of that
    ///  range, a missing one, or a file the drive doesn't write is refused before anything is written.
    /// </summary>
    [TestMethod]
    public void AChosenSizeProFileIsCheckedBeforeItIsWritten()
    {
        ProFileDrive drive = new("profile", "ProFile", "Parallel port", () => 0, 1, tagsFirst: true, ["image", "dc42"], ["image", "dc42"], blanks: ProFileDrive.LisaBlanks);
        ((IBlockDevice)drive.CreateBlank("MB", size: 1)).BlockCount.Should().Be(2048u);
        ((IBlockDevice)drive.CreateBlank("10MB", size: null)).BlockCount.Should().Be(2 * ProFileImage.FiveMegabyteBlocks);

        string path = Path.Join(s_root, $"sized-{Guid.NewGuid():N}.dc42");
        foreach (int? size in new int?[] { 0, ProFileDrive.MostBlankMegabytes + 1, null })
        {
            JsonObject args = Blank(drive, path, "MB");
            args["size"] = size;
            Action create = () => MediaActions.Device(drive, "createBlank", args, (_, _) => throw new AssertFailedException("Inserted."));
            create.Should().Throw<ArgumentException>().WithMessage("*from 1 to 64 MB*");
        }

        string text = Path.ChangeExtension(path, ".po");
        Action wrongFile = () => MediaActions.Device(drive, "createBlank", Blank(drive, text, "5MB"), (_, _) => { });
        wrongFile.Should().Throw<ArgumentException>().WithMessage("*.dc42, .image*");
        File.Exists(path).Should().BeFalse();
        File.Exists(text).Should().BeFalse();
    }

    /// <summary>
    ///  A failed insert reports the new image's path without risking deletion of a file another writer may own.
    /// </summary>
    [TestMethod]
    public void ABlankFloppyImageIsLeftWhenInsertionFails()
    {
        LisaSonyDrive drive = new();
        string path = Path.Join(s_root, $"failed-insert-{Guid.NewGuid():N}.dc42");
        Action create = () => MediaActions.Device(
            drive,
            "createBlank",
            Blank(drive, path, "400K"),
            (_, _) => throw new IOException("The insert failed."));

        create.Should().Throw<IOException>().WithMessage($"*{path}*not attached*The insert failed.");
        File.Exists(path).Should().BeTrue();
        drive.Disk.Should().BeNull();
    }

    private static JsonObject Blank(IDevice device, string path, string kind)
    {
        int generation = ((IMediumSlot)device).MountGeneration;
        JsonObject args = Speaking();
        args["path"] = path;
        args["blank"] = kind;
        args["generation"] = generation;
        args["mountGeneration"] = generation;
        return args;
    }

    /// <summary>
    ///  The off machine creates a blank image from a stable empty-drive token, keeps it for the next start, and
    ///  refuses an old token after a different image goes in or the image at the same path changes.
    /// </summary>
    [TestMethod]
    public void TheOffLisaCreatesAndKeepsABlankProFile()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string image = Path.Join(s_root, $"off-{Guid.NewGuid():N}.dc42");
        string stale = Path.Join(s_root, $"stale-{Guid.NewGuid():N}.image");
        JsonObject setup = new()
        {
            ["configuration"] = new JsonObject { ["machine"] = "lisa", ["romDirectory"] = roms }
        };

        try
        {
            JsonObject empty = OffProFile(OffMachine.Describe(setup));
            JsonObject created = ChangeOffProFile(setup, "createBlank", empty, image);
            created.String("outcome").Should().Be("inserted");
            OffProFile(created).Object("media")?.String("label").Should().Be(image);
            TaggedBlockDevice written = ProFileImage.LoadDiskCopy(File.ReadAllBytes(image));
            written.BlockCount.Should().Be(ProFileImage.FiveMegabyteBlocks);
            ReadBlock(written, 0).Should().AllBeEquivalentTo((byte)0);
            setup["machineState"] = created["configuration"]?.DeepClone();
            JsonObject mounted = OffProFile(OffMachine.Describe(setup));
            mounted.Object("media")?.String("label").Should().Be(image, "the next build uses the saved machine");

            Action oldEmpty = () => ChangeOffProFile(setup, "createBlank", empty, stale);
            oldEmpty.Should().Throw<InvalidOperationException>().WithMessage("*changed since you chose a new image*");

            written.WriteBlock(4, Enumerable.Repeat((byte)0x42, 512).ToArray());
            File.WriteAllBytes(image, ProFileImage.ToDiskCopyImage(written, "Edited"));
            Action oldFile = () => ChangeOffProFile(setup, "createBlank", mounted, stale);
            oldFile.Should().Throw<InvalidOperationException>().WithMessage("*changed since you chose a new image*");
            File.Exists(stale).Should().BeFalse();
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  The off machine holds a kept ProFile until answered, then lets the client use the saved drive's new token
    ///  without reusing the recovery snapshot's authorization.
    /// </summary>
    [TestMethod]
    public void TheOffLisaSavesAKeptProFileBeforeCreatingAnother()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string image = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.dc42");
        string blank = Path.Join(s_root, $"blank-{Guid.NewGuid():N}.image");
        string id = $"test-{Guid.NewGuid():N}";
        File.WriteAllBytes(image, ProFileImage.ToDiskCopyImage(new TaggedBlockDevice(32, ProFileImage.TagSize), "Kept"));
        JsonObject setup = new()
        {
            ["configuration"] = new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = roms,
                ["profile"] = image,
                ["recoveryId"] = id
            }
        };

        try
        {
            ProFileDrive drive = Launch(roms, image);
            WriteBlock(drive, 4, 0x5A);
            RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);

            JsonObject kept = OffProFile(OffMachine.Describe(setup));
            ChangeOffProFile(setup, "createBlank", kept, blank).String("outcome").Should().Be("changed");
            File.Exists(blank).Should().BeFalse();

            JsonObject saved = ChangeOffProFile(setup, "save", kept);
            saved.String("outcome").Should().Be("saved");
            setup["machineState"] = saved["configuration"]?.DeepClone();
            Action oldSnapshot = () => ChangeOffProFile(setup, "createBlank", kept, blank);
            oldSnapshot.Should().Throw<InvalidOperationException>().WithMessage("*changed since you chose a new image*");
            File.Exists(blank).Should().BeFalse();

            JsonObject created = ChangeOffProFile(setup, "createBlank", OffProFile(saved), blank);
            created.String("outcome").Should().Be("inserted");
            OffProFile(created).Object("media")?.String("label").Should().Be(blank);
            ReadBlock(ProFileImage.LoadDiskCopy(File.ReadAllBytes(image)), 4).Should().AllBeEquivalentTo((byte)0x5A);
            File.Exists(blank).Should().BeTrue();
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  Discarding a recovered disk does not remove its snapshot before the editor saves the replacement attachment.
    ///  If acknowledgment fails after the save, both an off-machine build and a debug launch can retry the retirement.
    /// </summary>
    /// <param name="next">Whether to acknowledge normally, retry while off, or retry at debug launch.</param>
    [TestMethod]
    [DataRow("acknowledge")]
    [DataRow("describe")]
    [DataRow("launch")]
    public void TheOffLisaRetiresAReplacedSnapshotOnlyAfterSavingTheAttachment(string next)
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string image = Path.Join(s_root, $"before-{Guid.NewGuid():N}.image");
        string blank = Path.Join(s_root, $"after-{Guid.NewGuid():N}.image");
        string id = $"test-{Guid.NewGuid():N}";
        File.WriteAllBytes(image, ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize)));
        JsonObject setup = new()
        {
            ["configuration"] = new JsonObject
            {
                ["machine"] = "lisa", ["romDirectory"] = roms, ["profile"] = image, ["recoveryId"] = id
            }
        };

        try
        {
            ProFileDrive drive = Launch(roms, image);
            WriteBlock(drive, 4, 0x5A);
            RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);

            JsonObject kept = OffProFile(OffMachine.Describe(setup));
            JsonObject created = ChangeOffProFile(setup, "createBlank", kept, blank, discard: true);
            created.String("outcome").Should().Be("discarded");
            OffProFile(OffMachine.Describe(setup)).Object("media")?.String("label").Should().Be(image);
            JsonObject receipt = created.Object("blankRecovery") ?? throw new AssertFailedException("No replacement to acknowledge.");
            JsonObject acknowledgment = (JsonObject)receipt.DeepClone();
            setup["machineState"] = created["configuration"]?.DeepClone();
            acknowledgment["recoveryId"] = id;
            if (next == "acknowledge")
            {
                OffMachine.BlankKept(acknowledgment);
            }
            else
            {
                string blocked = Path.Join(RecoveryJournal.Root, id, "journal.json.tmp");
                Directory.CreateDirectory(blocked);
                try
                {
                    Action acknowledge = () => OffMachine.BlankKept(acknowledgment);
                    acknowledge.Should().Throw<Exception>().Where(exception => exception is IOException || exception is UnauthorizedAccessException);
                    RecoveryJournal.Keeps(id).Should().BeTrue("the old checkpoint stands after an unsuccessful retirement");
                }
                finally
                {
                    Directory.Delete(blocked);
                }
            }

            if (next == "launch")
            {
                using DapTestClient client = new();
                client.Request("initialize", []);
                JsonObject launch = (JsonObject)(setup["configuration"]?.DeepClone() ?? throw new AssertFailedException("No configuration."));
                launch["machineState"] = setup["machineState"]?.DeepClone();
                launch["stopOnEntry"] = true;
                client.Request("launch", launch);
                client.Request("configurationDone", []);
                client.Event("stopped");
                OffProFile(client.Request("retro/devices", [])).Object("media")?.String("label").Should().Be(blank);
            }
            else
            {
                OffProFile(OffMachine.Describe(setup)).Object("media")?.String("label").Should().Be(blank);
            }

            RecoveryJournal.Keeps(id).Should().BeFalse("the replaced snapshot has been retired");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  A configured missing image is created after restore only if the launch's own blank ProFile remains mounted.
    /// </summary>
    [TestMethod]
    public void AConfiguredMissingProfileIsCreatedOnlyForItsLaunchBlank()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string missing = Path.Join(s_root, $"deferred-{Guid.NewGuid():N}.image");
        string savedImage = Path.Join(s_root, $"saved-{Guid.NewGuid():N}.image");
        File.WriteAllBytes(savedImage, ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize)));

        try
        {
            LisaDebugTarget savedTarget = LisaDebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = roms,
                ["profile"] = savedImage
            });

            JsonObject saved = MachineConfiguration.Capture(savedTarget);
            JsonObject launch = new()
            {
                ["romDirectory"] = roms,
                ["profile"] = missing,
                ["profileSize"] = "5MB"
            };

            LisaDebugTarget restored = LisaDebugTarget.Launch(launch, writesMedia: false);
            File.Exists(missing).Should().BeFalse();
            MachineConfiguration.Restore(restored, saved).Should().BeEmpty();
            restored.CreateMissingProfileImage();
            File.Exists(missing).Should().BeFalse("restored media replaced the launch's blank");
            restored.Machine.Bus.ProFile.Drive.Media?.Label.Should().Be(savedImage);

            JsonObject superseded = (JsonObject)launch.DeepClone();
            superseded["machine"] = "lisa";
            superseded.Remove("profileSize");
            LisaDebugTarget fromSaved = LisaDebugTarget.Launch(LaunchMedia.WithSaved(superseded, saved), writesMedia: false);
            fromSaved.Machine.Bus.ProFile.Drive.Media?.Label.Should().Be(savedImage, "the superseded launch image is gone");

            LisaDebugTarget blank = LisaDebugTarget.Launch(launch, writesMedia: false);
            ProFileDrive drive = blank.Machine.Bus.ProFile.Drive;
            IBlockDevice? mounted = drive.Image;
            int generation = drive.MountGeneration;
            WriteBlock(drive, 4, 0x5A);
            File.Copy(savedImage, missing);
            Action create = blank.CreateMissingProfileImage;
            create.Should().Throw<IOException>().WithMessage("*already exists*");
            File.ReadAllBytes(missing).Should().Equal(File.ReadAllBytes(savedImage));
            drive.Image.Should().BeSameAs(mounted);
            drive.MountGeneration.Should().Be(generation);
            File.Delete(missing);

            blank.CreateMissingProfileImage();
            File.Exists(missing).Should().BeTrue("the launch's blank remained mounted");
            drive.Media?.Label.Should().Be(missing);
            drive.Image.Should().BeSameAs(mounted);
            drive.MountGeneration.Should().Be(generation);
            ReadBlock(ProFileImage.LoadRaw(File.ReadAllBytes(missing)), 4).Should().AllBeEquivalentTo((byte)0x5A);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  Desktop creates the configured ProFile at power-on, not when it describes the off machine.
    /// </summary>
    [TestMethod]
    public void DesktopCreatesTheConfiguredProfileAtPowerOn()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string path = Path.Join(s_root, $"desktop-{Guid.NewGuid():N}.image");
        try
        {
            using MachineHost host = new(new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = roms,
                ["profile"] = path,
                ["profileSize"] = "5MB"
            });

            File.Exists(path).Should().BeFalse();
            host.Start();
            host.Capture().Object("media")?.Object("profile")?.String("path").Should().Be(path);
            new FileInfo(path).Length.Should().Be((long)ProFileImage.FiveMegabyteBlocks * (ProFileImage.BlockSize + ProFileImage.TagSize));
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  If Desktop cannot keep the attachment, the recovered disk goes back in its drive and stays in the journal.
    /// </summary>
    [TestMethod]
    public void DesktopKeepsTheRecoveredProfileWhenTheAttachmentWriteFails()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        string image = Path.Join(s_root, $"desktop-kept-{Guid.NewGuid():N}.image");
        string blank = Path.Join(s_root, $"desktop-unattached-{Guid.NewGuid():N}.image");
        string id = $"test-{Guid.NewGuid():N}";
        File.WriteAllBytes(image, ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize)));
        try
        {
            ProFileDrive drive = Launch(roms, image);
            WriteBlock(drive, 4, 0x5A);
            RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);
            JsonObject configuration = new() { ["machine"] = "lisa", ["romDirectory"] = roms, ["profile"] = image };
            using (MachineHost host = new(configuration, recoveryId: id))
            {
                host.Recover().Should().BeEmpty();
                DeviceState kept = host.DeviceStates().Single(device => device.Id == "profile");
                JsonObject args = new()
                {
                    ["path"] = blank,
                    ["blank"] = "5MB",
                    ["mountGeneration"] = kept.Generation,
                    ["discard"] = true
                };

                Action create = () => host.DeviceAction("profile", "createBlank", args, _ => throw new IOException("Write failed."));
                create.Should().Throw<IOException>().WithMessage("*not attached*Write failed.");
                DeviceState restored = host.DeviceStates().Single(device => device.Id == "profile");
                restored.Media?.Label.Should().Be(image);
                restored.Media?.Changed.Should().BeTrue();
            }

            using MachineHost reopened = new(configuration, recoveryId: id);
            reopened.Recover().Should().BeEmpty();
            reopened.DeviceStates().Single(device => device.Id == "profile").Media?.Changed.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  Desktop accepts its own successive saved changes, but not a blank attachment that would overwrite newer state.
    /// </summary>
    [TestMethod]
    public void DesktopDoesNotReplaceNewerSavedMediaWithABlank()
    {
        string roms = LisaDebugTargetTests.RomFolder();
        DesktopUser user = DesktopUser.In(s_root);
        MachineFile file = MachineFile.Create("Lisa", "lisa");
        file.Options = new JsonObject { ["romDirectory"] = roms };
        string path = Path.Join(roms, $"Lisa{MachineFile.Extension}");
        file.Save(path);
        try
        {
            using MachineSession session = new(user.Settings, user.Machines, open: path);
            string first = Path.Join(roms, "first.image");
            string second = Path.Join(roms, "second.image");
            session.Device("profile", "createBlank", Args(first));
            session.Device("profile", "createBlank", Args(second));
            MachineFile latest = MachineFile.Read(path);
            latest.State?.Object("media")?.Object("profile")?.String("path").Should().Be(Path.GetFileName(second));

            JsonObject media = latest.State?.Object("media") ?? throw new AssertFailedException("No saved drives.");
            media["profile"] = null;
            latest.Save(path);
            string newer = File.ReadAllText(path);
            Action stale = () => session.Device("profile", "createBlank", Args(Path.Join(roms, "stale.image")));
            stale.Should().Throw<IOException>().WithMessage("*newer saved machine state*");
            session.Host.DeviceStates().Single(device => device.Id == "profile").Media?.Label.Should().Be(second);
            session.Dispose();
            File.ReadAllText(path).Should().Be(newer, "neither the failed action nor closing overwrites the newer state");

            JsonObject Args(string image) => new()
            {
                ["path"] = image,
                ["blank"] = "MB",
                ["size"] = 1,
                ["mountGeneration"] = session.Host.DeviceStates().Single(device => device.Id == "profile").Generation
            };
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  The attachment saved while the journal cannot be written wins at the next startup, including an Undo.
    /// </summary>
    /// <param name="undo">Whether to put the recovered medium back before the journal can be written again.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DesktopRecoversTheSavedAttachmentAfterAFailedJournalUpdate(bool undo)
    {
        string roms = LisaDebugTargetTests.RomFolder();
        DesktopUser user = DesktopUser.In(s_root);
        string image = Path.Join(roms, "previous.image");
        string blank = Path.Join(roms, "blank.image");
        string path = Path.Join(roms, $"Lisa{MachineFile.Extension}");
        MachineFile file = MachineFile.Create("Lisa", "lisa");
        file.Options = new JsonObject { ["romDirectory"] = roms, ["profile"] = image };
        File.WriteAllBytes(image, ProFileImage.ToRawImage(new TaggedBlockDevice(32, ProFileImage.TagSize)));
        file.Save(path);
        try
        {
            ProFileDrive drive = Launch(roms, image);
            WriteBlock(drive, 4, 0x5A);
            RecoveryJournal journal = RecoveryJournal.Open(file.Id, []) ?? throw new AssertFailedException("The journal is taken.");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);
            using (MachineSession session = new(user.Settings, user.Machines, open: path))
            {
                string blocked = Path.Join(RecoveryJournal.Root, file.Id, "journal.json.tmp");
                Directory.CreateDirectory(blocked);
                try
                {
                    JsonObject args = new()
                    {
                        ["path"] = blank,
                        ["blank"] = "MB",
                        ["size"] = 1,
                        ["mountGeneration"] = Profile(session).Generation,
                        ["discard"] = true
                    };

                    JsonObject result = session.Device("profile", "createBlank", args) ?? throw new AssertFailedException("No replacement.");
                    Profile(session).Media?.Label.Should().Be(blank);
                    session.TakeOutputNotes().Should().Contain(note => note.Contains("The recovery journal could not be written", StringComparison.Ordinal));
                    if (undo)
                    {
                        session.Device("profile", "undo", new JsonObject { ["medium"] = result.String("undo") });
                        Profile(session).Media?.Label.Should().Be(image);
                    }
                }
                finally
                {
                    Directory.Delete(blocked);
                }
            }

            using MachineSession reopened = new(user.Settings, user.Machines, open: path);
            Profile(reopened).Media?.Label.Should().Be(undo ? image : blank);
            Profile(reopened).Media?.Changed.Should().Be(undo);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }

        static DeviceState Profile(MachineSession session) => session.Host.DeviceStates().Single(device => device.Id == "profile");
    }

    private static JsonObject OffProFile(JsonObject body) =>
        (body.Array("devices") ?? []).OfType<JsonObject>().Single(device => device.String("id") == "profile");

    private static JsonObject ChangeOffProFile(JsonObject setup, string action, JsonObject drive, string? path = null, bool discard = false)
    {
        JsonObject change = (JsonObject)setup.DeepClone();
        change["request"] = "device";
        JsonObject args = Speaking();
        args["id"] = "profile";
        args["action"] = action;
        args["generation"] = drive.Object("media")?.Int("generation");
        if (discard)
        {
            args["discards"] = new JsonArray(new JsonObject
            {
                ["device"] = "profile",
                ["generation"] = args["generation"]?.DeepClone()
            });
        }

        if (path is not null)
        {
            args["mountGeneration"] = drive.Int("mountGeneration");
            args["path"] = path;
            args["blank"] = "5MB";
        }

        change["arguments"] = args;
        return OffMachine.Change(change);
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
            .Devices.Installed.OfType<ProFileDrive>().Single();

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
