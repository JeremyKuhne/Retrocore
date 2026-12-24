// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh Classic: how its ROM knows it, the brightness of its screen, its drives, and the startup disk in its
///  ROM.
/// </summary>
[TestClass]
public sealed class MacClassicTests
{
    // The VIA's registers for port A's lines and their directions.
    private const uint PortA = 0xEF_E1FE + (15 * 0x200);
    private const uint PortADirections = 0xEF_E1FE + (3 * 0x200);

    // Low memory: the program that runs, the board that the ROM found, and the keys that are down.
    private const int ProgramName = 0x910;
    private const int Board = 0xCB3;
    private const byte ClassicBoard = 0x0B;

    /// <summary>
    ///  The VIA's PA3 reads 0 as an input, by which the ROM tells the board from the SE FDHD's.
    /// </summary>
    [TestMethod]
    public void PortATellsTheBoard()
    {
        foreach (MacModel model in new[] { MacModel.MacSEFdhd, MacModel.MacClassic })
        {
            MacBus bus = Machine(model).Bus;
            MacBusTests.WriteByte(bus, PortADirections, value: 0x77);
            (bus.Peek(PortA) & 0x08).Should().Be(model.IsClassic ? 0 : 0x08, model.Name);
        }
    }

    /// <summary>
    ///  There is no place for a second internal drive, and what selects the SE's has no effect on the one there is.
    /// </summary>
    [TestMethod]
    public void ThereIsOneInternalDrive()
    {
        MacBus bus = Machine(MacModel.MacClassic).Bus;
        bus.Drives.Upper.Should().BeNull();
        bus.Drives.Internal.Insert(Disk35Disk.Blank(Disk35Format.Mfm1440));
        MacBusTests.WriteByte(bus, PortADirections, value: 0x77);

        // SEL high and PA4 low, and then CA0-CA2 low, the motor's enable and the internal drive, for the drive's sense
        // of whether a disk is in it.
        MacBusTests.WriteByte(bus, PortA, value: 0x20);
        const uint Controller = 0xDF_E1FF;
        const uint Register = 0x200;
        foreach (uint line in (ReadOnlySpan<uint>)[0, 2, 4, 6, 9, 10, 13])
        {
            MacBusTests.ReadByte(bus, Controller + (line * Register));
        }

        (MacBusTests.ReadByte(bus, Controller + (14 * Register)) & 0x80).Should().Be(0, "a disk is in the drive");
    }

    /// <summary>
    ///  The pulse of the disk speed bytes sets how bright the white of the picture is, and not the black. On the other
    ///  models it is always the brightest.
    /// </summary>
    [TestMethod]
    public void DiskSpeedBytesSetTheBrightness()
    {
        // The ROM's values for its first, its default and its last brightness: pulses of 1, 29 and 44 of 44 steps.
        White(MacModel.MacClassic, 0x1E).Should().Be(Shade(1));
        White(MacModel.MacClassic, 0x19).Should().Be(Shade(29));
        White(MacModel.MacClassic, 0x01).Should().Be(255);
        White(MacModel.MacSEFdhd, 0x1E).Should().Be(255);

        static int Shade(int steps) => (int)Math.Round(255 * Math.Pow(steps / 44.0, 1 / 2.2));

        static int White(MacModel model, byte speed)
        {
            MacintoshMachine machine = Machine(model);
            MacVideo video = machine.Bus.Video;
            Span<byte> ram = machine.Bus.Ram;
            for (int line = 0; line < MacVideo.LinesPerFrame; line++)
            {
                ram[video.SoundAddress + (2 * line) + 1] = speed;
            }

            ram[video.ScreenAddress] = 0x80;
            machine.Bus.RunTo(2 * MacintoshMachine.ClocksPerSecond);
            byte[] pixels = new byte[video.Width * video.Height * 4];
            video.Render(pixels, scanned: false);
            pixels[..3].Should().OnlyContain(value => value == 0);
            pixels[4..7].Should().OnlyContain(value => value == pixels[4]);
            return pixels[4];
        }
    }

    /// <summary>
    ///  The SE's <c>model</c> makes it the Classic, with the ROM of its own set or the SDK's build.
    /// </summary>
    [TestMethod]
    public void LaunchTakesTheModel()
    {
        string folder = MacDebugTargetTests.RomFolder();
        try
        {
            JsonObject args = new() { ["machine"] = "macse", ["model"] = "classic", ["romDirectory"] = folder };
            MacDebugTarget.MissingRoms("macse", args).Should().Contain("341-0813").And.Contain("macclasc");
            MacDebugTargetTests.RenameSeRom(folder, MacModel.MacClassic);
            MacDebugTarget target = MacDebugTarget.Launch(args);
            target.ContractModel.Should().Be("Macintosh Classic");
            target.Hardware()[0].Description.Should().Contain("1990");
            target.Hardware()[1].Value.Should().StartWith("512 KB");
            target.Hardware().Single(row => row.Id == "disk").Description.Should().NotContain("upperDrive");

            args["upperDrive"] = true;
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*no place for upperDrive*");
            JsonObject sdk = new() { ["machine"] = "macse", ["model"] = "classic", ["roms"] = "sdk" };
            MacDebugTarget.MissingRoms("macse", sdk).Should().BeNull("the SDK builds it");
            MacDebugTarget.Launch(sdk).Hardware()[1].Value.Should().StartWith("512 KB");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Command, Option, X and O down, Apple's ROM starts the Finder from the disk that is in the ROM. It knows
    ///  the board, and has set the brightness that it starts with.
    /// </summary>
    [TestMethod]
    public void RomStartsFromItsOwnDisk()
    {
        MacintoshMachine machine = new(
            MacModel.MacClassic,
            MacRoms.LoadSeDumpOrSkip(MacModel.MacClassic),
            transceiver: MacRoms.LoadTransceiver());

        // Once the ROM takes keys, and before it looks at them.
        machine.Run(3 * MacintoshMachine.ClocksPerSecond);
        foreach (MacKey key in (ReadOnlySpan<MacKey>)[MacKey.Command, MacKey.Option, MacKey.X, MacKey.O])
        {
            machine.Bus.Keyboard.Press(key);
        }

        Starts(machine).Should().BeTrue();
        machine.Bus.Ram[Board].Should().Be(ClassicBoard);
        (machine.Bus.Ram[machine.Bus.Video.SoundAddress + 1] & 0x3F).Should().Be(0x19);
    }

    /// <summary>
    ///  Apple's ROM starts the Finder of System 6.0.8 from a 1.4 MB disk in the internal drive.
    /// </summary>
    [TestMethod]
    public void RomStartsFromAHighDensityDisk()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacClassic);
        string path = Path.Join(MacRoms.DiskDirectory, "system-6.0.8-1440k.img");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        machine.Bus.Drives.Internal.Insert(Disk35Disk.Load(File.ReadAllBytes(path)));
        Starts(machine).Should().BeTrue();
    }

    /// <summary>
    ///  The same from an 800K disk.
    /// </summary>
    [TestMethod]
    public void RomStartsFromAnOlderDisk()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacClassic);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img"));
        Starts(machine).Should().BeTrue();
    }

    /// <summary>
    ///  The debugger shows the SDK's source for Apple's own ROM, though the source leaves the disk in it out.
    /// </summary>
    [TestMethod]
    public void SourceMapsApplesRom()
    {
        MacRoms.LoadSeDumpOrSkip(MacModel.MacClassic);
        JsonObject args = new()
        {
            ["machine"] = "macse", ["model"] = "classic", ["roms"] = "dumps", ["romDirectory"] = MacRoms.Directory
        };

        MacDebugTarget target = MacDebugTarget.Launch(args);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Resolve("TestForHours").Should().BeInRange(0x43_E000, 0x43_FFFF);
    }

    private static bool Starts(MacintoshMachine machine) => MacDrivesTests.RunUntil(
        machine,
        () => machine.Bus.Ram.Slice(ProgramName, 7).SequenceEqual("\u0006Finder"u8),
        seconds: 60);

    private static MacintoshMachine Machine(MacModel model) =>
        new(model, new byte[model.RomSize], ramSize: null, new byte[1024]);
}
