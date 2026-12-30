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
        target.InstalledDevices.Select(device => device.Id).Should().NotContain("slot5scsi6");

        // A saved one comes back in place of the slot's card, with the SDK's firmware and empty places.
        target.HardwareAction("slot5", "addProFile", []);
        target.RestoreCards(new() { ["5"] = "scsi" }).Should().BeEmpty();
        target.Cards()?["5"]?.GetValue<string>().Should().Be("scsi");
        Row(5).Devices.Should().Equal("slot5scsi6", "slot5scsi5");
        Device("slot5scsi5").Media.Should().BeNull();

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
    ///  Without a dump the card runs the SDK's source, and breakpoints there stop in the card's page and in the banks: here
    ///  as the startup scan runs the page, which calls the bank that looks for disks.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheFirmwareHasItsSource()
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments(new JsonObject { ["slot"] = 7 });
        arguments["model"] = "iie-enhanced";
        arguments["stopOnEntry"] = true;
        arguments["speed"] = "max";
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
        (string File, int Line) page = BreakAt("ScsiProDos.asm", ".proc StartUp", "cld");
        (string File, int Line) bank = BreakAt("ScsiVolumes.asm", ".proc FindDisks", "sta CommandTimeout");
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop().Should().Be(page);
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop().Should().Be(bank);

        (string? File, int? Line) Stop()
        {
            client.Event("stopped");
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            JsonObject frame = (trace.Array("stackFrames") ?? []).OfType<JsonObject>().First();

            return (Path.GetFileName(frame.Object("source").String("path")), frame.Int("line"));
        }

        // Sets a breakpoint at the first line with some code after another.
        (string File, int Line) BreakAt(string file, string after, string code)
        {
            string path = Path.Join(Inputs, "Apple2", "Scsi", file);
            string[] lines = File.ReadAllLines(path);
            int start = Array.FindIndex(lines, text => text.StartsWith(after, StringComparison.Ordinal));
            int line = Array.FindIndex(lines, start, text => text.Trim() == code) + 1;
            line.Should().BeGreaterThan(1);
            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject
                {
                    ["path"] = path
                },
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["line"] = line
                })
            });

            (set.Array("breakpoints") ?? []).OfType<JsonObject>().Should().ContainSingle(point => (bool?)point["verified"] == true);
            return (file, line);
        }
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
