// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Apple's system software on the Apple IIgs: ProDOS 8 from both sizes of disk, and the system disks to their
///  desktops.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>) and the disks (the plans
///   repository's <c>RetroCore/assets/apple2gs-disks</c>), in <c>RETROCORE_IIGS_DISKS</c> or the test cache's
///   <c>apple2gs-disks</c>.
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSystemDiskTests
{
    private const int ExpansionRam = 4 << 20;

    private static byte[] LoadOrSkip(string file) => File.ReadAllBytes(FindOrSkip(file));

    // The path of one of Apple's system disks; without it the test ends inconclusive.
    private static string FindOrSkip(string file)
    {
        string folder = Environment.GetEnvironmentVariable("RETROCORE_IIGS_DISKS")
            ?? Path.Join(ExternalTestData.Root, "apple2gs-disks");

        string path = Path.Join(folder, file);
        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_IIGS_DISKS to a folder with the Apple IIgs's system disks.");
        }

        return path;
    }

    /// <summary>
    ///  Builds a disk that starts ProDOS 8 and BASIC.SYSTEM, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="blocks">The disk's size.</param>
    /// <returns>Its blocks in order.</returns>
    public static byte[] BuildProDos8OrSkip(int blocks)
    {
        SosVolume source = SosVolume.Read(LoadOrSkip("prodos-2.4.dsk"), proDosOrder: false);
        SosVolumeBuilder builder = new("WORK", blocks);
        builder.BootFrom(source);
        builder.Add(source, "PRODOS");
        builder.Add(source, "BASIC.SYSTEM");
        return builder.Build(proDosOrder: true);
    }

    // The Super Hi-Res picture, its control bytes and palettes.
    private static string Picture(Apple2gsMachine machine)
    {
        byte[] picture = new byte[0x8000];
        for (int i = 0; i < picture.Length; i++) { picture[i] = machine.Bus.Peek(0xE1_2000 + (uint)i); }
        return Convert.ToHexString(SHA256.HashData(picture));
    }

    /// <summary>
    ///  ProDOS 8 starts BASIC.SYSTEM from a 5.25-inch disk and from a 3.5-inch one, and BASIC saves a program on the
    ///  disk, lists it in the catalog and runs it from there.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="blocks">The disk's size in blocks.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, 280)]
    [DataRow(Apple2gsRomVersion.Rom01, 280)]
    [DataRow(Apple2gsRomVersion.Rom03, 280)]
    [DataRow(Apple2gsRomVersion.Rom00, 1600)]
    [DataRow(Apple2gsRomVersion.Rom01, 1600)]
    [DataRow(Apple2gsRomVersion.Rom03, 1600)]
    public void ProDos8SavesAndRunsAProgram(Apple2gsRomVersion version, int blocks)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        byte[] image = BuildProDos8OrSkip(blocks);
        DiskPort disks = machine.Bus.MegaII.Disks;
        if (blocks == 280)
        {
            disks.Mount525(drive: 1, DiskIIImage.Load(image, ".po", writable: true).Disk);
        }
        else
        {
            disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        }

        machine.RunUntil("PRODOS BASIC", seconds: 40);
        machine.Type("10 PRINT 355/113\rSAVE PI\rNEW\rCAT\r");
        machine.RunUntil("BLOCKS FREE", seconds: 30);
        machine.Screen().Should().Contain(" PI              BAS");
        machine.Type("RUN PI\r");
        machine.RunUntil("3.14159292");
    }

    /// <summary>
    ///  Apple's system disks start to their desktop: System 1.0's Program Launcher, and the Finder of System 3.2 and
    ///  6.0.1.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="disk">The disk's file.</param>
    /// <param name="picture">The desktop's hash, from a run looked at by eye.</param>
    /// <param name="seconds">The most of the machine's seconds it may take.</param>
    /// <remarks>
    ///  <para>
    ///   The picture of System 3.2 and of 6.0.1 is MAME 0.289's but for the icons of the two empty 5.25-inch drives,
    ///   which MAME's machine doesn't show.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [DataRow(
        Apple2gsRomVersion.Rom00,
        "system-1.0.2mg",
        "9F5C5805735BEE4BA573382FF5327056605CDB5E379C6C9A409F3A07FDB4D853",
        80)]
    [DataRow(
        Apple2gsRomVersion.Rom01,
        "system-3.2.2mg",
        "89CE41F59B6A70F25BA6EAB9FF6076042C6BB512EA01E19CC10F16ADDC773DF6",
        100)]
    [DataRow(
        Apple2gsRomVersion.Rom01,
        "system-6.0.1.2mg",
        "3A7C930D1AAE62AE175E21D6FC3FFE934E291D41708B6A9D09481BF82033EBD8",
        100)]
    [DataRow(
        Apple2gsRomVersion.Rom03,
        "system-6.0.1.2mg",
        "3A7C930D1AAE62AE175E21D6FC3FFE934E291D41708B6A9D09481BF82033EBD8",
        100)]
    public void SystemDiskReachesTheDesktop(Apple2gsRomVersion version, string disk, string picture, int seconds)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version, ExpansionRam);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(LoadOrSkip(disk)));
        for (int i = 0; i < seconds && Picture(machine) != picture; i++) { machine.Run(seconds: 1); }
        Picture(machine).Should().Be(picture);
    }

    /// <summary>
    ///  ProDOS 16 finds a UniDisk 3.5 beside the drive that it starts from, and its Finder shows the disk there.
    /// </summary>
    [TestMethod]
    public void SystemShowsAUniDisk()
    {
        const string Desktop = "BED0517355D0EEF6F8362B7CBF64E9FD97BBAB33BACA0BCFEB4154DABF34049E";
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(Apple2gsRomVersion.Rom01, ExpansionRam);
        DiskPort port = machine.Bus.MegaII.Disks;
        port.AddUniDisks(1);

        // The Finder takes no two disks of one name, which is in the volume directory's first entry, past the 2MG's header.
        byte[] other = [.. LoadOrSkip("system-1.0.2mg")];
        "OTHER.DISKS"u8.CopyTo(other.AsSpan(64 + (2 * 512) + 5));
        port.UniDisks[0].Insert(Disk35Disk.Load(other), "other", "2MG");
        port.Drive35(drive: 1).Insert(Disk35Disk.Load(LoadOrSkip("system-3.2.2mg")));
        for (int i = 0; i < 120 && Picture(machine) != Desktop; i++) { machine.Run(seconds: 1); }
        Picture(machine).Should().Be(Desktop);
    }

    /// <summary>
    ///  GS/OS starts to the same desktop from a System 6.0.1 disk whose extended files, its Finder among what they start,
    ///  Retrocore has read, deleted and written again in the opposite order, so that their blocks are others.
    /// </summary>
    [TestMethod]
    public void SystemStartsFromExtendedFilesWrittenAgain()
    {
        byte[] image = LoadOrSkip("system-6.0.1.2mg");
        ProDosVolume original = Open(image);
        List<MediaFile> extended = [];
        Seek("");
        extended.Should().HaveCount(5);
        foreach (MediaFile file in extended) { image = Open(image).Delete(file.Path); }
        extended.Reverse();
        foreach (MediaFile file in extended)
        {
            MacBinaryFile whole = MacBinaryFile.From(original, file.Path) ?? throw new AssertFailedException($"{file.Path} has no forks.");
            image = Open(image).Write(file.Path, whole.Contents, new(Locked: whole.IsLocked, Macintosh: whole.Attributes));
        }

        ProDosVolume changed = Open(image);
        changed.KnowsEveryFile(exactly: true).Should().BeTrue();
        foreach (MediaFile file in extended)
        {
            changed.Read(file.Path).Should().Equal(original.Read(file.Path));
            Blocks(changed, file.Path).Should().NotEqual(Blocks(original, file.Path));
        }

        const string Desktop = "3A7C930D1AAE62AE175E21D6FC3FFE934E291D41708B6A9D09481BF82033EBD8";
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(Apple2gsRomVersion.Rom01, ExpansionRam);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(Disk35Disk.Load(image));
        for (int i = 0; i < 100 && Picture(machine) != Desktop; i++) { machine.Run(seconds: 1); }
        Picture(machine).Should().Be(Desktop);

        void Seek(string directory)
        {
            foreach (MediaFile file in original.List(directory))
            {
                if (file.IsDirectory) { Seek(file.Path); }
                if (file.ResourceLength is not null) { extended.Add(file); }
            }
        }

        static int[] Blocks(ProDosVolume volume, string path)
        {
            IReadOnlyList<SectorUse> sectors = volume.Map().Sectors;
            return [.. Enumerable.Range(0, sectors.Count).Where(block => sectors[block].Files.Contains(path))];
        }

        static ProDosVolume Open(byte[] image) =>
            (ProDosVolume)MediaRecognizer.Read(image).First(reading => reading.Volumes.Count == 1).Volumes[0];
    }
}
