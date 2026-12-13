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
        MediaActions.Save(drive, Speaking()).String("outcome").Should().Be("saved");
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
        MediaActions.Save(machine.Drives[0], Speaking()).String("outcome").Should().Be("saved");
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
        MediaActions.Save(drive, Speaking()).String("outcome").Should().Be("saved");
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
            JsonObject refused = MediaActions.Save(drive, Speaking());
            refused.String("outcome").Should().Be("readOnly");
            refused.String("reason").Should().Be("cache");
            File.ReadAllBytes(master).Should().Equal(original);

            string copy = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.dsk");
            JsonObject asNew = Speaking();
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
        IDevice drive = target.Devices.Single(device => device.Id == "disk0");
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

    // A client that speaks the answers.
    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = 1 };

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
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "drive", "controller");
        Apple2Loader.Insert(drive, path);
        return drive;
    }
}
