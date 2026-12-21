// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The Apple III's memory decoding, on a made-up ROM, so no dump is needed.
/// </summary>
[TestClass]
public class Apple3BusTests
{
    private const ushort Via0PortB = 0xFFD0;
    private const ushort Via0DdrB = 0xFFD2;
    private const ushort Via0DdrA = 0xFFD3;
    private const ushort Environment = 0xFFDF;
    private const ushort Via1DdrA = 0xFFE3;
    private const ushort Bank = 0xFFEF;

    // I/O on, the VIAs' page, and the ROM: what the boot ROM sets first, less 1 MHz and video.
    private const byte BaseEnvironment = Apple3Bus.IoEnable | Apple3Bus.RomEnable | 0x02;

    /// <summary>
    ///  At power-on the VIAs' ports are inputs, so every register reads all ones: the ROM and I/O are in, the stack
    ///  is page 1 and RAM is write-protected.
    /// </summary>
    [TestMethod]
    public void PowerOnMapsTheRomIoAndVias()
    {
        Apple3Bus bus = Bus();
        bus.Environment.Should().Be(0xFF);
        bus.ReadArea(0xF000).Should().Be(Apple3MemoryArea.Rom);
        bus.Read(0xFFFC).Should().Be(0x00);
        bus.Read(0xFFFD).Should().Be(0xF0);
        bus.ReadArea(0xC000).Should().Be(Apple3MemoryArea.Io);
        bus.ReadArea(0xFFD0).Should().Be(Apple3MemoryArea.Vias);
        bus.ReadArea(0xFFC0).Should().Be(Apple3MemoryArea.SystemBank, "$FFC0-$FFCF is always RAM");
        bus.IsSlow.Should().BeTrue();
    }

    /// <summary>
    ///  The zero-page register moves zero page, and the stack to the page with the low bit flipped; between $20 and
    ///  $9F both are in the switchable bank. The primary stack bit pins the stack to the system bank's page 1.
    /// </summary>
    [TestMethod]
    public void ZeroPageAndStackFollowTheZeroPageRegister()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, 1);
        SetZeroPage(bus, 0x20);

        bus.Write(0x0012, 0xA5);
        bus.Ram[0x8000 + 0x0012].Should().Be(0xA5, "page $20 is the start of bank 1");
        bus.Write(0x01FF, 0x5A);
        bus.Ram[0x8000 + 0x01FF].Should().Be(0x5A, "the stack is page $21");

        SetZeroPage(bus, 0x03);
        int system = bus.Ram.Length - 0x8000;
        bus.Write(0x0012, 0x11);
        bus.Ram[system + 0x0312].Should().Be(0x11);
        bus.Write(0x0100, 0x22);
        bus.Ram[system + 0x0200].Should().Be(0x22, "the stack is page 2");

        SetEnvironment(bus, BaseEnvironment | Apple3Bus.PrimaryStack);
        bus.Write(0x0100, 0x33);
        bus.Ram[system + 0x0100].Should().Be(0x33);

        SetZeroPage(bus, 0xC0);
        bus.Write(0x0001, 0x44);
        bus.Ram[system + 0x4001].Should().Be(0x44, "page $C0 is in the system bank, as $C000 is");
    }

    /// <summary>
    ///  The bank register picks the RAM at $2000-$9FFF; the rest stays the system bank, the last 32K. The all-ones
    ///  number, 7 (15 with 512K), is bank 0, as the RAM decode PROMs have it; on 128K, 3-6 wrap at three banks.
    /// </summary>
    /// <param name="ramKilobytes">The RAM size.</param>
    /// <param name="bank">The bank register's bank.</param>
    /// <param name="expected">The bank it selects.</param>
    [TestMethod]
    [DataRow(256, 0, 0)]
    [DataRow(256, 1, 1)]
    [DataRow(256, 6, 6)]
    [DataRow(256, 7, 0)]
    [DataRow(128, 2, 2)]
    [DataRow(128, 3, 0)]
    [DataRow(128, 7, 0)]
    [DataRow(512, 7, 7)]
    [DataRow(512, 14, 14)]
    [DataRow(512, 15, 0)]
    public void BankRegisterSelectsTheBankAt2000(int ramKilobytes, int bank, int expected)
    {
        Apple3Bus bus = Bus(ramKilobytes);
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, bank);
        bus.Write(0x2000, 0x77);
        bus.Write(0x9FFF, 0x78);
        bus.Write(0xA000, 0x79);
        bus.Ram[(expected * 0x8000) + 0x0000].Should().Be(0x77);
        bus.Ram[(expected * 0x8000) + 0x7FFF].Should().Be(0x78);
        bus.Ram[bus.Ram.Length - 0x6000].Should().Be(0x79, "$A000 is the system bank's $2000");
        bus.ReadArea(0x2000).Should().Be(Apple3MemoryArea.Bank0 + expected);
    }

    /// <summary>
    ///  Clearing VIA 1 port A bit 6, the Apple II mode trap, hides the VIAs, so the mode cannot be left.
    /// </summary>
    [TestMethod]
    public void ClearingTheModeTrapHidesTheViasForGood()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, 0);
        bus.AppleIIMode.Should().BeFalse();

        // Bank register bit 6 low: Apple II mode. $FFD0-$FFEF become RAM, so the VIAs cannot be written again.
        bus.Write(Bank, 0x00);
        bus.AppleIIMode.Should().BeTrue();
        bus.Write(Bank, 0x40);
        bus.AppleIIMode.Should().BeTrue("the bank register is no longer there to write");
        bus.Ram[bus.Ram.Length - 0x10000 + Bank].Should().Be(0x40, "the write went to the system bank's RAM");
    }

    /// <summary>
    ///  With write protection, RAM from $C000 up keeps its contents; RAM under the ROM takes writes only without it.
    /// </summary>
    [TestMethod]
    public void WriteProtectionCoversTheSystemBankFromC000()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment | Apple3Bus.WriteProtect);
        bus.Write(0xD000, 0x12);
        bus.Write(0xF000, 0x12);
        bus.Write(0xBFFF, 0x12);
        bus.Peek(0xD000).Should().Be(0xFF);
        bus.Peek(0xBFFF).Should().Be(0x12, "$A000-$BFFF is not protected");

        SetEnvironment(bus, BaseEnvironment);
        bus.Write(0xF000, 0x34);
        bus.Peek(0xF000).Should().Be(0xA9, "the ROM still answers reads");
        SetEnvironment(bus, Apple3Bus.IoEnable);
        bus.Peek(0xF000).Should().Be(0x34, "the RAM under the ROM took the write");
    }

    /// <summary>
    ///  The RAM offset a write changes follows the write path: RAM under the ROM unless write protection is on, none
    ///  where I/O takes the write, and below $C000 the offset a read has.
    /// </summary>
    [TestMethod]
    public void WriteOffsetFollowsWhereWritesGo()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        bus.WriteOffset(0xF000).Should().Be(bus.RamOffset(0xF000), "the RAM under the ROM takes the write");
        bus.WriteOffset(0xC000).Should().BeNull("I/O takes the write");
        bus.WriteOffset(0x0400).Should().Be(bus.RamOffset(0x0400));
        SetEnvironment(bus, BaseEnvironment | Apple3Bus.WriteProtect);
        bus.WriteOffset(0xD000).Should().BeNull("write protection keeps the RAM from $C000 up");
        bus.WriteOffset(0xBFFF).Should().Be(bus.RamOffset(0xBFFF));
    }

    /// <summary>
    ///  With I/O off, $C000-$CFFF is RAM.
    /// </summary>
    [TestMethod]
    public void IoOffShowsRam()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, Apple3Bus.RomEnable);
        bus.ReadArea(0xC000).Should().Be(Apple3MemoryArea.SystemBank);
        bus.Write(0xC010, 0x42);
        bus.Read(0xC010).Should().Be(0x42);
    }

    /// <summary>
    ///  A zero-page read while zero page is in pages $18-$1F latches the X-byte at its address XOR $0C00; with bit 7
    ///  set, accesses above $00FF go to the bank pair it names until the next opcode fetch.
    /// </summary>
    [TestMethod]
    public void XByteRedirectsAccessesUntilTheNextFetch()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, 0);
        SetZeroPage(bus, 0x1A);
        int system = bus.Ram.Length - 0x8000;
        bus.Ram[system + 0x1621] = 0x81;     // the X-byte beside the pointer's high byte, $1A21
        bus.Ram[0x8000 + 0x3005] = 0x5A;     // bank pair 1, offset $3005
        bus.Ram[0x3005 - 0x2000] = 0xA5;     // bank 0, as $3005 normally reads

        bus.ReadOpcode(0xF000);
        bus.Read(0x0020);
        bus.Read(0x0021);
        bus.ExtendedBank.Should().Be(0x81);
        bus.Read(0x3005).Should().Be(0x5A);
        bus.Write(0x3006, 0x66);
        bus.Ram[0x8000 + 0x3006].Should().Be(0x66);

        bus.ReadOpcode(0xF000);
        bus.ExtendedBank.Should().Be(0);
        bus.Read(0x3005).Should().Be(0xA5);

        // Bit 7 clear is no redirection.
        bus.Ram[system + 0x1621] = 0x01;
        bus.Read(0x0021);
        bus.ExtendedBank.Should().Be(0);
        bus.Read(0x3005).Should().Be(0xA5);
    }

    /// <summary>
    ///  X-byte $8F reaches the system bank as the CPU sees it, including the RAM under the VIAs, and bank 0 at $2000.
    ///  With three bank lines, $87 is the same bank 7 and the same view.
    /// </summary>
    /// <param name="xByte">The X-byte.</param>
    [TestMethod]
    [DataRow(0x8F)]
    [DataRow(0x87)]
    public void XByteBank7ReachesTheRamUnderTheVias(int xByte)
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetZeroPage(bus, 0x18);
        int system = bus.Ram.Length - 0x8000;
        bus.Ram[system + 0x1410] = (byte)xByte;  // X-byte for $1810
        bus.Ram[system + 0x7FD0] = 0x3C;         // the RAM under VIA 0
        bus.Ram[0x0000] = 0x5A;                  // bank 0's first byte

        bus.Read(0x0010);
        bus.Read(0xFFD0).Should().Be(0x3C);
        bus.Read(0x2000).Should().Be(0x5A);
        bus.Read(0x1000).Should().Be(bus.Ram[system + 0x1000]);
    }

    /// <summary>
    ///  Through an X-byte naming bank N, $8000 and up is bank N + 1; past the last switchable bank, that is bank 0,
    ///  never the system bank.
    /// </summary>
    [TestMethod]
    public void XByteLastBankPairsWithBank0()
    {
        Apple3Bus bus = Bus(ramKilobytes: 128);
        SetEnvironment(bus, BaseEnvironment);
        SetZeroPage(bus, 0x18);
        int system = bus.Ram.Length - 0x8000;
        bus.Ram[system + 0x1410] = 0x82;
        bus.Ram[(2 * 0x8000) + 0x1000] = 0x22;   // bank 2
        bus.Ram[0x1000] = 0x00;                  // bank 0

        bus.Read(0x0010);
        bus.Read(0x1000).Should().Be(0x22);
        bus.Read(0x9000).Should().Be(0x00);
        bus.Ram[system + 0x1000] = 0x33;
        bus.Read(0x9000).Should().Be(0x00, "the system bank is not bank 3");
    }

    /// <summary>
    ///  Every X-byte's bank pair keeps the original mapping across bank writes and resets.
    /// </summary>
    /// <param name="ramKilobytes">The installed RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(256)]
    [DataRow(512)]
    public void ExtendedBankPairsSurviveBankChangesAndReset(int ramKilobytes)
    {
        Apple3Bus bus = Bus(ramKilobytes);
        int banks = (ramKilobytes / 32) - 1;
        int mask = ramKilobytes == 512 ? 15 : 7;
        int system = bus.Ram.Length - 0x8000;
        ushort[] addresses = [0x0100, 0x1FFF, 0x2000, 0x7FFF, 0x8000, 0x9FFF, 0xA000, 0xFFFF];

        void Check()
        {
            for (int x = 0; x < 16; x++)
            {
                int bank = x & mask;
                foreach (ushort address in addresses)
                {
                    int expected = bank == mask
                        ? address < 0x2000 ? system + address
                            : address < 0xA000 ? address - 0x2000 : system + address - 0x8000
                        : address < 0x8000 ? (bank % banks * 0x8000) + address
                            : (((bank % banks) + 1) % banks * 0x8000) + address - 0x8000;

                    bus.ExtendedOffset((byte)(0x80 | x), address).Should().Be(expected);
                }
            }
        }

        Check();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, banks - 1);
        SetZeroPage(bus, 0x18);
        bus.Ram[system + 0x1410] = (byte)(0x80 | (banks - 1));
        bus.Ram[0x7FFF] = 0x35;
        bus.Read(0x0010);
        bus.Read(0xFFFF).Should().Be(0x35, "the upper partner of the last bank is bank zero");
        bus.ReadOpcode(0xF000);
        SetBank(bus, 0);
        (bus.BankRegister & mask).Should().Be(0);
        Check();
        bus.ResetDevices();
        Check();
        bus.PowerOn();
        Check();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, banks - 1);
        Check();
    }

    /// <summary>
    ///  The processor tells the bus its opcode fetches, so <c>LDA ($20),Y</c> reads through the X-byte, and the next
    ///  instruction does not.
    /// </summary>
    [TestMethod]
    public void IndirectLoadReadsThroughTheXByte()
    {
        byte[] program =
        [
            0xA9, 0xFF, 0x8D, 0xD2, 0xFF,   // LDA #$FF; STA $FFD2  (zero-page register outputs)
            0xA9, 0x1A, 0x8D, 0xD0, 0xFF,   // LDA #$1A; STA $FFD0  (zero page = $1A00)
            0xA0, 0x00,                     // LDY #0
            0xB1, 0x20,                     // LDA ($20),Y
            0x8D, 0x00, 0x03,               // STA $0300
            0xAD, 0x00, 0x30,               // LDA $3000
            0x8D, 0x01, 0x03,               // STA $0301
            0x02                            // JAM
        ];

        Apple3Machine machine = new(Roms(program));
        Apple3Bus bus = machine.Bus;
        int system = bus.Ram.Length - 0x8000;
        bus.Ram[system + 0x1A20] = 0x00;
        bus.Ram[system + 0x1A21] = 0x30;
        bus.Ram[system + 0x1621] = 0x81;
        bus.Ram[0x8000 + 0x3000] = 0x5A;     // bank pair 1
        bus.Ram[0x1000] = 0xA5;              // the power-on bank register reads 7: bank 0 at $2000

        machine.Run(cycles: 200);
        bus.Ram[system + 0x0300].Should().Be(0x5A);
        bus.Ram[system + 0x0301].Should().Be(0xA5);
    }

    /// <summary>
    ///  A key sets the strobe at $C000; $C010 clears it, and the next comes a typist's beat later. $C008 reports the
    ///  modifiers, active low but for SHIFT, which a typed capital holds.
    /// </summary>
    [TestMethod]
    public void KeyboardStrobeAndModifiers()
    {
        Apple3Bus bus = Bus();
        bus.QueueKey((byte)'a');
        bus.QueueKey((byte)' ');
        bus.QueueKey((byte)'A');
        bus.Read(0xC000).Should().Be(0xC1, "the keyboard sends letters as capitals");
        bus.Read(0xC008).Should().Be(0x7D, "strobe, no modifiers");
        bus.Read(0xC010);
        bus.Read(0xC000).Should().Be(0x41, "the next key waits");
        bus.Advance(300_000_000);
        bus.Read(0xC000).Should().Be(0xA0, "space is the III's $A0");
        bus.Read(0xC008).Should().Be(0xFD, "bit 7 marks the III's special codes");
        bus.Write(0xC010, 0);
        bus.Read(0xC000).Should().Be(0x20);
        bus.Advance(300_000_000);
        bus.Read(0xC000).Should().Be(0xC1);
        bus.Read(0xC008).Should().Be(0x7F, "a capital comes with SHIFT");
        bus.Read(0xC010);

        bus.Modifiers = Apple3Modifiers.Shift | Apple3Modifiers.Control | Apple3Modifiers.OpenApple;
        bus.Read(0xC008).Should().Be(0x6A, "the last key, a letter, leaves bit 7 clear");
    }

    /// <summary>
    ///  A control character comes with CONTROL held, from which SOS makes it, as it makes a capital from SHIFT; RETURN,
    ///  ESCAPE and the arrows have keys of their own and do not.
    /// </summary>
    [TestMethod]
    public void ControlCharacterHoldsControl()
    {
        Apple3Bus bus = Bus();
        bus.QueueKey(0x03);
        bus.QueueKey((byte)'\r');
        bus.Read(0xC000).Should().Be(0x83);
        bus.Read(0xC008).Should().Be(0x79, "CONTROL reads low");
        bus.Read(0xC010);
        bus.Read(0xC008).Should().Be(0x7C, "CONTROL goes with the key");
        bus.Advance(300_000_000);
        bus.Read(0xC000).Should().Be(0x8D);
        bus.Read(0xC008).Should().Be(0x7D, "RETURN has its own key");
    }

    /// <summary>
    ///  The ACIA's registers read their reset values with nothing attached, as the boot ROM checks.
    /// </summary>
    [TestMethod]
    public void AciaReadsItsResetValues()
    {
        Apple3Bus bus = Bus();
        (((0x9F & bus.Read(0xC0F1)) + bus.Read(0xC0F2) + bus.Read(0xC0F3)) & 0xFF).Should().Be(0x10);
    }

    /// <summary>
    ///  With nothing attached the ACIA never interrupts, even with its transmit interrupt enabled and a character
    ///  written, so its status reads the transmitter empty and nothing more.
    /// </summary>
    [TestMethod]
    public void AciaWithNothingAttachedNeverInterrupts()
    {
        Apple3Bus bus = Bus();
        bus.Write(0xC0F3, 0x1E);
        bus.Write(0xC0F2, 0x05);
        bus.Write(0xC0F0, 0x41);
        bus.Read(0xC0F1).Should().Be(0x10);
        bus.Read(0xC0F1).Should().Be(0x10);
    }

    /// <summary>
    ///  The CPU's reads of the ACIA have their side effects: reading the data clears RDRF.
    /// </summary>
    [TestMethod]
    public void AciaDataReadClearsReceiveFull()
    {
        Apple3Bus bus = Bus();
        bus.Write(0xC0F3, 0x18);
        bus.Write(0xC0F2, 0x09);
        bus.Acia.Receive(0x41);
        (bus.Read(0xC0F1) & 0x08).Should().Be(0x08);
        bus.Read(0xC0F0).Should().Be(0x41);
        (bus.Read(0xC0F1) & 0x08).Should().Be(0);
    }

    /// <summary>
    ///  A slot's card answers its I/O at <c>$C080 + slot * 16</c> and its ROM page while I/O is on; a read of the page
    ///  selects its expansion ROM at <c>$C800</c>, and <c>$CFFF</c> deselects it. With I/O off, RAM is there.
    /// </summary>
    [TestMethod]
    public void SlotsDecodeTheirIoAndRom()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        Apple3TestCard card = new(slot: 2);
        bus.InstallCard(card);

        bus.Read(0xC0A3).Should().Be(0x23);
        bus.Write(0xC0A5, 0x77);
        card.Written.Should().Be((5, 0x77));
        bus.Read(0xC0B3).Should().Be(0xFF, "slot 3 is empty");

        bus.Read(0xC810).Should().Be(0xFF, "no expansion ROM is selected");
        bus.Peek(0xC245).Should().Be(0x45);
        bus.Peek(0xC810).Should().Be(0xFF, "a peek selects no expansion ROM");
        bus.Read(0xC245).Should().Be(0x45);
        bus.Peek(0xC810).Should().Be(0xE0);
        bus.Read(0xC810).Should().Be(0xE0);
        bus.Read(0xCFFF);
        bus.Read(0xC810).Should().Be(0xFF);

        SetEnvironment(bus, BaseEnvironment & ~Apple3Bus.IoEnable);
        bus.Read(0xC245).Should().Be(bus.Ram[bus.Ram.Length - 0x8000 + 0x4245]);
        bus.RemoveCard(2);
        bus.Card(2).Should().BeNull();
    }

    /// <summary>
    ///  A card's DMA sees memory as the 6502 does, through the zero-page register, but neither starts nor follows
    ///  extended addressing.
    /// </summary>
    [TestMethod]
    public void DmaIgnoresExtendedAddressing()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetBank(bus, 0);
        SetZeroPage(bus, 0x1A);
        int system = bus.Ram.Length - 0x8000;
        bus.Ram[system + 0x1621] = 0x81;
        bus.Ram[system + 0x1A21] = 0x33;
        bus.Ram[0x3005 - 0x2000] = 0xA5;

        bus.ReadOpcode(0xF000);
        bus.DmaRead(0x0021).Should().Be(0x33, "zero page is page $1A");
        bus.ExtendedBank.Should().Be(0);

        bus.Read(0x0021);
        bus.ExtendedBank.Should().Be(0x81);
        bus.DmaRead(0x3005).Should().Be(0xA5);
        bus.ExtendedBank.Should().Be(0x81, "the 6502's latch stays for its instruction");
    }

    /// <summary>
    ///  Low decoder addresses are safe only when the X-byte moves the entire sector into banked RAM.
    /// </summary>
    /// <param name="address">The decoder's logical destination.</param>
    /// <param name="extension">The extension byte of the SOS buffer pointer.</param>
    /// <param name="supported">Whether to use Skip for the buffer.</param>
    [TestMethod]
    [DataRow(0x022A, 0x84, true)]
    [DataRow(0x0300, 0x83, true)]
    [DataRow(0x00FF, 0x84, false)]
    [DataRow(0x0200, 0x8F, false)]
    [DataRow(0x0200, 0x00, false)]
    public void DecoderSkipUsesMappedRamBelow0400(int address, int extension, bool supported)
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        SetZeroPage(bus, 0x18);
        bus.Write(0x9B, (byte)address);
        bus.Write(0x9C, (byte)(address >> 8));
        bus.Write(0x149C, (byte)extension);

        int? destination = Apple3PascalReadSkip.BufferOffset(bus);
        if (!supported)
        {
            destination.Should().BeNull();
            return;
        }

        int offset = destination ?? throw new AssertFailedException("The decoder buffer should be mapped to banked RAM.");
        _ = bus.Read(0x9C);
        bus.Write((ushort)address, 0xA5);
        bus.Write((ushort)(address + 255), 0x5A);
        bus.Ram[offset].Should().Be(0xA5);
        bus.Ram[offset + 255].Should().Be(0x5A);
    }

    /// <summary>
    ///  Each analog input's ramp, after a full charge, runs 360 microseconds and 8 more for each step, and longer at the
    ///  top, by the inputs of the manual's table 10.4: ground, port B's X and Y, port A's X and Y, the battery, nothing
    ///  and the reference.
    /// </summary>
    [TestMethod]
    public void AnalogInputsTimeTheirRamps()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        bus.Joysticks.Apply([Controller(10, 55), Controller(200, 255)]);
        int[] inputs = [0, 10, 200, 200, 0, 255, 0, 255];
        for (int input = 0; input < 8; input++)
        {
            int ramp = inputs[input] == 255 ? 360 + (8 * 260) : 360 + (8 * inputs[input]);
            Ramp(bus, input).Should().Be(ramp, $"input {input}");
        }

        // The top three positions take the longest ramp, clear of the times SOS's rounding wraps to 0.
        bus.Joysticks.Apply([Controller(252, 255 - 253)]);
        Ramp(bus, input: 1).Should().Be(360 + (8 * 252));
        Ramp(bus, input: 2).Should().Be(360 + (8 * 260));

        // The diagnostics charge ground briefly, and expect a ramp that much shorter.
        Ramp(bus, input: 0, charge: 80).Should().Be(57);
        Ramp(bus, input: 0, charge: 2000).Should().Be(360, "it charges no further");

        // A second start without a charge has nothing to time.
        bus.Read(0xC05D);
        bus.Read(0xC066).Should().Be(0);

        bus.Joysticks.Release();
        Ramp(bus, input: 3).Should().Be(360 + (8 * 128), "a stick at rest is centered");
    }

    /// <summary>
    ///  The first controller is joystick 0, port B's, and in Apple II mode the Apple II's joystick: paddles 0 and 1 and
    ///  their buttons, which the Emulator reads from both ports.
    /// </summary>
    [TestMethod]
    public void ControllersFollowTheMode()
    {
        Apple3Bus bus = Bus();
        SetEnvironment(bus, BaseEnvironment);
        ControllerState first = Controller(10, 20, ControllerButtons.South);
        ControllerState second = Controller(30, 40, ControllerButtons.East);
        bus.Joysticks.Apply([first, second]);
        Buttons(bus).Should().Equal([0x00, 0x00, 0x80, 0x80], "port B's button is $C062 and port A's switch $C063");
        Ramp(bus, 1).Should().Be(360 + (8 * 10));
        bus.Joysticks.Apply([Controller(10, 20, ControllerButtons.East), Controller(30, 40, ControllerButtons.South)]);
        Buttons(bus).Should().Equal([0x80, 0x80, 0x00, 0x00], "port B's switch is $C060 and port A's button $C061");
        bus.Joysticks.Apply([Controller(0, 0, ControllerButtons.Right | ControllerButtons.Up)]);
        Ramp(bus, 1).Should().Be(360 + (8 * 260), "the d-pad pushes the stick all the way");
        Ramp(bus, 2).Should().Be(360 + (8 * 260), "up is the top of the range");

        // The Emulator's trap: the VIAs go out of sight, with I/O left on.
        bus.Joysticks.Apply([first, second]);
        bus.Write(Bank, 0x00);
        bus.Write(Via1DdrA, 0xFF);
        bus.AppleIIMode.Should().BeTrue();
        Buttons(bus).Should().Equal([0x00, 0x80, 0x00, 0x00], "South is pushbutton 0");
        Ramp(bus, 3).Should().Be(360 + (8 * 10), "paddle 0 is the stick's X");
        Ramp(bus, 1).Should().Be(360 + (8 * 20), "paddle 1 is its Y, 0 at the top");
        Ramp(bus, 4).Should().Be(360 + (8 * 30), "paddle 2");
        Ramp(bus, 2).Should().Be(360 + (8 * 40), "paddle 3");
        bus.Joysticks.Apply([Controller(0, 0, ControllerButtons.East), Controller(0, 0, ControllerButtons.South)]);
        Buttons(bus).Should().Equal([0x00, 0x00, 0x80, 0x80], "East is pushbutton 1, and the second's South pushbutton 2");
    }

    private static ControllerState Controller(int x, int y, ControllerButtons buttons = ControllerButtons.None) =>
        new("Pad", (short)((x << 8) - 32768), (short)((y << 8) - 32768), buttons);

    private static byte[] Buttons(Apple3Bus bus) =>
        [bus.Read(0xC060), bus.Read(0xC061), bus.Read(0xC062), bus.Read(0xC063)];

    // Selects an analog input, charges for some microseconds and counts the ramp's, by the VIAs' clock.
    private static int Ramp(Apple3Bus bus, int input, int charge = 500)
    {
        const int Microsecond = 14_000;
        bus.Read((ushort)(0xC058 + (input & 1)));
        bus.Read((ushort)(0xC05E + ((input >> 1) & 1)));
        bus.Read((ushort)(0xC05A + (input >> 2)));
        bus.Read(0xC05C);
        bus.Advance(charge * Microsecond);
        bus.Read(0xC05D);
        int time = 0;
        while (bus.Read(0xC066) == 0x80)
        {
            bus.Advance(Microsecond);
            time++;
        }

        return time;
    }

    private static Apple3Bus Bus(int ramKilobytes = 256) => new(Roms([0xA9]), ramKilobytes);

    // A ROM with the program at $F000 and every vector pointing there.
    private static Apple3Roms Roms(byte[] program)
    {
        byte[] rom = new byte[0x1000];
        program.CopyTo(rom, 0);
        rom[0xFFA] = rom[0xFFC] = rom[0xFFE] = 0x00;
        rom[0xFFB] = rom[0xFFD] = rom[0xFFF] = 0xF0;
        return new(rom, new byte[256]);
    }

    private static void SetEnvironment(Apple3Bus bus, int value)
    {
        bus.Write(Environment, (byte)value);
        bus.Write(Via0DdrA, 0xFF);
    }

    private static void SetZeroPage(Apple3Bus bus, byte page)
    {
        bus.Write(Via0PortB, page);
        bus.Write(Via0DdrB, 0xFF);
    }

    // Bit 6 keeps the VIAs in view. As the ROM does, the value goes in before the port becomes an output, or for
    // a moment bit 6 would be clear and the VIAs out of reach.
    private static void SetBank(Apple3Bus bus, int bank)
    {
        bus.Write(Bank, (byte)(0x40 | bank));
        bus.Write(Via1DdrA, 0xFF);
    }
}
