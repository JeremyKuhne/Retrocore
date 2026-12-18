// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 8563 VDC's display against the guide's chapter 10: pointers from R12/R13, attributes from R20/R21, the
///  character set at R28(7-5), the attribute bits and the cursor.
/// </summary>
[TestClass]
public class C128VdcDisplayTests
{
    private const int Foreground = 0x0F;
    private const int Background = 0x01;

    /// <summary>
    ///  A character's scan lines come from its 16 bytes in the set, in the attribute's foreground over R26's
    ///  background.
    /// </summary>
    [TestMethod]
    public void ACharacterDrawsFromTheSet()
    {
        C128Vdc vdc = TwoByOne();
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b1010_0001), pixels[0..8]);
        CollectionAssert.AreEqual(Row(0b0000_0000), pixels[(1 * 16)..((1 * 16) + 8)]);
    }

    /// <summary>
    ///  Bit 6 reverses a character; bit 5 underlines it on R29's scan line; bit 7 takes the alternate 256 characters.
    /// </summary>
    [TestMethod]
    public void AttributesReverseUnderlineAndSwitchSets()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 29, 1);
        vdc.Ram[0x0800] = 0x40 | Foreground;
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0101_1110), pixels[0..8]);

        vdc.Ram[0x0800] = 0x20 | Foreground;
        pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b1111_1111), pixels[16..24]);

        vdc.Ram[0x0800] = 0x80 | Foreground;
        vdc.Ram[0x2000 + ((256 + 1) * 16)] = 0b0011_0000;
        pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0011_0000), pixels[0..8]);
    }

    /// <summary>
    ///  A solid cursor (R10 bits 6-5 = 00) at R14/R15 reverses scan lines R10(4-0) up to R11(4-0).
    /// </summary>
    [TestMethod]
    public void TheCursorReversesItsScanLines()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 10, 0x00);
        SetRegister(vdc, 11, 1);
        SetRegister(vdc, 14, 0x00);
        SetRegister(vdc, 15, 0x00);
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0101_1110), pixels[0..8]);
        CollectionAssert.AreEqual(Row(0b0000_0000), pixels[16..24]);
    }

    /// <summary>
    ///  The screen as text reads the pointers as screen codes.
    /// </summary>
    [TestMethod]
    public void TheTextIsThePointers()
    {
        C128Vdc vdc = TwoByOne();
        vdc.Ram[0x0001] = 0x20;
        CollectionAssert.AreEqual(new[] { "A " }, vdc.ReadTextScreen());
    }

    /// <summary>
    ///  In bitmap mode each scan line's bytes are dots, in the cell attribute's foreground (bits 0-3) and background
    ///  (bits 4-7), with no reverse (the guide's bitmap R12/R13 entry).
    /// </summary>
    [TestMethod]
    public void BitmapCellsTakeBothColoursFromTheAttribute()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 25, 0xC0);
        vdc.Ram[0x0000] = 0b1100_0011;
        vdc.Ram[0x0002] = 0b0000_1111;
        vdc.Ram[0x0800] = 0x42;
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(new byte[] { 2, 2, 4, 4, 4, 4, 2, 2 }, pixels[0..8]);
        CollectionAssert.AreEqual(new byte[] { 4, 4, 4, 4, 2, 2, 2, 2 }, pixels[16..24]);
    }

    // Two characters on one row: pointers at $0000 (A, then 0), attributes at $0800, the set at $2000, eight scan
    // lines, no cursor; A's first scan line is 1010 0001.
    private static C128Vdc TwoByOne()
    {
        C128Vdc vdc = new();
        SetRegister(vdc, 1, 2);
        SetRegister(vdc, 6, 1);
        SetRegister(vdc, 9, 7);
        SetRegister(vdc, 10, 0x20);
        SetRegister(vdc, 12, 0x00);
        SetRegister(vdc, 13, 0x00);
        SetRegister(vdc, 20, 0x08);
        SetRegister(vdc, 21, 0x00);
        SetRegister(vdc, 22, 0x78);
        SetRegister(vdc, 23, 7);
        SetRegister(vdc, 25, 0x40);
        SetRegister(vdc, 26, Background);
        SetRegister(vdc, 28, 0x20);
        vdc.Ram[0x0000] = 1;
        vdc.Ram[0x0800] = Foreground;
        vdc.Ram[0x0801] = Foreground;
        vdc.Ram[0x2000 + 16] = 0b1010_0001;
        return vdc;
    }

    private static byte[] Render(C128Vdc vdc)
    {
        byte[] pixels = new byte[vdc.Width * vdc.Height];
        vdc.Render(pixels);
        return pixels;
    }

    private static byte[] Row(int bits)
    {
        byte[] row = new byte[8];
        for (int dot = 0; dot < 8; dot++)
        {
            row[dot] = (byte)((bits & (0x80 >> dot)) != 0 ? Foreground : Background);
        }

        return row;
    }

    private static void SetRegister(C128Vdc vdc, int register, int value)
    {
        vdc.Write(0, (byte)register);
        vdc.Write(1, (byte)value);
    }
}
