// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  What the STacy has beside an ST, from its schematic: the LCD panel and its register, the clock, and no blitter.
/// </summary>
[TestClass]
public class StacyTests
{
    private const uint Lcd = 0xFF_827E;
    private const uint Ports = 0xFF_FA01;
    private const byte MonochromeLine = 0x80;

    /// <summary>
    ///  Its register is beside the Shifter's, its clock is where the Mega ST's is, and nothing answers for a blitter.
    /// </summary>
    [TestMethod]
    public void Decoding()
    {
        StBus bus = StBoard.CreateStacy();
        bus.Area(Lcd).Should().Be(StMemoryArea.Shifter);
        bus.Area(0xFF_FC21).Should().Be(StMemoryArea.Clock);
        bus.Area(0xFF_8A00).Should().Be(StMemoryArea.None);
        bus.Clock.Should().NotBeNull();
        bus.Blitter.Should().BeNull();
    }

    /// <summary>
    ///  The panel holds the line that tells TOS of a monochrome monitor low, and a color monitor's plug lets it go.
    /// </summary>
    [TestMethod]
    public void PanelIsAMonochromeMonitor()
    {
        StBus panel = StBoard.CreateStacy();
        (panel.ReadByte(Ports) & MonochromeLine).Should().Be(0);
        panel.Shifter.Width.Should().Be(640);
        panel.Shifter.Height.Should().Be(400);

        StBus color = StBoard.CreateStacy(StMonitor.Color);
        (color.ReadByte(Ports) & MonochromeLine).Should().Be(MonochromeLine);
        color.Lcd.Should().BeNull();
        color.ReadWord(Lcd).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  Either byte's address sets the register, as the chip sees no data strobe, and reads it. Bits 0 to 2 blacken the
    ///  panel, the others don't, and a reset turns it on again.
    /// </summary>
    [TestMethod]
    public void RegisterTurnsThePanelOff()
    {
        StBus bus = StBoard.CreateStacy();
        StLcdController lcd = bus.Lcd ?? throw new AssertFailedException("The STacy has an LCD controller.");

        // In the high resolution, color 0 is white with its lowest bit set, and memory is clear.
        bus.WriteByte(0xFF_8260, 2);
        bus.WriteWord(0xFF_8240, 1);
        bus.RunTo(StMachine.ClocksPerSecond / 10);
        IsLit().Should().BeTrue();

        bus.WriteByte(Lcd, 0x02);
        lcd.Control.Should().Be(0x02);
        IsLit().Should().BeFalse("the display is off");
        bus.WriteByte(Lcd + 1, 0x04);
        lcd.Control.Should().Be(0x04);
        IsLit().Should().BeFalse("the backlight is off");
        bus.ReadByte(Lcd).Should().Be(0x04);
        bus.ReadByte(Lcd + 1).Should().Be(0x04);
        bus.WriteWord(Lcd, 0xFF01);
        lcd.Control.Should().Be(0x01);
        IsLit().Should().BeFalse("the chip is off");
        bus.WriteWord(Lcd, 0x00F8);
        IsLit().Should().BeTrue();

        bus.WriteWord(Lcd, 0x0006);
        bus.Reset();
        lcd.Control.Should().Be(0);

        bool IsLit()
        {
            byte[] pixels = new byte[bus.Shifter.Width * bus.Shifter.Height * 4];
            bus.Shifter.Render(pixels, scanned: true);
            return MemoryMarshal.Cast<byte, uint>(pixels).ContainsAnyExcept(0xFF00_0000);
        }
    }
}
