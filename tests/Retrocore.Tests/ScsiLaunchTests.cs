// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple II SCSI Card as a launch installs it.
/// </summary>
[TestClass]
public sealed class ScsiLaunchTests
{
    private readonly DirectoryInfo _folder = Directory.CreateTempSubdirectory("scsi");

    /// <summary>
    ///  Removes the test's files.
    /// </summary>
    [TestCleanup]
    public void RemoveFiles() => _folder.Delete(recursive: true);

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The launch puts a card in its slot with its disks, the first at ID 6, whose places take other images while the
    ///  machine runs, and Remove Card takes it out.
    /// </summary>
    [TestMethod]
    public void TheLaunchInstallsCards()
    {
        string rom = Write("card.bin", Apple2ScsiTests.MarkedRom());
        string disk = Write("disk.hda", new byte[1024]);
        string other = Write("other.po", new byte[2048]);
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(Arguments(
            new JsonObject { ["slot"] = 5, ["rom"] = rom, ["disks"] = new JsonArray(null, disk, null) },
            new JsonObject { ["slot"] = 7, ["rom"] = rom }));

        Row(5).Value.Should().Be("Apple II SCSI Card");
        Row(5).Devices.Should().Equal("slot5scsi6", "slot5scsi5", "slot5scsi4");
        Row(7).Devices.Should().Equal("slot7scsi6", "slot7scsi5");
        target.Cards()?.ToJsonString().Should().Contain("\"5\":\"scsi\"").And.Contain("\"7\":\"scsi\"");
        Device("slot5scsi6").Media.Should().BeNull();
        Device("slot5scsi5").Media.Should().Be(new MediaState(disk, "HDA", WriteProtected: false, Changed: false));

        IDevice place = Device("slot7scsi6");
        target.DeviceAction(place, "insert", new() { ["path"] = other });
        place.Media?.Format.Should().Be("PO");
        place.Info.SaveFormats.Should().Contain("po");
        target.DeviceAction(place, "writeProtect", new() { ["writeProtected"] = true });
        place.Media?.WriteProtected.Should().BeTrue();
        target.DeviceAction(place, "eject", []);
        place.Media.Should().BeNull();
        ((Action)(() => target.DeviceAction(place, "rewind", []))).Should().Throw<ArgumentException>();

        // Slot 5's card is the launch's own, so it stays.
        target.RestoreCards(new() { ["5"] = "scsi", ["7"] = "empty" }).Should().BeEmpty();
        target.InstalledDevices.Select(device => device.Id).Should().Contain("slot5scsi6").And.NotContain("slot7scsi6");
        target.HardwareAction("slot5", "removeCard", []);
        target.RestoreCards(new() { ["5"] = "scsi" }).Should().ContainSingle().Which.Should().Contain("341-0437-A");

        // A saved one that the launch no longer names leaves the slot's card in place.
        target.HardwareAction("slot5", "addProFile", []);
        target.RestoreCards(new() { ["5"] = "scsi" }).Should().ContainSingle();
        target.Cards()?["5"]?.GetValue<string>().Should().Be("proFile");

        string Write(string name, byte[] bytes)
        {
            string path = Path.Join(_folder.FullName, name);
            File.WriteAllBytes(path, bytes);
            return path;
        }

        HardwareRow Row(int slot) => target.Hardware().Single(row => row.Id == $"slot{slot}");
        IDevice Device(string id) => target.InstalledDevices.Single(device => device.Id == id);
    }

    /// <summary>
    ///  The launch says what is wrong with an option.
    /// </summary>
    [TestMethod]
    public void MistakesAreNamed()
    {
        string rom = Path.Join(_folder.FullName, "card.bin");
        File.WriteAllBytes(rom, Apple2ScsiTests.MarkedRom());
        string small = Path.Join(_folder.FullName, "small.bin");
        File.WriteAllBytes(small, new byte[100]);
        Refused(new JsonObject { ["rom"] = rom }).Should().Contain("slot");
        Refused(new JsonObject { ["slot"] = 7 }).Should().Contain("341-0437-A");
        Refused(new JsonObject { ["slot"] = 7, ["rom"] = small }).Should().Contain("16 KB");
        Refused(new JsonObject { ["slot"] = 7, ["rom"] = small + "x" }).Should().Contain("not found");
        Refused(new JsonObject { ["slot"] = 7, ["rom"] = rom, ["disks"] = "a.hda" }).Should().Contain("array");
        Refused(new JsonObject { ["slot"] = 7, ["rom"] = rom, ["disks"] = new JsonArray(1) }).Should().Contain("array");
        JsonArray eight = [null, null, null, null, null, null, null, null];
        Refused(new JsonObject { ["slot"] = 7, ["rom"] = rom, ["disks"] = eight }).Should().Contain("up to 7");
        Refused(new JsonObject { ["slot"] = 8, ["rom"] = rom }).Should().Contain("slot8");

        JsonObject notArray = Arguments();
        notArray["scsiCards"] = 7;
        ((Action)(() => Apple2DebugTarget.Launch(notArray))).Should().Throw<ArgumentException>().WithMessage("*array*");
        JsonObject noDisk = Arguments(new JsonObject { ["slot"] = 7, ["rom"] = rom, ["disks"] = new JsonArray(small) });
        ((Action)(() => Apple2DebugTarget.Launch(noDisk))).Should().Throw<InvalidDataException>().WithMessage("*whole blocks*");

        static string Refused(JsonObject card) =>
            ((Action)(() => Apple2DebugTarget.Launch(Arguments(card)))).Should().Throw<ArgumentException>().Which.Message;
    }

    private static JsonObject Arguments(params JsonNode?[] cards) => new()
    {
        ["machine"] = "apple2",
        ["sdkRoms"] = Inputs,
        ["scsiCards"] = new JsonArray(cards),
        ["controllers"] = false,
        ["sound"] = "off"
    };
}
