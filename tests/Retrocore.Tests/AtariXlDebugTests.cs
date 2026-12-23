// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Launches the Atari XL and XE as the debugger does, on the SDK's builds of their ROMs.
/// </summary>
[TestClass]
public sealed class AtariXlDebugTests
{
    /// <summary>
    ///  Each model has its own OS, the BASIC it was sold with and its RAM, and starts BASIC.
    /// </summary>
    /// <param name="model">The launch's <c>model</c>.</param>
    /// <param name="name">The model's name.</param>
    /// <param name="roms">The Machine view's ROMs row.</param>
    /// <param name="memory">The memory row.</param>
    [TestMethod]
    [DataRow("atari1200xl", "Atari 1200XL", "XL OS rev. 11, Atari BASIC rev. C, from the SDK's sources", "64 KB")]
    [DataRow("atari600xl", "Atari 600XL", "XL OS rev. 1, built-in Atari BASIC rev. B, from the SDK's sources", "16 KB")]
    [DataRow("atari800xl", "Atari 800XL", "XL OS rev. 2, built-in Atari BASIC rev. B, from the SDK's sources", "64 KB")]
    [DataRow("atari65xe", "Atari 65XE", "XL OS rev. 2, built-in Atari BASIC rev. C, from the SDK's sources", "64 KB")]
    [DataRow("atari130xe", "Atari 130XE", "XL OS rev. 2, built-in Atari BASIC rev. C, from the SDK's sources", "128 KB")]
    public void ModelsStartTheirBasic(string model, string name, string roms, string memory)
    {
        using AtariDebugTarget target = Launch(("model", model));
        Row(target, "model").Should().Be(name);
        Row(target, "rom").Should().Be(roms);
        Row(target, "memory").Should().Be(memory);
        target.ThreadName.Should().Be($"{name["Atari ".Length..]} 6502");
        target.Controllers.Ports.Should().Be(2);
        AtariMachineTests.RunToReady(target.Machine);
        string basic = model == "atari1200xl" ? "Cartridge" : "Atari BASIC, built in";
        target.Regions.Should().Contain(region => region.Name == basic && region.Start == 0xA000);
    }

    /// <summary>
    ///  Without BASIC, OPTION is held as the power comes on, so <c>$A000</c> is RAM; and a boot for a program stops
    ///  before the self-test takes the screen, after which the OS does go on to it.
    /// </summary>
    [TestMethod]
    public void WithoutBasicTheSelfTestWaits()
    {
        using AtariDebugTarget target = Launch(("model", "atari800xl"), ("basicCartridge", "none"));
        Row(target, "rom").Should().Contain("rev. B (off)");
        target.Boot(30);
        AtariBus bus = target.Machine.Bus;
        bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
        bus.Area(0x5000).Should().Be(AtariMemoryArea.Ram);
        ((byte)target.Machine.Keyboard.ConsoleKeys).Should().Be(0, "OPTION is let go of");

        target.RunCycles(200_000);
        bus.Area(0x5000).Should().Be(AtariMemoryArea.SelfTest);
        target.Regions.Should().Contain(region => region.Name == "Self-test, in the OS ROM");

        // A power-on holds OPTION again.
        target.Reset();
        target.Boot(30);
        bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
    }

    /// <summary>
    ///  An executable leaves BASIC off unless the launch asks for it, as one holds OPTION to load it.
    /// </summary>
    [TestMethod]
    public void ExecutablesRunWithoutBasic()
    {
        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.xex");
        File.WriteAllBytes(path, [0xFF, 0xFF, 0x00, 0x20, 0x02, 0x20, 0x4C, 0x00, 0x20, 0xE0, 0x02, 0xE1, 0x02, 0x00, 0x20]);
        try
        {
            using AtariDebugTarget off = Launch(("model", "atari65xe"), ("executable", path));
            Row(off, "rom").Should().Contain("(off)");
            using AtariDebugTarget on = Launch(("model", "atari65xe"), ("executable", path), ("basicCartridge", "a"));
            Row(on, "rom").Should().Contain("built-in Atari BASIC rev. A,");
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  <c>OsXl.asm</c> debugs in each of the places its ROM is mapped, the self-test's at <c>$5000</c>, and the built-in
    ///  BASIC against <c>AtariBasic.asm</c>, but neither describes the RAM under them.
    /// </summary>
    [TestMethod]
    public void SourcesFollowTheMap()
    {
        using AtariDebugTarget target = Launch(("model", "atari800xl"), ("basicCartridge", "none"));
        target.Boot(30);
        target.RunCycles(200_000);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        Source(0x5000).Should().Be("SelfTest.asm");
        Source(0xE456).Should().Be("Vectors.asm");
        Source(0xD800).Should().Be("Conversion.asm");
        Source(0xA000).Should().BeNull("BASIC is off");

        using AtariDebugTarget basic = Launch(("model", "atari800xl"));
        AtariMachineTests.RunToReady(basic.Machine);
        debug = new();
        basic.AddSdkModules(debug, directory: null);
        basic.BasicRom.Should().NotBeNull();
        debug.Position(basic, 0xA000).Should().NotBeNull();
        debug.Position(basic, 0x5000).Should().BeNull("the self-test is not mapped");

        string? Source(uint address) => debug.Position(target, address) is { } found ? Path.GetFileName(found.Chain[0].Path) : null;
    }

    /// <summary>
    ///  HELP is a key of the XL's, which its OS notes in <c>HELPFG</c>; the 800 has none.
    /// </summary>
    [TestMethod]
    public void HelpIsAKey()
    {
        using AtariDebugTarget target = Launch(("model", "atari130xe"));
        AtariMachineTests.RunToReady(target.Machine);
        target.Key(AtariDebugTarget.HelpKey).Should().BeTrue();
        target.RunCycles(100_000);
        target.Machine.Bus.Peek(0x02DC).Should().Be(0x11);

        using AtariDebugTarget old = Launch(("model", "atari800"));
        old.Key(AtariDebugTarget.HelpKey).Should().BeFalse();
        old.MaximumKey.Should().Be(AtariDebugTarget.SystemResetKey);
    }

    /// <summary>
    ///  The XEs take the last ones' OS, revision 3, which starts BASIC too; the 400's and 800's revisions are refused.
    /// </summary>
    [TestMethod]
    public void TheLastXEsOsIsAChoice()
    {
        using AtariDebugTarget target = Launch(("model", "atari130xe"), ("os", "3"));
        Row(target, "rom").Should().StartWith("XL OS rev. 3, ");
        AtariMachineTests.RunToReady(target.Machine);

        Action launch = () => Launch(("model", "atari65xe"), ("os", "b")).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage("os must be 2 or 3*");
    }

    /// <summary>
    ///  The 1200XL takes its first OS, revision 10, which debugs against its own build; other machines' are refused.
    /// </summary>
    [TestMethod]
    public void The1200XLsFirstOsIsAChoice()
    {
        using AtariDebugTarget target = Launch(("model", "atari1200xl"), ("os", "10"), ("basicCartridge", "none"));
        Row(target, "rom").Should().StartWith("XL OS rev. 10");
        target.Boot(30);
        target.RunCycles(3_000_000);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        DebugPosition? position = debug.Position(target, (uint)target.ProgramCounter);
        Path.GetFileName(position?.Chain[0].Path).Should().Be("Logo.asm");

        using AtariDebugTarget basic = Launch(("model", "atari1200xl"), ("os", "10"));
        AtariMachineTests.RunToReady(basic.Machine);

        Action launch = () => Launch(("model", "atari1200xl"), ("os", "2")).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage("os must be 10 or 11*");
    }

    /// <summary>
    ///  With no cartridge the 1200XL starts its logo, before which a boot for a program stops, and its F1 to F4 move the
    ///  cursor in BASIC's screen; the other XLs have no such keys.
    /// </summary>
    [TestMethod]
    public void The1200XLHasALogoAndFunctionKeys()
    {
        using AtariDebugTarget logo = Launch(("model", "atari1200xl"), ("basicCartridge", "none"));
        logo.Boot(30);
        DebugInfo debug = new();
        logo.AddSdkModules(debug, directory: null);
        Source().Should().Be("Editor.asm", "the boot stops at PUPDIV's routine, where DOSVEC points");
        logo.RunCycles(3_000_000);
        Source().Should().Be("Logo.asm");

        string? Source() => debug.Position(logo, (uint)logo.ProgramCounter) is { } found ? Path.GetFileName(found.Chain[0].Path) : null;

        using AtariDebugTarget target = Launch(("model", "atari1200xl"));
        AtariMachineTests.RunToReady(target.Machine);
        target.MaximumKey.Should().Be(AtariDebugTarget.F1Key + 3);
        AtariBus bus = target.Machine.Bus;
        (int row, int column) = Cursor();
        Press(0).Should().Be((row - 1, column));
        Press(1).Should().Be((row, column));
        Press(3).Should().Be((row, column + 1));
        Press(2).Should().Be((row, column));

        // The Chips scope's PIA has the lights, and the XL's memory switches.
        DebugChip pia = target.Chips.Single(chip => chip.Name == "PIA");
        pia.Summary().Should().StartWith("L1, keyboard disabled: off; L2, international characters: off; cassette motor off");
        pia.Registers().Should().Contain(register => register.Name == "Lights");

        using AtariDebugTarget other = Launch(("model", "atari800xl"));
        other.Key(AtariDebugTarget.F1Key).Should().BeFalse();
        AtariMachineTests.RunToReady(other.Machine);
        pia = other.Chips.Single(chip => chip.Name == "PIA");
        pia.Registers().Should().Contain(register => register.Value.EndsWith("OS ROM on, self-test off, BASIC on", StringComparison.Ordinal));
        pia.Registers().Should().NotContain(register => register.Name == "Lights");
        JsonObject args = new() { ["model"] = "atari800xl", ["roms"] = "sdk", ["selfTestJumper"] = true };
        Action jumper = () => AtariDebugTarget.Launch(args).Dispose();
        jumper.Should().Throw<ArgumentException>().WithMessage("*Only the 1200XL*");

        (int, int) Cursor() => (bus.Peek(0x54), bus.Peek(0x55));

        (int, int) Press(int key)
        {
            target.Key(AtariDebugTarget.F1Key + key).Should().BeTrue();
            target.RunCycles(400_000);
            return Cursor();
        }
    }

    /// <summary>
    ///  What an XL does not have is refused.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value.</param>
    /// <param name="message">What the refusal says.</param>
    [TestMethod]
    [DataRow("os", "a", "*the 600XL and 800XL have one each*")]
    [DataRow("chip", "ctia", "*no CTIA*")]
    [DataRow("rightCartridge", "x.rom", "*right cartridge slot*")]
    [DataRow("model", "atari800xe", "model must be*")]
    public void RefusesWhatAnXlLacks(string option, string value, string message)
    {
        Action launch = () => Launch(("model", "atari800xl"), (option, value)).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    /// <summary>
    ///  A SpartaDOS X cartridge takes BASIC on top of it, which debugs against its source only while it shows; no other
    ///  cartridge takes one.
    /// </summary>
    [TestMethod]
    public void BasicGoesOnTopOfSpartaDos()
    {
        DirectoryInfo folder = Directory.CreateTempSubdirectory("retrocore-");
        try
        {
            string sparta = Path.Join(folder.FullName, "sdx.car");
            File.WriteAllBytes(sparta, [.. "CART"u8, 0, 0, 0, 11, .. new byte[8 + 0x10000]]);
            string plain = Path.Join(folder.FullName, "plain.rom");
            File.WriteAllBytes(plain, new byte[0x2000]);
            using AtariDebugTarget target = Launch(
                ("model", "atari800"),
                ("cartridge", sparta),
                ("basicCartridge", "b"));

            Row(target, "rom").Should().Contain("left cartridge, 64 KB, Atari BASIC rev. B");
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Position(target, 0xA000).Should().BeNull();
            target.Machine.Bus.Read(0xD5E8);
            debug.Position(target, 0xA000).Should().NotBeNull();

            using AtariDebugTarget xl = Launch(("model", "atari800xl"), ("cartridge", sparta), ("pluggedCartridge", plain));
            Row(xl, "rom").Should().Contain("cartridge on top of it, 8 KB");

            Refused("*basicCartridge none with a cartridge*", ("cartridge", plain), ("basicCartridge", "c"));
            Refused("*needs a SpartaDOS X cartridge*", ("cartridge", plain), ("pluggedCartridge", plain));
            Refused("*goes in a SpartaDOS X cartridge*", ("basicCartridge", "none"), ("pluggedCartridge", plain));
            Refused("*holds one*", ("cartridge", sparta), ("basicCartridge", "c"), ("pluggedCartridge", plain));
        }
        finally
        {
            folder.Delete(recursive: true);
        }

        static void Refused(string message, params (string Name, string Value)[] options)
        {
            Action launch = () => Launch(options).Dispose();
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    private static string Row(AtariDebugTarget target, string id) => target.Hardware().Single(row => row.Id == id).Value;

    private static AtariDebugTarget Launch(params ReadOnlySpan<(string Name, string Value)> options)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["sound"] = "off", ["controllers"] = false };
        foreach ((string name, string value) in options) { args[name] = value; }
        return AtariDebugTarget.Launch(args);
    }
}
