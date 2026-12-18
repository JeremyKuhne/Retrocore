// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The ColecoVision under the debugger: its launch from a folder holding OS7, its cartridge, programs loaded as
///  cartridges, the controllers through <c>retro/joystick</c> and game controllers, and typed keypad keys. A synthetic
///  OS7 that jumps to the cartridge stands in for Coleco's, which CI does not have.
/// </summary>
[TestClass]
public sealed class ColecoDebugTargetTests
{
    /// <summary>
    ///  The launch loads OS7 from the folder (or its <c>coleco</c> folder) and the cartridge's files put together, and
    ///  lists its hardware; an unknown <c>video</c> is refused, the SDK builds PAL's OS7, and PAL takes the
    ///  <c>colecop</c> set's OS7 and the TMS9929A.
    /// </summary>
    [TestMethod]
    public void LaunchLoadsOs7AndTheCartridge()
    {
        string folder = RomFolder("coleco", "313_10031-4005_73108a.u2");
        try
        {
            string first = Path.Join(folder, "game.1");
            string second = Path.Join(folder, "game.2");
            File.WriteAllBytes(first, [0x55, 0xAA, 1, 2]);
            File.WriteAllBytes(second, [3, 4]);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = new JsonArray(first, second),
                ["controllers"] = false
            };

            using ColecoDebugTarget target = ColecoDebugTarget.Launch(args);
            target.Machine.Bus.Video.Model.Should().Be(Tms9918Model.Tms9928A);
            target.Peek(0x0000).Should().Be(0xC3, "OS7's first byte");
            target.Machine.Bus.Cartridge?.Size.Should().Be(6);
            target.Peek(0x8004).Should().Be(3, "the second file follows the first");
            target.CartridgeName.Should().Be("game.1, game.2");
            target.Hardware().Select(row => row.Id).Should().Equal(
                "model", "rom", "memory", "cartridge", "expansion", "video", "sound", "joysticks");

            target.Hardware()[4].Value.Should().Be("none");

            JsonObject state = target.DisplayState(running: false);
            ((string?)state["machine"]).Should().Be("colecovision");
            ((string?)state["sound"]).Should().Be("speaker");
            target.DefaultLoadAddress.Should().Be(0x8000);
            target.ThreadName.Should().Be("ColecoVision Z80");

            using (ColecoDebugTarget sdk = ColecoDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["roms"] = "sdk",
                ["video"] = "pal",
                ["controllers"] = false
            }))
            {
                // The SDK's PAL build: AMERICA ($0069) holds 50, the frames in a second.
                sdk.Machine.Bus.Video.Model.Should().Be(Tms9918Model.Tms9929A);
                sdk.Peek(0x0069).Should().Be(50);
                sdk.Hardware()[1].Value.Should().Be("OS7 (8K), from the SDK's source");
                sdk.Hardware()[1].Description.Should().Contain("the PAL chip's source");
                DebugInfo debug = new();
                sdk.AddSdkModules(debug, directory: null);
                debug.Modules.Count.Should().Be(1, "the debugger shows the PAL build's source");
            }

            Action video = () => ColecoDebugTarget.Launch(new() { ["romDirectory"] = folder, ["video"] = "secam" });
            video.Should().Throw<ArgumentException>().WithMessage("video is ntsc or pal, not secam.");
            Action pal = () => ColecoDebugTarget.Launch(new() { ["romDirectory"] = folder, ["video"] = "pal" });
            pal.Should().Throw<ArgumentException>().WithMessage("*r72114a_8317.u2*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        folder = RomFolder("colecop", "r72114a_8317.u2");
        try
        {
            using ColecoDebugTarget target = ColecoDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["video"] = "pal",
                ["controllers"] = false
            });

            target.Machine.Bus.Video.Model.Should().Be(Tms9918Model.Tms9929A);
            target.Machine.Bus.Cartridge.Should().BeNull();
            target.Hardware()[0].Name.Should().Be("ColecoVision (PAL)");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program from <c>$8000</c> becomes the cartridge, over what it held, and runs from there as OS7 jumps to it;
    ///  one at <c>$6000</c> goes into RAM, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadAsTheCartridge()
    {
        using ColecoDebugTarget target = Launch();
        target.Load(0x8000, [0x3E, 0x05, 0x18, 0xFE]);
        target.Load(0x8010, [0x77]);
        target.Machine.Bus.Cartridge?.Size.Should().Be(0x11);
        target.Peek(0x800F).Should().Be(0xFF, "the gap reads as an empty cartridge's bytes");
        target.Peek(0x8000).Should().Be(0x3E, "the second load keeps the first");
        target.CartridgeName.Should().Be("loaded program");

        for (int instruction = 0; instruction < 3; instruction++) { target.Machine.StepInstruction(); }
        target.Machine.Processor.Registers.A.Should().Be(5);

        target.Load(0x6000, [0x12, 0x34]);
        target.Peek(0x6400).Should().Be(0x12, "the RAM repeats");
        Action rom = () => target.Load(0x2000, [1]);
        rom.Should().Throw<ArgumentException>().WithMessage("A program goes in the cartridge*");
    }

    /// <summary>
    ///  <c>retro/joystick</c> holds a controller's joystick, fire buttons and keypad keys by port, and a game
    ///  controller adds its stick, d-pad and buttons to the first controller's; letting go of one leaves the other's.
    /// </summary>
    [TestMethod]
    public void JoystickHoldsTheControllers()
    {
        using ColecoDebugTarget target = Launch();
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        JsonObject state = joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        ((string?)state["port1"]).Should().Be("up, fire");
        ((string?)state["port2"]).Should().Be("none");
        state = joystick(new() { ["port"] = 2, ["5"] = true, ["fire2"] = true, ["#"] = true });
        ((string?)state["port2"]).Should().Be("fire2, 5, #");

        ColecoController first = target.Machine.Bus.Controller1;
        first.Read(keypad: false).Should().Be(0x7F & ~0x01 & ~0x40);

        target.ApplyControllers([new("Pad", 32767, 0, ControllerButtons.East | ControllerButtons.Start)]);
        first.IsPressed(ColecoButton.Right).Should().BeTrue("a stick past half way pushes");
        first.IsPressed(ColecoButton.RightFire).Should().BeTrue();
        first.IsPressed(ColecoButton.Pound).Should().BeTrue("Start is #");
        first.IsPressed(ColecoButton.Up).Should().BeTrue("the keys still hold theirs");

        joystick(new() { ["port"] = 1 });
        first.IsPressed(ColecoButton.Up).Should().BeFalse();
        first.IsPressed(ColecoButton.Right).Should().BeTrue("the game controller still holds its own");

        target.ApplyControllers([]);
        first.Read(keypad: false).Should().Be(0x7F);

        Action wrong = () => joystick(new() { ["port"] = 3 });
        wrong.Should().Throw<ArgumentException>().WithMessage("port must be 1 or 2.");
    }

    /// <summary>
    ///  <c>retro/joystick</c>'s spinner and a game controller's right stick turn a port's spinner, the keys' speed and the stick's added; the
    ///  shoulder buttons are the Super Action Controller's blue and purple; with <c>rollerController</c>, the first
    ///  game controller's right stick turns both ports' spinners.
    /// </summary>
    [TestMethod]
    public void SpinnersFollowTheRightStick()
    {
        using ColecoDebugTarget target = Launch();
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        JsonObject state = joystick(new() { ["port"] = 2, ["spinner"] = -20, ["blue"] = true });
        ((int?)state["spinner2"]).Should().Be(-20);
        ((string?)state["port2"]).Should().Be("blue");
        Action fast = () => joystick(new() { ["port"] = 1, ["spinner"] = 200 });
        fast.Should().Throw<ArgumentException>().WithMessage("spinner is from -128 to 127.");

        ColecoController first = target.Machine.Bus.Controller1;
        ColecoController second = target.Machine.Bus.Controller2;
        target.ApplyControllers(
        [
            new("Pad", 0, 0, ControllerButtons.RightShoulder, RightX: 32767, RightY: 32767),
            new("Pad", 0, 0, ControllerButtons.None, RightX: -32768)
        ]);

        first.Spinner.Should().Be(63, "full tilt right");
        first.IsPressed(ColecoButton.Purple).Should().BeTrue();
        second.Spinner.Should().Be(-84, "the keys' -20 and the stick's -64");
        target.ApplyControllers([new("Pad", 0, 0, ControllerButtons.None, RightX: 4000)]);
        first.Spinner.Should().Be(0, "inside the dead zone");
        second.Spinner.Should().Be(-20);

        string folder = RomFolder("", "313_10031-4005_73108a.u2");
        try
        {
            using ColecoDebugTarget roller = ColecoDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["rollerController"] = true
            });

            roller.ApplyControllers([new("Pad", 0, 0, ControllerButtons.None, RightX: 16384, RightY: -16384)]);
            roller.Machine.Bus.Controller1.Spinner.Should().Be(32);
            roller.Machine.Bus.Controller2.Spinner.Should().Be(-32, "the ball's Y on the second port");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A typed digit, <c>*</c> or <c>#</c> holds the first controller's keypad key for six frames and lets go of it
    ///  for six before the next; other characters have no key.
    /// </summary>
    [TestMethod]
    public void TypedKeysPressTheKeypad()
    {
        using ColecoDebugTarget target = Launch();
        target.Load(0x8000, [0x18, 0xFE]);
        target.Key('5').Should().BeTrue();
        target.Key('#').Should().BeTrue();
        target.Key('A').Should().BeFalse("the keypad has no A");
        target.PendingKeys.Should().Be(2);

        ColecoController first = target.Machine.Bus.Controller1;
        target.Machine.StepCycle();
        first.IsPressed(ColecoButton.Key5).Should().BeTrue();
        first.Read(keypad: true).Should().Be(0x73, "5's code is 3");

        target.Machine.Run(ColecoTyping.HoldCycles);
        first.IsPressed(ColecoButton.Key5).Should().BeFalse();
        first.IsPressed(ColecoButton.Pound).Should().BeFalse("the next waits while the last is let go");
        target.Machine.Run(ColecoTyping.HoldCycles);
        first.IsPressed(ColecoButton.Pound).Should().BeTrue();
        target.PendingKeys.Should().Be(1);

        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true });
        first.IsPressed(ColecoButton.Pound).Should().BeTrue("the keys' buttons leave the typed key held");
        target.Machine.Run(2 * ColecoTyping.HoldCycles);
        target.PendingKeys.Should().Be(0);
        first.IsPressed(ColecoButton.Pound).Should().BeFalse();
    }

    /// <summary>
    ///  <c>superGameModule</c> puts the module in the expansion port, and the hardware lists it and its sound chip; a
    ///  cartridge over 32K is a MegaCart, named with its size where it switches banks, and a program can't go over
    ///  one that does.
    /// </summary>
    [TestMethod]
    public void LaunchTakesTheSuperGameModuleAndAMegaCart()
    {
        string folder = RomFolder("", "313_10031-4005_73108a.u2");
        try
        {
            string game = Path.Join(folder, "mega.rom");
            File.WriteAllBytes(game, new byte[0x10000]);
            using ColecoDebugTarget target = ColecoDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = game,
                ["superGameModule"] = true,
                ["controllers"] = false
            });

            target.Machine.Bus.SuperGameModule.Should().NotBeNull();
            target.Machine.Bus.Cartridge?.Kind.Should().Be(ColecoCartridgeKind.MegaCart);
            Dictionary<string, string> rows = target.Hardware().ToDictionary(row => row.Id, row => row.Value);
            rows["expansion"].Should().Be("Super Game Module");
            rows["sound"].Should().Be("SN76489A, AY-3-8910");
            rows["cartridge"].Should().Be("mega.rom (MegaCart, 64K)");

            Action load = () => target.Load(0x8000, [0x00]);
            load.Should().Throw<ArgumentException>().WithMessage("A program can't go over a bank-switching cartridge*");

            File.WriteAllBytes(game, new byte[0xA000]);
            using ColecoDebugTarget small = ColecoDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = game,
                ["controllers"] = false
            });

            small.Machine.Bus.Cartridge?.IsBanked.Should().BeFalse("a 40K MegaCart has two whole banks");
            small.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("mega.rom");
            small.Load(0x8000, [0x5A]);
            small.Peek(0x8000).Should().Be(0x5A, "a program goes over a cartridge that doesn't switch banks");
            small.Machine.Bus.Cartridge?.Size.Should().Be(0xA000);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // A target from the synthetic OS7, with game controllers off.
    private static ColecoDebugTarget Launch()
    {
        string folder = RomFolder("", "313_10031-4005_73108a.u2");
        try
        {
            return ColecoDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Makes a folder with a synthetic OS7, <c>JP $8000</c>, under a name in a set's folder.
    /// </summary>
    /// <param name="set">The set's folder, or empty for the folder itself.</param>
    /// <param name="name">The dump's name.</param>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder(string set, string name)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coleco-").FullName;
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        os7[0] = 0xC3;
        os7[2] = 0x80;
        Directory.CreateDirectory(Path.Join(folder, set));
        File.WriteAllBytes(Path.Join(folder, set, name), os7);
        return folder;
    }
}
