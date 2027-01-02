// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using System.Buffers.Binary;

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
        if (external) { bus.InsertFunctionCartridge(C128Cartridge.Load(Rom(0x8000))); }
        else { bus.InsertFunctionRom(Rom(0x8000)); }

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
        bus.InsertFunctionCartridge(C128Cartridge.Load(Rom(0x4000)));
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
        bus.InsertFunctionRom(Rom(0x8000));
        bus.Mmu.WriteHigh(0, 0x14);
        Assert.AreEqual(bus.ReadIo(0x500, sideEffects: false), bus.ReadMemory(0xD500));
        bus.WriteMemory(0x8000, 0x99);
        Assert.AreEqual(0x99, bus.Ram[0x8000]);
        Assert.AreEqual(0x00, bus.ReadMemory(0x8000));

        bus.InsertFunctionRom([]);
        Assert.AreEqual(0xFF, bus.ReadMemory(0x8000));
    }

    /// <summary>
    ///  An 8K cartridge shows twice in the low space, as the VICE manual's "C128 Cartridge Specifics" says of a ROM
    ///  smaller than its 16K space.
    /// </summary>
    [TestMethod]
    public void AnEightKilobyteCartridgeShowsTwice()
    {
        C128Bus bus = Bus();
        bus.InsertFunctionCartridge(C128Cartridge.Load(Rom(0x2000)));
        bus.Mmu.WriteHigh(0, 0x28);
        Assert.AreEqual(0x01, bus.ReadMemory(0x8100));
        Assert.AreEqual(0x01, bus.ReadMemory(0xA100));
        Assert.AreEqual(0xFF, bus.ReadMemory(0xC000));
    }

    /// <summary>
    ///  The internal socket takes 32K ROMs only, and a raw cartridge is 8K, 16K or 32K.
    /// </summary>
    [TestMethod]
    public void OtherSizesAreRefused()
    {
        C128Bus bus = Bus();
        Assert.ThrowsExactly<InvalidDataException>(() => bus.InsertFunctionRom(new byte[0x4000]));
        Assert.ThrowsExactly<InvalidDataException>(() => C128Cartridge.Load(new byte[0x1000]));
    }

    /// <summary>
    ///  The expansion port takes one thing: a 128 cartridge, a 64 cartridge or a RAM expansion unit.
    /// </summary>
    [TestMethod]
    public void TheExpansionPortTakesOneThing()
    {
        C128Cartridge cartridge = C128Cartridge.Load(Rom(0x4000));
        C64Cartridge sixtyFour = C64Cartridge.Load(Rom(0x2000));

        C128Bus full = Bus();
        full.InsertFunctionCartridge(cartridge);
        Assert.ThrowsExactly<InvalidOperationException>(() => full.InsertCartridge(sixtyFour));

        C128Bus other = Bus();
        other.InsertCartridge(sixtyFour);
        Assert.ThrowsExactly<InvalidOperationException>(() => other.InsertFunctionCartridge(cartridge));
    }

    /// <summary>
    ///  A cartridge is the 128's by its <c>.crt</c> signature, by being 32K, or by the 128's header, and otherwise a
    ///  64's.
    /// </summary>
    [TestMethod]
    public void TheFileSaysWhichMachineItIsFor()
    {
        byte[] headed = new byte[0x2000];
        "CBM"u8.CopyTo(headed.AsSpan(7));
        Assert.IsTrue(C128Cartridge.IsCartridge(headed));
        Assert.IsTrue(C128Cartridge.IsCartridge(new byte[0x8000]));
        Assert.IsTrue(C128Cartridge.IsCartridge(Crt(0, (0, 0x8000, Rom(0x4000)))));
        Assert.IsFalse(C128Cartridge.IsCartridge(new byte[0x2000]));
        Assert.IsFalse(C128Cartridge.IsCartridge("C64 CARTRIDGE   "u8));
        Assert.IsFalse(C128Cartridge.IsCartridge([]));
    }

    /// <summary>
    ///  A normal <c>.crt</c>'s chips go where they load: one of less than 16K repeats, two of 8K make a space, and
    ///  <c>$C000</c> is the high space, with or without a low one.
    /// </summary>
    [TestMethod]
    public void ACrtsChipsGoWhereTheyLoad()
    {
        C128Cartridge both = C128Cartridge.Load(
            Crt(
                hardware: 0,
                (0, 0x8000, Rom(0x2000)),
                (0, 0xA000, Rom(0x2000, first: 0x40)),
                (0, 0xC000, Rom(0x2000, first: 0x80))));

        Assert.AreEqual("TEST", both.Name);
        Assert.AreEqual((byte)0x00, both.Read(0x8000));
        Assert.AreEqual((byte)0x40, both.Read(0xA000));
        Assert.AreEqual((byte)0x80, both.Read(0xC000));
        Assert.AreEqual((byte)0x80, both.Read(0xE000));

        C128Cartridge high = C128Cartridge.Load(Crt(0, (0, 0xC000, Rom(0x4000))));
        Assert.IsNull(high.Read(0x8000));
        Assert.AreEqual((byte)0x01, high.Read(0xC100));

        C128Cartridge whole = C128Cartridge.Load(Crt(0, (0, 0x8000, Rom(0x8000))));
        Assert.AreEqual((byte)0x00, whole.Read(0x8000));
        Assert.AreEqual((byte)0x40, whole.Read(0xC000));
    }

    /// <summary>
    ///  The VICE manual's hardware: Warp Speed 128 shows its ROM's <c>$9E00-$9FFF</c> at I/O 1 and 2; Partner 128 has
    ///  64 blocks of 128 bytes of RAM at <c>$DE00</c> chosen at <c>$DE80</c>; and Magic Desk 128 chooses its 16K bank at
    ///  <c>$DE00</c>, which a reset puts back.
    /// </summary>
    [TestMethod]
    public void TheHardwareAnswersInTheIo()
    {
        C128Bus warp = Bus();
        warp.InsertFunctionCartridge(C128Cartridge.Load(Crt(1, (0, 0x8000, Rom(0x4000)))));
        Assert.AreEqual(0x1E, warp.ReadIo(0xE00));
        Assert.AreEqual(0x1F, warp.ReadIo(0xF00));

        C128Bus partner = Bus();
        partner.InsertFunctionCartridge(C128Cartridge.Load(Crt(2, (0, 0x8000, Rom(0x4000)))));
        partner.WriteIo(0xE05, 0x11);
        partner.WriteIo(0xE80, 0x3F);
        partner.WriteIo(0xE05, 0x22);
        Assert.AreEqual(0x22, partner.ReadIo(0xE05));
        partner.WriteIo(0xE80, 0x00);
        Assert.AreEqual(0x11, partner.ReadIo(0xE05));
        Assert.AreEqual(0x1E, partner.ReadIo(0xE80));
        Assert.AreEqual(0xFF, partner.ReadIo(0xF00));

        C128Bus desk = Bus();
        byte[] banks = Crt(4, (0, 0x8000, Rom(0x4000)), (1, 0x8000, Rom(0x4000, first: 0x55)));
        desk.InsertFunctionCartridge(C128Cartridge.Load(banks));
        desk.Mmu.WriteHigh(0, 0x28);
        Assert.AreEqual(0x00, desk.ReadMemory(0x8000));
        desk.WriteIo(0xE00, 0x01);
        Assert.AreEqual(0x55, desk.ReadMemory(0x8000));
        desk.WriteIo(0xE00, 0xC2);
        Assert.AreEqual(0x00, desk.ReadMemory(0x8000), "Two banks: bit 1 goes nowhere.");
        desk.WriteIo(0xE00, 0x01);
        desk.Reset();
        desk.Mmu.WriteHigh(0, 0x28);
        Assert.AreEqual(0x00, desk.ReadMemory(0x8000));
    }

    /// <summary>
    ///  A <c>.crt</c> of hardware the 128 does not run, with a chip outside the function ROM's spaces, in a bank its
    ///  hardware does not have, or with no ROM is refused.
    /// </summary>
    [TestMethod]
    public void OtherCrtsAreRefused()
    {
        Refuses("*hardware type 3, which the 128 does not run*", Crt(3, (0, 0xC000, Rom(0x4000))));
        Refuses("*where no function ROM goes*", Crt(0, (0, 0x6000, Rom(0x2000))));
        Refuses("*where no function ROM goes*", Crt(0, (0, 0xA000, Rom(0x4000))));
        Refuses("*hardware does not have*", Crt(0, (1, 0x8000, Rom(0x4000))));
        Refuses("*hardware does not have*", Crt(4, (0, 0xC000, Rom(0x4000))));
        Refuses("*no ROM*", Crt(0));

        static void Refuses(string message, byte[] crt)
        {
            Action load = () => C128Cartridge.Load(crt);
            load.Should().Throw<InvalidDataException>().WithMessage(message);
        }
    }

    private static C128Bus Bus() =>
        new(new C128Roms(new byte[0x4000], new byte[0x4000], new byte[0x4000], new byte[0x2000]));

    /// <summary>
    ///  Makes a <c>.crt</c> signed for the 128.
    /// </summary>
    /// <param name="hardware">The hardware type.</param>
    /// <param name="chips">Each chip's bank, load address and bytes.</param>
    /// <returns>The file.</returns>
    internal static byte[] Crt(int hardware, params (int Bank, int Address, byte[] Bytes)[] chips)
    {
        byte[] header = new byte[0x40];
        "C128 CARTRIDGE  "u8.CopyTo(header);
        header[0x13] = 0x40;
        header[0x14] = 2;
        header[0x17] = (byte)hardware;
        "TEST"u8.CopyTo(header.AsSpan(0x20));
        List<byte> file = [.. header];
        foreach ((int bank, int address, byte[] bytes) in chips)
        {
            byte[] packet = new byte[0x10];
            "CHIP"u8.CopyTo(packet);
            BinaryPrimitives.WriteInt32BigEndian(packet.AsSpan(4), 0x10 + bytes.Length);
            BinaryPrimitives.WriteUInt16BigEndian(packet.AsSpan(10), (ushort)bank);
            BinaryPrimitives.WriteUInt16BigEndian(packet.AsSpan(12), (ushort)address);
            BinaryPrimitives.WriteUInt16BigEndian(packet.AsSpan(14), (ushort)bytes.Length);
            file.AddRange(packet);
            file.AddRange(bytes);
        }

        return [.. file];
    }

    // A ROM whose every byte is its offset's high byte, or the first one's with that added.
    private static byte[] Rom(int length, int first = 0)
    {
        byte[] rom = new byte[length];
        for (int index = 0; index < length; index++)
        {
            rom[index] = (byte)(first + (index >> 8));
        }

        return rom;
    }
}
