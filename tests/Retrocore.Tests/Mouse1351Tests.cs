// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Commodore's 1351 mouse on the 64 and the 128, against the developer's guide in the 1351 Mouse User's Manual, and the
///  drivers on Commodore's demonstration disk.
/// </summary>
[TestClass]
public sealed class Mouse1351Tests
{
    private const double NtscHertz = 1_022_727;

    /// <summary>
    ///  The place modulo 64 is in bits 6 to 1, and it passes from 63 to 0 as the register does from <c>$7E</c> to
    ///  <c>$80</c>.
    /// </summary>
    [TestMethod]
    public void ThePlaceIsInBits6To1()
    {
        Commodore1351Mouse mouse = new(isJoystick: false, NtscHertz);
        byte[] paddles = [0, 0, 1, 2];
        Read(mouse, paddles, 1);
        paddles.Should().Equal(0x80, 0x80, 1, 2);
        for (int count = 1; count <= 130; count++)
        {
            mouse.Move(1, 1);
            Read(mouse, paddles, 2);
            ((paddles[0] >> 1) & 0x3F).Should().Be(count & 0x3F);
            ((paddles[1] >> 1) & 0x3F).Should().Be(-count & 0x3F);
        }
    }

    /// <summary>
    ///  A leap of the host's pointer is spread out, so that a program that looks once a frame can still tell which way
    ///  it went.
    /// </summary>
    [TestMethod]
    public void ALeapIsSpreadOut()
    {
        Commodore1351Mouse mouse = new(isJoystick: false, NtscHertz);
        byte[] paddles = new byte[4];
        mouse.Move(500, -500);
        // A PAL frame holds the most readings, so it lets the most counts through.
        const int PalFrame = 312 * 63 / Commodore1351Mouse.ReadingCycles;
        (int across, int away) = (0, 0);
        (int right, int up) = (0, 0);
        for (int frame = 0; frame < 40; frame++)
        {
            Read(mouse, paddles, PalFrame + 1);
            (int x, int y) = ((paddles[0] >> 1) & 0x3F, (paddles[1] >> 1) & 0x3F);
            ((x - across) & 0x3F).Should().BeLessThan(32);
            right += (x - across) & 0x3F;
            up += (y - away) & 0x3F;
            (across, away) = (x, y);
        }

        (right, up).Should().Be((500, 500));
    }

    /// <summary>
    ///  In joystick mode a movement pushes the stick for 20 ms, and the right button is in POTX.
    /// </summary>
    [TestMethod]
    public void JoystickModePushesFor20Milliseconds()
    {
        Commodore1351Mouse mouse = new(isJoystick: true, NtscHertz);
        byte[] paddles = new byte[4];
        mouse.Read(paddles).Should().Be(CommodoreJoystick.None);
        paddles[0].Should().BeGreaterThanOrEqualTo(0x80);
        mouse.Move(-3, 0);
        mouse.Left = true;
        int readings = 0;
        while (mouse.Read(paddles) == (CommodoreJoystick.Left | CommodoreJoystick.Fire)) { readings++; }
        (readings * Commodore1351Mouse.ReadingCycles / NtscHertz).Should().BeApproximately(0.020, 0.0005);
        mouse.Read(paddles).Should().Be(CommodoreJoystick.Fire);
        mouse.Move(2, 5);
        mouse.Left = false;
        mouse.Right = true;
        mouse.Read(paddles).Should().Be(CommodoreJoystick.Right | CommodoreJoystick.Down);
        paddles[0].Should().BeLessThan(0x80);
    }

    /// <summary>
    ///  Commodore's driver for the 64 moves its sprite with the mouse, on NTSC and PAL, and its buttons are port 1's fire
    ///  and up.
    /// </summary>
    /// <param name="video">The launch's <c>video</c>.</param>
    [TestMethod]
    [DataRow("ntsc")]
    [DataRow("pal")]
    public void CommodoresDriverReadsItOnThe64(string video)
    {
        byte[] driver = Driver("M1351.64.BIN");
        using C64DebugTarget target = C64DebugTarget.Launch(Mouse(video: video));
        C64Machine machine = target.Machine;
        C64MachineTests.RunToReady(machine);
        machine.Bus.Load(0xC000, driver.AsSpan(2));
        C64MachineTests.Type(machine, "POKE53248,100:POKE53249,100:SYS49152\r");
        (int X, int Y) start = Sprite();
        Move(120, -45);
        (Sprite().X - start.X, Sprite().Y - start.Y).Should().Be((120, -45), "a count is a dot, and down is down");
        Move(-60, 100);
        (Sprite().X - start.X, Sprite().Y - start.Y).Should().Be((60, 55));

        target.Requests[Mouse1351.RequestName](new() { ["pressed"] = true });
        machine.RunFor(TimeSpan.FromSeconds(0.01));
        machine.Bus.Joystick1.Should().Be(CommodoreJoystick.Fire);
        target.Requests[Mouse1351.RequestName](new() { ["pressed"] = false, ["button"] = 0 });
        target.Requests[Mouse1351.RequestName](new() { ["pressed"] = true, ["button"] = 2 });
        machine.RunFor(TimeSpan.FromSeconds(0.01));
        machine.Bus.Joystick1.Should().Be(CommodoreJoystick.Up);

        (int X, int Y) Sprite() => (
            machine.Bus.Peek(0xD000) | ((machine.Bus.Peek(0xD010) & 1) << 8),
            machine.Bus.Peek(0xD001));

        void Move(int right, int down)
        {
            target.Requests[Mouse1351.RequestName](new() { ["dx"] = right, ["dy"] = down });
            machine.RunFor(TimeSpan.FromSeconds(0.5));
        }
    }

    /// <summary>
    ///  Commodore's driver for the 128 moves BASIC 7's copy of the sprite's place.
    /// </summary>
    [TestMethod]
    public void CommodoresDriverReadsItOnThe128()
    {
        byte[] driver = Driver("M1351.128.BIN");
        using C128DebugTarget target = C128DebugTarget.Launch(Mouse());
        C128Machine machine = target.Machine;
        C128TapeTests.WaitForReady(machine);
        driver.AsSpan(2).CopyTo(machine.Bus.Ram[0x1800..]);
        C128TapeTests.Type(machine, "POKE4566,100:POKE4567,100:BANK15:SYS6144\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        (byte x, byte y) = (machine.Bus.Ram[0x11D6], machine.Bus.Ram[0x11D7]);
        target.Requests[Mouse1351.RequestName](new() { ["dx"] = 90, ["dy"] = 40 });
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        (machine.Bus.Ram[0x11D6] - x, machine.Bus.Ram[0x11D7] - y).Should().Be((90, 40));
    }

    /// <summary>
    ///  The mouse has port 1, which neither the keys nor a game controller moves; the first controller has port 2.
    /// </summary>
    [TestMethod]
    public void TheMouseHasPort1()
    {
        using C64DebugTarget target = C64DebugTarget.Launch(Mouse("mouse1351Joystick"));
        ((bool?)target.MachineState()["mouse"]).Should().BeTrue();
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true });
        target.ApplyControllers([new("Pad", 0, 0, ControllerButtons.Down)]);
        target.Machine.Run(2_000);
        target.Machine.Bus.Joystick1.Should().Be(CommodoreJoystick.None);
        target.Machine.Bus.Joystick2.Should().Be(CommodoreJoystick.Down);
        target.Hardware().Single(row => row.Id == "joysticks").Value.Should().StartWith("1351 mouse as a joystick in port 1; ");
        OffMachine.Off(((IDebugTarget)target).Devices.Hardware(), []).Single(row => row.Id == "joysticks").Value
            .Should().Be("1351 mouse as a joystick in port 1; controllers, read while it runs");

        using C128DebugTarget c128 = C128DebugTarget.Launch(Mouse());
        c128.Hardware().Single(row => row.Id == "mouse1351").Value.Should().Be("1351 mouse");
        ((bool?)c128.MachineState()["mouse"]).Should().BeTrue();
        Action middle = () => c128.Requests[Mouse1351.RequestName](new() { ["pressed"] = true, ["button"] = 1 });
        middle.Should().Throw<ArgumentException>().WithMessage("button must be 0*");

        using C64DebugTarget none = C64DebugTarget.Launch(new() { ["roms"] = "sdk", ["controllers"] = false });
        none.Requests.Should().NotContainKey(Mouse1351.RequestName);
        ((bool?)none.MachineState()["mouse"]).Should().BeFalse();
    }

    /// <summary>
    ///  The Desktop offers the mouse, moves it by the picture's dots, and leaves its keys port 2's joystick.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("c64")]
    [DataRow("c128")]
    public void TheDesktopMovesIt(string id)
    {
        CatalogMachine machine = MachineCatalog.Machines.First(machine => machine.Id == id);
        machine.Choices.Single(choice => choice.Option == "controllerType").Values.Select(value => value.Value)
            .Should().Equal("joystick", "koalaPad", "mouse1351", "mouse1351Joystick");

        JsonObject configuration = MachineCatalog.Configuration(machine);
        configuration["controllerType"] = "mouse1351";
        using MachineHost host = new(configuration, saved: null);
        host.SteppingMouseButtons.Should().Be(2);
        host.KeyJoystickPorts.Should().Equal(2);
        host.StepMouse(3, -2, pressed: true, button: 2);
        object? target = typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)?.GetValue(host);
        Commodore1351Mouse? mouse = target switch
        {
            C64DebugTarget c64 => c64.Machine.Bus.Mouse,
            C128DebugTarget c128 => c128.Machine.Bus.Mouse,
            _ => null
        };

        mouse?.Right.Should().BeTrue();
        byte[] paddles = new byte[4];
        for (int reading = 0; reading < 8; reading++) { mouse?.Read(paddles); }
        paddles[..2].Should().Equal(0x86, 0x84);
    }

    // A driver from Commodore's demonstration disk, in MAME's c64_flop list.
    private static byte[] Driver(string name) =>
        CbmDosDisk.FromD64(C64DiskTests.Image("1351demo", "1351-demo.d64")).ReadFile(name);

    private static void Read(Commodore1351Mouse mouse, byte[] paddles, int readings)
    {
        for (int reading = 0; reading < readings; reading++) { mouse.Read(paddles); }
    }

    private static JsonObject Mouse(string type = "mouse1351", string video = "ntsc") => new()
    {
        ["roms"] = "sdk",
        ["controllers"] = false,
        ["controllerType"] = type,
        ["video"] = video
    };
}
