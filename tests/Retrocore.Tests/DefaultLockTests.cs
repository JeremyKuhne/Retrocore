// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The default lock: a disk from a read-only image loads locked, any other with the lock its image stores, and
///  unlocked when it stores none; for an image that keeps its lock, changing it is a change to save; and the
///  machine's state keeps a drive's choice.
/// </summary>
[TestClass]
public sealed class DefaultLockTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-lock-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder, read-only files and all.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup()
    {
        foreach (string file in Directory.EnumerateFiles(s_root, "*", SearchOption.AllDirectories))
        {
            File.SetAttributes(file, FileAttributes.Normal);
        }

        Directory.Delete(s_root, recursive: true);
    }

    /// <summary>
    ///  A Disk II disk from a sector image, which keeps no lock, loads unlocked; one from a WOZ loads with the WOZ's
    ///  write-protection flag; and one from a read-only file loads locked.
    /// </summary>
    [TestMethod]
    public void ADiskLoadsWithItsImagesLock()
    {
        (Drive(Sectors("plain.dsk")).Media?.WriteProtected).Should().BeFalse("a .dsk keeps no lock");
        (Drive(Woz("unlocked.woz", locked: false)).Media?.WriteProtected).Should().BeFalse("the WOZ's flag is clear");
        (Drive(Woz("locked.woz", locked: true)).Media?.WriteProtected).Should().BeTrue("the WOZ's flag is set");

        string readOnly = Sectors("read-only.dsk");
        File.SetAttributes(readOnly, FileAttributes.ReadOnly);
        (Drive(readOnly).Media?.WriteProtected).Should().BeTrue("a read-only file loads locked");
    }

    /// <summary>
    ///  An image under <c>RETROCORE_CACHE</c> is read-only: the SDK's boot media are kept there as they came.
    /// </summary>
    [TestMethod]
    public void AnImageInTheCacheIsReadOnly()
    {
        string cached = Path.Join(BootMedia.CacheDirectory, "dos33", "master.dsk");
        MediaActions.IsCached(cached).Should().BeTrue();
        MediaActions.IsReadOnlyImage(cached).Should().BeTrue();
        MediaActions.IsCached(Path.Join(s_root, "master.dsk")).Should().BeFalse();
        string beside = Path.TrimEndingDirectorySeparator(Path.GetFullPath(BootMedia.CacheDirectory)) + "-other";
        MediaActions.IsCached(Path.Join(beside, "a.dsk")).Should().BeFalse("a folder beside the cache is not in it");
    }

    /// <summary>
    ///  Unlocking a disk from a WOZ, which keeps its lock, is a change to save, which the save writes to the WOZ's flag;
    ///  locking one from a <c>.dsk</c>, which keeps none, changes nothing to save.
    /// </summary>
    [TestMethod]
    public void ALockChangeIsAChangeWhereTheImageKeepsIt()
    {
        string woz = Woz("toggle.woz", locked: true);
        Apple2FloppyDrive drive = Drive(woz);
        drive.SetWriteProtected(writeProtected: false);
        (drive.Media?.Changed).Should().BeTrue("a WOZ keeps the lock");
        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        (drive.Media?.Changed).Should().BeFalse();
        WozDisk.Load(File.ReadAllBytes(woz), writable: true).IsWriteProtected.Should().BeFalse("the save cleared the flag");

        Apple2FloppyDrive sectors = Drive(Sectors("toggle.dsk"));
        sectors.SetWriteProtected(writeProtected: true);
        (sectors.Media?.Changed).Should().BeFalse("a .dsk keeps no lock");
    }

    /// <summary>
    ///  A 2MG keeps the lock in its locked flag and bare blocks keep none; a JV3 keeps it in its table, and a save of a
    ///  lock-only change writes it there.
    /// </summary>
    [TestMethod]
    public void A2mgAndAJv3KeepTheLock()
    {
        byte[] blocks = new byte[1600 * 512];
        string twoImg = Path.Join(s_root, $"disk-{Guid.NewGuid():N}.2mg");
        byte[] wrapped = TwoImgContainer.Create(1600).Wrap(blocks, locked: false);
        File.WriteAllBytes(twoImg, wrapped);
        Disk35Disk disk = Disk35Disk.Load(wrapped);
        MediaActions.Register(disk, twoImg, BlockImageCodec.ForImage(wrapped, ".2mg"), wrapped);
        disk.IsWriteProtected = true;
        disk.IsDirty.Should().BeTrue("a 2MG keeps the lock");

        string bare = Path.Join(s_root, $"disk-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(bare, blocks);
        Disk35Disk plain = Disk35Disk.Load(blocks);
        MediaActions.Register(plain, bare, BlockImageCodec.ForImage(blocks, ".po"), blocks);
        plain.IsWriteProtected = true;
        plain.IsDirty.Should().BeFalse("bare blocks keep no lock");

        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 10))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: false));
        }

        string jv3 = Path.Join(s_root, $"disk-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(jv3, Jv3Format.Write(blank));
        Trs80Machine machine = Trs80MachineTests.Create(new());
        FloppyMedia.Insert(machine.Drives[0], jv3, FloppyFamily.Trs80);
        (machine.Drives[0].Media?.WriteProtected).Should().BeFalse("its table says unlocked");
        machine.Drives[0].SetWriteProtected(writeProtected: true);
        (machine.Drives[0].Media?.Changed).Should().BeTrue("a JV3 keeps the lock");
        MediaActions.Save(machine.Drives[0], []).String("outcome").Should().Be("saved");
        Jv3Format.Read(File.ReadAllBytes(jv3)).IsWriteProtected.Should().BeTrue("the save wrote the lock to its table");
    }

    /// <summary>
    ///  An ATR keeps the lock in bit 0 of its header's flags (offset 15): a disk loads with it, a lock-only change is a
    ///  change to save, which writes the flag; an XFD has no header, so its disk loads unlocked and locking it changes
    ///  nothing to save.
    /// </summary>
    [TestMethod]
    public void AnAtrKeepsTheLock()
    {
        AtariDiskDrive unlocked = AtariDrive(Atr("unlocked.atr", locked: false));
        (unlocked.Media?.WriteProtected).Should().BeFalse("the ATR's flag is clear");

        string path = Atr("locked.atr", locked: true);
        File.ReadAllBytes(path)[15].Should().Be(0x01, "the flag is bit 0 of the header's flags");
        AtariDiskDrive drive = AtariDrive(path);
        (drive.Media?.WriteProtected).Should().BeTrue("the ATR's flag is set");
        (drive.Media?.Changed).Should().BeFalse();

        (drive.Disk ?? throw new InvalidOperationException("The drive is empty.")).IsWriteProtected = false;
        (drive.Media?.Changed).Should().BeTrue("an ATR keeps the lock");
        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        (drive.Media?.Changed).Should().BeFalse();
        File.ReadAllBytes(path)[15].Should().Be(0, "the save cleared the flag");
        AtariDisk.Load(File.ReadAllBytes(path)).IsWriteProtected.Should().BeFalse();

        string xfd = Path.Join(s_root, $"disk-{Guid.NewGuid():N}.xfd");
        File.WriteAllBytes(xfd, AtariDisk.Create().ToXfd());
        AtariDiskDrive plain = AtariDrive(xfd);
        (plain.Media?.WriteProtected).Should().BeFalse("an XFD keeps no lock");
        (plain.Disk ?? throw new InvalidOperationException("The drive is empty.")).IsWriteProtected = true;
        (plain.Media?.Changed).Should().BeFalse("an XFD keeps no lock");
    }

    /// <summary>
    ///  Only bit 0 of an ATR's flags, APE's read-only flag, locks the disk: another bit, which atari800 would also take
    ///  as read-only, as it tests the whole byte, does not.
    /// </summary>
    [TestMethod]
    public void AnAtrsLockIsBitZero()
    {
        byte[] image = AtariDisk.Create().ToAtr();
        image[15] = 0x02;
        AtariDisk.Load(image).IsWriteProtected.Should().BeFalse();
        image[15] = 0x03;
        AtariDisk.Load(image).IsWriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A disk from an image under <c>RETROCORE_CACHE</c> loads locked, saves over its image only as another file, and
    ///  once saved as a <c>.dsk</c> elsewhere loads unlocked from there, so a drive's lock is a choice again.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ADiskFromTheCacheSavesOnlyAsAnotherFile()
    {
        string cache = Path.Join(s_root, $"cache-{Guid.NewGuid():N}");
        Directory.CreateDirectory(cache);
        string? before = Environment.GetEnvironmentVariable("RETROCORE_CACHE");
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
        try
        {
            string master = Path.Join(cache, "master.dsk");
            File.Move(Sectors("master.dsk"), master);
            byte[] original = File.ReadAllBytes(master);
            Apple2FloppyDrive drive = Drive(master);
            (drive.Media?.WriteProtected).Should().BeTrue("an image in the cache is read-only");
            WozDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
            MediaActions.DefaultLock(disk).Should().BeTrue();

            drive.SetWriteProtected(writeProtected: false);
            Change(disk);
            JsonObject refused = MediaActions.Save(drive, []);
            refused.String("outcome").Should().Be("readOnly");
            refused.String("reason").Should().Be("cache");
            File.ReadAllBytes(master).Should().Equal(original);

            string copy = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.dsk");
            JsonObject asNew = [];
            asNew["path"] = copy;
            asNew["overwrite"] = new JsonObject { ["sha256"] = null };
            MediaActions.Save(drive, asNew).String("outcome").Should().Be("saved");
            MediaActions.DefaultLock(disk).Should().BeFalse("a .dsk out of the cache loads unlocked");
        }
        finally
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", before);
        }
    }

    /// <summary>
    ///  A disk from a read-only library loads locked, and saves neither over its image nor as a new file in the library,
    ///  only somewhere else; nothing is recorded into the library; and the device list says why.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ADiskFromAReadOnlyLibrarySavesOnlyElsewhere()
    {
        WithLibraries(
            (dataFolder, mirror) =>
            {
                string master = Path.Join(mirror, "master.dsk");
                File.Move(Sectors("master.dsk"), master);
                byte[] original = File.ReadAllBytes(master);
                MediaLibraries.IsReadOnly(master).Should().BeTrue();
                MediaActions.IsReadOnlyImage(master).Should().BeTrue();
                MediaLibraries.IsReadOnly(Path.Join(dataFolder, "Software", "a.dsk")).Should().BeFalse("the data folder's library is writable");

                Apple2FloppyDrive drive = Drive(master);
                (drive.Media?.WriteProtected).Should().BeTrue("an image in a read-only library is read-only");
                WozDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
                MediaActions.DefaultLock(disk).Should().BeTrue();
                (DeviceJson.Write(drive)["media"]?["source"]?["readOnly"]?.GetValue<string>()).Should().Be("library");

                drive.SetWriteProtected(writeProtected: false);
                Change(disk);
                JsonObject refused = MediaActions.Save(drive, []);
                (refused.String("outcome"), refused.String("reason")).Should().Be(("readOnly", "library"));
                File.ReadAllBytes(master).Should().Equal(original);

                JsonObject inside = [];
                inside["path"] = Path.Join(mirror, "copy.dsk");
                MediaActions.Save(drive, inside).String("reason").Should().Be("library", "nothing at all is written into it");
                File.Exists(Path.Join(mirror, "copy.dsk")).Should().BeFalse();

                JsonObject record = new() { ["path"] = Path.Join(mirror, "tape.wav") };
                Action recording = () => MediaActions.Device(drive, "record", record);
                recording.Should().Throw<ArgumentException>().WithMessage("*read-only library*");

                string elsewhere = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.dsk");
                JsonObject asNew = [];
                asNew["path"] = elsewhere;
                asNew["overwrite"] = new JsonObject { ["sha256"] = null };
                MediaActions.Save(drive, asNew).String("outcome").Should().Be("saved");
                Directory.GetFiles(mirror).Should().Equal(master);
            },
            readOnly: true);
    }

    /// <summary>
    ///  A disk from a library whose library.retrocore loads its disks locked loads locked, and the machine can unlock it;
    ///  a save keeps the image's hash in the library's item for it; and marking the library read-only takes effect at once
    ///  for a save, which the drive says once a save is refused.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ALockedLibrarysDiskLoadsLocked()
    {
        WithLibraries(
            (dataFolder, masters) =>
            {
                string master = Path.Join(masters, "master.dsk");
                File.Move(Sectors("master.dsk"), master);
                File.WriteAllText(Path.Join(masters, MediaLibrary.FileName), """
                    { "format": 1, "name": "Masters", "loadLocked": true, "items": { "master.dsk": { "sha256": "old", "title": "Master" } } }
                    """);

                MediaLibraries.LoadsLocked(master).Should().BeTrue();
                MediaActions.IsReadOnlyImage(master).Should().BeFalse("a locked library is not read-only");
                Apple2FloppyDrive drive = Drive(master);
                (drive.Media?.WriteProtected).Should().BeTrue("the library loads its disks locked");
                WozDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
                MediaActions.DefaultLock(disk).Should().BeTrue();
                (DeviceJson.Write(drive)["media"]?["source"]?.AsObject()).Should().NotBeNull();
                DeviceJson.Write(drive)["media"]?["source"]?["readOnly"].Should().BeNull();

                drive.SetWriteProtected(writeProtected: false);
                (drive.Media?.WriteProtected).Should().BeFalse("the machine can unlock it");
                MediaActions.DefaultLock(disk).Should().BeTrue("unlocked is the drive's choice, not the disk's default");

                Change(disk);
                MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
                string sha256 = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(master)));
                LibraryFile kept = LibraryFile.Load(Path.Join(masters, MediaLibrary.FileName)) ?? throw new AssertFailedException("The library's file is gone.");
                (kept.Items["master.dsk"]["sha256"]?.GetValue<string>()).Should().Be(sha256);
                (kept.Items["master.dsk"]["title"]?.GetValue<string>()).Should().Be("Master");
                kept.LoadLocked.Should().BeTrue();

                // Marking the library read-only takes effect at once.
                MediaLibraries.IsReadOnly(master).Should().BeFalse();
                Locations locations = new();
                locations.Libraries.Add(new LibraryLocation(masters, ReadOnly: true, Read: null));
                locations.Save(RetrocorePlaces.Current.LocationsFile);
                MediaLibraries.IsReadOnly(master).Should().BeTrue("a change to locations.json is read at once");

                // The drive says what the disk's last save found, until a save is refused.
                (DeviceJson.Write(drive)["media"]?["source"]?.AsObject()).Should().NotBeNull();
                DeviceJson.Write(drive)["media"]?["source"]?["readOnly"].Should().BeNull();
                Change(disk);
                JsonObject refused = MediaActions.Save(drive, []);
                (refused.String("outcome"), refused.String("reason")).Should().Be(("readOnly", "library"));
                (DeviceJson.Write(drive)["media"]?["source"]?["readOnly"]?.GetValue<string>()).Should().Be("library");
            },
            readOnly: false);
    }

    /// <summary>
    ///  A write to a file whose own link leads into a read-only library is a write into it, as a save follows that
    ///  link: through it a disk loads locked, its drive says why, and a save is refused. A link to a folder is not
    ///  followed.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ALinkIntoAReadOnlyLibraryWritesNothingThere()
    {
        WithLibraries(
            (dataFolder, mirror) =>
            {
                string master = Path.Join(mirror, "master.dsk");
                File.Move(Sectors("master.dsk"), master);
                string folder = Path.Join(dataFolder, "Software", "linked");
                string file = Path.Join(dataFolder, "Software", "master.dsk");
                try
                {
                    File.CreateSymbolicLink(file, master);
                    Directory.CreateSymbolicLink(folder, mirror);
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    Assert.Inconclusive($"This system will not make a link: {exception.Message}");
                }

                MediaLibraries.IsReadOnly(file).Should().BeFalse("the link is in the writable library");
                MediaLibraries.WritesIntoReadOnly(file).Should().BeTrue();
                MediaLibraries.WritesIntoReadOnly(Path.Join(folder, "master.dsk")).Should().BeFalse("folder links are not followed");

                // Through the link, the disk loads locked, the drive says why, and a save is refused.
                byte[] original = File.ReadAllBytes(master);
                Apple2FloppyDrive drive = Drive(file);
                (drive.Media?.WriteProtected).Should().BeTrue();
                (DeviceJson.Write(drive)["media"]?["source"]?["readOnly"]?.GetValue<string>()).Should().Be("library");
                WozDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
                drive.SetWriteProtected(writeProtected: false);
                Change(disk);
                JsonObject refused = MediaActions.Save(drive, []);
                (refused.String("outcome"), refused.String("reason")).Should().Be(("readOnly", "library"));
                File.ReadAllBytes(master).Should().Equal(original);
                MediaLibraries.WritesIntoReadOnly(Path.Join(mirror, "new.dsk")).Should().BeTrue("a new image there is in the library");
                MediaLibraries.WritesIntoReadOnly(Path.Join(dataFolder, "Software", "other.dsk")).Should().BeFalse();
            },
            readOnly: true);
    }

    /// <summary>
    ///  <c>retrocore media</c> keeps a changed image's new hash in its library's item, and does not change an image in a
    ///  read-only library.
    /// </summary>
    /// <param name="readOnly">Whether the library is read-only.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void MediaCommandKeepsTheLibrarysRules(bool readOnly)
    {
        WithLibraries(
            (_, archive) =>
            {
                // The image is a link out of the library, where the system lets one be made without asking.
                string image = Path.Join(archive, "a.dsk");
                byte[] before = MediaVolumeTests.Dos();
                bool linked = !OperatingSystem.IsWindows();
                string real = linked ? Path.Join(s_root, "real.dsk") : image;
                File.WriteAllBytes(real, before);
                if (linked) { File.CreateSymbolicLink(image, real); }
                string library = Path.Join(archive, MediaLibrary.FileName);
                File.WriteAllText(library, """{ "format": 1, "name": "Archive", "items": { "a.dsk": { "sha256": "old" } } }""");
                using StringWriter output = new();
                Retrocore.Debug.MediaCommand.Run(["rm", image, "MAZE"], output, output).Should().Be(readOnly ? 1 : 0, output.ToString());
                byte[] after = File.ReadAllBytes(image);
                after.AsSpan().SequenceEqual(before).Should().Be(readOnly);
                string sha256 = readOnly ? "old" : Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(after));
                File.ReadAllText(library).Should().Contain($"\"{sha256}\"");

                // A link from outside to an image in the library.
                if (!linked || readOnly) { return; }
                File.Delete(image);
                File.Move(real, image);
                File.CreateSymbolicLink(real, image);
                Retrocore.Debug.MediaCommand.Run(["rm", real, "A/B"], output, output).Should().Be(0, output.ToString());
                sha256 = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(image)));
                File.ReadAllText(library).Should().Contain($"\"{sha256}\"");
                File.Delete(real);
            },
            readOnly,
            nested: false);
    }

    /// <summary>
    ///  An image in libraries one inside another is in the innermost; a read-only library stays read-only inside a
    ///  writable one, even when it is not used because another has its name, and no save's hash is written into it;
    ///  a save's new hash goes to the item with the hash the image had when the image moved from the item's path, not to
    ///  one whose path names another image with the same bytes; and the language server gives an image once, in the
    ///  innermost library.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void NestedLibrariesKeepTheirRules()
    {
        WithLibraries(
            (dataFolder, archive) =>
            {
                string image = Path.Join(archive, "a.dsk");
                File.Move(Sectors("a.dsk"), image);
                string was = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(image)));
                File.Copy(image, Path.Join(archive, "b.dsk"));
                File.WriteAllText(Path.Join(archive, MediaLibrary.FileName), $$"""
                    {
                        "format": 1, "name": "Archive", "loadLocked": true,
                        "items": { "b.dsk": { "sha256": "{{was}}" }, "old/a.dsk": { "sha256": "{{was}}", "title": "A" } }
                    }
                    """);

                (MediaLibraries.Of(image)?.Name).Should().Be("Archive", "the innermost library holds it");
                MediaLibraries.LoadsLocked(image).Should().BeTrue();
                MediaLibraries.Saved(image, was, sha256: "new").Should().BeNull();
                LibraryFile kept = LibraryFile.Load(Path.Join(archive, MediaLibrary.FileName)) ?? throw new AssertFailedException("The library's file is gone.");
                (kept.Items["old/a.dsk"]["sha256"]?.GetValue<string>()).Should().Be("new");
                (kept.Items["b.dsk"]["sha256"]?.GetValue<string>()).Should().Be(was, "b.dsk is still where its item says");

                // The language server gives each image once, in the innermost library.
                (MediaLibraries.Images([])["images"]?.AsArray().Select(image => $"{image?["library"]}:{image?["path"]}"))
                    .Should().Equal("Archive:a.dsk", "Archive:b.dsk");
            },
            readOnly: false,
            nested: true);

        WithLibraries(
            (dataFolder, archive) =>
            {
                string image = Path.Join(archive, "a.dsk");
                File.Move(Sectors("a.dsk"), image);
                File.WriteAllText(Path.Join(archive, MediaLibrary.FileName), """{ "format": 1, "name": "Software" }""");
                string outer = Path.Join(dataFolder, "Software", MediaLibrary.FileName);
                File.WriteAllText(outer, """{ "format": 1, "items": { "Archive/a.dsk": { "sha256": "old" } } }""");

                (MediaLibraries.Of(image)?.Root).Should().Be(Path.Join(dataFolder, "Software"), "the archive is named as the data folder's library, so is not used");
                MediaLibraries.IsReadOnly(image).Should().BeTrue("locations.json marks its folder read-only");
                MediaLibraries.IsReadOnly(Path.Join(dataFolder, "Software", "b.dsk")).Should().BeFalse();
                MediaLibraries.Saved(image, was: null, sha256: "new").Should().BeNull();
                File.ReadAllText(outer).Should().NotContain("new", "nothing is written for an image in a read-only library");
            },
            readOnly: true,
            nested: true);
    }

    /// <summary>
    ///  The language server's libraries and their images: the images a drive takes, by its formats, that a machine runs,
    ///  by the machines an image names (none, for an item's hardware that is not an object), with a library's own items'
    ///  titles; and a library whose folder locations.json marks read-only is listed so.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void TheLanguageServerOffersTheImagesADriveTakes()
    {
        WithLibraries(
            (dataFolder, masters) =>
            {
                string software = Path.Join(dataFolder, "Software");
                Directory.CreateDirectory(Path.Join(software, "Games"));
                File.Move(Sectors("lode.dsk"), Path.Join(software, "Games", "lode.dsk"));
                File.Move(Sectors("gs.dsk"), Path.Join(software, "Games", "gs.dsk"));
                File.Move(Sectors("sos.dsk"), Path.Join(software, "Games", "sos.dsk"));
                File.Move(Sectors("plus.dsk"), Path.Join(software, "Games", "plus.dsk"));
                File.Move(Sectors("tape.cas"), Path.Join(software, "tape.cas"));
                File.Move(Sectors("odd.dsk"), Path.Join(software, "odd.dsk"));
                File.Move(Sectors("dos.dsk"), Path.Join(masters, "dos.dsk"));
                File.WriteAllText(Path.Join(software, MediaLibrary.FileName), """
                    {
                      "format": 1,
                      "items": {
                        "Games/lode.dsk": { "title": "Lode Runner", "tags": ["game"], "hardware": { "machines": ["apple2-iie"] } },
                        "Games/gs.dsk": { "hardware": { "machines": ["apple2-iigs"] } },
                        "Games/sos.dsk": { "hardware": { "machines": ["apple3"] } },
                        "Games/plus.dsk": { "hardware": { "machines": ["apple3-plus"] } },
                        "odd.dsk": { "hardware": "IIe" }
                      }
                    }
                    """);

                JsonObject list = MediaLibraries.List([]);
                (list["libraries"]?.AsArray().Select(library => library?["name"]?.GetValue<string>())).Should().Equal("Software", "masters");
                (list["libraries"]?[1]?["readOnly"]?.GetValue<bool>()).Should().BeTrue();

                JsonObject images = MediaLibraries.Images(new JsonObject
                {
                    ["formats"] = new JsonArray("dsk", "woz"),
                    ["machine"] = "apple2-iie",
                });

                (images["images"]?.AsArray().Select(image => $"{image?["library"]}:{image?["path"]}:{image?["title"]}")).Should().Equal(
                    "Software:Games/lode.dsk:Lode Runner",
                    "Software:odd.dsk:odd",
                    "masters:dos.dsk:" + Path.GetFileNameWithoutExtension("dos.dsk"));

                // The Apple III Plus runs the III's software, and not the other way around.
                string?[] Offered(string machine) =>
                [
                    .. (MediaLibraries.Images(new JsonObject { ["machine"] = machine })["images"]?.AsArray() ?? [])
                        .Select(image => image?["path"]?.GetValue<string>())
                        .Where(path => path?.StartsWith("Games/", StringComparison.Ordinal) is true)
                ];

                Offered("apple3-plus").Should().BeEquivalentTo("Games/sos.dsk", "Games/plus.dsk");
                Offered("apple3").Should().Equal("Games/sos.dsk");

                JsonObject tapes = MediaLibraries.Images(new JsonObject
                {
                    ["formats"] = new JsonArray(".cas"),
                    ["library"] = "software",
                });

                (tapes["images"]?.AsArray().Select(image => image?["path"]?.GetValue<string>())).Should().Equal("tape.cas");
                (MediaLibraries.Images([])["images"]?.AsArray().Count).Should().Be(7);

                // The data folder's own library, marked read-only, is listed so.
                Locations marked = new();
                marked.Libraries.Add(new LibraryLocation(masters, ReadOnly: true, Read: null));
                marked.Libraries.Add(new LibraryLocation(software, ReadOnly: true, Read: null));
                marked.Save(RetrocorePlaces.Current.LocationsFile);
                (MediaLibraries.List([])["libraries"]?[0]?["readOnly"]?.GetValue<bool>()).Should().BeTrue();
            },
            readOnly: true);
    }

    // Runs a test with its own data folder and local data, and a library that locations.json names, read-only or not,
    // as the libraries a host finds: outside them, or nested, inside the data folder's own library.
    private static void WithLibraries(Action<string, string> test, bool readOnly, bool nested = false)
    {
        string root = Path.Join(s_root, $"libraries-{Guid.NewGuid():N}");
        string dataFolder = Path.Join(root, "Data");
        string localData = Path.Join(root, "Local");
        string library = nested ? Path.Join(dataFolder, "Software", "Archive") : Path.Join(root, "masters");
        Directory.CreateDirectory(Path.Join(dataFolder, "Software"));
        Directory.CreateDirectory(localData);
        Directory.CreateDirectory(library);
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(library, readOnly, Read: null));
        locations.Save(Path.Join(localData, "locations.json"));
        string? data = Environment.GetEnvironmentVariable(RetrocorePlaces.DataFolderVariable);
        string? local = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, dataFolder);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, localData);
        try
        {
            test(dataFolder, library);
        }
        finally
        {
            Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, data);
            Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, local);
        }
    }

    /// <summary>
    ///  Restoring a drive's saved lock gives the disk that lock without changing it, though its image keeps a lock:
    ///  the choice is the machine's state; and the configuration saves the choice only while it differs from the lock
    ///  the disk loads with.
    /// </summary>
    [TestMethod]
    public void RestoringADrivesLockIsNoChange()
    {
        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 10))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: false));
        }

        string jv3 = Path.Join(s_root, $"restore-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(jv3, Jv3Format.Write(blank));
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new JsonObject { ["disks"] = new JsonArray(jv3) });
        IDevice drive = target.Devices.Installed.Single(device => device.Id == "disk0");
        (drive.Media?.WriteProtected).Should().BeFalse();
        (MachineConfiguration.Capture(target)["media"]?["disk0"]?["lock"]).Should().BeNull("the drive's lock is the disk's own");

        JsonObject configuration = new()
        {
            ["media"] = new JsonObject { ["disk0"] = new JsonObject { ["path"] = jv3, ["lock"] = true } },
        };

        MachineConfiguration.Restore(target, configuration).Should().BeEmpty();
        (drive.Media?.WriteProtected).Should().BeTrue("the drive's choice wins");
        (drive.Media?.Changed).Should().BeFalse("restoring the choice is no change to the disk");
        (MachineConfiguration.Capture(target)["media"]?["disk0"]?.Bool("lock")).Should().BeTrue("it differs from the disk's own");
    }

    /// <summary>
    ///  A saved drive's <c>lock</c> is its choice; a configuration from before the default lock gives
    ///  <c>writeProtected</c>, a choice except for a Disk II's locked disk, which every one loaded as; and with neither
    ///  the disk keeps the lock it loaded with.
    /// </summary>
    [TestMethod]
    public void TheMachinesStateKeepsADrivesChoice()
    {
        Apple2FloppyDrive drive = Drive(Sectors("state.dsk"));
        MachineConfiguration.Lock(drive, new JsonObject { ["lock"] = true }).Should().BeTrue();
        JsonObject both = new()
        {
            ["lock"] = false,
            ["writeProtected"] = true,
        };

        MachineConfiguration.Lock(drive, both).Should().BeFalse("lock is the choice");
        MachineConfiguration.Lock(drive, new JsonObject { ["writeProtected"] = false }).Should().BeFalse();
        JsonObject before = new() { ["writeProtected"] = true };
        MachineConfiguration.Lock(drive, before).Should().BeNull("every Disk II disk loaded locked then");
        MachineConfiguration.Lock(drive, new JsonObject { ["path"] = "state.dsk" }).Should().BeNull();
        MachineConfiguration.Lock(drive, saved: null).Should().BeNull();

        // The lock the disk loaded with is what a choice differs from.
        WozDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        MediaActions.DefaultLock(disk).Should().BeFalse();
    }

    // The machine writes the disk: a bit on track 5, written as it was, so every sector still reads.
    private static void Change(WozDisk disk)
    {
        DiskTrack track = disk.Track(5 * 4) ?? throw new InvalidOperationException("Track 5 is not formatted.");
        disk.WriteBit(quarterTrack: 5 * 4, position: 4000, transition: track.ReadBit(4000));
    }

    // A DOS-order sector image of random bytes, which still reads as 35 tracks of sectors.
    private static string Sectors(string name)
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(name.Length).NextBytes(bytes);
        string path = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}{Path.GetExtension(name)}");
        File.WriteAllBytes(path, bytes);
        return path;
    }

    // A WOZ with its write-protection flag set or clear.
    private static string Woz(string name, bool locked)
    {
        WozDisk disk = DiskIIImage.Load(File.ReadAllBytes(Sectors("source.dsk")), "dsk").Disk;
        disk.IsWriteProtected = locked;
        string path = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}.woz");
        File.WriteAllBytes(path, disk.Export());
        return path;
    }

    // An ATR with its lock flag set or clear.
    private static string Atr(string name, bool locked)
    {
        AtariDisk disk = AtariDisk.Create();
        disk.IsWriteProtected = locked;
        string path = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}.atr");
        File.WriteAllBytes(path, disk.ToAtr());
        return path;
    }

    // An Atari's drive 1 with an image inserted as the debug host inserts one.
    private static AtariDiskDrive AtariDrive(string path)
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size], new byte[Atari810.RomSize]), diskDrives: 1);
        new AtariDebugTarget(machine).DeviceAction(machine.Drives[0], "insert", new JsonObject { ["path"] = path });
        return machine.Drives[0];
    }

    // A Disk II drive with an image inserted as the debug host inserts one.
    private static Apple2FloppyDrive Drive(string path)
    {
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        Apple2Loader.Insert(drive, path);
        return drive;
    }
}
