// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The ColecoVision's bank-switching cartridges (the MegaCart and the X-in-1), picked by size as MAME picks them, and
///  the Super Game Module in the expansion port, with synthetic images.
/// </summary>
[TestClass]
public sealed class ColecoExpansionTests
{
    /// <summary>
    ///  An image's size picks its board: 1M or 2M an X-in-1, anything else over 32K a MegaCart.
    /// </summary>
    /// <param name="size">The image's size.</param>
    /// <param name="kind">The board it picks.</param>
    [TestMethod]
    [DataRow(0x8000, ColecoCartridgeKind.Standard)]
    [DataRow(0x8001, ColecoCartridgeKind.MegaCart)]
    [DataRow(0x20000, ColecoCartridgeKind.MegaCart)]
    [DataRow(0x100000, ColecoCartridgeKind.XIn1)]
    [DataRow(0x200000, ColecoCartridgeKind.XIn1)]
    public void SizePicksTheBoard(int size, ColecoCartridgeKind kind) =>
        ColecoCartridge.KindOf(size).Should().Be(kind);

    /// <summary>
    ///  A MegaCart's last 16K bank is at <c>$8000</c>-<c>$BFFF</c> and bank 0 at <c>$C000</c> after reset; reading
    ///  <c>$FFC0</c>-<c>$FFFF</c> selects a bank, and the read returns the new bank's byte, where a peek selects none.
    /// </summary>
    [TestMethod]
    public void MegaCartSwitchesBanks()
    {
        ColecoBus bus = Machine().Bus;
        bus.Cartridge = new(Banks(8, 0x4000));
        bus.Cartridge.Kind.Should().Be(ColecoCartridgeKind.MegaCart);
        bus.Cartridge.IsBanked.Should().BeTrue();
        bus.Read(0x8000).Should().Be(7, "the last bank is fixed at $8000");
        bus.Read(0xBFFF).Should().Be(7);
        bus.Read(0xC000).Should().Be(0, "bank 0 at reset");

        bus.Peek(0xFFC3).Should().Be(0, "a peek selects nothing");
        bus.Cartridge.Bank.Should().Be(0);
        bus.Read(0xFFC3).Should().Be(3, "the read returns the bank it selects");
        bus.Read(0xC000).Should().Be(3);
        bus.Read(0x8000).Should().Be(7);
        bus.Read(0xFFFD).Should().Be(5, "the address is masked by the bank count");

        bus.Reset();
        bus.Read(0xC000).Should().Be(0);
    }

    /// <summary>
    ///  A MegaCart of two banks or fewer reads as a standard cartridge: its first 32K, at <c>$8000</c>-<c>$FFFF</c>.
    /// </summary>
    [TestMethod]
    public void SmallMegaCartDoesNotSwitch()
    {
        ColecoCartridge cartridge = new(Banks(3, 0x3000));
        cartridge.Kind.Should().Be(ColecoCartridgeKind.MegaCart);
        cartridge.IsBanked.Should().BeFalse("its 36K holds two whole 16K banks");
        cartridge.Read(0x7FC1).Should().Be(2);
        cartridge.Read(0x0000).Should().Be(0);
        cartridge.Bank.Should().Be(0);
    }

    /// <summary>
    ///  An X-in-1 starts in its last 32K game; reading <c>$FFC0</c>-<c>$FFFF</c> returns the shown game's byte, then
    ///  selects the game the address names, modulo the games; reset goes back to the last. An image of part of a game
    ///  is refused.
    /// </summary>
    [TestMethod]
    public void XIn1SwitchesGames()
    {
        ColecoBus bus = Machine().Bus;
        bus.Cartridge = new(Banks(32, ColecoCartridge.MaximumSize));
        bus.Cartridge.Kind.Should().Be(ColecoCartridgeKind.XIn1);
        bus.Read(0x8000).Should().Be(31, "the last game at reset");
        bus.Read(0xFFC2).Should().Be(31, "the read comes before the switch");
        bus.Read(0x8000).Should().Be(2);
        bus.Cartridge.Bank.Should().Be(2);
        bus.Read(0xFFC0 + 33).Should().Be(2);
        bus.Read(0xFFFF).Should().Be(1, "offset 63 modulo 32 games is game 31, after game 1's byte");
        bus.Cartridge.Bank.Should().Be(31);
        bus.Read(0xFFC0);
        bus.Reset();
        bus.Read(0x8000).Should().Be(31);

        Action ragged = () => _ = new ColecoCartridge(new byte[0x9000], ColecoCartridgeKind.XIn1);
        ragged.Should().Throw<ArgumentException>().WithMessage("*whole 32K games*");
    }

    /// <summary>
    ///  The Super Game Module's upper RAM is at <c>$2000</c>-<c>$7FFF</c> while bit 0 of port <c>$53</c> is set, and
    ///  its lower RAM in OS7's place while bit 1 of port <c>$7F</c> is clear (OS7 while it is set); both are RAM to
    ///  the debugger, and reset takes both away and keeps what they hold.
    /// </summary>
    [TestMethod]
    public void SuperGameModuleMapsItsRam()
    {
        ColecoVisionMachine machine = Machine(superGameModule: true);
        ColecoBus bus = machine.Bus;
        IMemoryInspection inspection = machine;
        bus.Write(0x6000, 0x11);
        bus.Read(0x0000).Should().Be(0xC3, "OS7 at power-on");
        bus.Read(0x2000).Should().Be(0x00, "the upper RAM is away at power-on");

        bus.Out(0x53, 0x01);
        bus.AreaAt(0x2000).Should().Be(ColecoMemoryArea.ModuleRam);
        bus.Write(0x2000, 0x22);
        bus.Write(0x6000, 0x33);
        bus.Read(0x2000).Should().Be(0x22);
        bus.Read(0x6400).Should().Be(0x00, "24K, not the console's repeated 1K");
        inspection.CanPoke(0x3000).Should().BeTrue();
        inspection.KindAt(0x4000).Should().Be(MemoryKind.Ram);

        bus.Out(0x7F, 0x0F);
        bus.Read(0x0000).Should().Be(0xC3, "bit 1 set keeps OS7");
        bus.Out(0x7F, 0x0D);
        bus.Write(0x0000, 0x44);
        bus.Read(0x0000).Should().Be(0x44);
        bus.AreaAt(0x1FFF).Should().Be(ColecoMemoryArea.ModuleRam);

        bus.Out(0x53, 0x00);
        bus.Read(0x6000).Should().Be(0x11, "the console's RAM again");
        bus.Read(0x2000).Should().Be(0x00);

        bus.Out(0x53, 0x01);
        bus.Reset();
        bus.Read(0x0000).Should().Be(0xC3);
        bus.Read(0x6000).Should().Be(0x11);
        bus.Out(0x53, 0x01);
        bus.Out(0x7F, 0x00);
        bus.Read(0x0000).Should().Be(0x44, "reset keeps the module's RAM");
        bus.Read(0x2000).Should().Be(0x22);
        bus.Read(0x6000).Should().Be(0x33);
    }

    /// <summary>
    ///  Ports <c>$50</c>-<c>$52</c> latch, write and read the AY-3-8910, whose output joins the sound; without the
    ///  module the ports read <c>$FF</c>.
    /// </summary>
    [TestMethod]
    public void SuperGameModulePortsReachTheAy38910()
    {
        ColecoBus bus = Machine(superGameModule: true).Bus;
        bus.Out(0x50, 0x00);
        bus.Out(0x51, 0xAB);
        bus.Out(0x50, 0x01);
        bus.Out(0x51, 0xFF);
        bus.Out(0x50, 0x00);
        bus.In(0x52).Should().Be(0xAB);
        bus.Out(0x50, 0x01);
        bus.In(0x52).Should().Be(0x0F, "the coarse tone register's four bits");
        bus.In(0x53).Should().Be(0xFF, "only $52 reads");
        bus.Audio.Expansion.Should().BeSameAs(bus.SuperGameModule?.Chip);

        ColecoBus plain = Machine().Bus;
        plain.SuperGameModule.Should().BeNull();
        plain.Out(0x53, 0x01);
        plain.Read(0x2000).Should().Be(0x00);
        plain.In(0x52).Should().Be(0xFF);
        plain.Audio.Expansion.Should().BeNull();
    }

    // Banks of a size, each filled with its number.
    private static byte[] Banks(int count, int size)
    {
        byte[] image = new byte[count * size];
        for (int bank = 0; bank < count; bank++) { image.AsSpan(bank * size, size).Fill((byte)bank); }
        return image;
    }

    // A machine whose OS7 starts with JP.
    private static ColecoVisionMachine Machine(bool superGameModule = false)
    {
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        os7[0] = 0xC3;
        return new(new(os7), superGameModule: superGameModule);
    }
}
