// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The FS-A1WX's board, without its ROMs: the slots within slots 0 and 3, the mapper, the built-in programs' banks, the
///  Kanji ROM, Panasonic's ports, the YM2413, the keyboard and the disk controller.
/// </summary>
[TestClass]
public class FsA1wxMachineTests
{
    // The first byte of each ROM.
    private const byte Bios = 0x11;
    private const byte SubRom = 0x22;
    private const byte KanjiDriver = 0x33;
    private const byte Music = 0x44;
    private const byte Disk = 0x55;

    /// <summary>
    ///  Slots 0 and 3 each have a register at <c>$FFFF</c>, which the slot shown in page 3 answers, and their ROMs and RAM
    ///  are each in a place of their own.
    /// </summary>
    [TestMethod]
    public void BothExpandedSlotsHoldTheirRoms()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.Read(0x0000).Should().Be(Bios);
        bus.SubslotAt(0x0000).Should().Be(0);
        bus.AreaAt(0x7FFF).Should().Be(MsxMemoryArea.Rom);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Empty);

        // Slot 0 in every page: 0-2 in page 1.
        bus.Write(0xFFFF, 0b00_00_10_00);
        bus.Read(0xFFFF).Should().Be(0b11_11_01_11);
        bus.Read(0x4000).Should().Be(Music);
        bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.Music);
        bus.Write(0xFFFF, 0b10_10_10_10);
        bus.AreaAt(0x0000).Should().Be(MsxMemoryArea.Empty);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Empty);

        // Slot 3, whose register is another: 3-1 in pages 0 to 2, and the RAM in page 3.
        Select(bus, 0xFF);
        bus.Read(0xFFFF).Should().Be(0xFF);
        bus.Write(0xFFFF, 0b00_01_01_01);
        bus.Read(0xFFFF).Should().Be(0b11_10_10_10);
        bus.Read(0x0000).Should().Be(SubRom);
        bus.Read(0x4000).Should().Be(KanjiDriver);
        bus.Read(0xBFFF).Should().Be(KanjiDriver + 1);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.KanjiDriver);
        bus.AreaAt(0xC000).Should().Be(MsxMemoryArea.Ram);

        // 3-2, the disk interface, whose registers are in page 2 too.
        bus.Write(0xFFFF, 0b00_10_10_10);
        bus.AreaAt(0x0000).Should().Be(MsxMemoryArea.Empty);
        bus.Read(0x4000).Should().Be(Disk);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Empty);
        bus.AreaAt(0xBFFA).Should().Be(MsxMemoryArea.DiskInterface);

        // 3-3, the built-in programs.
        bus.Write(0xFFFF, 0b11_11_11_11);
        bus.AreaAt(0x0000).Should().Be(MsxMemoryArea.Firmware);
        bus.AreaAt(0xC000).Should().Be(MsxMemoryArea.Empty);
        ((IMemoryInspection)machine).KindAt(0x0000).Should().Be(MemoryKind.Rom);

        // Slot 0's register is still what it was.
        Select(bus, 0b00_11_11_11);
        bus.Read(0xFFFF).Should().Be(0b01_01_01_01);

        machine.Reset();
        bus.Read(0x0000).Should().Be(Bios);
        bus.SubslotAt(0x4000).Should().Be(0);
    }

    /// <summary>
    ///  The mapper shows the RAM's four segments, and its registers read back with bit 7 set.
    /// </summary>
    [TestMethod]
    public void MapperShowsSegments()
    {
        MsxBus bus = Machine().Bus;
        Select(bus, 0xFF);
        for (int segment = 0; segment < 8; segment++)
        {
            bus.Out(0xFD, (byte)segment);
            bus.In(0xFD).Should().Be((byte)(0x80 | segment));
            bus.Write(0x4001, (byte)segment);
            bus.Ram[((segment & 3) << 14) | 1].Should().Be((byte)segment);
        }

        bus.RamIndex(0x4001).Should().Be(0xC001);
    }

    /// <summary>
    ///  Six registers set the banks of the built-in programs, which read back while the control byte says so; banks
    ///  <c>$80</c> to <c>$83</c> are the RAM, which pages 0 and 2 can write.
    /// </summary>
    [TestMethod]
    public void FirmwareSwitchesBanks()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        Select(bus, 0b00_11_11_11);
        SelectWithin(bus, 0xFF);
        ReadOnlySpan<ushort> registers = [0x6000, 0x6400, 0x6800, 0x6C00, 0x7000, 0x7800];
        for (int page = 0; page < registers.Length; page++) { bus.Write(registers[page], (byte)(0x20 + page)); }
        for (int page = 0; page < registers.Length; page++)
        {
            bus.Read((ushort)(page * 0x2000)).Should().Be((byte)(0x20 + page));
        }

        bus.Read(0x7FF0).Should().Be(0, "the ROM's byte, not a bank");
        bus.Write(0x7FF9, 0x04);
        for (int page = 0; page < 8; page++)
        {
            bus.Read((ushort)(0x7FF0 + page)).Should().Be((byte)(page < 6 ? 0x20 + page : 0));
        }

        bus.Write(0x7FF9, 0);
        bus.Write(0x2000, 0x99);
        bus.Read(0x2000).Should().Be(0x21, "a ROM takes no write");
        foreach (ushort register in registers) { bus.Write(register, 0x81); }
        bus.Write(0x0000, 0x5A);
        bus.Read(0xA000).Should().Be(0x5A);
        bus.Write(0xA001, 0x5B);
        bus.Read(0x4001).Should().Be(0x5B);
        bus.Write(0x4002, 0x5C);
        bus.Read(0x0002).Should().Be(0xFF, "page 1's writes go nowhere");
        bus.Write(0x6000, 0x83);
        bus.Read(0x0000).Should().Be(0x5A, "the RAM is there twice");
        bus.Write(0x6000, 0x82);
        bus.Read(0x0000).Should().Be(0xFF);
        bus.Write(0x6000, 0x84);
        bus.Read(0x0000).Should().Be(0x84);

        machine.Reset();
        MsxFirmware firmware = bus.Firmware ?? throw new AssertFailedException();
        firmware.Banks.ToArray().Should().OnlyContain(bank => bank == 0);
        firmware.Ram[0x2000].Should().Be(0x5A, "a battery keeps the RAM");
    }

    /// <summary>
    ///  A character's halves select it in a level of the Kanji ROM, whose reads step through its 32 bytes, while the
    ///  system control port connects that level.
    /// </summary>
    [TestMethod]
    public void KanjiRomGivesCharacters()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.In(0xD9).Should().Be(0xFF, "a reset leaves it disconnected");
        bus.Out(0xF5, 0x01);
        bus.Out(0xD8, 0xC5);
        bus.Out(0xD9, 0x43);
        for (int index = 0; index < 33; index++) { bus.In(0xD9).Should().Be(KanjiByte(0, 0x0C5, index)); }
        bus.In(0xDB).Should().Be(0xFF);

        bus.Out(0xF5, 0x02);
        bus.In(0xD9).Should().Be(0xFF);
        bus.Out(0xDB, 0x3F);
        bus.Out(0xDA, 0x01);
        bus.In(0xDB).Should().Be(KanjiByte(1, 0xFC1, 0));
        bus.In(0xDB).Should().Be(KanjiByte(1, 0xFC1, 1));
        machine.Reset();
        bus.In(0xDB).Should().Be(0xFF);
    }

    /// <summary>
    ///  Panasonic's ports answer once their number is written, with the program switch and the colors for a
    ///  character's dots.
    /// </summary>
    [TestMethod]
    public void PanasonicPortsAnswerWhenSelected()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        MsxPanasonicPorts ports = bus.PanasonicPorts ?? throw new AssertFailedException();
        bus.In(0x40).Should().Be(0xFF);
        bus.Out(0x40, 0x08);
        bus.In(0x40).Should().Be(0xF7);
        bus.In(0x41).Should().Be(0xFF);
        ports.ProgramSwitch = true;
        bus.In(0x41).Should().Be(0x7F);
        bus.Out(0x43, 0x2E);
        bus.Out(0x44, 0b1001_1100);
        bus.In(0x43).Should().Be(0xE2);
        bus.In(0x43).Should().Be(0x2E);
        bus.In(0x43).Should().Be(0xEE);
        bus.In(0x43).Should().Be(0x22);
        bus.In(0x43).Should().Be(0xE2, "the dots go around");
        bus.Out(0x40, 0x01);
        bus.In(0x41).Should().Be(0xFF, "another maker's device");
        bus.Out(0x40, 0x08);
        machine.Reset();
        bus.In(0x40).Should().Be(0xFF);
        ports.ProgramSwitch.Should().BeTrue("it is a switch");
    }

    /// <summary>
    ///  Port <c>$F4</c> keeps a byte that a reset sets to <c>$FF</c>, and the clock answers while <c>$F5</c> connects it.
    /// </summary>
    [TestMethod]
    public void ResetStatusAndClock()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.In(0xF4).Should().Be(0xFF);
        bus.Out(0xF4, 0x7F);
        bus.In(0xF4).Should().Be(0x7F);
        machine.Reset();
        bus.In(0xF4).Should().Be(0xFF);

        bus.In(0xF5).Should().Be(0xFF);
        bus.In(0xB5).Should().Be(0xFF, "reading the port connects nothing");
        bus.Out(0xF5, 0x80);
        bus.Out(0xB4, 0x0D);
        bus.Out(0xB5, 0x0A);
        bus.In(0xB5).Should().Be(0xFA);
    }

    /// <summary>
    ///  A note written to the YM2413's ports is heard, and a reset silences it and the V9958's picture.
    /// </summary>
    [TestMethod]
    public void MusicIsHeardUntilReset()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        foreach ((byte register, byte value) in new (byte, byte)[] { (0x30, 0x80), (0x10, 0x20), (0x20, 0x19) })
        {
            bus.Out(0x7C, register);
            machine.Run(50);
            bus.Out(0x7D, value);
            machine.Run(100);
        }

        PeakAudioSink sink = new();
        bus.Audio.Sink = sink;

        // A channel's swing of two ninths becomes a third, as one of the AY-3-8910's.
        float loudest = 0;
        for (int samples = 0; samples < 5000; samples++)
        {
            machine.Run(Ym2413.ClocksPerSample);
            loudest = Math.Max(loudest, Math.Abs(bus.Audio.Music?.Output ?? 0));
        }

        bus.Audio.Flush();
        loudest.Should().BeGreaterThan(0.08f);
        sink.Peak.Should().BeInRange(loudest * 1.2f, loudest * 1.6f, "a sample averages the peaks");

        bus.Video.Should().BeOfType<V9958>();
        bus.Out(0x99, 0x44);
        bus.Out(0x99, 0x87);
        machine.Run(100);
        bus.V9938?.Registers[7].Should().Be(0x44);
        machine.Reset();
        bus.V9938?.Registers[7].Should().Be(0, "its reset pin is on the board's line");
        for (int samples = 0; samples < 1000; samples++)
        {
            machine.Run(Ym2413.ClocksPerSample);
            bus.Audio.Music?.Output.Should().Be(0);
        }
    }

    /// <summary>
    ///  The keyboard has the Japanese layout's characters, and rows for the keypad and for 実行 and 取消.
    /// </summary>
    [TestMethod]
    public void KeyboardIsJapanese()
    {
        MsxMachine machine = Machine();
        MsxKeyboard keyboard = machine.Bus.Keyboard;
        keyboard.IsJapanese.Should().BeTrue();
        List<(MsxKey Key, MsxKey? With)?> keys =
            [.. Enumerable.Range(' ', 95).Select(code => MsxTyping.Key(code, japanese: true))];

        keys.Should().NotContainNulls().And.OnlyHaveUniqueItems();
        MsxTyping.Key('@', japanese: true).Should().Be(((MsxKey, MsxKey?))(MsxKey.OpenBracket, null));
        MsxTyping.Key('_', japanese: true).Should().Be(((MsxKey, MsxKey?))(MsxKey.DeadAccent, MsxKey.Shift));

        ((IKeyMatrix)machine).Press(MsxMachine.FirstMatrixKey + (int)MsxKey.Execute).Should().BeTrue();
        keyboard.Read(11).Should().Be(0xFD);
        keyboard.SetKey(MsxKey.Execute, down: false);
        keyboard.SetKey(MsxKey.Cancel, down: true);
        keyboard.Read(11).Should().Be(0xF7);
        keyboard.SetKey(MsxKey.Keypad4, down: true);
        keyboard.Read(9).Should().Be(0x7F);
        MsxMachine older = new(new MsxRoms(new byte[MsxRoms.BiosSize]));
        ((IKeyMatrix)older).Press(MsxMachine.FirstMatrixKey + (int)MsxKey.Cancel).Should().BeFalse("it has no such key");
        machine.Bus.Typing.Type('@').Should().BeTrue();
        machine.Run(1000);
        keyboard.Read(1).Should().Be(0xDF);
    }

    /// <summary>
    ///  CAPS LOCK is typed on every MSX, and the kana key, alone and with SHIFT, 実行 and 取消 on a Japanese keyboard,
    ///  which the sound chip's port A says is a JIS one.
    /// </summary>
    [TestMethod]
    public void JapaneseKeysAreTyped()
    {
        MsxMachine machine = Machine();
        MsxMachine older = new(new MsxRoms(new byte[MsxRoms.BiosSize]));
        (int Code, MsxKey Key, MsxKey? With)[] keys =
        [
            (MsxTyping.CapsKey, MsxKey.Caps, null),
            (MsxTyping.KanaKey, MsxKey.Code, null),
            (MsxTyping.RomanKanaKey, MsxKey.Code, MsxKey.Shift),
            (MsxTyping.ExecuteKey, MsxKey.Execute, null),
            (MsxTyping.CancelKey, MsxKey.Cancel, null)
        ];

        foreach ((int code, MsxKey key, MsxKey? with) in keys)
        {
            MsxTyping.Key(code, japanese: true).Should().Be((key, with));
            machine.Bus.Typing.Type(code).Should().BeTrue();
            older.Bus.Typing.Type(code).Should().Be(code == MsxTyping.CapsKey);
        }

        machine.Bus.Typing.Type(MsxTyping.CancelKey + 1).Should().BeFalse();
        ((IKeyboard)machine).MaximumCode.Should().Be(MsxTyping.CancelKey, "the debug host refuses codes above it");
        (JoystickPort(machine.Bus) & 0x40).Should().Be(0x40);
        (JoystickPort(older.Bus) & 0x40).Should().Be(0);

        static byte JoystickPort(MsxBus bus)
        {
            bus.Out(0xA0, 14);
            return bus.In(0xA2);
        }
    }

    /// <summary>
    ///  The disk controller's READY is the drive's own, active while a disk turns in it, or held active by the chip's
    ///  output C4, which a write changes only with the bit above it.
    /// </summary>
    [TestMethod]
    public void ReadyIsTheDrivesUnlessHeld()
    {
        MsxTc8566DiskInterface disks = new(new byte[MsxDiskInterface.RomSize]);
        disks.Read(0x7FFA).Should().Be(0, "the board's reset holds the controller's RESET");
        disks.Write(0x7FF8, 0x14);
        DriveStatus(disks).Should().Be(0x18, "at track 0 of a drive with two sides, with no disk");
        disks.Write(0x7FF9, 0x30);
        disks.Write(0xBFF9, 0x03);
        disks.Write(0xBFF9, 0x02);
        DriveStatus(disks).Should().Be(0x38, "C4 is still on");
        disks.Write(0x7FF9, 0x20);
        DriveStatus(disks).Should().Be(0x18);
        disks.Chip.Insert(0, StDiskFormat.Read(new byte[720 * 1024]));
        DriveStatus(disks).Should().Be(0x38);
        disks.Write(0x7FF8, 0x04);
        DriveStatus(disks).Should().Be(0x18, "the disk stands still");
        disks.Read(0x8000).Should().Be(0xFF);
        disks.Answers(0x8000).Should().BeFalse();

        MsxMachine machine = MsxMachine.CreateFsA1wx(Roms(), disks);
        machine.Reset();
        disks.Control.Should().Be(0);
        machine.Devices.Should().Contain(disks.Drives);
    }

    /// <summary>
    ///  A terminal count, a 1 after a 0 in the control byte, ends the command that reads the disk.
    /// </summary>
    [TestMethod]
    public void TerminalCountEndsRead()
    {
        MsxTc8566DiskInterface disks = new(new byte[MsxDiskInterface.RomSize]);
        disks.Chip.Insert(0, StDiskFormat.Read(new byte[720 * 1024]));
        disks.Write(0x7FF8, 0x14);
        Command(disks, 0x03, 0xDF, 0x03);
        Command(disks, 0x46, 0x00, 0x00, 0x00, 0x01, 0x02, 0x09, 0x50, 0xFF);
        for (int count = 0; count < 512; count++)
        {
            WaitFor(disks, 0xF0, 0xF0);
            disks.Read(0x7FFB).Should().Be(0);
        }

        disks.Write(0x7FF9, 0x02);
        disks.Write(0x7FF9, 0x03);
        WaitFor(disks, 0xF0, 0xD0);
        (disks.Read(0x7FFB) & 0xC0).Should().Be(0, "it ended well");
    }

    /// <summary>
    ///  Each ROM has its size, and the machine needs its own set.
    /// </summary>
    [TestMethod]
    public void RomsHaveTheirSizes()
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        byte[] page = new byte[0x4000];
        byte[] programs = new byte[MsxFirmware.RomSize];
        Action driver = () => _ = new MsxRoms(bios, page, page, page, programs, new byte[MsxKanjiRom.Size]);
        driver.Should().Throw<ArgumentException>().WithMessage("*Kanji driver*");
        Action firmware = () => _ = new MsxFirmware(bios);
        firmware.Should().Throw<ArgumentException>().WithMessage("*2 MB*");
        Action kanji = () => _ = new MsxKanjiRom(bios);
        kanji.Should().Throw<ArgumentException>().WithMessage("*256K*");
        Action disk = () => _ = new MsxTc8566DiskInterface(bios);
        disk.Should().Throw<ArgumentException>().WithMessage("*16K*");
        Action plain = () => MsxMachine.CreateFsA1wx(new(bios, page));
        plain.Should().Throw<ArgumentException>().WithMessage("*own ROMs*");
    }

    private static byte DriveStatus(MsxTc8566DiskInterface disks)
    {
        Command(disks, 0x04, 0x00);
        WaitFor(disks, 0xC0, 0xC0);
        return disks.Read(0x7FFB);
    }

    private static void Command(MsxTc8566DiskInterface disks, params ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            WaitFor(disks, 0xC0, 0x80);
            disks.Write(0x7FFB, value);
        }
    }

    private static void WaitFor(MsxTc8566DiskInterface disks, int mask, int status)
    {
        for (int cycles = 0; (disks.Peek(0x7FFA) & mask) != status; cycles++)
        {
            cycles.Should().BeLessThan(MsxTiming.ClockHertz);
            disks.Tick();
        }
    }

    // Selects each page's slot, on port A of the 8255 as the BIOS sets it up.
    private static void Select(MsxBus bus, byte slots)
    {
        bus.Out(0xAB, 0x82);
        bus.Out(0xA8, slots);
    }

    // Selects slot 3's own four, through page 3.
    private static void SelectWithin(MsxBus bus, byte slots)
    {
        byte before = bus.In(0xA8);
        bus.Out(0xA8, (byte)(before | 0xC0));
        bus.Write(0xFFFF, slots);
        bus.Out(0xA8, before);
    }

    private static MsxMachine Machine()
    {
        byte[] disk = new byte[MsxDiskInterface.RomSize];
        disk[0] = Disk;
        return MsxMachine.CreateFsA1wx(Roms(), new(disk));
    }

    private static byte KanjiByte(int level, int character, int index) =>
        (byte)((level * 0x80) + character + (index & 31));

    /// <summary>
    ///  Creates the synthetic ROMs for a machine at its reset vector.
    /// </summary>
    /// <returns>The ROM set.</returns>
    internal static MsxRoms Roms()
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios[0] = Bios;
        byte[] subRom = new byte[MsxRoms.SubRomSize];
        subRom[0] = SubRom;
        byte[] driver = new byte[MsxRoms.KanjiDriverSize];
        driver[0] = KanjiDriver;
        driver[^1] = KanjiDriver + 1;
        byte[] music = new byte[MsxRoms.MusicSize];
        music[0] = Music;
        byte[] firmware = new byte[MsxFirmware.RomSize];
        for (int bank = 0; bank < 0x100; bank++) { firmware[bank * 0x2000] = (byte)bank; }
        byte[] kanji = new byte[MsxKanjiRom.Size];
        for (int place = 0; place < kanji.Length; place++)
        {
            kanji[place] = KanjiByte(place >> 17, (place >> 5) & 0xFFF, place & 31);
        }

        return new(bios, subRom, driver, music, firmware, kanji);
    }
}
