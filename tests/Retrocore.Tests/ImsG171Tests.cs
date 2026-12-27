// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The IMS G171's registers, against INMOS's <i>Graphics Databook</i>.
/// </summary>
[TestClass]
public class ImsG171Tests
{
    // The register select lines.
    private const int WriteAddress = 0;
    private const int ColorValue = 1;
    private const int PixelMask = 2;
    private const int ReadAddress = 3;

    /// <summary>
    ///  Colors written one after another go to addresses one after another, with six bits of each byte, and the address
    ///  goes from 255 to 0.
    /// </summary>
    [TestMethod]
    public void ColorsAreWrittenInARow()
    {
        ImsG171 dac = new();
        dac.Write(WriteAddress, 255);
        Write(dac, 0xFF, 0x41, 0x02);
        Write(dac, 0x03, 0x04, 0x05);
        dac.Read(WriteAddress).Should().Be(1);
        dac.Look(255).Should().Be(0x3F0102);
        dac.Look(0).Should().Be(0x030405);
        dac.Colors[255].Should().Be(0x3F0102);
    }

    /// <summary>
    ///  Colors are read one after another, and the address is one ahead from the start.
    /// </summary>
    [TestMethod]
    public void ColorsAreReadInARow()
    {
        ImsG171 dac = Create();
        dac.Write(ReadAddress, 0x10);
        dac.Read(ReadAddress).Should().Be(0x11);
        dac.Read(WriteAddress).Should().Be(0x11, "it is the same register");
        dac.Peek(ColorValue).Should().Be(0x10);
        Read(dac).Should().Equal(0x10, 0x11, 0x12);
        dac.Read(ReadAddress).Should().Be(0x12);
        Read(dac).Should().Equal(0x11, 0x12, 0x13);
        dac.Look(0x10).Should().Be(0x101112);
    }

    /// <summary>
    ///  The table changes only with a color's third byte, and writing either address forgets an unfinished color.
    /// </summary>
    [TestMethod]
    public void AddressForgetsAnUnfinishedColor()
    {
        ImsG171 dac = Create();
        dac.Write(WriteAddress, 0x20);
        dac.Write(ColorValue, 1);
        dac.Write(ColorValue, 2);
        dac.Look(0x20).Should().Be(0x202122);
        dac.Write(WriteAddress, 0x21);
        Write(dac, 3, 4, 5);
        dac.Look(0x20).Should().Be(0x202122);
        dac.Look(0x21).Should().Be(0x030405);

        dac.Write(ReadAddress, 0x10);
        dac.Read(ColorValue).Should().Be(0x10);
        dac.Write(ReadAddress, 0x18);
        Read(dac).Should().Equal(0x18, 0x19, 0x1A);
        dac.Write(ReadAddress, 0x10);
        dac.Read(ColorValue).Should().Be(0x10);
        dac.Write(WriteAddress, 0x22);
        Write(dac, 6, 7, 8);
        dac.Look(0x22).Should().Be(0x060708);

        dac.Write(ReadAddress, 0x10);
        dac.Write(WriteAddress, 0x22);
        Read(dac).Should().Equal([0, 0, 0], "the address for writing starts the color value register afresh");
    }

    /// <summary>
    ///  Reading the addresses or using the pixel mask doesn't disturb a color that is under way.
    /// </summary>
    [TestMethod]
    public void OtherRegistersLeaveTheColorAlone()
    {
        ImsG171 dac = Create();
        dac.Write(WriteAddress, 0x20);
        dac.Write(ColorValue, 1);
        dac.Read(ReadAddress).Should().Be(0x20);
        dac.Write(PixelMask, 0x0F);
        dac.Read(PixelMask).Should().Be(0x0F);
        dac.Write(ColorValue, 2);
        dac.Read(WriteAddress).Should().Be(0x20);
        dac.Write(ColorValue, 3);
        dac.Colors[0x20].Should().Be(0x010203);
    }

    /// <summary>
    ///  The pixel mask is ANDed with the pixel, not with the address of the registers.
    /// </summary>
    [TestMethod]
    public void MaskHidesBitsOfAPixel()
    {
        ImsG171 dac = Create();
        dac.PixelMask.Should().Be(0xFF);
        dac.Write(PixelMask, 0x0F);
        dac.Look(0x35).Should().Be(0x050607);
        dac.Write(ReadAddress, 0x35);
        Read(dac).Should().Equal(0x35, 0x36, 0x37);
    }

    /// <summary>
    ///  The chip knows which of the two addresses was written last.
    /// </summary>
    [TestMethod]
    public void LastAddressSetsTheDirection()
    {
        ImsG171 dac = new();
        dac.IsReading.Should().BeFalse();
        dac.Write(ReadAddress, 0);
        dac.IsReading.Should().BeTrue();
        dac.Read(ColorValue);
        dac.Write(PixelMask, 0);
        dac.IsReading.Should().BeTrue();
        dac.Write(WriteAddress, 0);
        dac.IsReading.Should().BeFalse();
    }

    // Color n is n, n + 1 and n + 2, of which the chip keeps six bits.
    private static ImsG171 Create()
    {
        ImsG171 dac = new();
        dac.Write(WriteAddress, 0);
        for (int color = 0; color < ImsG171.ColorCount; color++)
        {
            Write(dac, (byte)color, (byte)(color + 1), (byte)(color + 2));
        }

        return dac;
    }

    private static void Write(ImsG171 dac, byte red, byte green, byte blue)
    {
        dac.Write(ColorValue, red);
        dac.Write(ColorValue, green);
        dac.Write(ColorValue, blue);
    }

    private static byte[] Read(ImsG171 dac) => [dac.Read(ColorValue), dac.Read(ColorValue), dac.Read(ColorValue)];
}
