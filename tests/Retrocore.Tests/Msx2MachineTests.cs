// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The NMS 8250's board, without its ROMs: the slots within slot 3, the memory mapper, the clock, the V9938's ports,
///  the keypad and the disk interface.
/// </summary>
[TestClass]
public class Msx2MachineTests
{
    // Port A of the 8255 with slot 3 in every page.
    private const byte AllExpanded = 0xFF;

    /// <summary>
    ///  From a reset every page shows slot 0, whose ROM is in the first two alone, and in slot 3 the byte at
    ///  <c>$FFFF</c> selects each page's of the four within, and reads back inverted.
    /// </summary>
    [TestMethod]
    public void ExpandedSlotSelectsEachPage()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.Read(0x0000).Should().Be(0x11);
        bus.AreaAt(0x7FFF).Should().Be(MsxMemoryArea.Rom);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Empty);
        bus.SubslotAt(0x0000).Should().BeNull("slot 0 isn't expanded");
        bus.Read(0xFFFF).Should().Be(0xFF, "nothing is there, and the bus is pulled up");

        Select(bus, AllExpanded);
        bus.Read(0xFFFF).Should().Be(0xFF, "3-0 in every page");
        bus.AreaAt(0xFFFF).Should().Be(MsxMemoryArea.SlotRegister);
        for (int page = 0; page < 4; page++) { bus.Read((ushort)(page << 14)).Should().Be(0x22, "the extension ROM"); }

        // Page 0 the extension ROM, 1 the disk interface, 2 the RAM and 3 nothing.
        bus.Write(0xFFFF, 0b01_10_11_00);
        bus.Read(0xFFFF).Should().Be(0b10_01_00_11);
        bus.SubslotAt(0x4000).Should().Be(3);
        bus.AreaAt(0x0000).Should().Be(MsxMemoryArea.SubRom);
        bus.Read(0x4000).Should().Be(0x33);
        bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.DiskInterface);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Ram);
        bus.AreaAt(0xC000).Should().Be(MsxMemoryArea.Empty);
        bus.Write(0x8000, 0x55);
        bus.Read(0x8000).Should().Be(0x55);
        bus.Write(0xFFFF, 0b10_10_10_10);
        bus.Ram[0x3FFF] = 0x66;
        bus.Read(0xFFFF).Should().Be(0b01_01_01_01, "the register hides the RAM there");

        // Page 3 in another slot leaves $FFFF to it.
        Select(bus, 0x3F);
        bus.Write(0xFFFF, 0);
        bus.SubslotAt(0x0000).Should().Be(2);

        machine.Reset();
        bus.Read(0x0000).Should().Be(0x11);
        Select(bus, AllExpanded);
        bus.SubslotAt(0x8000).Should().Be(0, "a reset clears the register");
    }

    /// <summary>
    ///  The mapper's register for each page has its 16K segment, of eight, and a reset leaves it.
    /// </summary>
    [TestMethod]
    public void MapperShowsSegments()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        ShowRam(bus);
        for (int segment = 0; segment < 8; segment++)
        {
            bus.Out(0xFD, (byte)(0xF8 | segment));
            bus.In(0xFD).Should().Be((byte)(0xF8 | segment), "the bits without a chip are pulled up");
            bus.Write(0x4123, (byte)(0x40 + segment));
        }

        bus.Ram.Length.Should().Be(0x2_0000);
        for (int segment = 0; segment < 8; segment++)
        {
            bus.Ram[(segment << 14) | 0x123].Should().Be((byte)(0x40 + segment));
        }

        bus.Out(0xFE, 5);
        bus.Read(0x8123).Should().Be(0x45);
        bus.RamIndex(0x8123).Should().Be(0x1_4123);
        machine.Reset();
        bus.In(0xFE).Should().Be(0xFD);
        bus.In(0xFC).Should().Be(0xF8);
    }

    /// <summary>
    ///  The clock answers only while bit 7 of port <c>$F5</c> is 1, which a reset clears and reading the port sets,
    ///  and counts the Z80's seconds.
    /// </summary>
    [TestMethod]
    public void ClockAnswersOnceEnabled()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.Clock?.SetTime(new(1986, 5, 4, 3, 2, 1, DateTimeKind.Unspecified), 1980);
        bus.In(0xB5).Should().Be(0xFF);
        bus.Out(0xF5, 0x80);
        bus.In(0xB5).Should().Be(0xF1, "its first register, with four bits");
        bus.Out(0xB4, 2);
        bus.In(0xB5).Should().Be(0xF2);
        bus.Out(0xB5, 7);
        bus.In(0xB5).Should().Be(0xF7);
        bus.Out(0xF5, 0x7F);
        bus.In(0xB5).Should().Be(0xFF);
        bus.In(0xF5).Should().Be(0xFF);
        bus.In(0xB5).Should().Be(0xF7);
        machine.Reset();
        bus.In(0xB5).Should().Be(0xFF);

        machine.Run(MsxTiming.ClockHertz - 1000);
        bus.Clock?.Read(0).Should().Be(1);
        machine.Run(1000);
        bus.Clock?.Read(0).Should().Be(2);
    }

    /// <summary>
    ///  The V9938 has four ports, its frame interrupt is the Z80's INT, and the board's reset doesn't reach it.
    /// </summary>
    [TestMethod]
    public void V9938HasFourPorts()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        V9938 video = bus.V9938 ?? throw new AssertFailedException();
        bus.Tms9918.Should().BeNull();
        ((IMachine)machine).Video.Should().BeSameAs(video);

        // R#16, the palette's color, then color 2, and R#17, the register that port $9B writes: 7.
        bus.Out(0x99, 2);
        bus.Out(0x99, 0x80 | 16);
        bus.Out(0x9A, 0x70);
        bus.Out(0x9A, 0x07);
        video.GetPaletteColor(2).Should().Be((7, 7, 0));
        bus.Out(0x99, 0x80 | 7);
        bus.Out(0x99, 0x80 | 17);
        bus.Out(0x9B, 0x5A);
        video.Registers[7].Should().Be(0x5A);
        bus.Out(0x99, 0x34);
        bus.Out(0x99, 0x52);
        bus.Out(0x98, 0x77);
        video.Memory[0x1234].Should().Be(0x77);
        bus.Out(0x9C, 0x99);
        video.Memory[0x1235].Should().Be(0, "the ports from $9C are something else's");
        bus.In(0x9A).Should().Be(0xFF);

        bus.Out(0x99, 0x20);
        bus.Out(0x99, 0x81);
        machine.Run((ulong)video.CyclesPerFrame + 1);
        bus.InterruptRequest.Should().BeTrue();
        int clock = video.LineClock;
        machine.Reset();
        video.LineClock.Should().Be(clock);
        video.Registers[1].Should().Be(0x20);
        (bus.In(0x99) & 0x80).Should().Be(0x80);
        bus.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  The keypad's keys are in rows of their own, while the SVI-728's digits, comma and point are the main keyboard's
    ///  keys.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="row">Its row on the NMS 8250.</param>
    /// <param name="column">Its column there.</param>
    /// <param name="sviRow">Its row on the SVI-728.</param>
    /// <param name="sviColumn">Its column there.</param>
    [TestMethod]
    [DataRow(MsxKey.KeypadMultiply, 9, 0, 9, 2)]
    [DataRow(MsxKey.KeypadPlus, 9, 1, 9, 0)]
    [DataRow(MsxKey.KeypadDivide, 9, 2, 9, 3)]
    [DataRow(MsxKey.Keypad0, 9, 3, 0, 0)]
    [DataRow(MsxKey.Keypad4, 9, 7, 0, 4)]
    [DataRow(MsxKey.Keypad5, 10, 0, 0, 5)]
    [DataRow(MsxKey.Keypad9, 10, 4, 1, 1)]
    [DataRow(MsxKey.KeypadMinus, 10, 5, 9, 1)]
    [DataRow(MsxKey.KeypadComma, 10, 6, 2, 2)]
    [DataRow(MsxKey.KeypadPeriod, 10, 7, 2, 3)]
    [DataRow(MsxKey.A, 2, 6, 2, 6)]
    public void KeypadHasItsPlaces(MsxKey key, int row, int column, int sviRow, int sviColumn)
    {
        (MsxModel Model, int Row, int Column)[] places =
            [(MsxModel.Nms8250, row, column), (MsxModel.Svi728, sviRow, sviColumn)];

        foreach ((MsxModel model, int at, int bit) in places)
        {
            MsxKeyboard keyboard = new(model);
            keyboard.SetKey(key, down: true);
            keyboard.IsDown(key).Should().BeTrue();
            for (int other = 0; other < 16; other++)
            {
                keyboard.Read(other).Should().Be((byte)(other == at ? ~(1 << bit) : 0xFF));
            }

            keyboard.SetKey(key, down: false);
            keyboard.IsDown(key).Should().BeFalse();
        }
    }

    /// <summary>
    ///  The disk interface's registers are the last eight bytes of every page, its latches read back, and its requests
    ///  are 0 when there is one.
    /// </summary>
    [TestMethod]
    public void DiskRegisters()
    {
        byte[] rom = new byte[MsxDiskInterface.RomSize];
        rom[0x3FF7] = 0x55;
        MsxDiskInterface disks = new(rom, MsxModel.Nms8250);
        disks.Read(0x7FF7).Should().Be(0x55);
        disks.Read(0x3FF7).Should().Be(0xFF, "the ROM is in page 1 alone");
        disks.Read(0x7FB8).Should().Be(0, "the SVI-707's registers aren't here");
        disks.Write(0x7FF8, 0xD0);
        foreach (int page in (int[])[0, 0x4000, 0x8000, 0xC000])
        {
            disks.Write((ushort)(page + 0x3FFA), (byte)(page >> 14));
            disks.Chip.Sector.Should().Be((byte)(page >> 14));
            disks.Peek((ushort)(page + 0x3FFA)).Should().Be((byte)(page >> 14));
        }

        disks.Read(0x7FFC).Should().Be(0xFE);
        disks.Read(0x7FFD).Should().Be(0x7C);
        disks.Chip.SelectedDrive.Should().Be(-1, "the first drive needs its motor");
        disks.Write(0x7FFC, 0xFF);
        disks.Write(0x7FFD, 0x80);
        disks.Read(0x7FFC).Should().Be(0xFF);
        disks.Read(0x7FFD).Should().Be(0xFC);
        disks.Chip.Side.Should().Be(1);
        disks.Chip.SelectedDrive.Should().Be(0);
        disks.Chip.MotorOn.Should().BeTrue();
        disks.Write(0x7FFD, 0x82);
        disks.Chip.SelectedDrive.Should().Be(0);
        disks.Write(0x7FFD, 0x01);
        disks.Chip.SelectedDrive.Should().Be(1);
        disks.Chip.MotorOn.Should().BeFalse();
        disks.Write(0x7FFD, 0x83);
        disks.Chip.SelectedDrive.Should().Be(-1);
        disks.Read(0x7FFE).Should().Be(0xFF);
        disks.Read(0x7FFF).Should().Be(0xFF, "no request, no interrupt");
        disks.Write(0x7FF8, 0xD8);
        disks.Peek(0x7FFF).Should().Be(0xBF, "an interrupt, forced");
        disks.Read(0x7FF8);
        disks.Read(0x7FFF).Should().Be(0xFF);

        // Reading a sector asks for each byte.
        disks.Chip.Insert(0, StDiskFormat.Read(new byte[720 * 1024]));
        disks.Write(0x7FFC, 0);
        disks.Write(0x7FFD, 0x80);
        disks.Write(0x7FFA, 1);
        disks.Write(0x7FF8, 0x88);
        for (int cycles = 0; disks.Read(0x7FFF) == 0xFF; cycles++)
        {
            cycles.Should().BeLessThan(MsxTiming.ClockHertz);
            disks.Chip.Tick();
        }

        disks.Read(0x7FFF).Should().Be(0x7F);

        disks.Write(0x7FFC, 1);
        MsxMachine machine = MsxMachine.CreateNms8250(Roms(), disks);
        machine.Reset();
        disks.Read(0x7FFC).Should().Be(0xFE, "a reset clears both latches");
        disks.Read(0x7FFD).Should().Be(0x7C);
        machine.Devices.Should().Contain(disks.Drives);
    }

    /// <summary>
    ///  Slot 1 has the cartridge, a debugger may write the RAM alone, and an MSX2 needs its extension ROM.
    /// </summary>
    [TestMethod]
    public void CartridgeAndAreas()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        byte[] image = new byte[0x4000];
        (image[0], image[1], image[3]) = ((byte)'A', (byte)'B', 0x40);
        bus.Cartridge = new(image);
        Select(bus, 0b11_10_01_00);
        bus.Read(0x4000).Should().Be((byte)'A');
        bus.CartridgeSlot.Info.Controller.Should().Be("Slot 1");
        bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.Cartridge);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Empty, "slot 2 is empty");

        IMemoryInspection memory = machine;
        bus.Write(0xFFFF, 0b10_10_10_10);
        memory.CanPoke(0xC000).Should().BeTrue();
        memory.CanPoke(0xFFFF).Should().BeFalse();
        memory.KindAt(0xFFFF).Should().Be(MemoryKind.Io);
        memory.KindAt(0x4000).Should().Be(MemoryKind.Rom);
        ((IMachine)machine).Peek(0xFFFF).Should().Be(0b01_01_01_01);

        Action small = () => _ = new MsxRoms(new byte[MsxRoms.BiosSize], new byte[0x2000]);
        small.Should().Throw<ArgumentException>().WithMessage("*16K*");
        Action none = () => MsxMachine.CreateNms8250(new(new byte[MsxRoms.BiosSize]));
        none.Should().Throw<ArgumentException>().WithMessage("*extension ROM*");
    }

    /// <summary>
    ///  Slot 2 has a cartridge of its own: writes to it switch its banks alone, and a reset starts them again.
    /// </summary>
    [TestMethod]
    public void SecondCartridgeIsInSlot2()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        byte[] first = new byte[0x20000], second = new byte[0x20000];
        for (int bank = 0; bank < 16; bank++)
        {
            first[bank * 0x2000] = (byte)bank;
            second[bank * 0x2000] = (byte)(0x80 + bank);
        }

        bus.Cartridge = new(first, MsxCartridgeBoard.Ascii8);
        bus.SecondCartridge = new(second, MsxCartridgeBoard.Ascii8);
        ICartridgeSlot<MsxCartridge> slot = bus.SecondCartridgeSlot ?? throw new AssertFailedException("There is no slot 2.");
        slot.Id.Should().Be("cartridge2");
        slot.Info.Controller.Should().Be("Slot 2");
        machine.Devices.OfType<ICartridgeSlot>().Select(device => device.Info.Name).Should().Equal("Cartridge 1", "Cartridge 2");

        Select(bus, 0b11_10_01_00);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Cartridge2);
        ((IMemoryInspection)machine).KindAt(0x8000).Should().Be(MemoryKind.Rom);
        Select(bus, 0b11_10_10_00);
        bus.Write(0x7000, 5);
        bus.Read(0x8000).Should().Be(0x85);
        Select(bus, 0b11_01_10_00);
        bus.Read(0x8000).Should().Be(0, "the write was slot 2's");

        machine.Reset();
        slot.ResetRequired.Should().BeFalse();
        Select(bus, 0b11_10_10_00);
        bus.Read(0x8000).Should().Be(0x80);

        MsxBus single = new MsxMachine(new MsxRoms(new byte[MsxRoms.BiosSize])).Bus;
        single.SecondCartridgeSlot.Should().BeNull();
        single.SecondCartridge.Should().BeNull();
        single.Invoking(it => it.SecondCartridge = new(second)).Should().Throw<InvalidOperationException>();
    }

    // Selects each page's slot, on port A of the 8255 as the BIOS sets it up.
    private static void Select(MsxBus bus, byte slots)
    {
        bus.Out(0xAB, 0x82);
        bus.Out(0xA8, slots);
    }

    private static void ShowRam(MsxBus bus)
    {
        Select(bus, AllExpanded);
        bus.Write(0xFFFF, 0b10_10_10_10);
    }

    private static MsxMachine Machine()
    {
        byte[] disk = new byte[MsxDiskInterface.RomSize];
        disk[0] = 0x33;
        return MsxMachine.CreateNms8250(Roms(), new(disk, MsxModel.Nms8250));
    }

    private static MsxRoms Roms()
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios[0] = 0x11;
        byte[] extension = new byte[MsxRoms.SubRomSize];
        extension[0] = 0x22;
        return new(bios, extension);
    }
}
