// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 8563 VDC's RAM access against the <em>Commodore 128 Programmer's Reference Guide</em>'s chapter 10: the
///  update address, the data register, block write and block copy.
/// </summary>
[TestClass]
public class C128VdcTests
{
    /// <summary>
    ///  Writing R31 stores at R18/R19 and steps the address; reading R31 returns the location and steps it too.
    /// </summary>
    [TestMethod]
    public void TheDataRegisterStepsTheUpdateAddress()
    {
        C128Vdc vdc = new();
        SetRegister(vdc, 18, 0x12);
        SetRegister(vdc, 19, 0x34);
        SetRegister(vdc, 31, 0xAA);
        SetRegister(vdc, 31, 0xBB);
        Assert.AreEqual(0xAA, vdc.Ram[0x1234]);
        Assert.AreEqual(0xBB, vdc.Ram[0x1235]);
        Assert.AreEqual(0x1236, vdc.UpdateAddress);

        SetRegister(vdc, 18, 0x12);
        SetRegister(vdc, 19, 0x34);
        Assert.AreEqual(0xAA, GetRegister(vdc, 31));
        Assert.AreEqual(0xBB, GetRegister(vdc, 31));
        Assert.AreEqual(0x1236, vdc.UpdateAddress);
        Assert.AreEqual(0x80, vdc.Read(0) & 0x80);
    }

    /// <summary>
    ///  A block write repeats R31's byte over R30's count after the write of R31 itself, leaving R18/R19 past the
    ///  last location written (the guide: "one write cycle will follow the initial write of data to R31").
    /// </summary>
    [TestMethod]
    public void BlockWriteFillsAfterTheFirstWrite()
    {
        C128Vdc vdc = new();
        SetRegister(vdc, 18, 0x00);
        SetRegister(vdc, 19, 0x10);
        SetRegister(vdc, 31, 0x20);
        SetRegister(vdc, 24, 0x00);
        SetRegister(vdc, 30, 9);
        for (int address = 0x10; address < 0x1A; address++)
        {
            Assert.AreEqual(0x20, vdc.Ram[address]);
        }

        Assert.AreEqual(0, vdc.Ram[0x1A]);
        Assert.AreEqual(0x1A, vdc.UpdateAddress);
    }

    /// <summary>
    ///  A block copy, R24 bit 7 set, copies R30's count of locations from R32/R33 to R18/R19.
    /// </summary>
    [TestMethod]
    public void BlockCopyCopiesFromTheSource()
    {
        C128Vdc vdc = new();
        for (int i = 0; i < 4; i++)
        {
            vdc.Ram[0x2000 + i] = (byte)(i + 1);
        }

        SetRegister(vdc, 18, 0x30);
        SetRegister(vdc, 19, 0x00);
        SetRegister(vdc, 24, 0x80);
        SetRegister(vdc, 32, 0x20);
        SetRegister(vdc, 33, 0x00);
        SetRegister(vdc, 30, 4);
        CollectionAssert.AreEqual(new byte[] { 1, 2, 3, 4, 0 }, vdc.Ram.Slice(0x3000, 5).ToArray());
        Assert.AreEqual(0x3004, vdc.UpdateAddress);
    }

    /// <summary>
    ///  R0, R22 and R25 change a line's length at once, and R4, R5, R6 and R9 the frame's as the scan comes to them.
    /// </summary>
    [TestMethod]
    public void TimingRegisterUpdatesAdjustVerticalBlankAndFrameCount()
    {
        // Use cpuHertz = 16_000_000 so each Tick() advances exactly 1 dot.
        C128Vdc vdc = new(cpuHertz: 16_000_000);
        SetRegister(vdc, 0, 3);     // 4 characters/line
        SetRegister(vdc, 22, 0x78); // 8 dots/character -> 32 dots/line
        SetRegister(vdc, 9, 1);     // 2 scan lines/row
        SetRegister(vdc, 6, 1);     // 1 displayed row -> 2 displayed lines (64 dots)
        SetRegister(vdc, 4, 1);     // 2 total rows -> 4 lines
        SetRegister(vdc, 5, 1);     // +1 fine adjust line -> 5 frame lines (160 dots)

        // The first line started before R9 was set, so its row has only that line: 128 dots in all.
        for (int dot = 0; dot < 127; dot++) { vdc.Tick(); }
        Assert.AreEqual(0L, vdc.Frames);
        vdc.Tick();
        Assert.AreEqual(1L, vdc.Frames);

        for (int dot = 0; dot < 63; dot++) { vdc.Tick(); }
        Assert.IsFalse(vdc.VerticalBlank);
        vdc.Tick();
        Assert.IsTrue(vdc.VerticalBlank);

        for (int dot = 0; dot < 95; dot++) { vdc.Tick(); }
        Assert.AreEqual(1L, vdc.Frames);
        vdc.Tick();
        Assert.AreEqual(2L, vdc.Frames);
        Assert.IsFalse(vdc.VerticalBlank);

        // Enable pixel double-width (R25 bit 4): CharacterPixels = 7, PixelDots = 2 -> 14 dots/char * 4 = 56 dots/line.
        SetRegister(vdc, 25, 0x10);
        for (int dot = 0; dot < (56 * 5) - 1; dot++) { vdc.Tick(); }
        Assert.AreEqual(2L, vdc.Frames);
        vdc.Tick();
        Assert.AreEqual(3L, vdc.Frames);
    }

    private static void SetRegister(C128Vdc vdc, int register, byte value)
    {
        vdc.Write(0, (byte)register);
        vdc.Write(1, value);
    }

    private static byte GetRegister(C128Vdc vdc, int register)
    {
        vdc.Write(0, (byte)register);
        return vdc.Read(1);
    }
}
