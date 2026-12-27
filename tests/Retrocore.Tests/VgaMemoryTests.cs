// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The VGA's sequencer and graphics controller, against IBM's <i>Personal System/2 Hardware Interface Technical
///  Reference</i>.
/// </summary>
[TestClass]
public class VgaMemoryTests
{
    private const uint Graphics = 0xA0000;

    // Plane 3's byte is the first two digits.
    private const uint Latched = 0xF0CCAA55;

    /// <summary>
    ///  Each write mode, function and mask makes what the manual says of the processor's byte and the latches.
    /// </summary>
    /// <param name="mode">The mode register.</param>
    /// <param name="set">The set/reset register.</param>
    /// <param name="enable">The enable set/reset register.</param>
    /// <param name="rotate">The data rotate register.</param>
    /// <param name="mask">The bit mask.</param>
    /// <param name="value">The processor's byte.</param>
    /// <param name="expected">The planes' bytes, plane 3's first.</param>
    [TestMethod]
    [DataRow(0, 0x0, 0x0, 0x00, 0xFF, 0x3C, 0x3C3C3C3Cu)]
    [DataRow(0, 0x0, 0x0, 0x03, 0xFF, 0xCA, 0x59595959u)]
    [DataRow(0, 0x0, 0x0, 0x00, 0x0F, 0x3C, 0xFCCCAC5Cu)]
    [DataRow(0, 0x5, 0x3, 0x00, 0xFF, 0x3C, 0x3C3C00FFu)]
    [DataRow(0, 0x0, 0x0, 0x08, 0xFF, 0x3C, 0x300C2814u)]
    [DataRow(0, 0x0, 0x0, 0x10, 0xFF, 0x3C, 0xFCFCBE7Du)]
    [DataRow(0, 0x0, 0x0, 0x18, 0xFF, 0x3C, 0xCCF09669u)]
    [DataRow(1, 0xF, 0xF, 0x18, 0x00, 0x3C, Latched)]
    [DataRow(2, 0x0, 0xF, 0x03, 0xFF, 0x05, 0x00FF00FFu)]
    [DataRow(2, 0x0, 0x0, 0x18, 0x0F, 0x03, 0xF0CCA55Au)]
    [DataRow(3, 0x5, 0x0, 0x00, 0xFF, 0x3C, 0xC0FC827Du)]
    [DataRow(3, 0x5, 0x0, 0x04, 0x0F, 0xC3, 0xF0CCA25Du)]
    [DataRow(3, 0x5, 0x0, 0x18, 0xFF, 0x3C, 0xF0F0AA69u)]
    public void WritesCombineWithTheLatches(
        int mode,
        int set,
        int enable,
        int rotate,
        int mask,
        int value,
        uint expected)
    {
        VgaMemory memory = Create();
        WritePlanes(memory, 0, Latched);
        memory.Read(Graphics);
        memory.WriteGraphics(0, (byte)set);
        memory.WriteGraphics(1, (byte)enable);
        memory.WriteGraphics(3, (byte)rotate);
        memory.WriteGraphics(5, (byte)mode);
        memory.WriteGraphics(8, (byte)mask);
        memory.Write(Graphics + 0x1234, (byte)value);
        memory.Fetch(0x1234).Should().Be(expected);
    }

    /// <summary>
    ///  The map mask picks the planes that a write reaches.
    /// </summary>
    [TestMethod]
    public void MapMaskPicksPlanes()
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(2, 0b0101);
        memory.Write(Graphics, 0x3C);
        memory.Fetch(0).Should().Be(0x003C003C);
    }

    /// <summary>
    ///  The processor reads a plane, or the pixels that have a color in the planes that count, as in Video Seven's
    ///  example of that.
    /// </summary>
    [TestMethod]
    public void ReadsGiveAPlaneOrACompare()
    {
        VgaMemory memory = Create();
        WritePlanes(memory, 0, Latched);
        byte[] planes = new byte[4];
        for (int plane = 0; plane < 4; plane++)
        {
            memory.WriteGraphics(4, (byte)plane);
            planes[plane] = memory.Read(Graphics);
        }

        planes.Should().Equal(0x55, 0xAA, 0xCC, 0xF0);

        // Bits 5 and 1 of the four planes, in that order, are 1010 and 0010.
        memory.WriteGraphics(5, 0x08);
        memory.WriteGraphics(2, 0b1010);
        memory.Read(Graphics).Should().Be(0b0010_0000);
        memory.WriteGraphics(7, 0b0111);
        memory.Read(Graphics).Should().Be(0b0010_0010);
        memory.WriteGraphics(7, 0);
        memory.Read(Graphics).Should().Be(0xFF, "no plane counts");
    }

    /// <summary>
    ///  A read that the debugger makes leaves the latches alone.
    /// </summary>
    [TestMethod]
    public void PeekLeavesTheLatches()
    {
        VgaMemory memory = Create();
        WritePlanes(memory, 0, Latched);
        WritePlanes(memory, 1, 0x01020304);
        memory.Read(Graphics);
        memory.Peek(Graphics + 1).Should().Be(0x04);
        memory.WriteGraphics(5, 1);
        memory.Write(Graphics + 2, 0);
        memory.Fetch(2).Should().Be(Latched);
    }

    /// <summary>
    ///  In chain 4, address bits 0 and 1 pick the plane for reads and writes, whatever the read map select register and
    ///  the odd/even bits say, and the map mask still counts.
    /// </summary>
    /// <param name="address">The processor's address.</param>
    /// <param name="plane">The plane.</param>
    /// <param name="cell">The address in it.</param>
    [TestMethod]
    [DataRow(0xA0000u, 0, 0x0000)]
    [DataRow(0xA0001u, 1, 0x0000)]
    [DataRow(0xA0006u, 2, 0x0004)]
    [DataRow(0xA3FFFu, 3, 0x3FFC)]
    [DataRow(0xA4000u, 0, 0x4001)]
    [DataRow(0xA8003u, 3, 0x8002)]
    [DataRow(0xAF9FFu, 3, 0xF9FF)]
    public void ChainFourPicksThePlaneByAddress(uint address, int plane, int cell)
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(4, 0x0A);
        memory.WriteGraphics(4, 2);
        memory.WriteGraphics(5, 0x10);
        memory.WriteGraphics(6, 0x07);
        memory.Write(address, 0x5A);
        memory.Fetch(cell).Should().Be(0x5Au << (plane * 8));
        memory.Read(address).Should().Be(0x5A);
        memory.Peek(address).Should().Be(0x5A);

        memory.WriteSequencer(2, (byte)~(1 << plane));
        memory.Write(address, 0xA5);
        memory.Read(address).Should().Be(0x5A);
    }

    /// <summary>
    ///  The CRT controller finds each byte of a 256-color picture where chain 4 put it, with the BIOS's values.
    /// </summary>
    [TestMethod]
    public void ChainFourIsWhatDoublewordsShow()
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(4, 0x0E);
        for (uint offset = 0; offset < 64_000; offset++) { memory.Write(Graphics + offset, Shade(offset)); }

        VgaCrtc crtc = VgaCrtcTests.Create("13");
        int wrong = 0;
        for (int line = 0; line < 400; line++)
        {
            crtc.Line.Should().Be(line);
            for (int cell = 0; cell < 80; cell++)
            {
                uint offset = (uint)(((line / 2) * 320) + (cell * 4));
                uint pixels = memory.Fetch(crtc.AddressAt(cell));
                for (uint pixel = 0; pixel < 4; pixel++)
                {
                    if ((byte)(pixels >> (int)(pixel * 8)) != Shade(offset + pixel)) { wrong++; }
                }
            }

            VgaCrtcTests.RunLine(crtc);
        }

        wrong.Should().Be(0);

        static byte Shade(uint offset) => (byte)((offset * 7) ^ (offset >> 8));
    }

    /// <summary>
    ///  Even addresses are plane 0's and odd ones plane 1's, and the bit that the choice leaves over comes from the
    ///  page bit, or from address bit 16 in the window of 128K.
    /// </summary>
    /// <param name="miscellaneous">The graphics controller's miscellaneous register.</param>
    /// <param name="isLowPage">The page bit.</param>
    /// <param name="address">The processor's address.</param>
    /// <param name="plane">The plane.</param>
    /// <param name="cell">The address in it.</param>
    [TestMethod]
    [DataRow(0x0E, true, 0xB8002u, 0, 0x0002)]
    [DataRow(0x0E, true, 0xB8003u, 1, 0x0002)]
    [DataRow(0x0E, false, 0xB8003u, 1, 0x0003)]
    [DataRow(0x0E, true, 0xBC002u, 0, 0x4002)]
    [DataRow(0x0A, true, 0xB0002u, 0, 0x0002)]
    [DataRow(0x06, true, 0xAC002u, 0, 0xC002)]
    [DataRow(0x02, false, 0xA0003u, 1, 0x0002)]
    [DataRow(0x02, true, 0xB0002u, 0, 0x0003)]
    [DataRow(0x0C, true, 0xB8003u, 1, 0x0003)]
    public void OddAndEvenAddressesChainThePlanes(
        int miscellaneous,
        bool isLowPage,
        uint address,
        int plane,
        int cell)
    {
        VgaMemory memory = Create();
        SetText(memory);
        memory.WriteGraphics(6, (byte)miscellaneous);
        memory.IsLowPage = isLowPage;
        memory.IsMapped(address).Should().BeTrue();
        memory.Write(address, 0x5A);
        memory.Peek(plane, cell).Should().Be(0x5A);
        memory.Read(address).Should().Be(0x5A);

        // The odd/even bit replaces only the low bit of the read map select register.
        memory.WriteGraphics(4, 2);
        memory.WriteSequencer(2, 0x0C);
        memory.Write(address, 0xA5);
        memory.Peek(plane + 2, cell).Should().Be(0xA5);
        memory.Read(address).Should().Be(0xA5);
    }

    /// <summary>
    ///  The miscellaneous register opens one of four windows.
    /// </summary>
    /// <param name="window">The memory map field.</param>
    /// <param name="first">The window's first address.</param>
    /// <param name="last">Its last.</param>
    [TestMethod]
    [DataRow(0, 0xA0000u, 0xBFFFFu)]
    [DataRow(1, 0xA0000u, 0xAFFFFu)]
    [DataRow(2, 0xB0000u, 0xB7FFFu)]
    [DataRow(3, 0xB8000u, 0xBFFFFu)]
    public void MemoryHasAWindow(int window, uint first, uint last)
    {
        VgaMemory memory = Create();
        memory.WriteGraphics(6, (byte)((window << 2) | 1));
        memory.IsMapped(first - 1).Should().BeFalse();
        memory.IsMapped(first).Should().BeTrue();
        memory.IsMapped(last).Should().BeTrue();
        memory.IsMapped(last + 1).Should().BeFalse();
    }

    /// <summary>
    ///  Without the extended memory bit a plane has the addresses of 16K.
    /// </summary>
    [TestMethod]
    public void ExtendedMemoryBitOpensThePlanes()
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(4, 0x04);
        memory.Write(Graphics + 0x4001, 0x5A);
        memory.Peek(0, 1).Should().Be(0x5A);
        memory.Fetch(0xC001).Should().Be(0x5A5A5A5A);
        memory.WriteSequencer(4, 0x06);
        memory.Write(Graphics + 0xC001, 0xA5);
        memory.Peek(0, 0xC001).Should().Be(0xA5);
        memory.Peek(0, 1).Should().Be(0x5A);
    }

    /// <summary>
    ///  The character map select register places two of eight fonts, and an attribute's bit 3 picks one of the two. It
    ///  works only with the extended memory bit.
    /// </summary>
    /// <param name="select">The register.</param>
    /// <param name="attribute">The attribute.</param>
    /// <param name="block">The 8K block of plane 2, from 0.</param>
    [TestMethod]
    [DataRow(0x00, 0x07, 0)]
    [DataRow(0x01, 0x07, 2)]
    [DataRow(0x02, 0x07, 4)]
    [DataRow(0x03, 0x07, 6)]
    [DataRow(0x10, 0x07, 1)]
    [DataRow(0x11, 0x07, 3)]
    [DataRow(0x12, 0x07, 5)]
    [DataRow(0x13, 0x07, 7)]
    [DataRow(0x13, 0x0F, 0)]
    [DataRow(0x04, 0x0F, 2)]
    [DataRow(0x08, 0x0F, 4)]
    [DataRow(0x0C, 0x0F, 6)]
    [DataRow(0x20, 0x0F, 1)]
    [DataRow(0x2C, 0x0F, 7)]
    [DataRow(0x2C, 0x07, 0)]
    public void CharacterMapsAreInPlaneTwo(int select, int attribute, int block)
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(2, 0x04);
        for (uint font = 0; font < 8; font++)
        {
            memory.Write(Graphics + (font * 0x2000) + (0x41 * 32) + 15, (byte)(0xF0 | font));
        }

        memory.WriteSequencer(3, (byte)select);
        memory.FetchFont(attribute, 0x41, 15).Should().Be((byte)(0xF0 | block));
        memory.WriteSequencer(4, 0x04);
        memory.FetchFont(attribute, 0x41, 15).Should().Be(0xF0);
    }

    /// <summary>
    ///  The registers read back the bits that they have, and an index with none reads <c>FFh</c>.
    /// </summary>
    [TestMethod]
    public void RegistersReadBack()
    {
        VgaMemory memory = new();
        for (int index = 0; index < 16; index++)
        {
            memory.WriteSequencer(index, 0xFF);
            memory.WriteGraphics(index, 0xFF);
        }

        Enumerable.Range(0, 7).Select(memory.ReadSequencer)
            .Should().Equal(0x03, 0x3D, 0x0F, 0x3F, 0x0E, 0xFF, 0xFF);

        Enumerable.Range(0, 10).Select(memory.ReadGraphics)
            .Should().Equal(0x0F, 0x0F, 0x0F, 0x1F, 0x03, 0x7B, 0x0F, 0x0F, 0xFF, 0xFF);

        memory.Sequencer.ToArray().Should().Equal(0x03, 0x3D, 0x0F, 0x3F, 0x0E);
        memory.Graphics[8].Should().Be(0xFF);
    }

    /// <summary>
    ///  The asynchronous reset clears the character map select register as it starts, and the synchronous one doesn't.
    /// </summary>
    [TestMethod]
    public void AsynchronousResetClearsTheCharacterMaps()
    {
        VgaMemory memory = Create();
        memory.WriteSequencer(3, 0x15);
        memory.WriteSequencer(0, 0x01);
        memory.ReadSequencer(3).Should().Be(0x15);
        memory.WriteSequencer(0, 0x00);
        memory.ReadSequencer(3).Should().Be(0x00);
        memory.WriteSequencer(3, 0x15);
        memory.WriteSequencer(0, 0x03);
        memory.ReadSequencer(3).Should().Be(0x15);
    }

    // Mode 12h, in which an address reaches the same one of all four planes.
    private static VgaMemory Create()
    {
        VgaMemory memory = new() { IsLowPage = true };
        byte[] sequencer = [0x03, 0x01, 0x0F, 0x00, 0x06];
        byte[] graphics = [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05, 0x0F, 0xFF];
        for (int index = 0; index < sequencer.Length; index++) { memory.WriteSequencer(index, sequencer[index]); }
        for (int index = 0; index < graphics.Length; index++) { memory.WriteGraphics(index, graphics[index]); }
        return memory;
    }

    private static void SetText(VgaMemory memory)
    {
        memory.WriteSequencer(2, 0x03);
        memory.WriteSequencer(4, 0x02);
        memory.WriteGraphics(5, 0x10);
        memory.WriteGraphics(6, 0x0E);
    }

    private static void WritePlanes(VgaMemory memory, uint address, uint planes)
    {
        for (int plane = 0; plane < 4; plane++)
        {
            memory.WriteSequencer(2, (byte)(1 << plane));
            memory.Write(Graphics + address, (byte)(planes >> (plane * 8)));
        }

        memory.WriteSequencer(2, 0x0F);
    }
}
