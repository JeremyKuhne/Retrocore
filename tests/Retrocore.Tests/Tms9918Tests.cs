// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMS9918A family's ports, screen modes, sprites, status and timing.
/// </summary>
[TestClass]
public class Tms9918Tests
{
    // The frame's border, and the line the picture starts on (NTSC).
    private const int Border = 12;
    private const int PictureTop = 40;

    /// <summary>
    ///  Two control bytes set the address; data writes step it, and a read returns the byte read ahead.
    /// </summary>
    [TestMethod]
    public void DataPortStepsTheAddressAndReadsAhead()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        SetWriteAddress(vdp, 0x1234);
        vdp.WriteData(0xAA);
        vdp.WriteData(0xBB);
        vdp.Memory[0x1234].Should().Be(0xAA);
        vdp.Memory[0x1235].Should().Be(0xBB);
        vdp.Address.Should().Be(0x1236);

        // A read address (bit 6 clear) reads the first byte ahead.
        vdp.WriteControl(0x34);
        vdp.WriteControl(0x12);
        vdp.ReadData().Should().Be(0xAA);
        vdp.ReadData().Should().Be(0xBB);

        // A write sets the read-ahead byte, as on the chip.
        SetWriteAddress(vdp, 0x0000);
        vdp.WriteData(0x5A);
        vdp.ReadData().Should().Be(0x5A);
    }

    /// <summary>
    ///  The address wraps at 16 KB.
    /// </summary>
    [TestMethod]
    public void AddressWrapsAt16K()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        SetWriteAddress(vdp, 0x3FFF);
        vdp.WriteData(1);
        vdp.WriteData(2);
        vdp.Memory[0x3FFF].Should().Be(1);
        vdp.Memory[0].Should().Be(2);
    }

    /// <summary>
    ///  A second byte with bit 7 set writes the first to a register, keeping the bits the register has.
    /// </summary>
    [TestMethod]
    public void RegisterWritesKeepTheirBits()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 0, 0xFF);
        WriteRegister(vdp, 1, 0xFF);
        WriteRegister(vdp, 2, 0xFF);
        WriteRegister(vdp, 4, 0xFF);
        WriteRegister(vdp, 5, 0xFF);
        WriteRegister(vdp, 6, 0xFF);
        WriteRegister(vdp, 7, 0xC5);
        vdp.Registers.ToArray().Should().Equal(0x03, 0xFB, 0x0F, 0x00, 0x07, 0x7F, 0x07, 0xC5);
    }

    /// <summary>
    ///  A data access or a status read between control bytes makes the next byte a first byte again.
    /// </summary>
    [TestMethod]
    public void DataAccessResetsTheControlByteCount()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        vdp.WriteControl(0x12);
        vdp.ReadStatus();
        vdp.WriteControl(0x34);
        vdp.WriteControl(0x47);
        vdp.Address.Should().Be(0x0734);

        vdp.WriteControl(0x99);
        vdp.WriteData(0);
        vdp.WriteControl(0x00);
        vdp.WriteControl(0x40);
        vdp.Address.Should().Be(0x0000);
    }

    /// <summary>
    ///  The frame flag sets as the beam reaches the picture's first dot on the second line after the picture, and INT
    ///  follows it while register 1 enables it; reading the status clears it.
    /// </summary>
    [TestMethod]
    public void FrameFlagSetsAfterThePictureAndStatusReadClearsIt()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        vdp.Reset();
        vdp.Line.Should().Be(0, "reset puts the beam at the frame's first line");
        WriteRegister(vdp, 1, 0x40);
        Load(vdp, 0x0000, 208);         // No sprites (the attribute table is at $0000).
        int flagLine = PictureTop + 193;
        int drawClock = 37 * Tms9918.ClocksPerDot;
        vdp.Run((flagLine * Tms9918.ClocksPerLine) + drawClock - 1);
        vdp.Status.Should().Be(0);
        vdp.Run(1);
        (vdp.Status & 0x80).Should().Be(0x80);
        vdp.InterruptRequest.Should().BeFalse();

        WriteRegister(vdp, 1, 0x60);
        vdp.InterruptRequest.Should().BeTrue();
        WriteRegister(vdp, 1, 0x40);
        vdp.InterruptRequest.Should().BeFalse();
        (vdp.Status & 0x80).Should().Be(0x80);
        WriteRegister(vdp, 1, 0x60);
        vdp.InterruptRequest.Should().BeTrue();
        (vdp.ReadStatus() & 0x80).Should().Be(0x80);
        vdp.InterruptRequest.Should().BeFalse();
        (vdp.Status & 0x80).Should().Be(0);
    }

    /// <summary>
    ///  The draw deadline samples VRAM at clock 74, even after a reset before line end.
    /// </summary>
    [TestMethod]
    public void ALineSamplesItsPatternAtTheDrawClock()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        vdp.Run(74);
        vdp.Reset();
        WriteRegister(vdp, 1, 0x40);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 3, 0x80);
        WriteRegister(vdp, 5, 0x36);
        Load(vdp, 0x1B00, 208);
        Load(vdp, 0x2000, 0xF4);

        vdp.Run((PictureTop * Tms9918.ClocksPerLine) + 73);
        Picture(vdp, 0, 0).Should().Be(0);
        vdp.Run(-1);
        Load(vdp, 0x0000, 0x80, 0x01);
        vdp.Run(1);
        Picture(vdp, 0, 0).Should().Be(15);
        Load(vdp, 0x0000, 0x00);

        vdp.Run(Tms9918.ClocksPerLine - 74);
        vdp.Line.Should().Be(PictureTop + 1);
        vdp.LineClock.Should().Be(0);
        vdp.Run(74);
        Picture(vdp, 0, 0).Should().Be(15);
        Picture(vdp, 7, 1).Should().Be(15);
    }

    /// <summary>
    ///  The 9929A has 313 lines a frame, the others 262; at power-on the beam starts at the line after the frame shown,
    ///  as MAME's screen does.
    /// </summary>
    [TestMethod]
    public void FrameLengthFollowsTheModel()
    {
        new Tms9918(Tms9918Model.Tms9918A).ClocksPerFrame.Should().Be(262 * 684);
        new Tms9918(Tms9918Model.Tms9928A).ClocksPerFrame.Should().Be(262 * 684);
        new Tms9918(Tms9918Model.Tms9929A).ClocksPerFrame.Should().Be(313 * 684);
        new Tms9918(Tms9918Model.Tms9928A).CyclesPerFrame.Should().Be(59_736);
        new Tms9918(Tms9918Model.Tms9929A).CyclesPerFrame.Should().Be(71_364);

        new Tms9918(Tms9918Model.Tms9928A).Line.Should().Be(40 + 192 + 12);
        Tms9918 vdp = new(Tms9918Model.Tms9929A);
        vdp.Line.Should().Be(64 + 192 + 12);
        vdp.LineClock.Should().Be(0);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.Frames.Should().Be(1UL);
        vdp.Line.Should().Be(64 + 192 + 12);
    }

    /// <summary>
    ///  With the screen off the whole frame is the backdrop.
    /// </summary>
    [TestMethod]
    public void BlankScreenShowsTheBackdrop()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 7, 0x04);
        vdp.Run(vdp.ClocksPerFrame);
        for (int y = 0; y < vdp.Height; y += 7)
        {
            for (int x = 0; x < vdp.Width; x += 5)
            {
                vdp.ScannedColour(x, y).Should().Be(4);
            }
        }
    }

    /// <summary>
    ///  Graphics I: a name picks an 8 × 8 pattern, and every eight names share a colour byte; colour 0 shows the
    ///  backdrop.
    /// </summary>
    [TestMethod]
    public void GraphicsOneDrawsPatternsInTheirGroupsColours()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 1, 0x40);
        WriteRegister(vdp, 2, 0x06);    // Names at $1800.
        WriteRegister(vdp, 3, 0x80);    // Colours at $2000.
        WriteRegister(vdp, 4, 0x00);    // Patterns at $0000.
        WriteRegister(vdp, 5, 0x36);    // Sprites at $1B00.
        WriteRegister(vdp, 7, 0x01);    // Black backdrop.
        Load(vdp, 0x1B00, 208);         // No sprites.

        // Name 9 in the top left: pattern rows $F0; group 1 (names 8-15) white on transparent.
        Load(vdp, 0x1800, 9);
        Load(vdp, 0x0048, 0xF0, 0xF0, 0xF0, 0xF0, 0xF0, 0xF0, 0xF0, 0xF0);
        Load(vdp, 0x2001, 0xF0);

        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 0, 0).Should().Be(15);
        Picture(vdp, 3, 7).Should().Be(15);
        Picture(vdp, 4, 0).Should().Be(1);
        Picture(vdp, -1, 0).Should().Be(1);
    }

    /// <summary>
    ///  Graphics II: each third of the screen has its own 256 patterns and colours, one colour byte a pattern row.
    /// </summary>
    [TestMethod]
    public void GraphicsTwoGivesEachThirdItsOwnPatternsAndColours()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 0, 0x02);
        WriteRegister(vdp, 1, 0x40);
        WriteRegister(vdp, 2, 0x06);    // Names at $1800.
        WriteRegister(vdp, 3, 0xFF);    // Colours at $2000, unmasked.
        WriteRegister(vdp, 4, 0x03);    // Patterns at $0000, unmasked.
        WriteRegister(vdp, 5, 0x36);
        WriteRegister(vdp, 7, 0x01);
        Load(vdp, 0x1B00, 208);

        // Name 0 at the top left of the first and second thirds; the second third's pattern 0 is at $0800.
        Load(vdp, 0x0000, 0xFF);
        Load(vdp, 0x2000, 0x40);        // Dark blue.
        Load(vdp, 0x0800, 0xFF);
        Load(vdp, 0x2800, 0x60);        // Dark red.
        Load(vdp, 0x0801, 0x00);
        Load(vdp, 0x2801, 0x0C);        // Dark green background.

        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 0, 0).Should().Be(4);
        Picture(vdp, 0, 64).Should().Be(6);
        Picture(vdp, 0, 65).Should().Be(12);
    }

    /// <summary>
    ///  The first TMS9918 has no Graphics II: with M3 set it goes on in Graphics I, a colour for each eight patterns.
    /// </summary>
    /// <param name="model">The chip.</param>
    /// <param name="colour">The colour of the pattern's second row.</param>
    [TestMethod]
    [DataRow(Tms9918Model.Tms9918, 4)]
    [DataRow(Tms9918Model.Tms9918A, 6)]
    public void TheFirstChipHasNoGraphicsTwo(Tms9918Model model, int colour)
    {
        Tms9918 vdp = new(model);
        WriteRegister(vdp, 0, 0x02);
        WriteRegister(vdp, 1, 0x40);
        WriteRegister(vdp, 2, 0x06);    // Names at $1800.
        WriteRegister(vdp, 3, 0x80);    // Colours at $2000.
        WriteRegister(vdp, 4, 0x00);    // Patterns at $0000.
        WriteRegister(vdp, 5, 0x36);
        Load(vdp, 0x1B00, 208);
        Load(vdp, 0x0000, 0xFF, 0xFF);

        // Graphics I's colour for the pattern's group, dark blue, is Graphics II's for its first row, and the next byte,
        // dark red, is for its second.
        Load(vdp, 0x2000, 0x40, 0x60);
        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 0, 0).Should().Be(4);
        Picture(vdp, 0, 1).Should().Be(colour);
    }

    /// <summary>
    ///  Graphics II's register 3 and 4 low bits mask the character's index into the tables.
    /// </summary>
    [TestMethod]
    public void GraphicsTwoMasksTheTableIndex()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 0, 0x02);
        WriteRegister(vdp, 1, 0x40);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 3, 0x9F);    // Colours at $2000, one 256-character table for every third.
        WriteRegister(vdp, 4, 0x00);    // Patterns at $0000, one table for every third.
        WriteRegister(vdp, 5, 0x36);
        WriteRegister(vdp, 7, 0x01);
        Load(vdp, 0x1B00, 208);

        Load(vdp, 0x0000, 0xFF);
        Load(vdp, 0x2000, 0x40);
        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 0, 0).Should().Be(4);
        Picture(vdp, 0, 64).Should().Be(4);
        Picture(vdp, 0, 128).Should().Be(4);
    }

    /// <summary>
    ///  Text: 40 columns of six dots in the text colour, after six dots of backdrop.
    /// </summary>
    [TestMethod]
    public void TextDrawsFortyColumnsOfSixDots()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 1, 0x50);
        WriteRegister(vdp, 2, 0x02);    // Names at $0800.
        WriteRegister(vdp, 4, 0x00);
        WriteRegister(vdp, 7, 0xF4);    // White on dark blue.
        Load(vdp, 0x0800, 1, 1);
        Load(vdp, 0x0008, 0b1010_1100);
        Load(vdp, 0x0800 + 39, 2);
        Load(vdp, 0x0010, 0b0000_0111);

        vdp.Run(vdp.ClocksPerFrame);
        int[] dots = Enumerable.Range(0, 18).Select(x => Picture(vdp, x, 0)).ToArray();
        dots.Should().Equal(4, 4, 4, 4, 4, 4, 15, 4, 15, 4, 15, 15, 15, 4, 15, 4, 15, 15);
        int[] lastDots = Enumerable.Range(240, 16).Select(x => Picture(vdp, x, 0)).ToArray();
        lastDots.Should().Equal(4, 4, 4, 4, 4, 15, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4);
    }

    /// <summary>
    ///  Multicolor: each name's pattern bytes are 4 × 4 blocks of two colours, a byte every four lines.
    /// </summary>
    [TestMethod]
    public void MulticolorDrawsBlocks()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 1, 0x48);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 4, 0x00);
        WriteRegister(vdp, 5, 0x36);
        WriteRegister(vdp, 7, 0x01);
        Load(vdp, 0x1B00, 208);
        Load(vdp, 0x1800, 2);
        Load(vdp, 0x0010, 0x6C, 0xA3);

        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 0, 0).Should().Be(6);
        Picture(vdp, 4, 3).Should().Be(12);
        Picture(vdp, 0, 4).Should().Be(10);
        Picture(vdp, 7, 7).Should().Be(3);
    }

    /// <summary>
    ///  A sprite at Y 255 starts on the picture's first line; 16 × 16 sprites use four patterns from the name with
    ///  its low two bits clear, the right half 16 bytes on; magnified sprites double each dot; the early clock bit
    ///  moves a sprite 32 dots left.
    /// </summary>
    [TestMethod]
    public void SpritesSizesMagnificationAndEarlyClock()
    {
        Tms9918 vdp = SpriteScreen(registerOne: 0x42);
        Load(vdp, 0x3820, Enumerable.Repeat((byte)0x80, 16).ToArray());
        Load(vdp, 0x3830, Enumerable.Repeat((byte)0x01, 16).ToArray());
        Load(vdp, 0x1B00, 255, 10, 5, 0x06, 208);

        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 10, 0).Should().Be(6);
        Picture(vdp, 11, 0).Should().Be(1);
        Picture(vdp, 18, 0).Should().Be(1);
        Picture(vdp, 25, 15).Should().Be(6);
        Picture(vdp, 10, 16).Should().Be(1);

        vdp = SpriteScreen(registerOne: 0x41);
        Load(vdp, 0x3800, 0xC0, 0xC0);
        Load(vdp, 0x1B00, 255, 40, 0, 0x86, 208);
        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 8, 0).Should().Be(6);
        Picture(vdp, 11, 3).Should().Be(6);
        Picture(vdp, 12, 0).Should().Be(1);
        Picture(vdp, 8, 4).Should().Be(1);
    }

    /// <summary>
    ///  Only four sprites show on a line; the fifth sets bit 6 and its number in the status, and the earlier sprite of
    ///  two wins a dot.
    /// </summary>
    [TestMethod]
    public void FifthSpriteIsFlaggedAndNotDrawn()
    {
        Tms9918 vdp = SpriteScreen(registerOne: 0x40);
        Load(vdp, 0x3800, 0xFF);
        Load(vdp, 0x1B00,
            255, 0, 0, 0x02,
            255, 4, 0, 0x04,
            255, 20, 0, 0x06,
            255, 30, 0, 0x08,
            255, 40, 0, 0x0A,
            208);

        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 4, 0).Should().Be(2);
        Picture(vdp, 8, 0).Should().Be(4);
        Picture(vdp, 40, 0).Should().Be(1);
        byte status = vdp.ReadStatus();
        (status & 0x40).Should().Be(0x40);
        (status & 0x1F).Should().Be(4);
        (status & 0x20).Should().Be(0x20);
    }

    /// <summary>
    ///  Sprites that touch set the coincidence flag even where their colour is transparent; Y 208 ends the list.
    /// </summary>
    [TestMethod]
    public void CoincidenceCountsTransparentSprites()
    {
        Tms9918 vdp = SpriteScreen(registerOne: 0x40);
        Load(vdp, 0x3800, 0x80);
        Load(vdp, 0x1B00, 255, 50, 0, 0x00, 255, 50, 0, 0x00, 208);
        vdp.Run(vdp.ClocksPerFrame);
        Picture(vdp, 50, 0).Should().Be(1);
        byte status = vdp.ReadStatus();
        (status & 0x20).Should().Be(0x20);
        (status & 0x1F).Should().Be(2);

        vdp = SpriteScreen(registerOne: 0x40);
        Load(vdp, 0x3800, 0x80);
        Load(vdp, 0x1B00, 255, 50, 0, 0x02, 208, 50, 0, 0x04);
        vdp.Run(vdp.ClocksPerFrame);
        (vdp.ReadStatus() & 0x20).Should().Be(0);
    }

    /// <summary>
    ///  A frame drawn from memory as it is now matches the frame the beam scanned when nothing changed.
    /// </summary>
    [TestMethod]
    public void RenderFromMemoryMatchesTheScannedFrame()
    {
        Tms9918 vdp = SpriteScreen(registerOne: 0x42);
        Load(vdp, 0x3800, Enumerable.Range(0, 64).Select(i => (byte)(i * 37)).ToArray());
        Load(vdp, 0x1800, Enumerable.Range(0, 768).Select(i => (byte)i).ToArray());
        Load(vdp, 0x0000, Enumerable.Range(0, 2048).Select(i => (byte)(i * 13)).ToArray());
        Load(vdp, 0x2000, Enumerable.Range(0, 32).Select(i => (byte)(i * 29)).ToArray());
        Load(vdp, 0x1B00, 20, 30, 0, 0x07, 100, 200, 4, 0x8D, 208);
        vdp.Run(vdp.ClocksPerFrame);

        byte[] scanned = new byte[vdp.Width * vdp.Height * 4];
        byte[] current = new byte[scanned.Length];
        vdp.Render(scanned, scanned: true);
        vdp.Render(current, scanned: false);
        current.Should().Equal(scanned);
    }

    /// <summary>
    ///  Rendering writes exact RGBA bytes for every palette entry (even into an unaligned span), leaves status flags
    ///  untouched when rendering directly from memory, and allocates zero managed bytes in both modes.
    /// </summary>
    [TestMethod]
    public void RenderWritesExactRgbaAndAllocatesNothing()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 1, 0x48);    // Multicolor, screen on.
        WriteRegister(vdp, 2, 0x06);    // Names at $1800.
        WriteRegister(vdp, 4, 0x00);    // Patterns at $0000.
        WriteRegister(vdp, 5, 0x36);    // Sprites at $1B00.
        WriteRegister(vdp, 6, 0x07);    // Sprite patterns at $3800.
        WriteRegister(vdp, 7, 0x04);    // Dark blue backdrop (colour 0 -> 4).

        // Place 8 multicolor tiles across row 0 showing colours 0..15 in 4-dot columns.
        for (int tile = 0; tile < 8; tile++)
        {
            Load(vdp, 0x1800 + tile, (byte)tile);
            Load(vdp, tile * 8, (byte)(((tile * 2) << 4) | ((tile * 2) + 1)));
        }

        // Five touching sprites on line 20 that would set fifth-sprite and coincidence if status were updated.
        Load(vdp, 0x3800, 0xFF);
        Load(
            vdp,
            0x1B00,
            19, 0, 0, 0x02,
            19, 0, 0, 0x03,
            19, 0, 0, 0x05,
            19, 0, 0, 0x06,
            19, 0, 0, 0x08,
            208);

        int byteLength = vdp.Width * vdp.Height * 4;
        byte[] direct = new byte[byteLength];
        vdp.Render(direct, scanned: false);
        vdp.Status.Should().Be(0, "unscanned rendering must not alter VDP status flags");

        vdp.Run(vdp.ClocksPerFrame);
        (vdp.Status & 0x60).Should().Be(0x60, "beam scanning records coincidence and fifth-sprite");

        byte[] unalignedBacking = new byte[byteLength + 1];
        Span<byte> unaligned = unalignedBacking.AsSpan(1, byteLength);
        vdp.Render(unaligned, scanned: true);
        unaligned.ToArray().Should().Equal(direct);
        unaligned.Clear();
        vdp.Render(unaligned, scanned: false);
        unaligned.ToArray().Should().Equal(direct);

        for (int colour = 0; colour < 16; colour++)
        {
            int expectedColour = colour == 0 ? 4 : colour;
            uint rgb = Tms9918.Rgb(expectedColour);
            int x = Border + (colour * 4);
            int offset = ((Border * vdp.Width) + x) * 4;
            direct[offset].Should().Be((byte)(rgb >> 16));
            direct[offset + 1].Should().Be((byte)(rgb >> 8));
            direct[offset + 2].Should().Be((byte)rgb);
            direct[offset + 3].Should().Be(0xFF);
        }

        void RenderBoth()
        {
            vdp.Render(direct, scanned: true);
            vdp.Render(direct, scanned: false);
        }

        RenderBoth();
        Allocations.During(RenderBoth).Should().Be(0);
    }

    private static Tms9918 SpriteScreen(byte registerOne)
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 1, registerOne);
        WriteRegister(vdp, 2, 0x06);    // Names at $1800, all 0.
        WriteRegister(vdp, 3, 0x80);    // Colours at $2000, all transparent.
        WriteRegister(vdp, 4, 0x00);
        WriteRegister(vdp, 5, 0x36);    // Sprite attributes at $1B00.
        WriteRegister(vdp, 6, 0x07);    // Sprite patterns at $3800.
        WriteRegister(vdp, 7, 0x01);
        return vdp;
    }

    // The colour of a dot of the picture, from its top left; negative or past 255 reach into the border.
    private static int Picture(Tms9918 vdp, int x, int y) => vdp.ScannedColour(x + Border, y + Border);

    private static void SetWriteAddress(Tms9918 vdp, int address)
    {
        vdp.WriteControl((byte)address);
        vdp.WriteControl((byte)(0x40 | (address >> 8)));
    }

    private static void WriteRegister(Tms9918 vdp, int register, byte value)
    {
        vdp.WriteControl(value);
        vdp.WriteControl((byte)(0x80 | register));
    }

    private static void Load(Tms9918 vdp, int address, params byte[] bytes)
    {
        SetWriteAddress(vdp, address);
        foreach (byte value in bytes) { vdp.WriteData(value); }
    }
}
