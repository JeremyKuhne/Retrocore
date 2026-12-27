// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The MSX under the debugger: its launch from a folder holding the SVI-728's ROM, its cartridge, tapes, joysticks and
///  programs. A ROM that only loops stands in for Spectravideo's, but in the tests that load a tape in BASIC.
/// </summary>
[TestClass]
public sealed class MsxDebugTargetTests
{
    private const string BiosName = "728bios.rom";

    /// <summary>
    ///  The launch loads the ROM from the folder or its <c>svi728</c> folder, the cartridge and the tape, and lists its
    ///  hardware; an unknown <c>model</c> or <c>video</c>, and a folder without the ROM, are refused,
    ///  and <c>roms</c> <c>sdk</c> takes the SDK's build.
    /// </summary>
    [TestMethod]
    public void LaunchLoadsTheRomCartridgeAndTape()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [(byte)'A', (byte)'B', 0x10, 0x40, .. new byte[0x1FFC]]);
            string tape = Path.Join(folder, "game.cas");
            File.WriteAllBytes(tape, BasicTape());
            using (MsxDebugTarget target = MsxDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = game,
                ["cassette"] = tape,
                ["controllers"] = false
            }))
            {
                target.Peek(0x0000).Should().Be(0x18, "the ROM's first byte");
                target.Machine.Bus.Tms9918?.Model.Should().Be(Tms9918Model.Tms9918A);
                target.ThreadName.Should().Be("MSX Z80");
                target.DefaultLoadAddress.Should().Be(0xC000);
                IReadOnlyList<HardwareRow> hardware = target.Hardware();
                hardware.Select(row => row.Id).Should().Equal(
                    "model", "rom", "memory", "cartridge", "cartridgeRam", "disks", "cassette", "printer", "video", "sound", "joysticks");

                hardware[0].Name.Should().Be("SVI-728");
                hardware[1].Value.Should().NotContain("SDK");
                hardware[3].Value.Should().Be("game.rom ($4000)");
                hardware[6].Value.Should().Be("game.cas");
                target.Accelerated.Should().BeFalse("the motor is off");
                JsonObject state = target.DisplayState(running: false);
                ((string?)state["machine"]).Should().Be("msx");
                ((string?)state["sound"]).Should().Be("speaker");
            }

            using (MsxDebugTarget pal = Launch(folder, ("video", "pal"), ("model", "svi728"), ("sound", "off")))
            {
                pal.Machine.Bus.Tms9918?.Model.Should().Be(Tms9918Model.Tms9929A);
                pal.Hardware()[0].Name.Should().Be("SVI-728 (PAL)");
                ((string?)pal.DisplayState(running: false)["sound"]).Should().Be("off");
            }

            Action video = () => Launch(folder, ("video", "secam"));
            video.Should().Throw<ArgumentException>().WithMessage("video is ntsc or pal, not secam.");
            Action model = () => Launch(folder, ("model", "hb10"));
            model.Should().Throw<ArgumentException>().WithMessage("model must be svi728, cx5m, nms8250, fsa1wx or fsa1st, not hb10.");
            using (MsxDebugTarget sdk = Launch(folder, ("roms", "sdk")))
            {
                sdk.Hardware()[1].Value.Should().Contain("SDK");
            }

            Directory.Delete(Path.Join(folder, "svi728"), recursive: true);
            JsonObject args = new() { ["romDirectory"] = folder, ["roms"] = "dumps" };
            MsxDebugTarget.MissingRoms(args).Should().Contain(BiosName);
            File.WriteAllBytes(Path.Join(folder, BiosName), new byte[MsxRoms.BiosSize]);
            MsxDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>model</c> <c>nms8250</c> launches the MSX2 from its set's ROMs, with its drives fitted, its clock at the
    ///  launch's time and the clock's memory in the file that <c>batteryRam</c> names; a program goes in the RAM its
    ///  mapper shows.
    /// </summary>
    [TestMethod]
    public void TheNms8250LaunchesFromItsSet()
    {
        string folder = RomFolder();
        try
        {
            (string, JsonNode) model = ("model", "nms8250");
            Action missing = () => Launch(folder, model);
            missing.Should().Throw<MissingRomsException>().WithMessage("*romDirectory needs MAME's nms8250 set*");
            using (MsxDebugTarget sdk = Launch(folder, model, ("roms", "sdk")))
            {
                Hardware(sdk, "rom").Should().Be("BIOS and MSX BASIC 2.1 (48K), from the SDK's source");
            }

            WriteNmsRoms(folder);
            string memory = Path.Join(folder, "clock.ram");
            (string, JsonNode)[] options = [model, ("batteryRam", memory), ("time", "1986-05-04T03:02:01")];
            using (MsxDebugTarget target = Launch(folder, options))
            {
                MsxBus bus = target.Machine.Bus;
                IReadOnlyList<HardwareRow> hardware = target.Hardware();
                hardware.Select(row => row.Id).Should().Equal(
                    "model",
                    "rom",
                    "memory",
                    "cartridge",
                    "cartridgeRam",
                    "cartridge2",
                    "cartridge2Ram",
                    "disks",
                    "cassette",
                    "printer",
                    "video",
                    "sound",
                    "batteryRam",
                    "joysticks");

                hardware[0].Name.Should().Be("NMS 8250");
                Hardware(target, "video").Should().Be("V9938");
                Hardware(target, "disks").Should().Be("A: empty, B: empty");
                Hardware(target, "batteryRam").Should().Be(memory);
                target.VideoSize.Should().Be((568, 588));
                target.RenderVideo().Length.Should().Be(568 * 588 * 4);
                target.PressesReturnForPrompt.Should().BeFalse("the clock has the date");
                Rp5c01 clock = bus.Clock ?? throw new AssertFailedException("There is no clock.");
                clock.Read(0).Should().Be(1, "the seconds' units");
                clock.Read(11).Should().Be(6, "years are counted from 1980");

                target.Boot(0.001);
                target.Load(0xBFFF, [1, 2]);
                bus.Ram[0x7FFF].Should().Be(1, "segment 1 is at $8000");
                bus.Ram[0x0000].Should().Be(2, "and 0 at $C000");
                target.Peek(0xC000).Should().Be(2);
                target.Hardware()[2].Description.Should().EndWith("shows segment 0, 0, 1, 0.");
                target.CheckpointRecordings();
                File.Exists(memory).Should().BeTrue();
                clock.LoadMemory([.. Enumerable.Repeat((byte)5, Rp5c01.MemorySize)]);
                target.SaveRecordings();
            }

            // A cartridge RAM file that is gone by the end, folder and all, leaves the clock's to be written.
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, new byte[0x20000]);
            string gone = Directory.CreateDirectory(Path.Join(folder, "gone")).FullName;
            (string, JsonNode)[] saves =
            [
                .. options,
                ("cartridge", game),
                ("cartridgeBoard", "ascii8-ram"),
                ("cartridgeRam", Path.Join(gone, "game.ram"))
            ];

            using (MsxDebugTarget target = Launch(folder, saves))
            {
                Directory.Delete(gone);
                target.Machine.Bus.Clock?.LoadMemory([.. Enumerable.Repeat((byte)7, Rp5c01.MemorySize)]);
                target.Invoking(machine => machine.SaveRecordings()).Should().Throw<IOException>();
                File.ReadAllBytes(memory).Should().OnlyContain(digit => digit == 7);
            }

            using (MsxDebugTarget again = Launch(folder, options))
            {
                again.Machine.Bus.Clock?.Memory.ToArray().Should().OnlyContain(digit => digit == 7);
            }

            File.WriteAllBytes(memory, [1]);
            Refused("*has 1 bytes; the clock's memory has 26.", options);
            Refused("time must be a date and time*", model, ("time", "noon"));
            Refused("The NMS 8250 is a PAL machine*", model, ("video", "ntsc"));
            Refused("batteryRam keeps what an MSX2's battery does*", ("batteryRam", memory));
            File.Delete(Path.Join(folder, "nms8250", "v1.08.ic117"));
            Refused("*v1.08.ic117 of MAME's nms8250 set*", model, ("roms", "dumps"));
            using (MsxDebugTarget built = Launch(folder, model))
            {
                ((MsxDiskInterface?)built.Machine.Bus.DiskInterface)?.Rom[0].Should().Be((byte)'A', "the SDK's build");
            }

            using MsxDebugTarget driveless = Launch(folder, model, ("diskController", false));
            driveless.Machine.Bus.DiskInterface.Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string, JsonNode)[] options)
        {
            Action launch = () => Launch(folder, options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  <c>model</c> <c>fsa1wx</c> launches the MSX2+ from its set's ROMs, with its drive fitted, its front switch as
    ///  <c>programSwitch</c> has it, and in <c>batteryRam</c>'s file the clock's memory and the built-in programs' RAM.
    /// </summary>
    [TestMethod]
    public void TheFsA1wxLaunchesFromItsSet()
    {
        string folder = RomFolder();
        try
        {
            (string, JsonNode) model = ("model", "fsa1wx");
            Action missing = () => Launch(folder, model);
            missing.Should().Throw<MissingRomsException>().WithMessage("*romDirectory needs MAME's fsa1wx set*");
            using (MsxDebugTarget sdk = Launch(folder, model, ("roms", "sdk"), ("programSwitch", false)))
            {
                Hardware(sdk, "rom").Should().EndWith("FM music and no programs");
            }

            Action programs = () => Launch(folder, model, ("roms", "sdk"), ("programSwitch", true));
            programs.Should().Throw<MissingRomsException>().WithMessage("programSwitch starts*the SDK's build*fsa1wx set*");

            // For another model the option is wrong, and no ROM is missing.
            JsonObject other = new() { ["model"] = "nms8250", ["roms"] = "sdk", ["programSwitch"] = true };
            MsxDebugTarget.MissingRoms(other).Should().BeNull();
            WriteWxRoms(folder);
            string memory = Path.Join(folder, "battery.ram");
            (string, JsonNode)[] options = [model, ("batteryRam", memory), ("time", "1988-10-21T00:00:09")];
            using (MsxDebugTarget target = Launch(folder, options))
            {
                MsxBus bus = target.Machine.Bus;
                target.Hardware().Select(row => row.Id).Should().Equal(
                    "model",
                    "rom",
                    "memory",
                    "cartridge",
                    "cartridgeRam",
                    "cartridge2",
                    "cartridge2Ram",
                    "disks",
                    "cassette",
                    "printer",
                    "video",
                    "sound",
                    "batteryRam",
                    "programSwitch",
                    "joysticks");

                target.Hardware()[0].Name.Should().Be("FS-A1WX");
                Hardware(target, "video").Should().Be("V9958");
                Hardware(target, "disks").Should().Be("A: empty");
                Hardware(target, "sound").Should().Be("AY-3-8910 and YM2413");
                Hardware(target, "programSwitch").Should().Be("off");
                target.VideoSize.Should().Be((568, 486));
                target.PressesReturnForPrompt.Should().BeFalse("the clock has the date");
                Rp5c01 clock = bus.Clock ?? throw new AssertFailedException("There is no clock.");
                clock.Read(0).Should().Be(9, "the seconds' units");
                clock.LoadMemory([.. Enumerable.Repeat((byte)5, Rp5c01.MemorySize)]);
                bus.Firmware?.Ram.Fill(0x77);
                target.CheckpointRecordings();
                File.ReadAllBytes(memory).Should().HaveCount(Rp5c01.MemorySize + MsxFirmware.RamSize);
                bus.Firmware?.Ram[^1] = 0x78;
                target.CheckpointRecordings();
            }

            using (MsxDebugTarget again = Launch(folder, [.. options, ("programSwitch", true)]))
            {
                MsxBus bus = again.Machine.Bus;
                bus.Clock?.Memory.ToArray().Should().OnlyContain(digit => digit == 5);
                bus.Firmware?.Ram[0].Should().Be(0x77);
                bus.Firmware?.Ram[^1].Should().Be(0x78);
                bus.PanasonicPorts?.ProgramSwitch.Should().BeTrue();
                Hardware(again, "programSwitch").Should().Be("on");
            }

            File.WriteAllBytes(memory, new byte[Rp5c01.MemorySize]);
            Refused("*has 26 bytes; the clock's memory and the built-in programs' RAM has 16410.", options);
            Refused("The FS-A1WX is an NTSC machine*", model, ("video", "pal"));
            Refused("programSwitch is the switch on the front of models fsa1wx and fsa1st.", ("programSwitch", false));
            Refused("The disk interface has 1 drive.", model, ("disks", new JsonArray("a.dsk", "b.dsk")));
            File.Delete(Path.Join(folder, "fsa1wx", "a1wxdisk.rom"));
            Refused("*a1wxdisk.rom of MAME's fsa1wx set*", model, ("roms", "dumps"));
            using (MsxDebugTarget built = Launch(folder, model))
            {
                ((MsxTc8566DiskInterface?)built.Machine.Bus.DiskInterface)?.Rom[0].Should().Be((byte)'A', "the SDK's build");
            }

            using MsxDebugTarget driveless = Launch(folder, model, ("diskController", false), ("video", "ntsc"));
            driveless.Machine.Bus.DiskInterface.Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string, JsonNode)[] options)
        {
            Action launch = () => Launch(folder, options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  <c>model</c> <c>cx5m</c> launches Yamaha's MSX from its set and the FM unit's, or the CX5MU from its own, with
    ///  the music keyboard played by its request. The unit can be left out, and drives take the second cartridge slot.
    /// </summary>
    [TestMethod]
    public void TheCx5mLaunchesFromItsSets()
    {
        string folder = RomFolder();
        try
        {
            (string, JsonNode) model = ("model", "cx5m");
            Action missing = () => Launch(folder, model);
            missing.Should().Throw<MissingRomsException>().WithMessage("*romDirectory needs MAME's yis503f set*");
            using (MsxDebugTarget sdk = Launch(folder, model, ("roms", "sdk")))
            {
                Hardware(sdk, "fmUnit").Should().Be("YM2151, music keyboard and MIDI, on the SDK's build");
                sdk.Machine.Bus.FmUnit?.Rom[..4].ToArray().Should().Equal(0x16, 0x00, 0x19, 0x5E);
            }

            WriteCx5mRoms(folder);
            using (MsxDebugTarget target = Launch(folder, model))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(
                    "model",
                    "rom",
                    "memory",
                    "cartridge",
                    "cartridgeRam",
                    "cartridge2",
                    "cartridge2Ram",
                    "disks",
                    "cassette",
                    "printer",
                    "video",
                    "sound",
                    "fmUnit",
                    "joysticks");

                target.Hardware()[0].Name.Should().Be("CX5M");
                Hardware(target, "memory").Should().Be("32 KB of RAM, 16 KB of video RAM");
                Hardware(target, "video").Should().Be("TMS9929A");
                Hardware(target, "sound").Should().Be("YM2149 and YM2151");
                Hardware(target, "fmUnit").Should().Be("YM2151, music keyboard and MIDI");
                target.Hardware().Single(row => row.Id == "fmUnit").Devices.Should().Equal("midi");
                target.ScreenState()["musicKeyboard"]?.GetValue<bool>().Should().BeTrue();
                target.Load(0xC000, [0x55]);
                target.Machine.Bus.Ram[0x4000].Should().Be(0x55);

                MsxMusicKeyboard keys = target.Machine.Bus.FmUnit?.Keyboard ?? throw new AssertFailedException("No unit.");
                Func<JsonObject, JsonObject> music = target.Requests["msx/music"];
                music(new() { ["code"] = 48, ["pressed"] = true });
                music(new() { ["code"] = 24, ["pressed"] = true });
                music(new() { ["code"] = 24, ["pressed"] = false });
                keys.IsDown(48).Should().BeTrue();
                keys.IsDown(24).Should().BeFalse();
                music(new() { ["releaseAll"] = true });
                keys.IsDown(48).Should().BeFalse();
                Action high = () => music(new() { ["code"] = 49, ["pressed"] = true });
                high.Should().Throw<ArgumentException>().WithMessage("code must be 0 (the lowest key) to 48.");
            }

            using (MsxDebugTarget american = Launch(folder, model, ("video", "ntsc"), ("fmUnit", false)))
            {
                american.Hardware()[0].Name.Should().Be("CX5MU");
                american.Machine.Bus.Bios[2].Should().Be(1, "it has a ROM of its own");
                Hardware(american, "video").Should().Be("TMS9918A");
                Hardware(american, "sound").Should().Be("YM2149");
                Hardware(american, "fmUnit").Should().Be("none");
                american.Requests.Should().NotContainKey("msx/music");
                american.ScreenState()["musicKeyboard"]?.GetValue<bool>().Should().BeFalse();
            }

            WriteDiskRom(folder);
            using (MsxDebugTarget drives = Launch(folder, model, ("diskController", true)))
            {
                Hardware(drives, "disks").Should().Be("A: empty, B: empty");
                drives.Hardware().Select(row => row.Id).Should().NotContain("cartridge2");
                drives.PressesReturnForPrompt.Should().BeTrue();
            }

            Refused("The CX5M's disk interface is in its*", model, ("diskController", true), ("cartridge2Board", "ascii8"));
            Refused("fmUnit is the FM synthesizer of model cx5m.", ("fmUnit", true));
            Refused("batteryRam keeps*", model, ("batteryRam", "a.ram"));
            Refused("programSwitch is*", model, ("programSwitch", true));
            File.Delete(Path.Join(folder, "msx_cart_sfg05", "sfg05a.rom"));
            Refused("sfg05a.rom is missing; romDirectory needs MAME's msx_cart_sfg05 set*fmUnit false leaves the unit out*", model);
            JsonObject args = new() { ["romDirectory"] = folder, ["model"] = "cx5m" };
            MsxDebugTarget.MissingRoms(args).Should().Contain("sfg05a.rom");
            args["fmUnit"] = false;
            MsxDebugTarget.MissingRoms(args).Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string, JsonNode)[] options)
        {
            Action launch = () => Launch(folder, options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  <c>model</c> <c>fsa1st</c> launches the MSX turbo R from its set's two ROMs, with its drive, its front switch
    ///  and its battery's memory as the FS-A1WX has them, but no cassette, and with a PAUSE key; the rows say which
    ///  processor runs.
    /// </summary>
    [TestMethod]
    public void TheFsA1stLaunchesFromItsSet()
    {
        string folder = RomFolder();
        try
        {
            (string, JsonNode) model = ("model", "fsa1st");
            Action missing = () => Launch(folder, model);
            missing.Should().Throw<MissingRomsException>().WithMessage("*romDirectory needs MAME's fsa1st set*");
            using (MsxDebugTarget sdk = Launch(folder, model, ("roms", "sdk"), ("programSwitch", false)))
            {
                Hardware(sdk, "rom").Should().EndWith("FM music and no programs");
            }

            Action programs = () => Launch(folder, model, ("roms", "sdk"), ("programSwitch", true));
            programs.Should().Throw<MissingRomsException>().WithMessage("programSwitch starts*the SDK's build*fsa1st set*");
            WriteStRoms(folder);
            string memory = Path.Join(folder, "battery.ram");
            using (MsxDebugTarget target = Launch(folder, model, ("batteryRam", memory), ("programSwitch", true)))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(
                    "model",
                    "rom",
                    "memory",
                    "cartridge",
                    "cartridgeRam",
                    "cartridge2",
                    "cartridge2Ram",
                    "disks",
                    "printer",
                    "video",
                    "sound",
                    "batteryRam",
                    "programSwitch",
                    "joysticks");

                target.Hardware()[0].Name.Should().Be("FS-A1ST");
                Hardware(target, "model").Should().Be("Z80A at 3.58 MHz");
                target.Cpu.Should().Be("R800");
                target.InstructionSet.Name.Should().Be("Z80");
                Hardware(target, "video").Should().Be("V9958");
                Hardware(target, "rom").Should().Contain("MSX-DOS2");
                Hardware(target, "disks").Should().Be("A: empty");
                Hardware(target, "sound").Should().Be("AY-3-8910, YM2413 and PCM");
                target.MaximumKey.Should().Be(MsxTyping.PauseKey);
                Hardware(target, "programSwitch").Should().Be("on");
                target.ThreadName.Should().Be("MSX Z80 and R800");

                target.FramesPerSecond.Should().BeApproximately(59.92, 0.01);

                // The stand-in chooses the R800, whose clocks the machine counts, two for each of the Z80's.
                target.Boot(1);
                target.CycleCount.Should().BeInRange(7_159_090, 7_159_200);
                Hardware(target, "model").Should().Be("R800 at 7.16 MHz, the ROMs in RAM");
                target.InstructionSet.Name.Should().Be("R800");
                MsxS1990 system = target.Machine.Bus.SystemIc ?? throw new AssertFailedException("There is no system IC.");
                IKeyboard keyboard = target.Machine;
                keyboard.Type(MsxTyping.PauseKey).Should().BeTrue();
                system.IsPaused.Should().BeTrue();
                keyboard.Type(MsxTyping.PauseKey).Should().BeTrue();
                system.IsPaused.Should().BeFalse();
                target.SaveRecordings();
                File.ReadAllBytes(memory).Should().HaveCount(Rp5c01.MemorySize + MsxFirmware.RamSize);
            }

            Refused("The FS-A1ST is an NTSC machine*", model, ("video", "pal"));
            Refused("The FS-A1ST has no cassette port.", model, ("cassette", "a.cas"));
            Refused("The disk interface has 1 drive.", model, ("disks", new JsonArray("a.dsk", "b.dsk")));
            Refused("disks go in the disk interface's*", model, ("diskController", false), ("disks", new JsonArray("a.dsk")));
            using MsxDebugTarget driveless = Launch(folder, model, ("diskController", false));
            driveless.Machine.Bus.DiskInterface.Should().BeNull();
            Hardware(driveless, "rom").Should().NotContain("MSX-DOS2");
            Hardware(driveless, "programSwitch").Should().Be("off");
            using MsxDebugTarget older = Launch(folder);
            ((IKeyboard)older.Machine).Type(MsxTyping.PauseKey).Should().BeFalse("it has no such key");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string, JsonNode)[] options)
        {
            Action launch = () => Launch(folder, options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  Steps over, into and out of a routine that changes the FS-A1ST's processor follow it to the other and keep
    ///  its call, and a line's cycles are the clock's on either.
    /// </summary>
    [TestMethod]
    [Timeout(30000)]
    public void StepsFollowTheFsA1stsChangeOfProcessor()
    {
        string folder = RomFolder();
        try
        {
            WriteStRoms(folder, s_changes);
            using (MsxDebugTarget target = Launch(folder, ("model", "fsa1st"), ("diskController", false)))
            {
                ulong total = 0;
                ulong start = target.CycleCount;
                while (target.ProgramCounter != 0x1F || !target.IsInstructionBoundary)
                {
                    target.StepCycle();
                    total += (ulong)target.LineCycles;
                    total.Should().BeLessThan(10_000);
                }

                total.Should().Be(target.CycleCount - start);
            }

            using DapTestClient client = LaunchClient(folder);
            RunTo(client, 0x17);
            Step(client, "next").Should().Be(0x1A);
            Processor(client).Should().StartWith("R800");
            Step(client, "next").Should().Be(0x1C);
            Step(client, "next").Should().Be(0x1F);
            Processor(client).Should().StartWith("Z80A");

            using DapTestClient inside = LaunchClient(folder);
            RunTo(inside, 0x17);
            Step(inside, "stepIn").Should().Be(0x30);
            Step(inside, "stepIn").Should().Be(0x34);
            Frames(inside).Should().Be(2);
            Step(inside, "stepIn").Should().Be(0, "the R800 starts there");
            Frames(inside).Should().Be(2);
            Step(inside, "stepOut").Should().Be(0x1A);
            Frames(inside).Should().Be(1);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The FS-A1ST's PAUSE key holds the Z80 as a device does: a step waits for it a while and pauses, and goes on
    ///  once the key is pressed again.
    /// </summary>
    [TestMethod]
    [Timeout(60000)]
    public void TheFsA1stsPauseHoldsAStep()
    {
        string folder = RomFolder();
        try
        {
            WriteStRoms(folder, s_changes);
            using DapTestClient client = LaunchClient(folder);
            RunTo(client, 0x23);
            client.Request("retro/key", new() { ["code"] = MsxTyping.PauseKey });
            client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("pause");
            client.Request("retro/key", new() { ["code"] = MsxTyping.PauseKey });
            Step(client, "next").Should().Be(0x24);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // A BIOS that calls a routine at $0030 to change to the R800, which starts from 0 and returns for it from $0028,
    // and again to change back. It then lets PAUSE hold the Z80, and loops.
    private static readonly byte[] s_changes =
    [
        0x3E, 0x06, 0xD3, 0xE4,             // 0000 LD A,6: OUT ($E4),A
        0xDB, 0xE5, 0xCB, 0x6F, 0x28, 0x1E, // 0004 IN A,($E5): BIT 5,A: JR Z,$0028
        0x3E, 0x82, 0xD3, 0xAB,             // 000A LD A,$82: OUT ($AB),A
        0x3E, 0xC0, 0xD3, 0xA8,             // 000E LD A,$C0: OUT ($A8),A
        0x31, 0x00, 0xF0,                   // 0012 LD SP,$F000
        0x3E, 0x40, 0xCD, 0x30, 0x00,       // 0015 LD A,$40: CALL $0030
        0x3E, 0x60, 0xCD, 0x30, 0x00,       // 001A LD A,$60: CALL $0030
        0x3E, 0x02, 0xD3, 0xA7,             // 001F LD A,2: OUT ($A7),A
        0x00, 0x18, 0xFD,                   // 0023 NOP: JR $0023
        0, 0,
        0xED, 0x7B, 0xFD, 0xFF, 0xC9,       // 0028 LD SP,($FFFD): RET
        0, 0, 0,
        0xED, 0x73, 0xFD, 0xFF, 0xD3, 0xE5, // 0030 LD ($FFFD),SP: OUT ($E5),A
        0xED, 0x7B, 0xFD, 0xFF, 0xC9        // 0036 LD SP,($FFFD): RET
    ];

    private static DapTestClient LaunchClient(string folder)
    {
        DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = DebugMachines.Msx,
            ["model"] = "fsa1st",
            ["diskController"] = false,
            ["romDirectory"] = folder,
            ["controllers"] = false,
            ["speed"] = "max",
            ["bootSeconds"] = 0,
            ["stopOnEntry"] = true
        });

        return client;
    }

    private static void RunTo(DapTestClient client, int address)
    {
        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{address:X4}" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
    }

    // Steps, and gives where it stops.
    private static int Step(DapTestClient client, string request)
    {
        client.Request(request, new() { ["threadId"] = 1, ["granularity"] = "instruction" });
        client.Event("stopped").String("reason").Should().Be("step");
        string? address = client.Request("evaluate", new() { ["expression"] = "PC" }).String("memoryReference");
        return Convert.ToInt32(address, 16);
    }

    private static int? Frames(DapTestClient client) =>
        client.Request("stackTrace", new() { ["threadId"] = 1 }).Int("totalFrames");

    private static string? Processor(DapTestClient client) =>
        (client.Request("retro/devices", [])["hardware"] as JsonArray ?? [])
            .Single(row => row.String("id") == "model").String("value");

    /// <summary>
    ///  The FS-A1WX's own ROMs are at BASIC's prompt when a program would load, and the Desktop types what loads a tape
    ///  there, as BASIC lists it.
    /// </summary>
    [TestMethod]
    public void TheFsA1wxLoadsATape()
    {
        using MsxDebugTarget target = MsxDebugTarget.Launch(new() { ["model"] = "fsa1wx", ["controllers"] = false });
        target.Boot(target.StartupSeconds);
        target.ReadTextSurface("visibleText")?.Rows.Should().Contain(row => row.Trim() == "Ok");
        LoadTapeByTyping(target, text: false);
    }

    /// <summary>
    ///  The text of the NMS 8250's screens reads as wide as its mode, where register 2 puts it, and the bitmap modes have
    ///  none.
    /// </summary>
    [TestMethod]
    public void TheNms8250sTextIsRead()
    {
        string folder = RomFolder();
        try
        {
            WriteNmsRoms(folder);
            using MsxDebugTarget target = Launch(folder, ("model", "nms8250"));
            V9938 video = target.Machine.Bus.V9938 ?? throw new AssertFailedException("There is no V9938.");
            foreach ((V9938Mode mode, int table, int address, int columns) in ((V9938Mode, int, int, int)[])
                [(V9938Mode.Text1, 0x41, 0x1_0400, 40), (V9938Mode.Text2, 0x43, 0x1_0000, 80), (V9938Mode.Graphic1, 6, 0x1800, 32)])
            {
                // M3 to M5 are register 0's bits 1 to 3, and M1 and M2 register 1's bits 4 and 3.
                video.WriteRegister(0, (byte)(((int)mode >> 2) << 1));
                video.WriteRegister(1, (byte)(0x40 | (((int)mode & 1) << 4)));
                video.Mode.Should().Be(mode);
                video.WriteRegister(2, (byte)table);
                "MSX2"u8.CopyTo(video.Memory[(address + columns)..]);
                DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new AssertFailedException($"{mode}");
                text.Columns.Should().Be(columns);
                text.Rows.Should().HaveCount(24);
                text.Rows[1].Should().Be("MSX2".PadRight(columns));
                video.WriteRegister(9, 0x80);
                target.ReadTextSurface("visibleText")?.Rows.Should().HaveCount(26, "of 212 lines");
                video.WriteRegister(9, 0);
            }

            // TEXT 1 of 212 lines with its names at $1FC00: the last line's end is at the memory's start.
            video.WriteRegister(0, 0);
            video.WriteRegister(1, 0x50);
            video.WriteRegister(2, 0x7F);
            video.WriteRegister(9, 0x80);
            video.Memory[0x1_FFFF] = (byte)'A';
            video.Memory[0] = (byte)'B';
            target.ReadTextSurface("visibleText")?.Rows[25][23..25].Should().Be("AB");

            video.WriteRegister(1, 0);
            target.ReadTextSurface("visibleText")?.Rows.Should().BeEmpty("the screen is off");
            video.WriteRegister(0, 6);
            target.ReadTextSurface("textMemory").Should().BeNull("GRAPHIC 4 is a bitmap");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes in the RAM that BASIC selects, from <c>$8000</c>, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        using MsxDebugTarget target = Launch();
        target.Load(0xC000, [0x3E, 0x05]);
        target.Machine.Bus.Ram[0xC000].Should().Be(0x3E);
        Action low = () => target.Load(0x4000, [1]);
        low.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, $8000-$FFFF; it is at $4000-$4000.*");
        Action high = () => target.Load(0xFFFF, [1, 2]);
        high.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  <c>retro/joystick</c> holds a joystick's switches and triggers by port.
    /// </summary>
    [TestMethod]
    public void JoystickHoldsTheSwitches()
    {
        using MsxDebugTarget target = Launch();
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        MsxBus bus = target.Machine.Bus;
        bus.Joystick(0).Should().Be(MsxJoystick.Up | MsxJoystick.TriggerA);
        bus.Joystick(1).Should().Be(MsxJoystick.None);
        joystick(new() { ["port"] = 2, ["left"] = true, ["down"] = true });
        bus.Joystick(1).Should().Be(MsxJoystick.Left | MsxJoystick.Down);
        target.Hardware().Single(row => row.Id == "joysticks").Value
            .Should().EndWith("joystick 1 up, trigger a, joystick 2 down, left");

        joystick(new() { ["port"] = 1 });
        bus.Joystick(0).Should().Be(MsxJoystick.None);
    }

    /// <summary>
    ///  The cartridge goes in and out while the machine runs, and a tape is put in, recorded and taken out.
    /// </summary>
    [TestMethod]
    public void MediaChange()
    {
        string folder = RomFolder();
        try
        {
            using MsxDebugTarget target = Launch(folder);
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [(byte)'A', (byte)'B', 0x10, 0x40, .. new byte[0x3FFC]]);
            ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
            target.DeviceAction(slot, "insert", new() { ["path"] = game });
            target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("game.rom ($4000)");
            target.DeviceAction(slot, "eject", []);
            slot.Cartridge.Should().BeNull();

            MsxCassetteDrive drive = target.Machine.Bus.CassetteDrive;
            string tape = Path.Join(folder, "tape.cas");
            File.WriteAllBytes(tape, BasicTape());
            target.DeviceAction(drive, "insert", new() { ["path"] = tape });
            drive.Media?.Label.Should().Be(tape);
            string none = Path.Join(folder, "none.cas");
            Action missing = () => target.DeviceAction(drive, "insert", new() { ["path"] = none });
            missing.Should().Throw<IOException>();
            drive.Media?.Label.Should().Be(tape, "a tape that can't be read leaves the one that is in");

            string blank = Path.Join(folder, "blank.cas");
            target.DeviceAction(drive, "record", new() { ["path"] = blank });
            drive.Media?.Label.Should().Be(blank);
            File.Exists(blank).Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();
            Action other = () => target.DeviceAction(drive, "rewind it", []);
            other.Should().Throw<ArgumentException>().WithMessage("* does not support rewind it.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>disks</c> fits the disk interface with its ROM and puts an image in each drive, <c>diskController</c> fits it
    ///  empty, a drive's disk is protected, taken out and changed, and what doesn't fit is refused.
    /// </summary>
    [TestMethod]
    public void DisksGoInTheInterfacesDrives()
    {
        string folder = RomFolder();
        try
        {
            string first = Path.Join(folder, "first.dsk");
            File.WriteAllBytes(first, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx-360"), ".dsk"));
            string second = Path.Join(folder, "second.dmk");
            File.WriteAllBytes(second, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dmk"));
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(first, second),
                ["controllers"] = false
            };

            args["roms"] = "dumps";
            MsxDebugTarget.MissingRoms(args).Should().Contain("fs_cf351.rom");
            Action missing = () => MsxDebugTarget.Launch(args);
            missing.Should().Throw<MissingRomsException>().WithMessage("*none of the disk interface's ROM*");
            args.Remove("roms");
            MsxDebugTarget.MissingRoms(args).Should().BeNull("the SDK has a build");
            using (MsxDebugTarget built = MsxDebugTarget.Launch(args))
            {
                ((MsxDiskInterface?)built.Machine.Bus.DiskInterface)?.Rom[0].Should().Be((byte)'A');
            }

            string set = Directory.CreateDirectory(Path.Join(folder, "fscf351")).FullName;
            File.WriteAllBytes(Path.Join(set, "fs_cf351.rom"), new byte[100]);
            missing.Should().Throw<ArgumentException>().WithMessage("The disk interface's ROM * cannot be read: *16K*");
            WriteDiskRom(folder);
            MsxDebugTarget.MissingRoms(args).Should().BeNull();
            using (MsxDebugTarget target = MsxDebugTarget.Launch(args))
            {
                target.Hardware().Single(row => row.Id == "disks").Value.Should().Be("A: first.dsk, B: second.dmk");
                FloppyDrive drive = target.Machine.Devices.OfType<FloppyDrive>().First();
                string bad = Path.Join(folder, "bad.dsk");
                File.WriteAllBytes(bad, new byte[100]);
                Action unreadable = () => target.DeviceAction(drive, "insert", new() { ["path"] = bad });
                unreadable.Should().Throw<InvalidDataException>().WithMessage("An MSX disk image holds*");
                drive.Media?.Label.Should().Be(first, "a disk that can't be read leaves the one that is in");
                target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
                drive.Media?.WriteProtected.Should().BeTrue();
                target.DeviceAction(drive, "eject", []);
                drive.Media.Should().BeNull();
                target.DeviceAction(drive, "insert", new() { ["path"] = second });
                drive.Media?.Format.Should().Be("DMK");
            }

            using (MsxDebugTarget empty = Launch(folder, ("diskController", true)))
            {
                empty.Hardware().Single(row => row.Id == "disks").Value.Should().Be("A: empty, B: empty");
            }

            using (MsxDebugTarget gone = Launch(folder, ("disks", new JsonArray((JsonNode?)null))))
            {
                gone.Machine.Bus.DiskInterface.Should().NotBeNull("a place whose disk is gone keeps its drive");
            }

            Action refused = () => Launch(folder, ("disks", new JsonArray(first)), ("diskController", false));
            refused.Should().Throw<ArgumentException>().WithMessage("disks go in the disk interface's drives*");
            Action named = () => Launch(folder, ("diskController", "diskII"));
            named.Should().Throw<ArgumentException>().WithMessage("diskController is true or false on the MSX.");
            Action third = () => Launch(folder, ("disks", new JsonArray(first, null, second)));
            third.Should().Throw<ArgumentException>().WithMessage("The disk interface has 2 drives.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A tape says what BASIC wrote on it, and a file that isn't an MSX's tape says nothing.
    /// </summary>
    [TestMethod]
    public void TapesTellTheirFirstFile()
    {
        MsxTapeFiles.First(BasicTape()).Should().Be(MsxTapeFile.Basic);
        MsxTapeFiles.First(TextTape()).Should().Be(MsxTapeFile.Text);
        MsxTapeFiles.First(Block(Enumerable.Repeat((byte)0xD0, 10))).Should().Be(MsxTapeFile.Memory);
        MsxTapeFiles.First(Block(data: [1, .. new byte[9]])).Should().BeNull();
        MsxTapeFiles.First(Block(data: [0xD3])).Should().BeNull("it is cut short");
        MsxTapeFiles.IsTape("FUJI"u8).Should().BeFalse();
    }

    /// <summary>
    ///  The Desktop types what loads a tape by its first file, with the function keys' line below the prompt, and BASIC
    ///  loads and runs it.
    /// </summary>
    /// <param name="text">Whether the program is text, as <c>SAVE</c> writes, and not <c>CSAVE</c>'s.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TheDesktopTypesATapesCommand(bool text)
    {
        using MsxDebugTarget target = new(new(MsxMameTraces.LoadRoms(), Tms9918Model.Tms9918A));
        LoadTapeByTyping(target, text);
    }

    /// <summary>
    ///  A launch names a cartridge's board, and keeps its RAM in a file, which only that cartridge uses.
    /// </summary>
    [TestMethod]
    public void CartridgeBoardAndRam()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, new byte[0x20000]);
            string other = Path.Join(folder, "other.rom");
            File.WriteAllBytes(other, [1, .. new byte[0x1FFFF]]);
            string ram = Path.Join(folder, "game.ram");
            (string, JsonNode)[] options =
                [("cartridge", game), ("cartridgeBoard", "ascii8-ram"), ("cartridgeRam", ram)];

            using (MsxDebugTarget target = Launch(folder, options))
            {
                ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
                slot.Board.Should().Be("ascii8-ram");
                Hardware(target, "cartridge").Should().Be("game.rom (ascii8-ram, banks 0 0 0 0)");
                Hardware(target, "cartridgeRam").Should().Be(ram);
                target.Machine.Bus.Cartridge?.Ram.Fill(0x55);
                target.DeviceAction(slot, "insert", new() { ["path"] = other });
                File.ReadAllBytes(ram).Should().HaveCount(0x2000).And.OnlyContain(value => value == 0x55);
                slot.Board.Should().Be("ascii16", "its program writes nowhere");
                target.SaveRecordings();
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                slot.Board.Should().Be("ascii8-ram");
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                target.DeviceAction(slot, "eject", []);
                byte[] saved = File.ReadAllBytes(ram);
                File.WriteAllBytes(ram, [1]);
                Action unreadable = () => target.DeviceAction(slot, "insert", new() { ["path"] = game });
                unreadable.Should().Throw<ArgumentException>().WithMessage("*has 1 bytes*");
                target.SaveRecordings();
                File.ReadAllBytes(ram).Should().Equal(1);
                slot.Cartridge.Should().BeNull();
                File.WriteAllBytes(ram, saved);
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                target.Machine.Bus.Cartridge?.Ram.Fill(0x66);
                target.CheckpointRecordings();
            }

            using (MsxDebugTarget target = Launch(folder, options))
            {
                target.Machine.Bus.Cartridge?.Ram[0x1FFF].Should().Be(0x66);
            }

            Action wrong = () => Launch(folder, ("cartridge", game), ("cartridgeBoard", "other"));
            wrong.Should().Throw<ArgumentException>().WithMessage("cartridgeBoard is auto or one of*r-type, not other.");
            Action none = () => Launch(folder, ("cartridge", game), ("cartridgeRam", ram));
            none.Should().Throw<ArgumentException>().WithMessage("*board, ascii16, has none*");
            Action empty = () => Launch(folder, ("cartridgeRam", ram));
            empty.Should().Throw<ArgumentException>().WithMessage("*no cartridge.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A restored session whose slot has another cartridge, or none, keeps the launch's board and RAM file for the
    ///  launch's own, for when it comes back.
    /// </summary>
    [TestMethod]
    public void RestoredCartridgeKeepsItsBoardAndRam()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            string other = Path.Join(folder, "other.rom");
            File.WriteAllBytes(game, new byte[0x20000]);
            File.WriteAllBytes(other, [2]);
            string ram = Path.Join(folder, "game.ram");
            File.WriteAllBytes(ram, [.. Enumerable.Repeat((byte)0x55, 0x2000)]);
            JsonObject launch = new()
            {
                ["machine"] = "msx",
                ["cartridge"] = game,
                ["cartridgeBoard"] = "ascii8-ram",
                ["cartridgeRam"] = ram,
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            };

            LaunchMedia.WithSaved(launch, Saved(game)).ContainsKey(LaunchMedia.LaunchCartridge).Should().BeFalse();
            foreach (string? saved in (string?[])[other, null])
            {
                JsonObject restored = LaunchMedia.WithSaved(launch, Saved(saved));
                ((string?)restored["cartridge"]).Should().Be(saved);
                using MsxDebugTarget target = MsxDebugTarget.Launch(restored);
                ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
                slot.Board.Should().Be(saved is null ? null : "standard");
                target.SaveRecordings();
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                slot.Board.Should().Be("ascii8-ram");
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                using MsxDebugTarget again = MsxDebugTarget.Launch(LaunchMedia.WithSaved(restored, Saved(game)));
                again.Machine.Bus.CartridgeSlot.Board.Should().Be("ascii8-ram");
                again.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
            }

            File.Delete(game);
            List<string> problems = [];
            JsonObject without = MachineCatalog.WithoutGoneMedia(LaunchMedia.WithSaved(launch, Saved(game)), problems);
            problems.Should().ContainSingle();
            using MsxDebugTarget empty = MsxDebugTarget.Launch(without);
            empty.Machine.Bus.Cartridge.Should().BeNull();
            launch.Remove("cartridge");
            launch.Remove("cartridgeRam");
            LaunchMedia.WithSaved(launch, Saved(other)).ContainsKey("cartridgeBoard").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonObject Saved(string? path) => new()
        {
            ["media"] = new JsonObject
            {
                ["cartridge"] = path is null ? null : new JsonObject { ["path"] = path }
            }
        };
    }

    /// <summary>
    ///  The NMS 8250's second slot has a cartridge, board and RAM file of its own, which a restored session keeps apart
    ///  from the first's; the SVI-728 has no such slot.
    /// </summary>
    [TestMethod]
    public void SecondCartridgeHasItsOwnOptions()
    {
        string folder = RomFolder();
        try
        {
            WriteNmsRoms(folder);
            string first = Path.Join(folder, "first.rom");
            string second = Path.Join(folder, "second.rom");
            string other = Path.Join(folder, "other.rom");
            File.WriteAllBytes(first, new byte[0x20000]);
            File.WriteAllBytes(second, [1, .. new byte[0x1FFFF]]);
            File.WriteAllBytes(other, [2]);
            string firstRam = Path.Join(folder, "first.ram");
            string secondRam = Path.Join(folder, "second.ram");
            (string, JsonNode)[] slot2 =
                [("cartridge2", second), ("cartridge2Board", "ascii8-ram"), ("cartridge2Ram", secondRam)];

            (string, JsonNode)[] options =
            [
                ("model", "nms8250"),
                ("cartridge", first),
                ("cartridgeBoard", "ascii16-ram"),
                ("cartridgeRam", firstRam),
                .. slot2
            ];

            using (MsxDebugTarget target = Launch(folder, options))
            {
                MsxBus bus = target.Machine.Bus;
                Hardware(target, "cartridge").Should().StartWith("first.rom (ascii16-ram");
                Hardware(target, "cartridge2").Should().StartWith("second.rom (ascii8-ram");
                Hardware(target, "cartridge2Ram").Should().Be(secondRam);
                bus.Cartridge?.Ram.Fill(0x11);
                bus.SecondCartridge?.Ram.Fill(0x22);
                ICartridgeSlot<MsxCartridge> slot = bus.SecondCartridgeSlot ?? throw new AssertFailedException("There is no slot 2.");
                target.DeviceAction(slot, "eject", []);
                File.ReadAllBytes(secondRam).Should().HaveCount(0x2000).And.OnlyContain(value => value == 0x22);
                File.Exists(firstRam).Should().BeFalse("only slot 2's cartridge came out");
                target.SaveRecordings();
                File.ReadAllBytes(firstRam).Should().HaveCount(0x800).And.OnlyContain(value => value == 0x11);
                target.DeviceAction(slot, "insert", new() { ["path"] = second });
                slot.Board.Should().Be("ascii8-ram");
                bus.SecondCartridge?.Ram[0].Should().Be(0x22);
            }

            JsonObject launch = new()
            {
                ["machine"] = "msx",
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            };

            foreach ((string option, JsonNode value) in options) { launch[option] = value.DeepClone(); }
            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    ["cartridge"] = new JsonObject { ["path"] = first },
                    ["cartridge2"] = new JsonObject { ["path"] = other }
                }
            };

            JsonObject restored = LaunchMedia.WithSaved(launch, saved);
            restored.ContainsKey(LaunchMedia.LaunchCartridge).Should().BeFalse();
            ((string?)restored[LaunchMedia.SecondLaunchCartridge]).Should().Be(second);
            using (MsxDebugTarget target = MsxDebugTarget.Launch(restored))
            {
                target.Machine.Bus.CartridgeSlot.Board.Should().Be("ascii16-ram");
                ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.SecondCartridgeSlot
                    ?? throw new AssertFailedException("There is no slot 2.");

                slot.Board.Should().Be("standard");
                target.DeviceAction(slot, "insert", new() { ["path"] = second });
                slot.Board.Should().Be("ascii8-ram");
                target.Machine.Bus.SecondCartridge?.Ram[0].Should().Be(0x22);
            }

            foreach (string option in (string[])["cartridgeRam", "batteryRam"])
            {
                Action shared = () => Launch(folder, [.. options.Where(it => it.Item1 != option), (option, secondRam)]);
                shared.Should().Throw<ArgumentException>().WithMessage($"*{option}*need a file each*for both.");
            }

            File.Delete(second);
            List<string> problems = [];
            using (MsxDebugTarget target = MsxDebugTarget.Launch(MachineCatalog.WithoutGoneMedia(launch, problems)))
            {
                problems.Should().ContainSingle();
                target.Machine.Bus.SecondCartridge.Should().BeNull();
                target.Machine.Bus.Cartridge.Should().NotBeNull();
            }

            foreach ((string, JsonNode) option in (ReadOnlySpan<(string, JsonNode)>)[("cartridge2", first), ("cartridge2Board", "ascii8"), ("cartridge2Ram", firstRam)])
            {
                Action single = () => Launch(folder, option);
                single.Should().Throw<ArgumentException>().WithMessage("The SVI-728 has one cartridge slot*cx5m, nms8250, fsa1wx and fsa1st.");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // Types what the Desktop does for a tape, as it reads the screen, until BASIC has loaded and run it.
    private static void LoadTapeByTyping(MsxDebugTarget target, bool text)
    {
        string tape = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.cas");
        File.WriteAllBytes(tape, text ? TextTape() : BasicTape());
        try
        {
            target.DeviceAction(target.Machine.Bus.CassetteDrive, "insert", new() { ["path"] = tape });
            StartFileChoice choice = StartFile.Best(tape) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("msx");
            LoadScript script = LoadScript.For(choice.Machine, choice.Kind, tape) ?? throw new AssertFailedException("No script.");
            script.Command.Should().Be(text ? "RUN\"CAS:\"" : "CLOAD");
            StartupRun typing = new(script);
            string screen = "";
            for (int tenth = 0; tenth < 400 && !(typing.Done && IsRun(screen)); tenth++)
            {
                target.Boot(0.1);
                screen = string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(line => line.TrimEnd()) ?? []);
                if (typing.Next(screen) is { } typed)
                {
                    foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
                }
            }

            typing.Done.Should().BeTrue(screen);
            IsRun(screen).Should().BeTrue(screen);
        }
        finally
        {
            File.Delete(tape);
        }

        static bool IsRun(string screen) => screen.Split('\n').Any(line => line.Trim() == "HELLO");
    }

    private static string Hardware(MsxDebugTarget target, string id) =>
        target.Hardware().Single(row => row.Id == id).Value;

    /// <summary>
    ///  Makes a folder with a ROM that only loops, where MAME's is looked for.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Path.Join(Path.GetTempPath(), Path.GetRandomFileName());
        Directory.CreateDirectory(Path.Join(folder, "svi728"));
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios[0] = 0x18;
        bios[1] = 0xFE;
        File.WriteAllBytes(Path.Join(folder, "svi728", BiosName), bios);
        return folder;
    }

    /// <summary>
    ///  Puts a stand-in for the disk interface's ROM where MAME's is looked for.
    /// </summary>
    /// <param name="folder">The folder that holds the machine's ROM.</param>
    internal static void WriteDiskRom(string folder)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "fscf351")).FullName;
        File.WriteAllBytes(Path.Join(set, "fs_cf351.rom"), new byte[MsxDiskInterface.RomSize]);
    }

    /// <summary>
    ///  Puts stand-ins for the CX5M's, the CX5MU's and the FM unit's ROMs where MAME's are looked for: BIOSes that only
    ///  loop, of which the CX5MU's has a 1 after that.
    /// </summary>
    /// <param name="folder">The folder, which can have the others' too.</param>
    internal static void WriteCx5mRoms(string folder)
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios[0] = 0x18;
        bios[1] = 0xFE;
        Write("yis503f", "yis503f.rom", bios);
        bios[2] = 1;
        Write("cx5mu", "ym2301-23907.tmm23256p-2011", bios);
        Write("msx_cart_sfg05", "sfg05a.rom", new byte[MsxFmUnit.LargeRomSize]);

        void Write(string set, string name, byte[] rom) =>
            File.WriteAllBytes(Path.Join(Directory.CreateDirectory(Path.Join(folder, set)).FullName, name), rom);
    }

    /// <summary>
    ///  Puts stand-ins for the NMS 8250's ROMs where MAME's are looked for: a BIOS that selects the RAM for the upper half
    ///  of the memory, with its segments 1 and 0, and loops, and others that are blank.
    /// </summary>
    /// <param name="folder">The folder, which can have the SVI-728's too.</param>
    internal static void WriteNmsRoms(string folder)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "nms8250")).FullName;
        byte[] bios = new byte[MsxRoms.BiosSize];

        // LD A,$82: OUT ($AB),A: LD A,$F0: OUT ($A8),A: LD A,$A0: LD ($FFFF),A, which is slot 3-2 for $8000 on, then
        // LD A,1: OUT ($FE),A: XOR A: OUT ($FF),A: JR to itself.
        new byte[]
        {
            0x3E, 0x82, 0xD3, 0xAB, 0x3E, 0xF0, 0xD3, 0xA8, 0x3E, 0xA0, 0x32, 0xFF, 0xFF,
            0x3E, 0x01, 0xD3, 0xFE, 0xAF, 0xD3, 0xFF, 0x18, 0xFE
        }.CopyTo(bios, 0);

        File.WriteAllBytes(Path.Join(set, "d23c256eac.ic119"), bios);
        File.WriteAllBytes(Path.Join(set, "d23128ec.ic118"), new byte[MsxRoms.SubRomSize]);
        File.WriteAllBytes(Path.Join(set, "v1.08.ic117"), new byte[MsxDiskInterface.RomSize]);
    }

    /// <summary>
    ///  Puts blank stand-ins for the FS-A1WX's ROMs where MAME's are looked for.
    /// </summary>
    /// <param name="folder">The folder, which can have the others' too.</param>
    internal static void WriteWxRoms(string folder)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "fsa1wx")).FullName;
        foreach ((string name, int size) in ((string, int)[])
            [
                ("bios", MsxRoms.BiosSize),
                ("ext", MsxRoms.SubRomSize),
                ("kdr", MsxRoms.KanjiDriverSize),
                ("musp", MsxRoms.MusicSize),
                ("firm", MsxFirmware.RomSize),
                ("kfn", MsxKanjiRom.Size),
                ("disk", MsxDiskInterface.RomSize)
            ])
        {
            File.WriteAllBytes(Path.Join(set, $"a1wx{name}.rom"), new byte[size]);
        }
    }

    /// <summary>
    ///  Puts stand-ins for the FS-A1ST's ROMs where MAME's are looked for: a BIOS that chooses the R800, which loops,
    ///  and nothing else.
    /// </summary>
    /// <param name="folder">The folder, which can have the others' too.</param>
    /// <param name="bios">Another BIOS, or null.</param>
    internal static void WriteStRoms(string folder, byte[]? bios = null)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "fsa1st")).FullName;
        byte[] firmware = new byte[MsxFirmware.StRomSize];

        // LD A,6: OUT ($E4),A: XOR A: OUT ($E5),A: JR to itself, in each processor's turn.
        bios ??= [0x3E, 0x06, 0xD3, 0xE4, 0xAF, 0xD3, 0xE5, 0x18, 0xFE];
        bios.CopyTo(firmware, 0x5_0000);
        File.WriteAllBytes(Path.Join(set, "a1stfirm.rom"), firmware);
        File.WriteAllBytes(Path.Join(set, "a1stkfn.rom"), new byte[MsxKanjiRom.Size]);
    }

    private static MsxDebugTarget Launch() => LaunchWith(new() { ["controllers"] = false });

    /// <summary>
    ///  Launches the machine on the ROM that only loops.
    /// </summary>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The target.</returns>
    internal static MsxDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return MsxDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static MsxDebugTarget Launch(string folder, params (string Name, JsonNode Value)[] options)
    {
        JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
        foreach ((string name, JsonNode value) in options) { args[name] = value.DeepClone(); }
        return MsxDebugTarget.Launch(args);
    }

    private static byte[] Block(IEnumerable<byte> data) => [0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74, .. data];

    // 10 PRINT "HELLO" as CSAVE writes it: the name's block, then the program from $8001 with a line's link, number,
    // PRINT's token and text, the zero link, and zeros to the end. Blocks start at multiples of eight.
    private static byte[] BasicTape()
    {
        byte[] line = [0x0F, 0x80, 10, 0, 0x91, .. "\"HELLO\""u8, 0];
        return
        [
            .. Aligned(Block([.. Enumerable.Repeat((byte)0xD3, 10), .. "HELLO "u8])),
            .. Aligned(Block([.. line, 0, 0, .. new byte[7]]))
        ];
    }

    // The same as text, in a block of 256 bytes with control-Z after the last line.
    private static byte[] TextTape()
    {
        byte[] text = new byte[256];
        text.AsSpan().Fill(0x1A);
        "10 PRINT \"HELLO\"\r\n"u8.CopyTo(text);
        return
        [
            .. Aligned(Block([.. Enumerable.Repeat((byte)0xEA, 10), .. "HELLO "u8])),
            .. Block(text)
        ];
    }

    private static byte[] Aligned(byte[] block) => [.. block, .. new byte[-block.Length & 7]];
}
