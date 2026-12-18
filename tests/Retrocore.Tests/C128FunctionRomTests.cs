// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The function ROM sockets on the bus, as the MMU's configuration register maps them (the guide's chapter 13,
///  figure 13-5), on blank system ROMs.
/// </summary>
[TestClass]
public class C128FunctionRomTests
{
    /// <summary>
    ///  A 32K ROM's halves are at <c>$8000</c> and <c>$C000</c> when the configuration selects the socket, internal
    ///  (<c>%01</c>) or external (<c>%10</c>), and an empty socket reads as an open bus.
    /// </summary>
    /// <param name="external">Whether the ROM is in the expansion port.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TheSocketsHalvesAreTheLowAndHighSpaces(bool external)
    {
        C128Bus bus = Bus();
        bus.InsertFunctionRom(external, Rom(0x8000));
        int bits = external ? 2 : 1;
        int configuration = (bits << 2) | (bits << 4) | C128Pla.NoIo;
        bus.Mmu.WriteHigh(0, (byte)configuration);
        Assert.AreEqual(0x00, bus.ReadMemory(0x8000));
        Assert.AreEqual(0x3F, bus.ReadMemory(0xBFFF));
        Assert.AreEqual(0x40, bus.ReadMemory(0xC000));
        Assert.AreEqual(0x50, bus.ReadMemory(0xD000));

        int other = external ? 1 : 2;
        bus.Mmu.WriteHigh(0, (byte)((other << 2) | (other << 4) | C128Pla.NoIo));
        Assert.AreEqual(0xFF, bus.ReadMemory(0x8000), "The other socket is empty.");
    }

    /// <summary>
    ///  A 16K cartridge ROM is only the low space's; the high space reads as an open bus.
    /// </summary>
    [TestMethod]
    public void A16KCartridgeIsOnlyTheLowSpace()
    {
        C128Bus bus = Bus();
        bus.InsertFunctionRom(external: true, Rom(0x4000));
        bus.Mmu.WriteHigh(0, 0x28);
        Assert.AreEqual(0x01, bus.ReadMemory(0x8100));
        Assert.AreEqual(0xFF, bus.ReadMemory(0xC000));
    }

    /// <summary>
    ///  With the I/O selected, it covers <c>$D000-$DFFF</c> of the high space; a write to the ROM reaches the RAM under
    ///  it; and emptying the socket leaves an open bus.
    /// </summary>
    [TestMethod]
    public void TheIoCoversTheRomAndWritesReachRam()
    {
        C128Bus bus = Bus();
        bus.InsertFunctionRom(external: false, Rom(0x8000));
        bus.Mmu.WriteHigh(0, 0x14);
        Assert.AreEqual(bus.ReadIo(0x500, sideEffects: false), bus.ReadMemory(0xD500));
        bus.WriteMemory(0x8000, 0x99);
        Assert.AreEqual(0x99, bus.Ram[0x8000]);
        Assert.AreEqual(0x00, bus.ReadMemory(0x8000));

        bus.InsertFunctionRom(external: false, []);
        Assert.AreEqual(0xFF, bus.ReadMemory(0x8000));
    }

    /// <summary>
    ///  A ROM is 32K, or 16K in a cartridge: the internal socket takes 32K ROMs only.
    /// </summary>
    [TestMethod]
    public void OtherSizesAreRefused()
    {
        C128Bus bus = Bus();
        Assert.ThrowsExactly<ArgumentException>(() => bus.InsertFunctionRom(external: true, new byte[0x2000]));
        Assert.ThrowsExactly<ArgumentException>(() => bus.InsertFunctionRom(external: false, new byte[0x4000]));
    }

    private static C128Bus Bus() =>
        new(new C128Roms(new byte[0x4000], new byte[0x4000], new byte[0x4000], new byte[0x2000]));

    // A ROM whose every byte is its offset's high byte.
    private static byte[] Rom(int length)
    {
        byte[] rom = new byte[length];
        for (int index = 0; index < length; index++)
        {
            rom[index] = (byte)(index >> 8);
        }

        return rom;
    }
}
