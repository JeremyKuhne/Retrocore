// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The Atari XL and XE: the memory the PIA's port B switches, the cartridge sense, RESET, and the OS's start.
/// </summary>
[TestClass]
public class AtariXlTests
{
    /// <summary>
    ///  Gets the folder holding MAME's sets of the XL and XE's ROMs, unzipped.
    /// </summary>
    private static string SetDirectory(AtariModel model) => Path.Join(
        Path.GetDirectoryName(AtariMachineTests.RomDirectory),
        model switch
        {
            AtariModel.Atari1200XL => "a1200xl",
            AtariModel.Atari600XL => "a600xl",
            AtariModel.Atari800XL => "a800xl",
            AtariModel.Atari65XE => "a65xe",
            _ => "a130xe"
        });

    /// <summary>
    ///  Makes a machine on the dumps, or on the SDK's builds without them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine at power-on.</returns>
    internal static AtariMachine Machine(AtariModel model)
    {
        string directory = SetDirectory(model);
        if (Directory.Exists(directory)) { return new(AtariRoms.LoadXlFromDirectory(directory), model); }
        return SdkMachine(model);
    }

    // A machine on the SDK's builds of its OS and of the revision of Atari BASIC it was sold with, if any.
    private static AtariMachine SdkMachine(AtariModel model, int? build = null)
    {
        string sources = AtariSdkModules.SdkDirectory(directory: null);
        int os = build ?? model switch
        {
            AtariModel.Atari1200XL => AtariSdkModules.Os1200XL,
            AtariModel.Atari600XL => AtariSdkModules.Os600XL,
            _ => AtariSdkModules.Os800XL
        };

        char basic = model is AtariModel.Atari65XE or AtariModel.Atari130XE ? 'C' : 'B';
        return new(
            new AtariRoms(
                AtariSdkModules.AssembleXlOs(sources, os).Sections[0].Bytes.Span,
                basic: model.HasBuiltInBasic ? AtariMachineTests.Basic(basic).Rom : default),
            model);
    }

    /// <summary>
    ///  The SDK's builds alone start BASIC.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari600XL)]
    [DataRow(AtariModel.Atari800XL)]
    public void SdkBuildsStartBasic(AtariModel model)
    {
        AtariMachine machine = SdkMachine(model);
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "PRINT 6*7\u009B");
        AtariMachineTests.RunUntil(machine, line => line.Trim() == "42", 5).Should().Contain(line => line.Trim() == "42");
    }

    // A machine whose ROMs hold their own pages' numbers, so a read says what it came from: the OS's pages $C0-$FF,
    // the BASIC's $20-$3F.
    private static AtariMachine Marked(AtariModel model, int? ramSize = null, AtariCartridge? left = null)
    {
        byte[] os = new byte[AtariRoms.XlSize];
        for (int index = 0; index < os.Length; index++) { os[index] = (byte)(0xC0 | (index >> 8)); }
        byte[] basic = new byte[AtariRoms.BasicSize];
        for (int index = 0; index < basic.Length; index++) { basic[index] = (byte)(0x20 | (index >> 8)); }
        return new(new AtariRoms(os, basic: basic), model, ramSize, left);
    }

    // Makes port B outputs, and sets them.
    private static void SetPortB(AtariBus bus, byte value)
    {
        bus.Write(0xD303, 0x38);
        bus.Write(0xD301, 0xFF);
        bus.Write(0xD303, 0x3C);
        bus.Write(0xD301, value);
    }

    /// <summary>
    ///  Port B's bits switch the OS, the BASIC and the self-test over RAM, which keeps what it holds and takes no
    ///  writes meanwhile.
    /// </summary>
    [TestMethod]
    public void PortBSwitchesTheRoms()
    {
        AtariBus bus = Marked(AtariModel.Atari800XL).Bus;
        bus.Read(0xC000).Should().Be(0xC0, "the pins are pulled high at power-on");
        bus.Read(0xD800).Should().Be(0xD8);
        bus.Read(0xA000).Should().Be(0xFF, "BASIC is off until the OS turns it on");

        SetPortB(bus, 0xFE);
        (ushort Address, byte Value)[] ram = [(0x5000, 1), (0xA000, 2), (0xC000, 3), (0xD800, 4), (0xFFFF, 5)];
        foreach ((ushort address, byte value) in ram) { bus.Write(address, value); }
        foreach ((ushort address, byte value) in ram) { bus.Read(address).Should().Be(value); }
        bus.Area(0xC000).Should().Be(AtariMemoryArea.Ram);

        SetPortB(bus, 0x7D);
        bus.Read(0x5000).Should().Be(0xD0, "the self-test is the ROM under the registers");
        bus.Read(0x57FF).Should().Be(0xD7);
        bus.Read(0x5800).Should().Be(0xFF);
        bus.Read(0xA000).Should().Be(0x20);
        bus.Read(0xBFFF).Should().Be(0x3F);
        bus.Read(0xFFFF).Should().Be(0xFF);
        bus.DmaRead(0x5000).Should().Be(0xD0);
        AtariMemoryArea[] areas = [bus.Area(0x5000), bus.Area(0xA000), bus.Area(0xC000), bus.Area(0xD800), bus.Area(0xD000)];
        areas.Should().Equal(
            AtariMemoryArea.SelfTest,
            AtariMemoryArea.BuiltInBasic,
            AtariMemoryArea.OperatingSystem,
            AtariMemoryArea.FloatingPoint,
            AtariMemoryArea.Io);

        foreach ((ushort address, _) in ram) { bus.Write(address, 0x99); }
        SetPortB(bus, 0x7E);
        foreach ((ushort address, byte value) in ram) { bus.Read(address).Should().Be(value, "ROM takes no writes"); }
        bus.Area(0x5000).Should().Be(AtariMemoryArea.Ram, "the self-test needs the OS's ROM on");

        // Turned to inputs, the pins are pulled high whatever the output register holds.
        bus.Write(0xD303, 0x38);
        bus.Write(0xD301, 0x00);
        bus.Read(0xC000).Should().Be(0xC0);
    }

    /// <summary>
    ///  The 130XE's port B puts a bank of its second 64 KB at <c>$4000-$7FFF</c> for the CPU, ANTIC or both.
    /// </summary>
    [TestMethod]
    public void The130XEBanksForTheCpuAndAnticApart()
    {
        AtariBus bus = Marked(AtariModel.Atari130XE).Bus;
        SetPortB(bus, 0xFF);
        bus.Write(0x4000, 0x0F);
        for (int bank = 0; bank < 4; bank++)
        {
            SetPortB(bus, (byte)(0xE3 | (bank << 2)));
            bus.Write(0x4000, (byte)(0x10 + bank));
            bus.Poke(0x7FFF, (byte)(0x20 + bank));
            bus.Area(0x4000).Should().Be(AtariMemoryArea.ExtendedRam);
            bus.DmaRead(0x4000).Should().Be(0x0F, "ANTIC still sees the main RAM");
        }

        for (int bank = 0; bank < 4; bank++)
        {
            SetPortB(bus, (byte)(0xE3 | (bank << 2)));
            bus.Read(0x4000).Should().Be((byte)(0x10 + bank));
            bus.Read(0x7FFF).Should().Be((byte)(0x20 + bank));
            SetPortB(bus, (byte)(0xD3 | (bank << 2)));
            bus.Read(0x4000).Should().Be(0x0F);
            bus.DmaRead(0x4000).Should().Be((byte)(0x10 + bank));
            SetPortB(bus, (byte)(0xC3 | (bank << 2)));
            bus.Read(0x4000).Should().Be((byte)(0x10 + bank));
            bus.DmaRead(0x7FFF).Should().Be((byte)(0x20 + bank));
        }

        SetPortB(bus, 0x4F);
        bus.Read(0x5000).Should().Be(0xD0, "the self-test covers the bank");
        bus.Read(0x4000).Should().Be(0x13);

        // An 800XL has nothing there to bank.
        bus = Marked(AtariModel.Atari800XL).Bus;
        SetPortB(bus, 0xFF);
        bus.Write(0x4000, 0x0F);
        SetPortB(bus, 0xC3);
        bus.Read(0x4000).Should().Be(0x0F);
    }

    /// <summary>
    ///  A cartridge goes before the built-in BASIC, and the last trigger tells of it: 1 with a cartridge, 0 without.
    /// </summary>
    [TestMethod]
    public void CartridgeIsSensedAndComesBeforeBasic()
    {
        AtariBus bus = Marked(AtariModel.Atari800XL).Bus;
        SetPortB(bus, 0xFD);
        bus.Read(0xD013).Should().Be(0);
        bus.Read(0xD012).Should().Be(1);
        bus.Read(0xA000).Should().Be(0x20);

        byte[] rom = new byte[0x2000];
        rom.AsSpan().Fill(0x55);
        bus = Marked(AtariModel.Atari800XL, left: new AtariCartridge(rom)).Bus;
        SetPortB(bus, 0xFD);
        bus.Read(0xD013).Should().Be(1);
        bus.Read(0xA000).Should().Be(0x55);
        bus.Area(0xA000).Should().Be(AtariMemoryArea.LeftCartridge);
    }

    /// <summary>
    ///  The 1200XL, with no BASIC, starts its logo, and HELP goes from there to the self-test.
    /// </summary>
    /// <param name="os">The OS's revision, on its SDK build.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os1200XLFirst)]
    [DataRow(AtariSdkModules.Os1200XL)]
    public void The1200XLStartsTheSelfTestFromItsLogo(int os)
    {
        AtariMachine machine = SdkMachine(AtariModel.Atari1200XL, os);
        for (int frame = 0; frame < 300; frame++) { machine.RunFrame(); }
        machine.Bus.Area(0x5000).Should().Be(AtariMemoryArea.Ram);
        machine.Bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
        machine.Bus.Peek(0x0001).Should().Be(0, "NGFLAG: its test of the ROM fails, as the self-test's isn't mapped yet");
        machine.Keyboard.Press(AtariKey.Help);
        for (int frame = 0; frame < 60; frame++) { machine.RunFrame(); }
        machine.Keyboard.Release(AtariKey.Help);
        machine.Bus.Area(0x5000).Should().Be(AtariMemoryArea.SelfTest);
    }

    /// <summary>
    ///  With the jumper J1 on, the 1200XL's OS shows the ROM test that always fails at power-up: it goes to the self-test
    ///  by itself. No other model has the jumper.
    /// </summary>
    [TestMethod]
    public void The1200XLsJumperStartsTheSelfTest()
    {
        AtariMachine machine = Machine(AtariModel.Atari1200XL);
        machine.Bus.SetSelfTestJumper(installed: true);
        for (int frame = 0; frame < 300; frame++) { machine.RunFrame(); }
        machine.Bus.Area(0x5000).Should().Be(AtariMemoryArea.SelfTest);
        machine.Bus.Peek(0x030E).Should().Be(0x0E, "JMPERS: the other three are off");

        Action other = () => Machine(AtariModel.Atari800XL).Bus.SetSelfTestJumper(installed: true);
        other.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  CTRL+F1 turns the keyboard off and lights L1, and CTRL+F4 chooses the international characters and lights L2, in
    ///  both of the 1200XL's OSs. Only revision 11 keeps a program's own character set to swap back to.
    /// </summary>
    /// <param name="os">The OS's revision, on its SDK build.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os1200XLFirst)]
    [DataRow(AtariSdkModules.Os1200XL)]
    public void The1200XLsLightsFollowItsKeys(int os)
    {
        AtariMachine machine = SdkMachine(AtariModel.Atari1200XL, os);
        for (int frame = 0; frame < 300; frame++) { machine.RunFrame(); }
        AtariBus bus = machine.Bus;
        Lights().Should().Be((false, false));
        Press(AtariKey.F4).Should().Be((false, true));
        Press(AtariKey.F4).Should().Be((false, false));
        Press(AtariKey.F1).Should().Be((true, false));
        Press(AtariKey.F1).Should().Be((false, false));

        bus.Write(0x02F4, 0x90);        // CHBAS
        Press(AtariKey.F4).Should().Be((false, true));
        bus.Peek(0x02F4).Should().Be(0xCC);
        Press(AtariKey.F4).Should().Be((false, false));
        bus.Peek(0x02F4).Should().Be((byte)(os == AtariSdkModules.Os1200XL ? 0x90 : 0xE0));

        (bool, bool) Lights() => (bus.KeyboardLight, bus.InternationalLight);

        (bool, bool) Press(AtariKey key)
        {
            machine.Keyboard.Control = true;
            machine.Keyboard.Press(key);
            for (int frame = 0; frame < 6; frame++) { machine.RunFrame(); }
            machine.Keyboard.Release(key);
            machine.Keyboard.Control = false;
            for (int frame = 0; frame < 6; frame++) { machine.RunFrame(); }
            return Lights();
        }
    }

    /// <summary>
    ///  The 600XL has 16 KB, or 64 KB expanded, and nothing past it but its ROMs.
    /// </summary>
    [TestMethod]
    public void The600XLHas16KB()
    {
        AtariBus bus = Marked(AtariModel.Atari600XL).Bus;
        SetPortB(bus, 0xFE);
        bus.Write(0x3FFF, 1);
        bus.Write(0x4000, 1);
        bus.Read(0x3FFF).Should().Be(1);
        bus.Read(0x4000).Should().Be(0xFF);
        bus.Area(0x4000).Should().Be(AtariMemoryArea.None);
        bus.Area(0xC000).Should().Be(AtariMemoryArea.None);

        bus = Marked(AtariModel.Atari600XL, ramSize: 0x10000).Bus;
        SetPortB(bus, 0xFE);
        bus.Area(0xC000).Should().Be(AtariMemoryArea.Ram);
    }

    /// <summary>
    ///  The model's ROMs, memory and ports are checked.
    /// </summary>
    [TestMethod]
    public void WrongPartsAreRefused()
    {
        AtariRoms old = new(new byte[AtariRoms.Size]);
        AtariRoms xl = new(new byte[AtariRoms.XlSize]);
        Action[] wrong =
        [
            () => _ = new AtariMachine(old, AtariModel.Atari800XL),
            () => _ = new AtariMachine(xl),
            () => _ = new AtariMachine(xl, AtariModel.Atari800XL),
            () => _ = Marked(AtariModel.Atari800XL, ramSize: 0x4000),
            () => _ = new AtariRoms(new byte[AtariRoms.XlSize], basic: new byte[1]),
            () => Marked(AtariModel.Atari800XL).Bus.SetJoystick(2, 1),
            () => Marked(AtariModel.Atari800XL).Bus.SetTrigger(3, held: true),
            () => Marked(AtariModel.Atari800XL).Bus.SetPaddle(4, 1)
        ];

        foreach (Action action in wrong) { action.Should().Throw<ArgumentException>(); }
        _ = new AtariMachine(xl, AtariModel.Atari1200XL);
    }

    /// <summary>
    ///  The OS starts BASIC, RESET keeps the program in memory, and a power-on with OPTION held starts the self-test.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari600XL)]
    [DataRow(AtariModel.Atari800XL)]
    [DataRow(AtariModel.Atari65XE)]
    [DataRow(AtariModel.Atari130XE)]
    public void BasicStartsAndResetKeepsTheProgram(AtariModel model)
    {
        AtariMachine machine = Machine(model);
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "10 PRINT 6*7\u009B");
        machine.Keyboard.SystemReset = true;
        machine.RunFrame();
        machine.Keyboard.SystemReset = false;

        // The old screen says READY until the OS clears it.
        for (int frame = 0; frame < 60; frame++) { machine.RunFrame(); }
        machine.Bus.Peek(0x0244).Should().Be(0, "this isn't a cold start");
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "RUN\u009B");
        AtariMachineTests.RunUntil(machine, line => line.Trim() == "42", 5).Should().Contain(line => line.Trim() == "42");

        machine.PowerOn();
        machine.Keyboard.ConsoleKeys = AtariConsoleKeys.Option;
        for (int frame = 0; frame < 300; frame++) { machine.RunFrame(); }
        machine.Bus.Area(0x5000).Should().Be(AtariMemoryArea.SelfTest);
    }
}
