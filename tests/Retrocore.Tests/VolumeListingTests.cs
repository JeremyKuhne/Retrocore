// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A volume lists what the system's own directory command prints for the same disk, on the emulated machine.
/// </summary>
[TestClass]
public class VolumeListingTests
{
    /// <summary>
    ///  DOS 3.3's <c>CATALOG</c>: the lock, the type's letter, the sectors and the name.
    /// </summary>
    [TestMethod]
    public void MatchesDosCatalog()
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", inputs), master: false).Sections[0].Bytes.ToArray();
        byte[] image = DosDisk.Create(
            DosDisk.Dos33Tracks(dos),
            [
                DosFile.Binary("MAZE", 0x2000, new byte[0x1234]),
                DosFile.Text("READ ME PLEASE", "HELLO\n") with { Locked = true },
                DosFile.IntegerBasic("OLD", [1, 2, 3])
            ],
            16);

        Apple2Machine machine = new(Apple2Model.IIPlus, SdkModules.BuildRoms(Apple2Model.IIPlus, inputs, autostart: true));
        machine.Bus.InstallDiskII(slot: 6, SdkModules.BuildDiskII(16, inputs));
        machine.Drives[0].Insert(SectorDiskConverter.Convert(image, proDosOrder: false), "built", "DSK");
        machine.Bus.ResetSwitches();
        machine.Processor.Reset();
        Apple2DebugTarget target = new(machine, machine.Bus.Model);
        MediaRun.Until(target, () => AppleScreen(machine).Contains("FILE NOT FOUND", StringComparison.Ordinal), 300UL * 102_048, "DOS boot");
        foreach (char key in "CATALOG\r") { machine.Bus.QueueKey((byte)key); }

        IMediaVolume volume = Single(image, "dsk", "DOS order");
        volume.FileSystem.Should().Be("DOS 3.3");
        IReadOnlyList<MediaFile> files = volume.List();
        files.Should().HaveCount(3);
        string[] lines =
        [
            $"DISK VOLUME {volume.Name}",
            .. files.Select(file => $"{(file.Locked ? '*' : ' ')}{file.Type} {file.Sectors:000} {file.Name}")
        ];

        MediaRun.Until(target, () => AppleScreen(machine).Contains(lines[^1], StringComparison.Ordinal), 300UL * 102_048, "CATALOG");
        string screen = AppleScreen(machine);
        foreach (string line in lines) { screen.Should().Contain(line); }
    }

    /// <summary>
    ///  A file put on the disk in the drive of a running machine, by swapping the disk for a changed one, is in its next
    ///  <c>CATALOG</c>, and what the machine then saves is with it.
    /// </summary>
    [TestMethod]
    public void AFileAddedWhileTheMachineRunsIsInItsCatalog()
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", inputs), master: false).Sections[0].Bytes.ToArray();
        byte[] image = DosDisk.Create(DosDisk.Dos33Tracks(dos), [DosFile.Text("NOTES", "HELLO\n")], 16);
        Apple2Machine machine = new(Apple2Model.IIPlus, SdkModules.BuildRoms(Apple2Model.IIPlus, inputs, autostart: true));
        machine.Bus.InstallDiskII(slot: 6, SdkModules.BuildDiskII(16, inputs));
        machine.Drives[0].Insert(SectorDiskConverter.Convert(image, proDosOrder: false), "built.dsk", "DSK");
        machine.Bus.ResetSwitches();
        machine.Processor.Reset();
        Apple2DebugTarget target = new(machine, machine.Bus.Model);
        MediaRun.Until(target, () => AppleScreen(machine).Contains("FILE NOT FOUND", StringComparison.Ordinal), 300UL * 102_048, "DOS boot");
        IDevice drive = target.Devices.Installed.First(device => device.Media is not null);
        ((IMediumSlot)drive).Medium?.IsWriteProtected = false;

        DriveImage read = Read();
        IEditableVolume volume = (IEditableVolume)Single(read.Bytes, read.Extension, "DOS order");
        byte[] added = volume.Write("ADDED", "NEW\r"u8);
        MediaActions.Rewrite(drive, added, read.Extension, read.Stamp, "built.dsk", Act).String("outcome").Should().Be("rewritten");
        Type("CATALOG\r");
        MediaRun.Until(target, () => AppleScreen(machine).Contains("002 ADDED", StringComparison.Ordinal), 300UL * 102_048, "CATALOG");

        Type("10 PRINT 1\rSAVE PROGRAM\r");
        MediaRun.Until(target, () => Names().Contains("PROGRAM"), 600UL * 102_048, "SAVE");
        Names().Should().Equal("NOTES", "ADDED", "PROGRAM");
        MediaActions.Rewrite(drive, added, read.Extension, read.Stamp, "built.dsk", Act).String("outcome").Should().Be("conflict");

        DriveImage Read() => MediaActions.ImageOf(drive)?.Invoke() ?? throw new AssertFailedException("The drive has no image.");
        string[] Names() => [.. Single(Read().Bytes, read.Extension, "DOS order").List().Select(file => file.Name)];
        void Act(string action, JsonObject args) => target.Devices.DeviceAction(drive, action, args);
        void Type(string text)
        {
            foreach (char key in text) { machine.Bus.QueueKey((byte)key); }
        }
    }

    /// <summary>
    ///  Disk BASIC's <c>DIR</c>: the name, extension, type, ASCII flag and granules, and <c>FREE</c>'s granules.
    /// </summary>
    [TestMethod]
    public void MatchesColorComputerDir()
    {
        byte[] image = RsDosDisk.Create(
            [
                ("GAME", "BIN", RsDosDisk.MachineLanguage, false, new byte[(9 * 256 * 2) + 5]),
                ("NOTES", "TXT", RsDosDisk.Data, true, [65, 13]),
                ("HELLO", "BAS", RsDosDisk.Basic, false, RsDosDisk.BasicFile([0, 0]))
            ]);

        CocoMachine machine = CocoDiskTests.Create(CocoModel.Coco2);
        machine.Bus.DiskController?.Drives[0].Insert(JvcFormat.Read(image), "built", "dsk");
        CocoMachineTests.Type(machine, "cls:dir:print free(0)\r");
        CocoDiskTests.WaitForOk(machine, limit: 20, disk: MediaSpeed.Normal);
        string[] screen = CocoMachineTests.Screen(machine).Split('\n');

        IMediaVolume volume = Single(image, "dsk", "JVC");
        IReadOnlyList<MediaFile> files = volume.List();
        files.Should().HaveCount(3);
        foreach (MediaFile file in files)
        {
            string[] name = file.Name.Split('.');
            string flag = file.Type.EndsWith("ASCII", StringComparison.Ordinal) ? "A" : "B";
            string line = $"{name[0],-8} {name[1],-3}  {file.TypeCode} {flag} {file.Sectors}";
            screen.Should().Contain(row => row.TrimEnd() == line, string.Join('\n', screen));
        }

        volume.Space?.Unit.Should().Be("granules");
        string free = $"{volume.Space?.Free}";
        screen.Should().Contain(row => row.Trim() == free, string.Join('\n', screen));
    }

    /// <summary>
    ///  The 4040's directory: the blocks, the name, the type and the free blocks.
    /// </summary>
    [TestMethod]
    public void MatchesCommodoreDirectory()
    {
        CbmDosDisk disk = CbmDosDisk.Format("retrocore", "rc");
        disk.AddProgram("game", new byte[3000]);
        disk.AddSequential("notes 1", "HELLO\r"u8);
        PetMachine machine = new(
            PetSdkModules.BuildRoms(PetModel.Pet4032, Path.Join(AppContext.BaseDirectory, "Inputs", "Commodore")),
            PetModel.Pet4032,
            32,
            PetMachineTests.Drive4040Roms());

        machine.Disks[0].Drive0.Insert(disk.ToDisk(), "built", "D64");
        PetMachineTests.RunToReady(machine);
        PetDiskTests.Command(machine, "LOAD\"$0\",8");
        string[] screen = PetDiskTests.Command(machine, "LIST");
        string text = string.Join('\n', screen);

        IMediaVolume volume = Single(disk.ToD64(), "d64", "D64");
        screen.Should().Contain(line => line.Contains($"\"{volume.Name,-16}\"", StringComparison.Ordinal), text);
        IReadOnlyList<MediaFile> files = volume.List();
        files.Should().HaveCount(2);
        foreach (MediaFile file in files)
        {
            string quoted = $"\"{file.Name}\"";
            screen.Should().Contain(line => line.TrimEnd() == $" {file.Sectors,-4} {quoted,-18} {file.Type}", text);
        }

        string free = $" {volume.Space?.Free} BLOCKS FREE.";
        screen.Should().Contain(line => line.TrimEnd() == free, text);
    }

    /// <summary>
    ///  The Acorn DFS's <c>*INFO</c>: the name, the lock, the addresses and the length.
    /// </summary>
    [TestMethod]
    public void MatchesAcornInfo()
    {
        AcornDfsDisk disk = AcornDfsDisk.Create();
        disk.Title = "CATALOGUE";
        disk.Add(new('$', "HELLO", 0x2000, 0x2003, [1, 2, 3]));
        disk.Add(new('B', "HIGH", 0xFFFF1900, 0xFFFF8023, new byte[0x10100], Locked: true));
        byte[] image = AcornDiskImage.Encode(disk.ToDisk(), doubleSided: false).Bytes;

        BbcMachine machine = new(BbcSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs", "Acorn"), filingSystem: true));
        machine.Drives[0].Insert(disk.ToDisk(), "built", "SSD");
        BbcMachineTests.RunToPrompt(machine);
        string[] screen = BbcDiskTests.Command(machine, "*CAT\r*INFO *.*\r");
        string text = string.Join('\n', screen);

        IMediaVolume volume = Single(image, "ssd", "SSD");
        text.Should().Contain(volume.Name);
        IReadOnlyList<MediaFile> files = volume.List();
        files.Should().HaveCount(2);
        foreach (MediaFile file in files)
        {
            string line = $"{file.Name,-11}{(file.Locked ? "L" : " ")}  {file.Address & 0xFFFFFF:X6} {file.ExecutionAddress & 0xFFFFFF:X6} {file.Length:X6}";
            text.Should().Contain(line);
        }
    }

    // The one volume an image holds, read one way.
    private static IMediaVolume Single(byte[] image, string extension, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject;
        reading.Format.Should().Be(format);
        return reading.Volumes.Should().ContainSingle().Subject;
    }

    private static string AppleScreen(Apple2Machine machine) => string.Join(
        "\n",
        Enumerable.Range(0, 24).Select(row => new string([.. Enumerable.Range(0, 40)
            .Select(column => (char)(machine.Bus.TextByte(row, column) & 0x7F))
            .Select(character => character < 32 ? (char)(character + 64) : character)])));
}
