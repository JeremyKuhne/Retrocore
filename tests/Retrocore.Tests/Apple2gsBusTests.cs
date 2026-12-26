// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's memory map, shadowing, registers and cycle times as the documents give them, numbered as in
///  <c>docs/AppleIIgsHardware.md</c>: [1] the <i>Hardware Reference</i>, [2] the <i>Firmware Reference</i> and [4] the
///  technical notes, with what they leave open taken as <see cref="Apple2gsBus"/>'s remarks read it.
/// </summary>
[TestClass]
public class Apple2gsBusTests
{
    private const uint ShadowRegister = 0xC035;
    private const uint SpeedRegister = 0xC036;

    // Each ROM byte names its place: the bank's low byte, the page and the byte mixed.
    private static byte RomByte(uint address) => (byte)((address >> 16) ^ (address >> 8) ^ (address * 3));

    private static byte[] Rom(Apple2gsRomVersion version)
    {
        byte[] rom = new byte[version == Apple2gsRomVersion.Rom03 ? 0x4_0000 : 0x2_0000];
        uint start = 0x100_0000 - (uint)rom.Length;
        for (uint i = 0; i < rom.Length; i++) { rom[i] = RomByte(start + i); }
        return rom;
    }

    private static Apple2gsBus Bus(Apple2gsRomVersion version = Apple2gsRomVersion.Rom01, int expansion = 0) =>
        new(version, Rom(version), expansion);

    private static byte Read(Apple2gsBus bus, uint address, W65C816BusAccess access = W65C816BusAccess.Data)
    {
        bus.Read(address, access, out byte value).Should().Be(BusResponse.Acknowledged);
        return value;
    }

    private static void Write(Apple2gsBus bus, uint address, byte value) =>
        bus.Write(address, W65C816BusAccess.Data, value).Should().Be(BusResponse.Acknowledged);

    // The clock periods an access takes from the start of a Mega II cycle, or some periods into one.
    private static ulong Periods(Apple2gsBus bus, Action access, int into = 0)
    {
        bus.Clock.Synchronize();
        bus.Clock.Advance(into);
        ulong start = bus.Clock.Now;
        access();
        return bus.Clock.Now - start;
    }

    /// <summary>
    ///  Warm fast reads agree with the uncached map across each mapping change, including switches reached by reads
    ///  or by writing the same registers through the slow banks.
    /// </summary>
    [TestMethod]
    public void FastReadsFollowEveryMappingChange()
    {
        Apple2gsBus bus = Bus(Apple2gsRomVersion.Rom03);
        Random random = new(816);
        random.NextBytes(bus.FastRam);
        random.NextBytes(bus.MegaII.Ram);
        Write(bus, SpeedRegister, 0x80);
        CheckPages();

        Change(0xE0_C003); // RAMRD
        Change(0xC009); // ALTZP
        Change(0xC001); // 80STORE overrides RAMRD for text.
        Change(0xC055, read: true); // PAGE2
        Change(0xC002); // Main RAM outside the display pages.
        Change(0xC057); // HIRES adds its first page to 80STORE.
        Change(0xC080, read: true); // LC RAM, bank 2.
        Change(0xC088); // LC RAM, bank 1.
        Change(0xE1_C068, 0x08); // Restore main RAM and LC ROM through the State register.
        Change(ShadowRegister, 0x40);
        Change(0xE0_C035, 0);
        Change(0xC068, 0xE4);
        bus.Reset();
        Write(bus, SpeedRegister, 0x80);
        CheckPages();

        ReadOnlySpan<uint> registers =
        [
            0xC000, 0xC001, 0xC002, 0xC003, 0xC008, 0xC009, 0xC054, 0xC055, 0xC056, 0xC057, 0xC068,
            0xC080, 0xC081, 0xC088, 0xC089, ShadowRegister
        ];

        for (int i = 0; i < 24; i++)
        {
            Change(0xE0_0000 + registers[random.Next(registers.Length)], (byte)random.Next(256));
        }

        void Change(uint address, byte value = 0, bool read = false)
        {
            if (read) { Read(bus, address); }
            else { Write(bus, address, value); }
            CheckPages();
        }

        void CheckPages()
        {
            foreach (uint bank in (ReadOnlySpan<uint>)[0, 1, 0xE0, 0xE1, 0xFC, 0xFD, 0xFE, 0xFF])
            {
                for (uint page = 0; page < 256; page++)
                {
                    // I/O registers may have read effects and may return a different value than Peek.
                    if (bank < 0xFC && page == 0xC0) { continue; }
                    uint address = (bank << 16) | (page << 8) | 0x22;
                    byte expected = bus.Peek(address);
                    bus.Read(address, W65C816BusAccess.Data, out byte actual);
                    if (actual != expected)
                    {
                        Assert.Fail($"Read ${address:X6}: expected ${expected:X2}, got ${actual:X2}.");
                    }
                }
            }
        }
    }

    /// <summary>
    ///  Each board has its RAM from bank <c>$00</c>, the expansion card's after it and its ROM at the top [1 ch. 3,
    ///  Figure 3-2]; ROM ignores writes, and a bank with no memory reads as its number.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="firstExpansionBank">The expansion card's first bank.</param>
    /// <param name="firstRomBank">The ROM's first bank.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, 0x02u, 0xFEu)]
    [DataRow(Apple2gsRomVersion.Rom01, 0x02u, 0xFEu)]
    [DataRow(Apple2gsRomVersion.Rom03, 0x10u, 0xFCu)]
    public void BanksHoldTheBoardsMemory(Apple2gsRomVersion version, uint firstExpansionBank, uint firstRomBank)
    {
        Apple2gsBus bus = Bus(version, expansion: 0x2_0000);
        for (uint bank = 0; bank < firstExpansionBank + 2; bank++)
        {
            Write(bus, (bank << 16) | 0x1234, (byte)(bank + 0x40));
        }

        for (uint bank = 0; bank < firstExpansionBank + 2; bank++)
        {
            Read(bus, (bank << 16) | 0x1234).Should().Be((byte)(bank + 0x40));
            bus.ReadArea((bank << 16) | 0x1234).Should().Be(Apple2gsMemoryArea.FastRam);
        }

        uint empty = (firstExpansionBank + 2) << 16;
        Write(bus, empty, 0x99);
        Read(bus, empty).Should().Be((byte)(firstExpansionBank + 2));
        bus.ReadArea(empty).Should().Be(Apple2gsMemoryArea.None);
        Read(bus, ((firstRomBank - 1) << 16) | 0x1234).Should().Be((byte)(firstRomBank - 1));

        for (uint bank = firstRomBank; bank <= 0xFF; bank++)
        {
            uint address = (bank << 16) | 0x1234;
            Write(bus, address, 0x00);
            Read(bus, address).Should().Be(RomByte(address));
        }
    }

    /// <summary>
    ///  A full expansion card's RAM appears again in the banks above it, through <c>$7F</c> [1 ch. 3, Figure 3-9].
    /// </summary>
    /// <param name="version">The ROM, which chooses the board.</param>
    /// <param name="expansion">The card's size.</param>
    /// <param name="bank">A bank of the card.</param>
    /// <param name="ghost">The bank that repeats it.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01, 0x10_0000, 0x02u, 0x12u)]
    [DataRow(Apple2gsRomVersion.Rom01, 0x10_0000, 0x11u, 0x71u)]
    [DataRow(Apple2gsRomVersion.Rom03, 0x10_0000, 0x10u, 0x70u)]
    [DataRow(Apple2gsRomVersion.Rom03, 0x10_0000, 0x1Fu, 0x2Fu)]
    [DataRow(Apple2gsRomVersion.Rom01, 0x40_0000, 0x02u, 0x42u)]
    public void FullCardsRepeat(Apple2gsRomVersion version, int expansion, uint bank, uint ghost)
    {
        Apple2gsBus bus = Bus(version, expansion);
        Write(bus, (ghost << 16) | 0xC123, 0x5A);
        Read(bus, (bank << 16) | 0xC123).Should().Be(0x5A);
        Read(bus, (ghost << 16) | 0xC123).Should().Be(0x5A);
        Read(bus, 0x80_0000).Should().Be(0x80);
    }

    /// <summary>
    ///  RAMRD and RAMWRT move bank <c>$00</c>'s <c>$0200</c>-<c>$BFFF</c> to bank <c>$01</c>, and ALTZP its first two
    ///  pages [1 ch. 3, Table 3-3].
    /// </summary>
    /// <param name="address">The address read.</param>
    /// <param name="on">The switch that selects auxiliary memory.</param>
    /// <param name="off">The switch that selects main memory.</param>
    [TestMethod]
    [DataRow(0x0100u, 0xC009u, 0xC008u)]
    [DataRow(0x0200u, 0xC003u, 0xC002u)]
    [DataRow(0xBFFFu, 0xC003u, 0xC002u)]
    public void SwitchesMoveBankZeroReads(uint address, uint on, uint off)
    {
        Apple2gsBus bus = Bus();
        bus.FastRam[(int)address] = 0x11;
        bus.FastRam[(int)address + 0x1_0000] = 0x22;

        Read(bus, address).Should().Be(0x11);
        Write(bus, on, 0);
        Read(bus, address).Should().Be(0x22);
        Read(bus, address + 0x1_0000).Should().Be(0x22);
        Write(bus, off, 0);
        Read(bus, address).Should().Be(0x11);
    }

    /// <summary>
    ///  The IIe's rule for writes: RAMWRT for the most part, and with 80STORE on PAGE2 alone for text page 1 and, with
    ///  HIRES, hi-res page 1 [1 ch. 3].
    /// </summary>
    [TestMethod]
    public void Store80GivesTheDisplayPagesToPage2()
    {
        Apple2gsBus bus = Bus();
        Write(bus, 0xC005, 0);
        Write(bus, 0x0400, 0x01);
        bus.FastRam[0x1_0400].Should().Be(0x01);

        Write(bus, 0xC001, 0);
        Write(bus, 0x0400, 0x02);
        Write(bus, 0x2000, 0x03);
        bus.FastRam[0x0400].Should().Be(0x02);
        bus.FastRam[0x1_2000].Should().Be(0x03, "without HIRES RAMWRT still rules hi-res page 1");

        Read(bus, 0xC057);
        Write(bus, 0x2000, 0x04);
        bus.FastRam[0x2000].Should().Be(0x04);
        Read(bus, 0xC055);
        Write(bus, 0x2000, 0x05);
        bus.FastRam[0x1_2000].Should().Be(0x05);
    }

    /// <summary>
    ///  After a reset <c>$D000</c>-<c>$FFFF</c> reads bank <c>$FF</c>'s ROM and writes the language card's RAM, bank 2
    ///  [1 ch. 3]; with the I/O space inhibited it is plain RAM, where bank 1 shows at <c>$C000</c> [1 ch. 3, Figure
    ///  3-4].
    /// </summary>
    [TestMethod]
    public void LanguageCardBanksArePlainRamWhenInhibited()
    {
        Apple2gsBus bus = Bus();
        Write(bus, 0xD000, 0x22);
        Read(bus, 0xD000).Should().Be(RomByte(0xFF_D000));
        Read(bus, 0xC08B);
        Read(bus, 0xC08B);
        Write(bus, 0xD000, 0x11);
        Write(bus, 0xE000, 0x33);
        Read(bus, 0xD000).Should().Be(0x11);
        Read(bus, 0xC080);
        Read(bus, 0xD000).Should().Be(0x22);
        Write(bus, 0xD000, 0x44);
        Read(bus, 0xD000).Should().Be(0x22, "$C080 protects the RAM");

        Write(bus, ShadowRegister, 0x40);
        Read(bus, 0xC000).Should().Be(0x11);
        Read(bus, 0xD000).Should().Be(0x22);
        Read(bus, 0xE000).Should().Be(0x33);
        Write(bus, 0xC035, 0x55);
        bus.Shadow.Should().Be(0x40, "$C035 is RAM now");
        Read(bus, 0xE0_C012).Should().Be(0x80, "banks $E0 and $E1 keep their I/O space");
    }

    /// <summary>
    ///  Two reads in a row write-enable the language card's RAM; writes to the switches do not count [1 ch. 3, Table
    ///  3-1].
    /// </summary>
    [TestMethod]
    public void LanguageCardWritesNeedTwoReads()
    {
        Apple2gsBus bus = Bus();
        Read(bus, 0xC082);
        Read(bus, 0xC081);
        bus.MegaII.LanguageCardWrite.Should().BeFalse();
        Write(bus, 0xC081, 0);
        Read(bus, 0xC081);
        bus.MegaII.LanguageCardWrite.Should().BeFalse();
        Read(bus, 0xC081);
        bus.MegaII.LanguageCardWrite.Should().BeTrue();
        bus.MegaII.LanguageCardRead.Should().BeFalse();
    }

    /// <summary>
    ///  Bits 0 to 5 of the Shadow register each inhibit an area, and a write elsewhere never reaches the Mega II [1 ch. 2,
    ///  Table 2-1]. A bank <c>$01</c> hi-res page is in the Super Hi-Res buffer too, so it takes both bits to stop.
    /// </summary>
    /// <param name="address">An address in the area.</param>
    /// <param name="inhibit">The bits that together inhibit it, or 0 for an address never shadowed.</param>
    [TestMethod]
    [DataRow(0x00_0400u, 0x01)]
    [DataRow(0x00_07FFu, 0x01)]
    [DataRow(0x01_0400u, 0x01)]
    [DataRow(0x00_2000u, 0x02)]
    [DataRow(0x00_3FFFu, 0x02)]
    [DataRow(0x00_4000u, 0x04)]
    [DataRow(0x00_5FFFu, 0x04)]
    [DataRow(0x01_2000u, 0x0A)]
    [DataRow(0x01_2000u, 0x18)]
    [DataRow(0x01_5FFFu, 0x0C)]
    [DataRow(0x01_5FFFu, 0x18)]
    [DataRow(0x01_6000u, 0x08)]
    [DataRow(0x01_9FFFu, 0x08)]
    [DataRow(0x00_0300u, 0x00)]
    [DataRow(0x00_0800u, 0x00)]
    [DataRow(0x00_6000u, 0x00)]
    [DataRow(0x01_A000u, 0x00)]
    public void ShadowRegisterInhibitsItsAreas(uint address, int inhibit)
    {
        Apple2gsBus bus = Bus();
        Write(bus, 0xC029, 0x01);
        Write(bus, ShadowRegister, 0x00);
        Write(bus, address, 0x5A);
        bus.FastRam[(int)address].Should().Be(0x5A);
        bus.MegaII.Ram[(int)address].Should().Be(inhibit == 0 ? (byte)0 : (byte)0x5A);

        // All the bits but one of the area's own leave it shadowed; its own alone stop it.
        for (int bit = 1; bit <= 0x10; bit <<= 1)
        {
            if ((inhibit & bit) == 0) { continue; }
            bus.MegaII.Ram[(int)address] = 0;
            Write(bus, ShadowRegister, (byte)(inhibit & ~bit));
            Write(bus, address, 0x5B);
            bus.MegaII.Ram[(int)address].Should().Be(0x5B);
        }

        if (inhibit == 0) { return; }
        Write(bus, ShadowRegister, (byte)inhibit);
        Write(bus, address, 0x5C);
        bus.FastRam[(int)address].Should().Be(0x5C);
        bus.MegaII.Ram[(int)address].Should().Be(0x5B);
    }

    /// <summary>
    ///  Only the 1 MB board shadows text page 2, by bit 5 [1 ch. 2, Table 2-1], and the shadow-all bit takes in the
    ///  banks above <c>$01</c> [1 ch. 2, Table 2-2].
    /// </summary>
    [TestMethod]
    public void TextPage2AndHigherBanksShadowWhereTheBoardAllows()
    {
        Apple2gsBus small = Bus(expansion: 0x1_0000);
        Write(small, 0x0800, 0x11);
        small.MegaII.Ram[0x0800].Should().Be(0);
        Write(small, 0x02_0400, 0x12);
        small.MegaII.Ram[0x0400].Should().Be(0);
        Write(small, SpeedRegister, 0x10);
        Write(small, 0x02_0400, 0x13);
        small.MegaII.Ram[0x0400].Should().Be(0x13);

        Apple2gsBus large = Bus(Apple2gsRomVersion.Rom03);
        Write(large, 0x0800, 0x11);
        large.MegaII.Ram[0x0800].Should().Be(0x11);
        Write(large, ShadowRegister, 0x20);
        Write(large, 0x0800, 0x12);
        large.MegaII.Ram[0x0800].Should().Be(0x11);
    }

    /// <summary>
    ///  An odd bank reaches the Mega II's auxiliary memory only with the New-Video register's bit 0 set; without it the
    ///  switches choose [1 ch. 2, "Mega II auxiliary memory bank access"].
    /// </summary>
    [TestMethod]
    public void NewVideoBitZeroGivesOddBanksAuxiliaryMemory()
    {
        Apple2gsBus bus = Bus();
        Write(bus, 0xE1_1000, 0x11);
        bus.MegaII.Ram[0x1000].Should().Be(0x11);
        Write(bus, 0xC029, 0x01);
        Write(bus, 0xE1_1000, 0x22);
        bus.MegaII.Ram[0x1_1000].Should().Be(0x22);
        Read(bus, 0xE0_1000).Should().Be(0x11);
        Write(bus, 0xC003, 0);
        Read(bus, 0xE0_1000).Should().Be(0x22, "the switches rule bank $E0 as they do bank $00");
    }

    /// <summary>
    ///  The State register's bits, with ALTZP and LCBNK2 the way round [4 IIgs #30] corrects them, and what a reset
    ///  leaves: reading ROM, language card bank 2.
    /// </summary>
    [TestMethod]
    public void StateRegisterPacksEightSwitches()
    {
        Apple2gsBus bus = Bus();
        Read(bus, 0xC068).Should().Be(0x0C);
        (uint Switch, int Bit)[] writes = [(0xC009, 0x80), (0xC003, 0x20), (0xC005, 0x10), (0xC007, 0x01)];
        foreach ((uint address, int bit) in writes)
        {
            Write(bus, address, 0);
            Read(bus, 0xC068).Should().Be((byte)(0x0C | bit));
            Write(bus, address - 1, 0);
            Read(bus, 0xC068).Should().Be(0x0C);
        }

        Write(bus, 0xC068, 0xF1);
        uint[] set = [0xC012, 0xC013, 0xC014, 0xC015, 0xC016, 0xC01C];
        foreach (uint status in set) { Read(bus, status).Should().Be(0x80); }
        Read(bus, 0xC011).Should().Be(0);
        Read(bus, 0xC068).Should().Be(0xF1);
    }

    /// <summary>
    ///  From the start of a Mega II cycle a fast cycle is 5 periods and a slow one 14, "nearly three fast cycles"; a
    ///  slow access off that start waits for the next [1 ch. 2, "I/O space addresses"].
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="write">Whether to write it.</param>
    /// <param name="periods">The clock periods it takes.</param>
    [TestMethod]
    [DataRow(0x00_1000u, false, 5)]
    [DataRow(0xFE_1000u, false, 5)]
    [DataRow(0x00_E000u, false, 5)]
    [DataRow(0x00_C000u, false, 14)]
    [DataRow(0x00_C090u, false, 14)]
    [DataRow(0x00_C035u, false, 5)]
    [DataRow(0x00_C036u, false, 5)]
    [DataRow(0x00_C037u, false, 5)]
    [DataRow(0x00_C037u, true, 5)]
    [DataRow(0x00_C02Du, false, 5)]
    [DataRow(0x00_C02Du, true, 14)]
    [DataRow(0x00_C068u, false, 5)]
    [DataRow(0x00_C068u, true, 14)]
    [DataRow(0x00_C071u, false, 5)]
    [DataRow(0x00_C07Fu, false, 5)]
    [DataRow(0x00_C070u, false, 14)]
    [DataRow(0x00_C100u, false, 5)]
    [DataRow(0x00_0400u, false, 5)]
    [DataRow(0x00_0400u, true, 14)]
    [DataRow(0x00_0300u, true, 5)]
    [DataRow(0xE0_1000u, false, 14)]
    [DataRow(0xE1_1000u, true, 14)]
    public void AccessesTakeTheirSidesTime(uint address, bool write, int periods)
    {
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        void Access()
        {
            if (write) { Write(bus, address, 0); }
            else { Read(bus, address); }
        }

        Periods(bus, Access).Should().Be((ulong)periods);
        if (periods == 14)
        {
            Write(bus, SpeedRegister, 0x80);
            Periods(bus, Access, into: 5).Should().Be(9 + 14);
        }
    }

    /// <summary>
    ///  A slot given to its card by the Slot register reads slowly from the slot; the built-in firmware is ROM at full
    ///  speed [4, "The Mega II Select Signal"]. INTCXROM overrides it, and SLOTC3ROM alone chooses slot 3's [1 ch. 8,
    ///  Table 8-7].
    /// </summary>
    [TestMethod]
    public void SlotRegisterChoosesBuiltInFirmware()
    {
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        Read(bus, 0xC600).Should().Be(RomByte(0xFF_C600));
        Write(bus, 0xC02D, 0x48);
        bus.ReadArea(0xC600).Should().Be(Apple2gsMemoryArea.None);
        bus.ReadArea(0xC500).Should().Be(Apple2gsMemoryArea.Rom);
        bus.ReadArea(0xC300).Should().Be(Apple2gsMemoryArea.Rom, "bit 3 does nothing");
        Periods(bus, () => Read(bus, 0xC600)).Should().Be(14);
        Write(bus, 0xC00B, 0);
        bus.ReadArea(0xC300).Should().Be(Apple2gsMemoryArea.None);
        Write(bus, 0xC007, 0);
        bus.ReadArea(0xC300).Should().Be(Apple2gsMemoryArea.Rom);
        bus.ReadArea(0xC600).Should().Be(Apple2gsMemoryArea.Rom);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.Rom);
    }

    /// <summary>
    ///  Slot 3's built-in firmware takes <c>$C800</c>-<c>$CFFF</c> when it is read, until <c>$CFFF</c> is, as on the
    ///  IIe.
    /// </summary>
    [TestMethod]
    public void SlotThreeFirmwareHoldsTheExpansionSpace()
    {
        Apple2gsBus bus = Bus();
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);
        Read(bus, 0xC600);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);
        Read(bus, 0xC300);
        Read(bus, 0xC800).Should().Be(RomByte(0xFF_C800));
        Read(bus, 0xCFFF).Should().Be(RomByte(0xFF_CFFF));
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);
    }

    /// <summary>
    ///  At the slow speed each cycle is a Mega II cycle, and a disk motor in a slot whose detector is on brings a fast
    ///  machine to it until the motor goes off [1 ch. 2, Table 2-2].
    /// </summary>
    /// <param name="motorOn">The slot's motor-on switch.</param>
    /// <param name="detector">The slot's detector bit.</param>
    [TestMethod]
    [DataRow(0xC0C9u, 0x01)]
    [DataRow(0xC0D9u, 0x02)]
    [DataRow(0xC0E9u, 0x04)]
    [DataRow(0xC0F9u, 0x08)]
    public void DiskMotorsSlowTheMachine(uint motorOn, int detector)
    {
        Apple2gsBus bus = Bus();
        bus.IsFast.Should().BeFalse();
        Periods(bus, () => Read(bus, 0x1000)).Should().Be(14);
        Write(bus, SpeedRegister, 0x80);
        Read(bus, motorOn);
        bus.IsFast.Should().BeTrue();
        Write(bus, SpeedRegister, (byte)(0x80 | detector));
        bus.IsFast.Should().BeFalse();
        Periods(bus, () => Read(bus, 0x1000)).Should().Be(14);
        Read(bus, motorOn - 1);
        bus.IsFast.Should().BeTrue();

        Read(bus, 0xFE_1000);
        Periods(bus, () => Read(bus, 0xFE_1000)).Should().Be(5);
        Write(bus, motorOn, 0);
        Periods(bus, () => Read(bus, 0xFE_1000)).Should().Be(14);
        Write(bus, motorOn - 1, 0);
        Periods(bus, () => Read(bus, 0xFE_1000)).Should().Be(5);
        Write(bus, SpeedRegister, 0);
        Periods(bus, () => Read(bus, 0xFE_1000)).Should().Be(14);
    }

    /// <summary>
    ///  Reads of fast RAM lose a cycle to each refresh, about every 3.5 µs; ROM runs at full speed [1 ch. 2, "RAM
    ///  control"].
    /// </summary>
    /// <param name="address">The address read 200 times.</param>
    /// <param name="periods">The clock periods the reads take.</param>
    [TestMethod]
    [DataRow(0x00_1000u, 1100)]
    [DataRow(0xFE_1000u, 1000)]
    public void RefreshHoldsOnlyRamCycles(uint address, int periods)
    {
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        for (int i = 0; i < 100; i++) { Read(bus, address); }
        ulong start = bus.Clock.Now;
        for (int i = 0; i < 200; i++) { Read(bus, address); }
        ((int)(bus.Clock.Now - start)).Should().BeInRange(periods, periods + 15);
    }

    /// <summary>
    ///  A refresh that comes due during a slow cycle is done in it, and holds no later RAM cycle
    ///  [1 ch. 2, "RAM control"].
    /// </summary>
    [TestMethod]
    public void SlowCyclesHideTheirRefreshes()
    {
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        for (int i = 0; i < 40; i++)
        {
            // Four Mega II cycles are at least 56 periods, so a refresh comes due in them.
            for (int j = 0; j < 4; j++) { Read(bus, 0xC019); }
            ulong start = bus.Clock.Now;
            Read(bus, 0x1000);
            (bus.Clock.Now - start).Should().Be(5);
        }
    }

    /// <summary>
    ///  A write to a slot's space takes a slow cycle for a card's ROM and a fast one for the internal ROM
    ///  [4 IIgs #68].
    /// </summary>
    [TestMethod]
    public void WritesToInternalRomAreFast()
    {
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        ulong start = bus.Clock.Now;
        Write(bus, 0xC100, 0);
        (bus.Clock.Now - start).Should().Be(5);
        Write(bus, 0xC02D, 0x02);
        start = bus.Clock.Now;
        Write(bus, 0xC100, 0);
        (bus.Clock.Now - start).Should().BeGreaterThanOrEqualTo(14);
    }

    /// <summary>
    ///  The interrupt vectors, and the entry code at <c>$C071</c>-<c>$C07F</c>, come from ROM whatever the switches say
    ///  while the I/O space is on, and from RAM once it is off [2 ch. 8] [1 ch. 8].
    /// </summary>
    [TestMethod]
    public void VectorsComeFromRomUntilTheIoSpaceIsOff()
    {
        const W65C816BusAccess Vector = W65C816BusAccess.Data | W65C816BusAccess.VectorPull;
        Apple2gsBus bus = Bus();
        Write(bus, SpeedRegister, 0x80);
        Read(bus, 0xC083);
        Read(bus, 0xC083);
        Write(bus, 0xFFFE, 0x77);
        Read(bus, 0xFFFE).Should().Be(0x77);
        Read(bus, 0xFFFE, Vector).Should().Be(RomByte(0xFF_FFFE));
        Write(bus, 0xC00B, 0);
        Read(bus, 0xC071).Should().Be(RomByte(0xFF_C071));
        Write(bus, ShadowRegister, 0x40);
        Read(bus, 0xFFFE, Vector).Should().Be(0x77);
        Read(bus, 0xC071).Should().Be(0);
    }

    /// <summary>
    ///  A line is 65 cycles, one of them two periods longer, and a frame 262 lines [1 ch. 2, Figure 2-2] [4 IIgs #39].
    ///  The counters run <c>$00</c>, <c>$40</c>-<c>$7F</c> and <c>$100</c>-<c>$1FF</c>, <c>$FA</c>-<c>$FF</c>, and
    ///  blanking starts at line 192 [4 IIgs #40].
    /// </summary>
    [TestMethod]
    public void CountersFollowTheScan()
    {
        Apple2gsBus bus = Bus();
        List<int> horizontal = [];
        for (int i = 0; i < 65; i++) { horizontal.Add(Read(bus, 0xC02F) & 0x7F); }
        horizontal.Should().Equal([0, .. Enumerable.Range(0x40, 0x40)]);
        bus.Clock.Now.Should().Be(912);
        Read(bus, 0xC02E).Should().Be(0x80);
        Read(bus, 0xC02F).Should().Be(0xC0, "line 1's low bit is with the horizontal counter");

        void GoToLine(int line)
        {
            while (bus.Clock.Line != line) { bus.Clock.FinishCycle(); }
        }

        GoToLine(191);
        Read(bus, 0xC019).Should().Be(0);
        GoToLine(192);
        Read(bus, 0xC019).Should().Be(0x80);
        GoToLine(255);
        bus.Clock.VerticalCounter.Should().Be(0x1FF);
        GoToLine(256);
        Read(bus, 0xC02E).Should().Be(0x7D);
        GoToLine(261);
        bus.Clock.VerticalCounter.Should().Be(0xFF);
        GoToLine(0);
        bus.Clock.Now.Should().Be(912 * 262);
    }

    /// <summary>
    ///  A reset clears the Shadow and Speed registers, but for the 1 MB board's power-on bit, which only the power
    ///  switch sets [1 ch. 2], and keeps the RAM.
    /// </summary>
    [TestMethod]
    public void ResetKeepsRamAndThePowerOnBit()
    {
        Bus().Speed.Should().Be(0);
        Apple2gsBus bus = Bus(Apple2gsRomVersion.Rom03);
        bus.Speed.Should().Be(0x40);
        Write(bus, 0x1000, 0x12);
        Write(bus, ShadowRegister, 0x1F);
        Write(bus, SpeedRegister, 0xC4);
        bus.Reset();
        (bus.Shadow, bus.Speed).Should().Be(((byte)0, (byte)0x40));
        Write(bus, SpeedRegister, 0x80);
        bus.Reset();
        bus.Speed.Should().Be(0);
        Read(bus, 0x1000).Should().Be(0x12);
    }

    /// <summary>
    ///  A peek changes nothing: not a switch, not the speaker, not the time.
    /// </summary>
    [TestMethod]
    public void PeeksChangeNothing()
    {
        Apple2gsBus bus = Bus();
        for (uint address = 0xC000; address < 0xD000; address++)
        {
            byte state = bus.MegaII.State;
            bus.Peek(address);
            bus.MegaII.State.Should().Be(state);
        }

        bus.MegaII.Speaker.Should().BeFalse();
        bus.Clock.Now.Should().Be(0);
        bus.Peek(0xC300).Should().Be(RomByte(0xFF_C300));
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);
    }

    /// <summary>
    ///  The machine takes its reset vector from ROM and runs native code: an absolute load of an I/O address from ROM
    ///  takes three fast cycles, and a slow one with up to a cycle's wait [1 ch. 2, "I/O space
    ///  addresses" and "Synchronization"], against 4 fast ones from
    ///  ROM alone.
    /// </summary>
    [TestMethod]
    public void MachineRunsFromItsRom()
    {
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program =
        [
            0x18, 0xFB,       // CLC, XCE
            0xA9, 0x80,       // LDA #$80
            0x8D, 0x36, 0xC0, // STA $C036
            0xAD, 0x00, 0xE0, // LDA $E000
            0xAD, 0x19, 0xC0, // LDA $C019
            0xA9, 0x5A,       // LDA #$5A
            0x8F, 0x34, 0x12, 0x01, // STA $011234
            0xDB              // STP
        ];

        program.CopyTo(rom.AsSpan(0x1_F000));
        rom[0x1_FFFD] = 0xF0;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        Dictionary<uint, ulong> starts = [];
        for (int i = 0; i < 100 && machine.Cpu.Status == ProcessorExecutionStatus.Running; i++)
        {
            if (machine.Cpu.IsInstructionBoundary)
            {
                starts.TryAdd(machine.Cpu.ProgramCounter, machine.Bus.Clock.Now);
            }

            machine.StepCycle();
        }

        machine.Cpu.Status.Should().Be(ProcessorExecutionStatus.Stopped);
        (starts[0xF00A] - starts[0xF007]).Should().Be(4 * 5);
        (starts[0xF00D] - starts[0xF00A]).Should().BeInRange(3 * 5 + 14, 3 * 5 + 28);
        machine.Bus.FastRam[0x1_1234].Should().Be(0x5A);
        machine.Bus.IsFast.Should().BeTrue();
    }
}
