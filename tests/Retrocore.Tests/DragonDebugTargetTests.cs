// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A Dragon as a debug session launches it: its options, ROM, cartridges and hardware rows, on a blank ROM, and
///  published tapes and cartridges on the dump.
/// </summary>
[TestClass]
public sealed class DragonDebugTargetTests
{
    private readonly string _folder = RomFolder();

    /// <summary>
    ///  Makes a folder with a blank BASIC in MAME's folder for the Dragon 32.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-dragon-").FullName;
        Directory.CreateDirectory(Path.Join(folder, "dragon32"));
        File.WriteAllBytes(Path.Join(folder, "dragon32", "d32.rom"), new byte[CocoRoms.DragonBasicSize]);
        return folder;
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    private CocoDebugTarget Launch(params (string Name, JsonNode? Value)[] options)
    {
        JsonObject args = new() { ["machine"] = "dragon", ["romDirectory"] = _folder };
        foreach ((string name, JsonNode? value) in options) { args[name] = value; }
        return CocoDebugTarget.Launch(args);
    }

    /// <summary>
    ///  With no model it is a Dragon 32, whose rows name its parts and its printer, and which hosts no BASIC yet.
    /// </summary>
    [TestMethod]
    public void LaunchesADragon32()
    {
        using CocoDebugTarget target = Launch();
        target.Machine.Model.Should().Be(CocoModel.Dragon32);
        target.HostsBasic.Should().BeFalse();
        target.Basic.Should().BeNull();
        target.Hardware().Select(row => (row.Id, row.Value)).Should().Equal(
            ("model", "Dragon 32"),
            ("cpu", "6809E at 0.889 MHz"),
            ("rom", "Dragon 32 BASIC"),
            ("memory", "32 KB"),
            ("video", "MC6847 VDG, PAL"),
            ("cassette", "Cassette recorder"),
            ("cartridge", "none"),
            ("printer", "Parallel printer"));

        string[] devices = [.. target.Devices.Installed.Select(device => device.Id)];
        target.Hardware().SelectMany(row => row.Devices ?? []).Should().BeSubsetOf(devices);
        target.Regions.Where(region => region.Name.StartsWith("BASIC ROM", StringComparison.Ordinal))
            .Select(region => region.Start).Should().Equal(0x8000, 0xA000);

        using CocoDebugTarget other = Launch(("model", "dragon32"), ("ramKilobytes", 64), ("cpu", "6309"), ("diskController", false));
        other.Machine.Configuration.RamBytes.Should().Be(64 * 1024);
        other.Machine.Configuration.Cpu.Should().Be(M6809Variant.HD6309);
    }

    /// <summary>
    ///  The options of the Color Computer's own hardware are refused, as are disks, other models and the SDK's build.
    /// </summary>
    /// <param name="name">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the refusal says.</param>
    [TestMethod]
    [DataRow("model", "\"coco2\"", "model must be dragon32*")]
    [DataRow("diskController", "true", "diskController is a Color Computer option*")]
    [DataRow("multiPak", "{}", "multiPak is a Color Computer option*")]
    [DataRow("serialBaud", "600", "serialBaud is a Color Computer option*")]
    [DataRow("artifacts", "\"none\"", "artifacts is a Color Computer option*")]
    [DataRow("disks", "[\"game.vdk\"]", "*no disk controller*")]
    [DataRow("roms", "\"sdk\"", "*no SDK build yet*")]
    [DataRow("ramKilobytes", "16", "*")]
    public void RefusesWhatADragonLacks(string name, string value, string message)
    {
        Action launch = () => Launch((name, JsonNode.Parse(value))).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    /// <summary>
    ///  A project's test is told when the ROM is not there, and nothing when it is.
    /// </summary>
    [TestMethod]
    public void SaysWhenItsRomIsMissing()
    {
        CocoDebugTarget.MissingDragonRoms(new() { ["romDirectory"] = _folder }).Should().BeNull();
        CocoDebugTarget.MissingDragonRoms(new() { ["roms"] = "sdk" }).Should().Contain("dragon32 set");
        File.Delete(Path.Join(_folder, "dragon32", "d32.rom"));
        CocoDebugTarget.MissingDragonRoms(new() { ["romDirectory"] = _folder }).Should().Contain("dragon32 set");
    }

    /// <summary>
    ///  A <c>.dgn</c> file goes in without its header, at the launch and later, and one with another header, or for
    ///  another address, is refused with the cartridge that was there kept.
    /// </summary>
    [TestMethod]
    public void TakesACartridgeFile()
    {
        byte[] rom = [.. Enumerable.Range(0, 0x2000).Select(at => (byte)((at >> 5) ^ at))];
        byte[] header = [0xA1, .. "GAME    "u8, 0x02, 0x00, 0x00, 0xC0, 0x00, 0xC0, 0x00];
        string first = File("first.dgn", [.. header, .. rom]);
        string plain = File("plain.rom", [.. rom.Reverse()]);
        string wrong = File("wrong.dgn", rom);
        header[12] = 0x80;
        string elsewhere = File("elsewhere.dgn", [.. header, .. rom]);

        using CocoDebugTarget target = Launch(("cartridge", first), ("autostart", false));
        CocoBus bus = target.Machine.Bus;
        Enumerable.Range(0, rom.Length).Select(at => bus.Peek((ushort)(0xC000 + at))).Should().Equal(rom);
        target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("ROM pack, 8 KB");

        target.Devices.Installed.OfType<ICartridgeSlot>().Single().Info.Formats.Should().Equal("dgn", "rom");

        Insert(plain);
        bus.Peek(0xC000).Should().Be(rom[^1]);
        Insert(first);
        bus.Peek(0xC001).Should().Be(rom[1]);
        foreach (string refused in (string[])[wrong, elsewhere])
        {
            FluentActions.Invoking(() => Insert(refused)).Should().Throw<ArgumentException>();
            bus.Peek(0xC001).Should().Be(rom[1]);
            FluentActions.Invoking(() => Launch(("cartridge", refused)).Dispose()).Should().Throw<ArgumentException>();
        }

        string File(string name, byte[] bytes)
        {
            string path = Path.Join(_folder, name);
            System.IO.File.WriteAllBytes(path, bytes);
            return path;
        }

        void Insert(string path)
        {
            ICartridgeSlot slot = target.Devices.Installed.OfType<ICartridgeSlot>().Single();
            IDevice device = target.Devices.Installed.Single(candidate => candidate.Id == slot.Id);
            MediaActions.Device(
                device,
                "insert",
                new() { ["path"] = path, ["generation"] = slot.MountGeneration },
                (what, with) => target.Devices.DeviceAction(device, what, with));
        }
    }

    /// <summary>
    ///  A published cartridge starts itself.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RunsAPublishedCartridge()
    {
        string cartridge = Published("Applications - [DGN]", "6809 Editor Assembler (1983)(Kerry, M.J.)");
        using CocoDebugTarget target = LaunchDump(("cartridge", cartridge));
        target.Machine.Run(4 * (ulong)target.Machine.Configuration.Board.ClockHertz);
        CocoMachineTests.Screen(target.Machine).Should().Contain("6809 EDITOR - ASSEMBLER").And.Contain("OLD TEXT ?");
    }

    /// <summary>
    ///  A published tape, whose file has its leaders cut to 15 bytes and none, loads: its first part shows this as it
    ///  loads the next.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void LoadsAPublishedTape()
    {
        using CocoDebugTarget target = LaunchDump(("cassette", Published("Games - [CAS]", "Donkey King (1983)(Microdeal)")));
        CocoMachine machine = target.Machine;
        ulong second = (ulong)machine.Configuration.Board.ClockHertz;
        machine.Run(2 * second);
        CocoMachineTests.Type(machine, "CLOADM\r");
        machine.Run(12 * second);
        CocoMachineTests.Screen(machine).Should().Contain("copyright 1983");
    }

    private static CocoDebugTarget LaunchDump((string Name, string Path) media)
    {
        _ = CocoTestRoms.Dragon32();
        JsonObject args = new() { ["machine"] = "dragon", [media.Name] = media.Path };
        if (Environment.GetEnvironmentVariable("RETROCORE_DRAGON_ROMS") is null)
        {
            args["romDirectory"] = Path.Join(ExternalTestData.Root, "dragon-roms", "extract");
        }

        return CocoDebugTarget.Launch(args);
    }

    // A file of TOSEC's Dragon set of 2012-04-23, a zip of zips, copied to the test's folder, or inconclusive.
    private string Published(string kind, string name)
    {
        string set = Path.Join(ExternalTestData.Root, "dragon-media", "Dragon_Data_Dragon_TOSEC_2012_04_23.zip");
        if (!File.Exists(set)) { Assert.Inconclusive($"TOSEC's Dragon set isn't at {set}."); }
        using ZipArchive archive = ZipFile.OpenRead(set);
        using Stream inner = archive.Entries.Single(entry =>
            entry.FullName.Contains(kind, StringComparison.Ordinal) && entry.Name == name + ".zip").Open();

        using MemoryStream copy = new();
        inner.CopyTo(copy);
        using ZipArchive one = new(copy);
        ZipArchiveEntry file = one.Entries.Single();
        string path = Path.Join(_folder, "published" + Path.GetExtension(file.Name));
        file.ExtractToFile(path);
        return path;
    }
}
