// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The program that DOS runs first and a disk's volume number, read and changed.
/// </summary>
[TestClass]
public sealed class DosStartupTests
{
    // Where DOS 3.3 has the names of its files (sector 9 of track 1), and the volume that commands are for before them.
    private const int Names = (25 * 256) + 0x75;
    private const int CommandVolume = Names - 15;

    // The volume that DOS starts from, on sector 1.
    private const int StartVolume = 256 + 0xEB;

    /// <summary>
    ///  The program is found by its name, and another takes its place, in only its name's bytes.
    /// </summary>
    [TestMethod]
    public void TheStartupProgramChanges()
    {
        byte[] disk = Disk("HELLO");
        IStartupVolume volume = Open(disk, ".dsk");
        StartupArea area = volume.Startup();
        (area.HasSystem, area.HasCode, area.IsOriginal, area.Runs, area.File).Should().Be((true, true, false, "HELLO", "HELLO"));
        volume.CanStart("OTHER").Should().BeTrue();
        volume.CanStart("DATA").Should().BeFalse("DOS runs a BASIC program");
        volume.CanStart("NONE").Should().BeFalse();

        byte[] changed = volume.SetStartup("OTHER");
        Open(changed, ".dsk").Startup().Runs.Should().Be("OTHER");
        Enumerable.Range(0, disk.Length).Where(at => disk[at] != changed[at]).Should().OnlyContain(at => at >= Names && at < Names + 30);
        FluentActions.Invoking(() => volume.SetStartup("DATA")).Should().Throw<ArgumentException>();
        Open(Disk("GONE"), ".dsk").Startup().Should().BeEquivalentTo(new { Runs = "GONE", File = (string?)null });
    }

    /// <summary>
    ///  The map says what each of DOS's own sectors is.
    /// </summary>
    [TestMethod]
    public void TheMapNamesTheSystemsParts()
    {
        SectorMap map = ((ISectorVolume)Open(Disk("HELLO"), ".dsk")).Map();
        (map.Parts[0], map.Parts[25], map.Parts[17 * 16], map.Parts[(17 * 16) + 15]).Should().Be(("Startup code", "DOS", "Free sector table", "Catalog"));
        map.Parts.Keys.Should().OnlyContain(index => map.Sectors[index].Kind != SectorKind.Used && map.Sectors[index].Kind != SectorKind.Free);
        ((ISectorVolume)Open(Files(new byte[3 * 16 * 256]), ".dsk")).Map().Parts.Keys.Should().OnlyContain(index => index / 16 == 17);
    }

    /// <summary>
    ///  A disk with no DOS runs none, and says how many sectors are kept for one.
    /// </summary>
    [TestMethod]
    public void ADiskWithoutDosRunsNothing()
    {
        IStartupVolume volume = Open(Files(new byte[3 * 16 * 256]), ".dsk");
        StartupArea area = volume.Startup();
        (area.HasSystem, area.HasCode, area.Runs, area.Used).Should().Be((false, false, null, 0));
        area.Kept.Should().Be(3 * 16);
        area.Spare.Should().Be(2 * 16, "DOS gives no file a sector of track 0");
        volume.CanStart("HELLO").Should().BeFalse();
        FluentActions.Invoking(() => volume.SetStartup("HELLO")).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A sector image keeps the number only in the free sector table; DOS's own stay, as its sectors have 254 all the
    ///  same.
    /// </summary>
    [TestMethod]
    public void ASectorImagesVolumeIsInItsTable()
    {
        byte[] disk = Disk("HELLO");
        IRenamableVolume volume = (IRenamableVolume)Open(disk, ".dsk");
        byte[] changed = volume.RenameVolume("17");
        Enumerable.Range(0, disk.Length).Where(at => disk[at] != changed[at]).Should().Equal((17 * 16 * 256) + 6);
        changed[(17 * 16 * 256) + 6].Should().Be(17);
        foreach (string name in new[] { "0", "255", "", "A", "-1", " 7" })
        {
            volume.TakesVolumeName(name).Should().BeFalse(name);
            FluentActions.Invoking(() => volume.RenameVolume(name)).Should().Throw<ArgumentException>();
        }
    }

    /// <summary>
    ///  A WOZ image's sectors get the number too, and DOS the one to start from and to run its first program on; the files
    ///  stay.
    /// </summary>
    [TestMethod]
    public void AWozImagesSectorsHaveTheVolume()
    {
        WozDisk disk = SectorDiskConverter.Convert(Disk("HELLO"), proDosOrder: false);
        disk.IsWriteProtected = false;
        byte[] woz = disk.Export();
        IRenamableVolume volume = (IRenamableVolume)Open(woz, ".woz");
        byte[] changed = volume.RenameVolume("17");
        changed.Length.Should().Be(woz.Length);
        IStartupVolume after = Open(changed, ".woz");
        after.List().Select(file => file.Path).Should().Equal(volume.List().Select(file => file.Path));
        after.Startup().Runs.Should().Be("HELLO");

        byte[] expected = Disk("HELLO");
        expected[(17 * 16 * 256) + 6] = expected[StartVolume] = expected[CommandVolume] = 17;
        SectorDiskReader.Decode(WozDisk.Load(changed), proDosOrder: false).Bytes.Should().Equal(expected);

        // Every address on the disk is as on one made with that number.
        WozDisk made = SectorDiskConverter.Convert(expected, proDosOrder: false, volume: 17);
        made.IsWriteProtected = false;
        changed.Should().Equal(made.Export());
    }

    // A disk with enough of a DOS on it to be known for one: what comes after its names is how many files can be open, and
    // the character that commands start with.
    private static byte[] Disk(string runs)
    {
        byte[] system = new byte[3 * 16 * 256];
        system[0] = 1;
        system[StartVolume] = system[CommandVolume] = 254;
        system.AsSpan(Names, 60).Fill(0xA0);
        for (int index = 0; index < runs.Length; index++) { system[Names + index] = (byte)(runs[index] | 0x80); }
        system[Names + 60] = 3;
        system[Names + 61] = 0x84;
        return Files(system);
    }

    private static byte[] Files(byte[] system) => DosDisk.Create(
        system,
        [
            DosFile.AppleSoft("HELLO", [1, 2, 0, 0]),
            DosFile.AppleSoft("OTHER", [1, 2, 0, 0]),
            DosFile.Text("DATA", "HELLO\n")
        ],
        16);

    private static IStartupVolume Open(byte[] image, string extension) =>
        (IStartupVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
}
