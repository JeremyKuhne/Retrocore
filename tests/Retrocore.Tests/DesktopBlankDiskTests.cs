// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The formatted, empty disks Retrocore Desktop makes for a machine's drives.
/// </summary>
[TestClass]
public sealed class DesktopBlankDiskTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-blanks-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Each disk offered for a machine's drives is made in every format named, and goes in the drive.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="setting">A setting that gives it drives, with its value, or null.</param>
    /// <param name="card">A card that gives it drives, with the row it goes in, or null.</param>
    /// <param name="kinds">The disks its drives take, all together.</param>
    [TestMethod]
    [DataRow("apple2-iie", null, "slot6 addDiskII 16", "cpm-softcard dos33 pascal prodos")]
    [DataRow("apple2-iie", null, "slot6 addDiskII 13", "dos32")]
    [DataRow("apple2-iie", null, "slot5 addDisk35", "pascal-35 prodos")]
    [DataRow("apple2-iie", null, "slot7 addProFile", "prodos")]
    [DataRow("apple2-iic", null, null, "dos33 pascal prodos")]
    [DataRow("apple2-iic-plus", null, null, "dos33 pascal pascal-35 prodos")]
    [DataRow("apple2gs", null, null, "dos33 pascal pascal-35 prodos")]
    [DataRow("apple3", null, null, "pascal prodos")]
    [DataRow("trs80-model1-level2", "expansionInterface true", null, "")]
    [DataRow("trs80-model3", "diskController true", null, "ldos ldos-360 ldos-720")]
    [DataRow("trs80-model4", null, null, "cpm-model4 ldos ldos-360 ldos-720 lsdos lsdos-360 lsdos-720 trsdos6 trsdos6-360 trsdos6-720")]
    [DataRow("trs80-model2", null, null, "cpm-8inch trsdos-model2 trsdos-model2-12")]
    [DataRow("trs80-model100", null, null, "tpdd tpdd2")]
    [DataRow("coco2", "diskController true", null, "os9 os9-180 os9-360 os9-720 rsdos")]
    [DataRow("dragon64", "diskController true", null, "dragondos dragondos-360 dragondos-720 os9-180 os9-360 os9-720")]
    [DataRow("pet4032", null, null, "commodore")]
    [DataRow("pet2001-basic2", null, "ieee8 add2040", "commodore-2040")]
    [DataRow("c64", null, "serial8 add1541", "commodore")]
    [DataRow("c128", null, "serial8 add1571", "commodore commodore-1571 cpm-c128 cpm-c128-ds")]
    [DataRow("c64", null, "serial8 add1581", "commodore-1581")]
    [DataRow("c128", null, "serial8 add1581", "commodore-1581 cpm-c128-1581")]
    [DataRow("bbcb", null, null, "acorn")]
    [DataRow("atari800", "diskDrives 1", null, "atari mydos")]
    [DataRow("atarist", null, null, "atarist atarist-360")]
    [DataRow("msx", "diskController true", null, "msx msx-360")]
    [DataRow("cx5m", "diskController true", null, "msx msx-360")]
    [DataRow("nms8250", null, null, "msx msx-360")]
    [DataRow("fsa1wx", null, null, "msx msx-360")]
    [DataRow("fsa1st", null, null, "msx msx-360")]
    [DataRow("ibmpc", null, null, "msdos msdos-160 msdos-180 msdos-320")]
    [DataRow("ibmpcxt", null, null, "msdos msdos-160 msdos-180 msdos-320")]
    [DataRow("ibmpcxt", "floppyDrives \"360,720\"", null, "msdos msdos-160 msdos-180 msdos-320 msdos-720")]
    [DataRow("ibmpcat", null, null, "msdos msdos-1200 msdos-160 msdos-180 msdos-320")]
    [DataRow("clone286", null, null, "msdos msdos-1200 msdos-160 msdos-180 msdos-320")]
    [DataRow("clone286", "floppyDrives \"1440,720\"", null, "msdos-1440 msdos-720")]
    [DataRow("pcjr", null, null, "msdos msdos-160 msdos-180 msdos-320")]
    [DataRow("tandy1000", null, null, "msdos msdos-160 msdos-180 msdos-320")]
    [DataRow("tandy1000sx", "floppyDrives \"720\"", null, "msdos-720")]
    [DataRow("altair", "diskController true", null, "cpm-altair")]
    [DataRow("altair", "diskController \"minidisk\"", null, "cpm-altair-minidisk")]
    [DataRow("imsai", "diskController true", null, "cpm-8inch")]
    [DataRow("kaypro2", null, null, "cpm-kaypro2")]
    [DataRow("kaypro4", null, null, "cpm-kaypro4")]
    [DataRow("adam", null, null, "adam cpm-adam")]
    [DataRow("ti99-4a", "diskController true", null, "ti99 ti99-double ti99-pascal ti99-pascal-ds")]
    public void EachDiskOfferedGoesIn(string id, string? setting, string? card, string kinds)
    {
        using MachineSession session = Session(id, setting, card);
        List<string> made = [];
        HashSet<string> tried = [];
        foreach (DeviceState drive in session.Host.DeviceStates())
        {
            foreach (BlankDisk disk in For(session, drive))
            {
                made.Add(disk.Kind.Id);
                foreach (string format in disk.Formats)
                {
                    // The drives of a pair are alike.
                    if (!tried.Add($"{drive.Info.Description} {disk.Kind.Id} {format}")) { continue; }
                    string path = Path.Join(s_root, $"{id} {drive.Id} {(setting is null ? "" : "set")} {card} {disk.Kind.Id} {tried.Count}.{format}");
                    int? kilobytes = disk.AsksSize ? disk.Kind.Kilobytes?.Most : disk.Kilobytes;
                    NewImageFile.Write(path, disk.Kind, disk.VolumeName(path), kilobytes, system: null, overwrite: false);
                    session.Device(drive.Id, "insert", new JsonObject { ["path"] = path });
                    DeviceState now = session.Host.DeviceStates().First(state => state.Id == drive.Id);
                    now.Media?.Label.Should().Be(path);
                    now.Media.Should().NotBeNull();
                    session.Device(drive.Id, "eject", []);
                }
            }
        }

        string.Join(" ", made.Distinct().Order(StringComparer.Ordinal)).Should().Be(kinds);
    }

    /// <summary>
    ///  A Model 4 gets its own systems' disks however a launch configuration names it.
    /// </summary>
    /// <param name="machine">The machine option.</param>
    /// <param name="model">The model option, or null.</param>
    /// <param name="read">The model it is.</param>
    [TestMethod]
    [DataRow("trs80-model3", "model4", "4")]
    [DataRow("trs80-model3", "4P", "4p")]
    [DataRow("trs80-model4", null, "4")]
    [DataRow("trs80-model3", null, "3")]
    [DataRow("lisa", null, "")]
    public void AModelIsReadAsTheHostReadsIt(string machine, string? model, string read) =>
        MachineCatalog.Model(new JsonObject { ["machine"] = machine, ["model"] = model }).Should().Be(read);

    /// <summary>
    ///  A volume is named after its image, as far as its system's names go.
    /// </summary>
    [TestMethod]
    public void AVolumeIsNamedAfterItsImage()
    {
        using MachineSession session = Session("apple2-iie", setting: null, "slot6 addDiskII 16");
        DeviceState drive = session.Host.DeviceStates().First(device => device.Id == "disk1");
        IReadOnlyList<BlankDisk> disks = For(session, drive);
        BlankDisk proDos = disks.First(disk => disk.Kind.Id == "prodos");
        proDos.VolumeName("My Work 2.po").Should().Be("MyWork2");
        proDos.VolumeName("2027 budget and more letters.po").Should().Be("budgetandmorele");
        proDos.VolumeName("1234.po").Should().BeNull();
        disks.First(disk => disk.Kind.Id == "dos33").VolumeName("Work.dsk").Should().BeNull();
    }

    /// <summary>
    ///  A 1571 offers the same new disks while an MFM disk is in it, whose own formats are others.
    /// </summary>
    [TestMethod]
    public void A1571WithAnMfmDiskOffersItsDisks()
    {
        using MachineSession session = Session("c128", setting: null, "serial8 add1571");
        DeviceState drive = session.Host.DeviceStates().First(device => device.Id == "disk8");
        (string Id, string Formats)[] empty = Offered(drive);
        string path = Path.Join(s_root, "kaypro.imd");
        File.WriteAllBytes(path, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-kaypro2"), ".imd"));
        JsonObject args = [];
        args["path"] = path;
        session.Device(drive.Id, "insert", args);
        drive = session.Host.DeviceStates().First(device => device.Id == "disk8");
        drive.Info.SaveFormats.Should().Contain("imd").And.NotContain("d64");
        Offered(drive).Should().Equal(empty).And.NotBeEmpty();

        (string Id, string Formats)[] Offered(DeviceState state) =>
            [.. For(session, state).Select(disk => (disk.Kind.Id, string.Join(" ", disk.Formats)))];
    }

    /// <summary>
    ///  An Apple IIgs's 3.5-inch drive takes a new disk as a WOZ too.
    /// </summary>
    [TestMethod]
    public void A35InchDriveTakesAWoz()
    {
        using MachineSession session = Session("apple2gs", setting: null, card: null);
        DeviceState drive = session.Host.DeviceStates().First(device => device.Info.FloppySize == FloppySize.Inch35);
        IReadOnlyList<BlankDisk> disks = For(session, drive);
        disks.Select(disk => disk.Kind.Id).Should().Equal("prodos", "pascal-35");
        foreach (BlankDisk disk in disks)
        {
            disk.Formats.Should().Contain("woz").And.Contain("po").And.NotContain("dsk");
        }
    }

    private static IReadOnlyList<BlankDisk> For(MachineSession session, DeviceState drive) => BlankDisk.For(
        session.Host.KeyMapName,
        MachineCatalog.Model(session.Configuration),
        session.Host.Hardware().FirstOrDefault(row => row.Devices?.Contains(drive.Id) == true)?.Value,
        drive);

    // An off machine with the SDK's ROMs and the drives asked for.
    private static MachineSession Session(string id, string? setting, string? card)
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
        JsonObject configuration = MachineCatalog.Configuration(
            MachineCatalog.ById(id) ?? throw new InvalidOperationException($"No {id}."));

        configuration["roms"] = "sdk";
        if (id is "msx" or "cx5m" or "nms8250" or "fsa1wx" or "fsa1st" or "ibmpc" or "ibmpcxt" or "ibmpcat" or "pcjr" or "tandy1000" or "tandy1000sx")
        {
            // The SDK can't build their ROMs, so stand-ins are their dumps.
            string folder = id switch
            {
                "msx" or "cx5m" or "nms8250" or "fsa1wx" or "fsa1st" => MsxDebugTargetTests.RomFolder(),
                "ibmpc" or "ibmpcxt" or "ibmpcat" => PcDebugTargetTests.RomFolder(),
                "pcjr" => PcjrDebugTargetTests.RomFolder(),
                _ => Tandy1000DebugTargetTests.RomFolder()
            };

            if (id is "msx" or "cx5m") { MsxDebugTargetTests.WriteDiskRom(folder); }
            if (id == "cx5m") { MsxDebugTargetTests.WriteCx5mRoms(folder); }
            if (id == "nms8250") { MsxDebugTargetTests.WriteNmsRoms(folder); }
            if (id == "fsa1wx") { MsxDebugTargetTests.WriteWxRoms(folder); }
            if (id == "fsa1st") { MsxDebugTargetTests.WriteStRoms(folder); }
            string roms = Path.Join(s_root, Path.GetFileName(folder));
            Directory.Move(folder, roms);
            configuration.Remove("roms");
            configuration["romDirectory"] = roms;
        }

        if (setting?.Split(' ') is [string option, string value]) { configuration[option] = JsonNode.Parse(value); }
        MachineSession session = new(user.Settings, user.Machines, named: configuration);
        session.Host.SoundOn = false;
        if (card?.Split(' ') is [string row, string action, .. string[] sectors])
        {
            JsonObject args = new() { ["action"] = action };
            if (sectors is [string count]) { args["sectors"] = JsonNode.Parse(count); }
            session.Hardware(row, args);
        }

        return session;
    }
}