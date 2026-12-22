// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Coco;
using Retrocore.Media.Trs80;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Dragon 32 as a machine: what its <see cref="CocoBoard"/> changes, checked on the bus with blank ROMs, and its
///  BASIC from the dump.
/// </summary>
[TestClass]
public class DragonMachineTests
{
    private const int UnitsPerField = 312 * CocoTiming.UnitsPerLine;

    private static CocoMachine Blank(int kilobytes = 32) => new(
        new() { Model = CocoModel.Dragon32, RamKilobytes = kilobytes },
        CocoRoms.ForDragon32(new byte[CocoRoms.DragonBasicSize]));

    private static CocoMachine Booted()
    {
        CocoMachine machine = new(new() { Model = CocoModel.Dragon32 }, CocoTestRoms.Dragon32());
        machine.Run(2 * (ulong)machine.Configuration.Board.ClockHertz);
        return machine;
    }

    // Makes port B of PIA 0 outputs, as the ROM does, and all of port A inputs.
    private static void OpenKeyboard(CocoBus bus)
    {
        bus.Write(0xFF03, 0x00);
        bus.Write(0xFF02, 0xFF);
        bus.Write(0xFF01, 0x04);
        bus.Write(0xFF03, 0x04);
    }

    /// <summary>
    ///  The board's clock is a 14.218 MHz crystal's: the CPU at 888,625 Hz and 312 lines a field, just under 50 a second.
    /// </summary>
    [TestMethod]
    public void RunsAtItsOwnClock()
    {
        CocoMachine machine = Blank();
        IMachineClock clock = machine;
        clock.TicksPerSecond.Hertz.Should().Be(14_218_000 / 8.0);
        clock.ReferenceHertz.Should().Be(888_625);
        machine.Bus.VideoOutput.CyclesPerFrame.Should().Be(312 * CocoTiming.CyclesPerLine);
        (machine.Configuration.Board.ClockHertz / machine.Bus.VideoOutput.CyclesPerFrame).Should().BeApproximately(49.967, 0.001);
        ((IMachine)machine).Id.Should().Be("dragon");
        CocoBoard.Coco.LinesPerField.Should().Be(262);
        CocoBoard.Dragon32.LinesPerField.Should().Be(312);
    }

    /// <summary>
    ///  A field has 312 lines, with field sync low for 71: the VDG's 46 and the 25 the board adds. PIA 0 gets the VDG's 262
    ///  line pulses alone, none in the two stops of 25 lines, the first 24 lines after field sync falls.
    /// </summary>
    [TestMethod]
    public void BoardStopsTheVdgTwiceAField()
    {
        CocoBus bus = Blank().Bus;
        CocoVideo video = bus.Video ?? throw new InvalidOperationException("A Dragon has a VDG.");

        // To the start of the next field, whose first line follows a stop.
        while (video.FieldSync) { bus.Tick(1); }
        while (!video.FieldSync) { bus.Tick(1); }

        List<int> pulses = [];
        int low = 0;
        int fell = 0;
        bool sync = video.HorizontalSync;
        bool field = video.FieldSync;
        for (int unit = 1; unit <= UnitsPerField; unit++)
        {
            bus.Tick(1);
            if (sync && !video.HorizontalSync) { pulses.Add(unit / CocoTiming.UnitsPerLine); }
            if (field && !video.FieldSync) { fell = unit / CocoTiming.UnitsPerLine; }
            sync = video.HorizontalSync;
            field = video.FieldSync;
            if (!field) { low++; }
        }

        video.FieldSync.Should().BeTrue("the field has just ended");
        fell.Should().Be(25 + CocoVideo.FieldSyncLine);
        low.Should().Be(71 * CocoTiming.UnitsPerLine);
        int[] stopped = [.. Enumerable.Range(0, 312).Except(pulses)];
        stopped.Should().Equal([.. Enumerable.Range(0, 25), .. Enumerable.Range(fell + 24, 25)]);
        pulses.Should().HaveCount(262);
    }

    /// <summary>
    ///  The digits are on PA0 and PA1 and the letters on PA2 to PA5, in the CoCo's columns; ENTER's row stays.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="row">Its row, PA0 to PA6.</param>
    /// <param name="column">Its column, PB0 to PB7.</param>
    [TestMethod]
    [DataRow(CocoKey.D0, 0, 0)]
    [DataRow(CocoKey.D7, 0, 7)]
    [DataRow(CocoKey.D8, 1, 0)]
    [DataRow(CocoKey.Slash, 1, 7)]
    [DataRow(CocoKey.At, 2, 0)]
    [DataRow(CocoKey.G, 2, 7)]
    [DataRow(CocoKey.H, 3, 0)]
    [DataRow(CocoKey.P, 4, 0)]
    [DataRow(CocoKey.X, 5, 0)]
    [DataRow(CocoKey.Space, 5, 7)]
    [DataRow(CocoKey.Enter, 6, 0)]
    [DataRow(CocoKey.Shift, 6, 7)]
    public void KeyboardHasTheDragonsRows(CocoKey key, int row, int column)
    {
        CocoBus bus = Blank().Bus;
        OpenKeyboard(bus);
        bus.Keyboard.Set(key, pressed: true);
        bus.Keyboard.IsPressed(key).Should().BeTrue();
        for (int strobe = 0; strobe < 8; strobe++)
        {
            bus.Write(0xFF02, (byte)~(1 << strobe));
            int expected = strobe == column ? 0x7F & ~(1 << row) : 0x7F;
            (bus.Read(0xFF00) & 0x7F).Should().Be(expected, $"column {strobe}");
        }

        bus.Keyboard.Set(key, pressed: false);
        bus.Keyboard.AnyPressed.Should().BeFalse();
    }

    /// <summary>
    ///  PIA 1's PB2, the RAM strap, is low at 32 and 64 KB, whatever PIA 0's PB6 does, and PB0 reads a ready printer.
    /// </summary>
    /// <param name="kilobytes">The RAM.</param>
    [TestMethod]
    [DataRow(32)]
    [DataRow(64)]
    public void RamStrapIsLow(int kilobytes)
    {
        CocoMachine machine = Blank(kilobytes);
        CocoBus bus = machine.Bus;
        bus.Write(0xFF23, 0x04);
        OpenKeyboard(bus);
        foreach (byte columns in (byte[])[0xFF, 0xBF])
        {
            bus.Write(0xFF02, columns);
            machine.StepCycle();
            (bus.Read(0xFF22) & 0x05).Should().Be(0);
        }
    }

    /// <summary>
    ///  The printer takes port B's character as PA1 rises, once it is an output, and acknowledges it on CA1.
    /// </summary>
    [TestMethod]
    public void PrinterTakesTheCharacterAsItIsStrobed()
    {
        CocoBus bus = Blank().Bus;
        OpenKeyboard(bus);
        DragonPrinterPort printer = bus.Printer ?? throw new InvalidOperationException("A Dragon has a printer port.");
        bus.Tick(2);
        printer.Device.Held.ToArray().Should().BeEmpty("PA1 is not an output yet");

        bus.Write(0xFF20, 0xFE);
        bus.Write(0xFF21, 0x04);
        bus.Tick(2);
        bus.Write(0xFF02, (byte)'D');
        bus.Tick(2);
        printer.Device.Held.ToArray().Should().BeEmpty();
        (bus.Pia1.ControlA & 0x80).Should().Be(0);

        bus.Write(0xFF20, 0x02);
        bus.Tick(2);
        bus.Tick(2);
        (bus.Pia1.ControlA & 0x80).Should().Be(0x80, "the acknowledge fell on CA1");
        bus.Write(0xFF20, 0x00);
        bus.Tick(2);
        printer.Device.Held.ToArray().Should().Equal((byte)'D');

        FluentActions.Invoking(() => bus.SerialPort).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Its BASIC is one area from <c>$8000</c> to <c>$BFFF</c>, with the vectors at the top of memory.
    /// </summary>
    [TestMethod]
    public void BasicIsOneRom()
    {
        byte[] rom = [.. Enumerable.Range(0, CocoRoms.DragonBasicSize).Select(at => (byte)((at >> 8) ^ at))];
        CocoBus bus = new CocoMachine(new() { Model = CocoModel.Dragon32 }, CocoRoms.ForDragon32(rom)).Bus;
        for (int at = 0; at < rom.Length; at++) { bus.Read((ushort)(0x8000 + at)).Should().Be(rom[at]); }
        for (int at = 0; at < 0x20; at++) { bus.Read((ushort)(0xFFE0 + at)).Should().Be(rom[0x3FE0 + at]); }

        ushort[] basic = [0x8000, 0x9FFF, 0xA000, 0xBFFF, 0xFFE0, 0xFFFF];
        foreach (ushort address in basic) { bus.Area(address).Should().Be(CocoMemoryArea.DragonBasic); }
        bus.Area(0x7FFF).Should().Be(CocoMemoryArea.Ram);
        bus.Area(0xC000).Should().Be(CocoMemoryArea.None);
        bus.Area(0xFF00).Should().Be(CocoMemoryArea.Io);
    }

    /// <summary>
    ///  The configuration refuses RAM, a VDG, ROMs and paks the machine never had.
    /// </summary>
    [TestMethod]
    public void RefusesWhatDoesNotFit()
    {
        CocoRoms dragon = CocoRoms.ForDragon32(new byte[CocoRoms.DragonBasicSize]);
        CocoRoms coco = CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []);
        CocoConfiguration dragon32 = new() { Model = CocoModel.Dragon32 };
        dragon32.RamBytes.Should().Be(32 * 1024);
        ((Action[])
        [
            () => _ = new CocoMachine(dragon32 with { RamKilobytes = 16 }, dragon),
            () => _ = new CocoMachine(dragon32 with { LowercaseVdg = true }, dragon),
            () => _ = new CocoMachine(dragon32, coco),
            () => _ = new CocoMachine(new(), dragon),
            () => _ = new CocoMachine(dragon32, dragon, new CocoDiskController(new byte[CocoRoms.BasicSize])),
            () => new CocoMachine(dragon32, dragon).Bus.Rs232Pak = new CocoRs232Pak(),
            () => new CocoMachine(dragon32, dragon).Bus.CartridgePort = new CocoMultiPak(),
            () =>
            {
                CocoBus bus = new CocoMachine(dragon32, dragon).Bus;
                bus.Cartridge = new(new byte[0x2000]);
                bus.Rs232Pak = new CocoRs232Pak();
            },
            () => CocoRoms.ForDragon32(new byte[CocoRoms.BasicSize])
        ]).Should().AllSatisfy(build => build.Should().Throw<ArgumentException>());
    }

    /// <summary>
    ///  Two-color graphics have no artifact colors on a PAL machine, where an NTSC CoCo shows them: of a row of alternate
    ///  dots, two together differ, rather than making one color.
    /// </summary>
    [TestMethod]
    public void ShowsNoArtifactColors()
    {
        AlternateDotsDiffer(Blank()).Should().BeTrue();
        AlternateDotsDiffer(new(new(), CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []))).Should().BeFalse();

        static bool AlternateDotsDiffer(CocoMachine machine)
        {
            // All of PIA 1's port B outputs, for the 256 by 192 two-color mode.
            CocoBus bus = machine.Bus;
            bus.Write(0xFF22, 0xF8);
            bus.Write(0xFF23, 0x04);
            bus.Write(0xFF22, 0xF8);
            bus.Ram[..0x1800].Fill(0xAA);
            byte[] pixels = new byte[bus.VideoOutput.Width * bus.VideoOutput.Height * 4];
            bus.VideoOutput.Render(pixels, scanned: false);
            int middle = ((bus.VideoOutput.Width * 100) + 100) * 4;
            return !pixels.AsSpan(middle, 4).SequenceEqual(pixels.AsSpan(middle + 4, 4));
        }
    }

    /// <summary>
    ///  Its BASIC signs on, runs a typed line, and prints with <c>LLIST</c>.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootsTypesAndPrints()
    {
        CocoMachine machine = Booted();
        CocoMachineTests.Screen(machine).Should().Contain("(C) 1982 DRAGON DATA LTD").And.Contain("OK");
        CocoMachineTests.Type(machine, "10 PRINT 6*7\rRUN\rLLIST\r");
        machine.Run((ulong)machine.Configuration.Board.ClockHertz);
        CocoMachineTests.Screen(machine).Should().Contain(" 42");
        Encoding.ASCII.GetString((machine.Bus.Printer ?? throw new InvalidOperationException()).Device.Held)
            .Should().Be("10 PRINT 6*7\r");
    }

    /// <summary>
    ///  <c>SOUND</c> strobes the printer, as its middle level sets PA1 with the DAC's bits.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SoundStrobesThePrinter()
    {
        CocoMachine machine = Booted();
        DragonPrinterPort printer = machine.Bus.Printer ?? throw new InvalidOperationException("A Dragon has a printer port.");
        CocoMachineTests.Type(machine, "PRINT 1\r");
        printer.Device.Written.Should().Be(0);
        printer.Device.Held.ToArray().Should().BeEmpty();
        CocoMachineTests.Type(machine, "SOUND 200,2\r");
        printer.Device.Held.ToArray().Should().NotBeEmpty();
    }

    /// <summary>
    ///  A program saved with <c>CSAVE</c> loads with <c>CLOAD</c>, and saving sends nothing to the printer.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SavesAndLoadsATape()
    {
        CocoMachine machine = Booted();
        CocoMachineTests.Type(machine, "10 PRINT \"TAPED\"\r");
        CassetteImage tape = new();
        machine.Cassette.Record(tape, "tape", "cas");
        CocoMachineTests.Type(machine, "CSAVE \"PROG\"\r");
        machine.Run(6 * (ulong)machine.Configuration.Board.ClockHertz);
        machine.Cassette.Eject();
        (machine.Bus.Printer ?? throw new InvalidOperationException()).Device.Held.ToArray().Should().BeEmpty();

        CocoMachineTests.Type(machine, "NEW\r");
        machine.Cassette.Play(tape, "tape");
        CocoMachineTests.Type(machine, "CLOAD\r");
        machine.Run(8 * (ulong)machine.Configuration.Board.ClockHertz);
        CocoMachineTests.Type(machine, "RUN\r");
        CocoMachineTests.Screen(machine).Should().Contain("\nTAPED");
    }
}
