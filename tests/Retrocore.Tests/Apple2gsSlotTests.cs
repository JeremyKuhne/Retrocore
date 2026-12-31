// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Apple II cards in the Apple IIgs's slots: when each answers, by the Slot register and the IIe's switches ([1 ch. 8]
///  of <c>docs/AppleIIgsHardware.md</c>), and ProDOS 8 from the disks on them.
/// </summary>
[TestClass]
public class Apple2gsSlotTests
{
    private const uint SlotRegister = 0xC02D;
    private const byte RomByte = 0x6E;
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<byte[]> s_superDrive = new(Apple2SuperDriveTests.Assemble);

    // A board whose ROM is one byte over and over, so that a card's bytes stand out.
    private static Apple2gsBus Bus()
    {
        byte[] rom = new byte[0x2_0000];
        rom.AsSpan().Fill(RomByte);
        return new(Apple2gsRomVersion.Rom01, rom);
    }

    private static byte Read(Apple2gsBus bus, uint address)
    {
        bus.Read(address, W65C816BusAccess.Data, out byte value);
        return value;
    }

    private static void Write(Apple2gsBus bus, uint address, byte value) =>
        bus.Write(address, W65C816BusAccess.Data, value);

    /// <summary>
    ///  A card's page and its ports answer once the Slot register gives it the slot, and until then the built-in ROM
    ///  does at the page. The ports of slots 3 and 4 always answer, and slot 3's page follows SLOTC3ROM
    ///  [1 ch. 8, Table 8-2 and the note before it].
    /// </summary>
    /// <param name="slot">The slot.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(6)]
    [DataRow(7)]
    public void TheSlotRegisterChoosesTheCard(int slot)
    {
        Apple2gsBus bus = Bus();
        Apple2ProFileCard card = bus.MegaII.Slots.InstallProFile(slot);
        card.Drive.Insert(new MemoryBlockDevice(new byte[0x1234 * 512]), "test", "PO");
        uint page = 0xC000 + ((uint)slot << 8);
        uint sizeLow = 0xC088 + ((uint)slot << 4);

        // The ports at $C0n8 and $C0n9 are the ProFile's size.
        bool portsAnswer = slot is 3 or 4;
        Read(bus, page + 1).Should().Be(RomByte);
        bus.ReadArea(page).Should().Be(Apple2gsMemoryArea.Rom);
        (Read(bus, sizeLow) == 0x34).Should().Be(portsAnswer);

        Write(bus, slot == 3 ? 0xC00Bu : SlotRegister, (byte)(1 << slot));
        Read(bus, page + 1).Should().Be(ProFileRom.Bytes[1]);
        bus.Peek(page + 5).Should().Be(ProFileRom.Bytes[5]);
        bus.ReadArea(page).Should().Be(Apple2gsMemoryArea.Card);
        Read(bus, sizeLow).Should().Be(0x34);
        bus.Peek(sizeLow + 1).Should().Be(0x12);
        Read(bus, 0xE0_0000 | page + 1).Should().Be(ProFileRom.Bytes[1], "bank $E0 has the slots too");

        // INTCXROM hides every card's page.
        Write(bus, 0xC007, 0);
        Read(bus, page + 1).Should().Be(RomByte);
        Read(bus, sizeLow).Should().Be(0x34);
    }

    /// <summary>
    ///  Giving slot 6 to its card takes its ports from the built-in disk port.
    /// </summary>
    [TestMethod]
    public void ACardInSlotSixReplacesTheDiskPort()
    {
        Apple2gsBus bus = Bus();
        DiskIIController card = bus.MegaII.Slots.InstallDiskII(slot: 6, SdkModules.BuildDiskII(sectors: 16, s_inputs));
        Read(bus, 0xC0E9);
        card.State(drive: 1).Motor.Should().BeFalse();

        Read(bus, 0xC0E8);
        Write(bus, SlotRegister, 1 << 6);
        Read(bus, 0xC0E9);
        card.State(drive: 1).Motor.Should().BeTrue();
    }

    /// <summary>
    ///  An access to a card's page gives it <c>$C800</c>-<c>$CFFF</c>, which it keeps until an access to <c>$CFFF</c>.
    /// </summary>
    [TestMethod]
    public void ACardTakesTheExpansionSpace()
    {
        Apple2gsBus bus = Bus();
        Apple2SuperDriveCard card = bus.MegaII.Slots.InstallSuperDrive(slot: 5, s_superDrive.Value);

        // Built in, the page is ROM, and the card doesn't see the access.
        Read(bus, 0xC500);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);

        Write(bus, SlotRegister, 1 << 5);
        bus.Peek(0xC500);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None, "a look is not an access");
        Read(bus, 0xC500);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.Card);

        // The host sees the RAM bank that the last port accessed chose.
        Read(bus, 0xC0D3);
        Write(bus, 0xC812, 0x5A);
        card.Ram[(3 * 0x400) + 0x12].Should().Be(0x5A);
        Read(bus, 0xC812).Should().Be(0x5A);
        Read(bus, 0xC0D4);
        Read(bus, 0xC812).Should().NotBe(0x5A);

        Read(bus, 0xCFFF);
        bus.ReadArea(0xC800).Should().Be(Apple2gsMemoryArea.None);
    }

    /// <summary>
    ///  An indexed store's internal clock reads the card: one to a 6522's timer 1 clears its flag, which the write
    ///  alone leaves, as mb-audit finds on real machines.
    /// </summary>
    /// <param name="opcode">The store, with 0 in X.</param>
    /// <param name="cleared">Whether the flag goes.</param>
    [TestMethod]
    [DataRow((byte)0x8D, false, DisplayName = "STA $C404")]
    [DataRow((byte)0x9D, true, DisplayName = "STA $C404,X")]
    public void AnIndexedStoreReadsTheCardToo(byte opcode, bool cleared)
    {
        // LDX #0 and the store.
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program = [0xA2, 0x00, opcode, 0x04, 0xC4];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        rom[0x1_FFFD] = 0xFF;
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        machine.StepInstruction();
        machine.StepInstruction();
        machine.Bus.MegaII.Slots.InstallMockingboard(slot: 4);
        const W65C816BusAccess Data = W65C816BusAccess.Data;
        machine.Bus.Write(0xC02D, Data, 0x10);
        machine.Bus.Write(0xC404, Data, 2);
        machine.Bus.Write(0xC405, Data, 0);
        for (int i = 0; i < 6; i++) { machine.Bus.Read(0xC40D, Data, out _); }
        machine.Bus.Read(0xC40D, Data, out byte flags);
        (flags & 0x40).Should().Be(0x40);

        machine.StepInstruction();
        machine.Bus.Read(0xC40D, Data, out flags);
        (flags & 0x40).Should().Be(cleared ? 0 : 0x40);
    }

    /// <summary>
    ///  A Mockingboard's timer runs with the Mega II's cycles and pulls the processor's interrupt line, until a reset
    ///  or the card comes out.
    /// </summary>
    [TestMethod]
    public void ACardInterrupts()
    {
        Apple2gsBus bus = Bus();
        Mockingboard card = bus.MegaII.Slots.InstallMockingboard(slot: 4);
        Write(bus, SlotRegister, 1 << 4);

        // The left 6522's timer 1, for 256 cycles, and its interrupt.
        Start();
        ulong start = bus.Clock.Cycles;
        while (!bus.MegaII.InterruptRequest && bus.Clock.Cycles - start < 1000) { bus.Clock.FinishCycle(); }
        (bus.Clock.Cycles - start).Should().BeInRange(254, 260);

        bus.Reset();
        bus.MegaII.InterruptRequest.Should().BeFalse();
        Write(bus, SlotRegister, 1 << 4);
        Start();
        RunPastTimer();
        bus.MegaII.InterruptRequest.Should().BeTrue();
        bus.Peek(0xC40D).Should().Be(0xC0, "a look does not acknowledge");
        bus.MegaII.InterruptRequest.Should().BeTrue();
        Read(bus, 0xC404);
        bus.MegaII.InterruptRequest.Should().BeFalse();
        card.InterruptRequested.Should().BeFalse();

        Start();
        RunPastTimer();
        bus.MegaII.InterruptRequest.Should().BeTrue();
        bus.MegaII.Slots.Remove(4);
        bus.MegaII.InterruptRequest.Should().BeFalse();

        void RunPastTimer()
        {
            for (int i = 0; i < 300; i++) { bus.Clock.FinishCycle(); }
        }

        void Start()
        {
            Write(bus, 0xC40E, 0xC0);
            Write(bus, 0xC404, 0x00);
            Write(bus, 0xC405, 0x01);
        }
    }

    /// <summary>
    ///  Each Mockingboard's sound is in the machine's, and as loud as the other's.
    /// </summary>
    [TestMethod]
    public void MockingboardsAreHeard()
    {
        Apple2gsBus bus = Bus();
        bus.MegaII.Slots.InstallMockingboard(slot: 4);
        bus.MegaII.Slots.InstallMockingboard(slot: 5);
        Write(bus, SlotRegister, (1 << 4) | (1 << 5));
        bus.MegaII.Slots.MixSound().Should().Be(0);
        SetVolume(page: 0xC400);
        float one = bus.MegaII.Slots.MixSound();
        one.Should().BePositive();
        CollectingAudioSink sink = new();
        bus.MegaII.Audio.Sink = sink;

        // Long enough for the output's filter to settle, then the second card's step.
        RunCycles(500_000);
        int still = sink.Samples.Length;
        float before = sink.Samples[^1];
        SetVolume(page: 0xC500);
        bus.MegaII.Slots.MixSound().Should().BeApproximately(2 * one, 0.001f);
        RunCycles(1000);
        (sink.Samples[still + 10] - before).Should().BeApproximately(one / 8, 0.005f);

        void RunCycles(int cycles)
        {
            for (int i = 0; i < cycles; i++) { bus.Clock.FinishCycle(); }
            bus.MegaII.Audio.Flush();
        }

        // Turns off the tone and noise of the left sound chip's channels, which leaves each at its volume, and turns
        // the first up.
        void SetVolume(uint page)
        {
            Write(bus, page + 2, 0xFF);
            Write(bus, page + 3, 0xFF);
            Write(bus, page, 0x04);
            SetRegister(page, register: 7, value: 0x3F);
            SetRegister(page, register: 8, value: 0x0F);
        }

        // Port B's low bits are the sound chip's: 7 latches the register's number, 6 writes it and 4 rests.
        void SetRegister(uint page, byte register, byte value)
        {
            Write(bus, page + 1, register);
            Write(bus, page, 7);
            Write(bus, page, 4);
            Write(bus, page + 1, value);
            Write(bus, page, 6);
            Write(bus, page, 4);
        }
    }

    /// <summary>
    ///  A slot takes one card, and the machine lists the drives of those that are in.
    /// </summary>
    [TestMethod]
    public void CardsGoInAndComeOut()
    {
        byte[] rom = new byte[0x2_0000];
        Apple2gsMachine machine = new(Apple2gsRomVersion.Rom01, rom);
        Apple2gsSlots slots = machine.Bus.MegaII.Slots;
        slots.InstallBlockController();
        slots.InstallDiskII(slot: 6, SdkModules.BuildDiskII(sectors: 16, s_inputs));
        slots.InstallProFile(slot: 2);
        Names().Should().Equal("slot2profile", "disk1", "disk2", "blockController");

        slots.IsFree(6).Should().BeFalse();
        slots.IsFree(5).Should().BeTrue();
        slots.IsFree(0).Should().BeFalse();
        slots.IsFree(8).Should().BeFalse();
        ((Action)(() => slots.InstallProFile(slot: 6))).Should().Throw<InvalidOperationException>();
        ((Action)(() => slots.InstallMockingboard(slot: 0))).Should().Throw<InvalidOperationException>();
        ((Action)(() => slots.Remove(5))).Should().Throw<InvalidOperationException>();

        slots.Remove(6);
        slots.IsFree(6).Should().BeTrue();
        Names().Should().Equal("slot2profile", "blockController");

        // The slots' devices, without the disk port's drives and the serial ports.
        IEnumerable<string> Names() => ((IMachine)machine).Devices
            .Select(device => device.Id)
            .Where(id => !id.StartsWith("disk35", StringComparison.Ordinal)
                && !id.StartsWith("disk525", StringComparison.Ordinal)
                && !id.StartsWith("serial", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A change of a slot's setting keeps the checksum that the firmware looks for. The settings are the standard
    ///  ones, as ROM 01 writes them.
    /// </summary>
    [TestMethod]
    public void BatteryRamKeepsItsChecksum()
    {
        byte[] ram = new byte[Apple2gsBatteryRam.Size];
        Action set = () => Apple2gsBatteryRam.SetSlot(ram, slot: 6, card: true);
        set.Should().Throw<InvalidOperationException>();

        ram.AsSpan().Fill(0xFF);
        byte[] settings = Convert.FromHexString(
            "0000000100000D060201010001000000"
                + "000007060201010000000F0606000506"
                + "01000000000000010000000003020202"
                + "00000000000000000800010203040506"
                + "070A000102030405060708090A0B0C0D"
                + "0E0F");

        settings.CopyTo(ram, 0);
        Apple2gsBatteryRam.IsValid(ram).Should().BeFalse();
        Convert.FromHexString("1324B98E").CopyTo(ram, 0xFC);
        Apple2gsBatteryRam.IsValid(ram).Should().BeTrue();

        Apple2gsBatteryRam.SetSlot(ram, slot: 6, card: true);
        ram[0x26].Should().Be(1);
        Apple2gsBatteryRam.IsValid(ram).Should().BeTrue();
        Apple2gsBatteryRam.SetSlot(ram, slot: 6, card: false);
        ram.AsSpan(0xFC).ToArray().Should().Equal(0x13, 0x24, 0xB9, 0x8E);
    }

    /// <summary>
    ///  The startup scan finds each card, ProDOS 8 starts BASIC.SYSTEM from its disk, and BASIC saves a program on it
    ///  and runs it from there. Slot 7 is its card's by the standard settings, and the settings give the others to
    ///  theirs. With a Disk II card the firmware turns on the detector that slows the machine for the slot's motor.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="card">The card.</param>
    /// <param name="slot">The slot.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01, "block", 7)]
    [DataRow(Apple2gsRomVersion.Rom03, "block", 7)]
    [DataRow(Apple2gsRomVersion.Rom01, "profile", 2)]
    [DataRow(Apple2gsRomVersion.Rom01, "diskII", 6)]
    [DataRow(Apple2gsRomVersion.Rom03, "diskII", 4)]
    [DataRow(Apple2gsRomVersion.Rom01, "superDrive", 5)]
    [DataRow(Apple2gsRomVersion.Rom03, "superDrive", 7)]
    public void ProDos8RunsFromACard(Apple2gsRomVersion version, string card, int slot)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        if (slot != 7)
        {
            // The first power-up writes the standard settings in the battery RAM, which the next one keeps.
            machine.RunUntil("Check startup device", seconds: 30);
            Span<byte> settings = machine.Bus.MegaII.Vgc.RealTimeClock.Ram;
            Apple2gsBatteryRam.SetSlot(settings, slot, card: true);
            machine = Apple2gsRoms.LoadMachineOrSkip(version);
            settings.CopyTo(machine.Bus.MegaII.Vgc.RealTimeClock.Ram);
        }

        byte[] image = Apple2gsSystemDiskTests.BuildProDos8OrSkip(card == "diskII" ? 280 : 1600);
        Apple2gsSlots slots = machine.Bus.MegaII.Slots;
        switch (card)
        {
            case "block":
                slots.InstallBlockController(new MemoryBlockDevice(image, isReadOnly: false));
                break;
            case "profile":
                Apple2ProFileCard proFile = slots.InstallProFile(slot);
                proFile.Drive.Insert(new MemoryBlockDevice(image, isReadOnly: false), "test", "PO");
                break;
            case "diskII":
                DiskIIController diskII = slots.InstallDiskII(slot, SdkModules.BuildDiskII(sectors: 16, s_inputs));
                diskII.Mount(drive: 1, DiskIIImage.Load(image, ".po", writable: true).Disk);
                break;
            default:
                slots.InstallSuperDrive(slot, s_superDrive.Value).GetDrive(drive: 1).Insert(Disk35Disk.Load(image));
                break;
        }

        machine.RunUntil("PRODOS BASIC", seconds: 40);
        if (card == "diskII") { (machine.Bus.Speed & (1 << (slot - 4))).Should().NotBe(0, "the detector is on"); }
        machine.Type("10 PRINT 355/113\rSAVE PI\rNEW\rCAT\r");
        machine.RunUntil("BLOCKS FREE", seconds: 30);
        machine.Screen().Should().Contain(" PI              BAS");
        machine.Type("RUN PI\r");
        machine.RunUntil("3.14159292");
    }
}
