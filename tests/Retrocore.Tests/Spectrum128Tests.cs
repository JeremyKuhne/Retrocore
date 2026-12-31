// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Spectrum;
using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  What a Spectrum 128 and a +2 have that a 48K machine hasn't: pages of RAM, a second ROM and screen, the sound chip,
///  another timing, and snapshots of them.
/// </summary>
[TestClass]
public class Spectrum128Tests
{
    private const ushort BankPort = 0x7FFD;
    private const ushort ChipAddressPort = 0xFFFD;
    private const ushort ChipDataPort = 0xBFFD;

    /// <summary>
    ///  Each page comes at $C000, pages 5 and 2 are the ones below it too, and the ULA shares the odd ones. The manual
    ///  names the debugger's areas by page.
    /// </summary>
    [TestMethod]
    public void EightPages()
    {
        SpectrumBus bus = Machine().Bus;
        for (byte page = 0; page < 8; page++)
        {
            bus.Out(BankPort, page);
            bus.Write(0xC123, (byte)(0x80 + page));
        }

        for (byte page = 0; page < 8; page++)
        {
            bus.Out(BankPort, page);
            bus.Read(0xC123).Should().Be((byte)(0x80 + page));
            bus.Page(page)[0x123].Should().Be((byte)(0x80 + page));
            bus.IsShared(0xC123).Should().Be((page & 1) != 0);
            bus.AreaAt(0xC123).ToString().Should().Be(page == 0 ? "Ram" : $"Page{page}");
        }

        bus.Read(0x4123).Should().Be(0x85);
        bus.Read(0x8123).Should().Be(0x82);
    }

    /// <summary>
    ///  Bit 4 of the bank register chooses the ROM, and bit 5 stops it changing until a reset, which also clears it.
    /// </summary>
    [TestMethod]
    public void RomsAndLock()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        bus.Read(0).Should().Be(0x10);
        bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom);

        // Any port with A1 and A15 clear.
        bus.Out(0x0001, 0x31);
        bus.Read(0).Should().Be(0x11);
        bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom1);
        bus.Out(BankPort, 0);
        bus.BankRegister.Should().Be(0x31);
        machine.Reset();
        bus.BankRegister.Should().Be(0);
        bus.Read(0).Should().Be(0x10);
        bus.AreaAt(0xC000).Should().Be(SpectrumMemoryArea.Ram);

        // Ports with A1 or A15 set are others.
        bus.Out(0x7FFF, 0x11);
        bus.Out(0xFFFD, 0x11);
        bus.BankRegister.Should().Be(0);
    }

    /// <summary>
    ///  Reading the bank register's port writes what is on the bus to it, which in the border is $FF.
    /// </summary>
    [TestMethod]
    public void ReadingTheBankPortWritesIt()
    {
        SpectrumBus bus = Machine().Bus;
        bus.In(BankPort).Should().Be(0xFF);
        bus.BankRegister.Should().Be(0x3F);

        // A joystick interface that answers the same address puts its byte on the bus.
        bus = Machine().Bus;
        bus.JoystickInterface = SpectrumJoystickInterface.Kempston;
        bus.SetJoystick(0, SpectrumJoystick.Fire);
        bus.In(0x0001).Should().Be(0x10);
        bus.BankRegister.Should().Be(0x10);
    }

    /// <summary>
    ///  Bit 3 shows page 7 in place of 5, wherever the Z80 has it.
    /// </summary>
    [TestMethod]
    public void SecondScreen()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        bus.Page(5)[0x1800] = 0x08;
        bus.Page(7)[0x1800] = 0x10;
        byte[] pixels = new byte[bus.Ula.Width * bus.Ula.Height * 4];
        int first = ((SpectrumUla.TopBorder * bus.Ula.Width) + SpectrumUla.SideBorder) * 4;
        bus.Ula.Render(pixels, scanned: false);
        pixels.AsSpan(first, 4).ToArray().Should().Equal(0, 0, 0xBF, 0xFF);
        bus.Out(BankPort, 0x08);
        bus.ShownPage.Should().Be(7);
        bus.Ula.Render(pixels, scanned: false);
        pixels.AsSpan(first, 4).ToArray().Should().Equal(0xBF, 0, 0, 0xFF);
    }

    /// <summary>
    ///  The sound chip's registers are chosen and read at $FFFD and written at $BFFD, and the chip is heard.
    /// </summary>
    [TestMethod]
    public void SoundChip()
    {
        SpectrumMachine machine = Machine();
        SpectrumBus bus = machine.Bus;
        foreach ((byte register, byte value) in (ReadOnlySpan<(byte, byte)>)[(0, 0xFE), (7, 0x3E), (8, 0x0F)])
        {
            bus.Out(ChipAddressPort, register);
            bus.Out(ChipDataPort, value);
            bus.In(ChipAddressPort).Should().Be(value);
        }

        bus.Out(ChipAddressPort, 0);
        bus.In(ChipAddressPort).Should().Be(0xFE);

        // Half of a period of 16 times 254 of the chip's clocks, which are two of the Z80's.
        SampleRecorder sound = new();
        ((IAudioSource)machine).Attach(sound);
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 4);
        ((IAudioSource)machine).Flush();
        float middle = (sound.Values.Max() + sound.Values.Min()) / 2;
        int rises = sound.Values.Zip(sound.Values.Skip(1)).Count(pair => pair.First < middle && pair.Second >= middle);
        rises.Should().BeInRange(34, 36, "it is a tone of 436 Hz for 0.08 s");

        machine.Reset();
        bus.In(ChipAddressPort).Should().Be(0xFF, "a reset deselects the chip");
        bus.Out(ChipAddressPort, 0);
        bus.In(ChipAddressPort).Should().Be(0);
    }

    /// <summary>
    ///  A 48K machine has none of it: its ROM and RAM stay, and nothing answers the chip's port.
    /// </summary>
    [TestMethod]
    public void NoneOnA48K()
    {
        SpectrumBus bus = new SpectrumMachine(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize])).Bus;
        bus.Out(BankPort, 0x17);
        bus.BankRegister.Should().Be(0);
        bus.AreaAt(0xC000).Should().Be(SpectrumMemoryArea.Ram);
        bus.In(ChipAddressPort).Should().Be(0xFF);
        ((Action)(() => _ = new SpectrumMachine(SpectrumModel.Spectrum48K, Roms()))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new SpectrumMachine(SpectrumModel.Plus2, new(new byte[SpectrumRoms.RomSize]))))
            .Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A frame is 311 lines of 228 T-states, and the Z80 waits for the ULA from T-state 14361 of it.
    /// </summary>
    /// <param name="cycle">The T-state.</param>
    /// <param name="wait">The T-states an opcode's fetch from the shared RAM waits in it.</param>
    [TestMethod]
    [DataRow(14360, 0)]
    [DataRow(14361, 6)]
    [DataRow(14366, 1)]
    [DataRow(14367, 0)]
    [DataRow(14369, 6)]
    [DataRow(14361 + 228, 6)]
    [DataRow(14361 + (191 * 228), 6)]
    [DataRow(14361 + (192 * 228), 0)]
    public void FetchesWaitForThePicture(int cycle, int wait)
    {
        SpectrumMachine machine = Machine();
        machine.Bus.Ula.CyclesPerFrame.Should().Be(70908);
        machine.Bus.Out(BankPort, 1);
        foreach ((ushort address, int expected) in (ReadOnlySpan<(ushort, int)>)[(0x6000, wait), (0xE000, wait), (0x8000, 0)])
        {
            machine.Bus.Ula.MoveTo(cycle);
            machine.Processor.Registers = machine.Processor.Registers with { PC = address };
            machine.StepInstruction().Cycles.Should().Be((ulong)(4 + expected));
        }
    }

    /// <summary>
    ///  A border written by an OUT that ends just before one of four T-states is seen from the picture's first column.
    ///  On a 128 they are 26 later than on a 48K machine, as the FAQ has them (14339 to 14342, and 14365 to 14368).
    ///  MAME's are one earlier on a 48K machine, but photographs of a 48K, a 128 and a +2 running Mark Woodmass's IR
    ///  Contention agree with the FAQ. This looks ten lines above the picture.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="end">The first of them.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K, 14339)]
    [DataRow(SpectrumModel.Spectrum128, 14365)]
    public void BorderChangesAtTheDocumentedPlace(SpectrumModel model, int end)
    {
        const int OutCycles = 11;
        for (int late = -1; late <= 4; late++)
        {
            SpectrumMachine machine = Machine(model);
            SpectrumUla ula = machine.Bus.Ula;
            ula.MoveTo(end + late - OutCycles - (10 * ula.Timing.CyclesPerLine));
            machine.Bus.Write(0x8000, 0xD3);
            machine.Bus.Write(0x8001, 0xFE);
            machine.Processor.Registers = machine.Processor.Registers with { A = 7, PC = 0x8000 };
            machine.StepInstruction().Cycles.Should().Be(OutCycles);
            machine.Run((ulong)ula.Timing.CyclesPerLine);
            byte[] pixels = new byte[ula.Width * ula.Height * 4];
            ula.Render(pixels, scanned: true);
            int line = (SpectrumUla.TopBorder - 10) * ula.Width;
            int column = Enumerable.Range(0, ula.Width).First(x => pixels[(line + x) * 4] != 0);
            column.Should().Be(SpectrumUla.SideBorder + (late < 0 ? -8 : late > 3 ? 8 : 0));
        }
    }

    /// <summary>
    ///  A 128's .sna file has the page at $C000 with the rest of the Z80's space, and the others after it, that page
    ///  again if it is 5 or 2.
    /// </summary>
    /// <param name="bank">The bank register.</param>
    [TestMethod]
    [DataRow((byte)0x10)]
    [DataRow((byte)0x0B)]
    [DataRow((byte)0x05)]
    [DataRow((byte)0x22)]
    public void Sna(byte bank)
    {
        int upper = bank & 7;
        byte[] header = new byte[27];
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(0x17), 0x3000);
        header[0x19] = 1;
        header[0x1A] = 4;
        IEnumerable<int> rest = Enumerable.Range(0, 8).Where(page => page is not (5 or 2) && page != upper);
        byte[] file =
        [
            .. header, .. Page(5), .. Page(2), .. Page(upper),
            0x34, 0x12, bank, 0, .. rest.SelectMany(Page)
        ];

        SpectrumSnapshot snapshot = SpectrumSnapshot.Read(file);
        snapshot.BankRegister.Should().Be(bank);
        SpectrumMachine machine = Machine();
        machine.Load(snapshot);
        ShouldHavePages(machine);
        machine.Bus.BankRegister.Should().Be(bank);
        machine.Bus.Ula.Border.Should().Be(4);
        machine.Processor.Registers.PC.Should().Be(0x1234);
        machine.Processor.Registers.SP.Should().Be(0x3000);

        SpectrumMachine small = new(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]));
        ((Action)(() => small.Load(snapshot))).Should().Throw<ArgumentException>();
        file[27 + 0xC000 + 2] = (byte)(upper is 5 or 2 ? 0 : 5);
        ((Action)(() => SpectrumSnapshot.Read(file))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A 128's .z80 file, of version 2 or 3, has all its pages, the bank register and the sound chip.
    /// </summary>
    /// <param name="extra">The bytes the version adds to the header.</param>
    /// <param name="hardware">The machine's number.</param>
    [TestMethod]
    [DataRow(23, (byte)3)]
    [DataRow(54, (byte)4)]
    [DataRow(54, (byte)12)]
    public void Z80(int extra, byte hardware)
    {
        byte[] header = new byte[30 + 2 + extra];
        header[30] = (byte)extra;
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(32), 0x1234);
        header[34] = hardware;
        header[35] = 0x1E;
        header[38] = 9;
        for (int register = 0; register < 13; register++) { header[39 + register] = (byte)(register + 1); }
        if (extra > 23)
        {
            // The first T-state of the frame's second quarter.
            BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(55), 17726);
            header[57] = 0;
        }

        byte[] file =
        [
            .. header,
            .. Enumerable.Range(0, 8).SelectMany(page => (byte[])[0xFF, 0xFF, (byte)(page + 3), .. Page(page)])
        ];

        SpectrumMachine machine = Machine();
        machine.Load(SpectrumSnapshot.Read(file));
        ShouldHavePages(machine);
        machine.Bus.BankRegister.Should().Be(0x1E);
        machine.Processor.Registers.PC.Should().Be(0x1234);
        machine.Bus.In(ChipAddressPort).Should().Be(10);
        machine.Bus.Out(ChipAddressPort, 0);
        machine.Bus.In(ChipAddressPort).Should().Be(1);
        if (extra > 23) { machine.Bus.Ula.Cycle.Should().Be(17727); }

        ((Action)(() => SpectrumSnapshot.Read(file.AsSpan(0, file.Length - 0x4003)))).Should()
            .Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A 48K machine's snapshot runs on a 128 with 48K BASIC's ROM, page 0 and the bank register locked.
    /// </summary>
    [TestMethod]
    public void SnapshotOfA48K()
    {
        SpectrumMachine machine = Machine();
        machine.Load(SpectrumSnapshot.Read(SpectrumInstructionProgram.CreateSnapshot(0x3F)));
        machine.Bus.BankRegister.Should().Be(0x30);
        machine.Bus.Read(0).Should().Be(0x11);
        machine.Reset();
        machine.Bus.Read(0).Should().Be(0x10);
    }

    /// <summary>
    ///  The menu leads to 128 BASIC, where words are typed letter by letter, and to 48 BASIC, which has the keywords.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum128)]
    [DataRow(SpectrumModel.Plus2)]
    public void RomRunsBasic(SpectrumModel model)
    {
        SpectrumMachine machine = new(model, SpectrumMameTraces.LoadRoms(model));
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 150);
        Type(machine, "\u001F\r");
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 50);
        Type(machine, "print 6*7\r");
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 50);
        SpectrumMachineTests.ScreenText(machine, 0).Should().Be("print 6*7");
        SpectrumMachineTests.ScreenText(machine, 1).Should().Be("42");

        // The first key after a program's output only brings the editor back.
        Type(machine, "\r");
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 50);
        Type(machine, "spectrum\r");
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 50);
        machine.Bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom1);
        Type(machine, "p6*8\r");
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 50);
        SpectrumMachineTests.ScreenText(machine, 1).Should().Be("48");
    }

    private static void Type(SpectrumMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
    }

    private static void ShouldHavePages(SpectrumMachine machine)
    {
        for (int page = 0; page < 8; page++) { machine.Bus.Page(page).ToArray().Should().Equal(Page(page)); }
    }

    private static byte[] Page(int number)
    {
        byte[] page = new byte[SpectrumBus.PageSize];
        page.AsSpan().Fill((byte)(0xA0 + number));
        return page;
    }

    // ROMs that start with $10 and $11.
    private static SpectrumRoms Roms()
    {
        byte[] editor = new byte[SpectrumRoms.RomSize];
        byte[] basic = new byte[SpectrumRoms.RomSize];
        editor[0] = 0x10;
        basic[0] = 0x11;
        return new(editor, basic);
    }

    private static SpectrumMachine Machine(SpectrumModel model = SpectrumModel.Spectrum128) =>
        new(model, model >= SpectrumModel.Spectrum128 ? Roms() : new(new byte[SpectrumRoms.RomSize]));
}
