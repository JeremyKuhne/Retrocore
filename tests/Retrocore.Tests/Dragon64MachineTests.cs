// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Dragon 64, Tano Dragon 64, Dragon 200 and 200-E as machines: their serial port, second ROM and address decoding on
///  blank ROMs, and their 64K mode and serial commands in the ROMs.
/// </summary>
[TestClass]
public class Dragon64MachineTests
{
    private const ushort Data = 0xFF04;
    private const ushort Status = 0xFF05;
    private const ushort Command = 0xFF06;
    private const ushort Control = 0xFF07;

    private static byte[] Rom(byte seed) =>
        [.. Enumerable.Range(0, CocoRoms.DragonBasicSize).Select(at => (byte)((at >> 8) ^ at ^ seed))];

    private static CocoMachine Blank(CocoModel model = CocoModel.Dragon64) =>
        new(new() { Model = model }, CocoRoms.ForDragon64(
            Rom(0x00),
            Rom(0x5A),
            model == CocoModel.Dragon200E ? new byte[CocoRoms.CharacterRomSize] : []));

    private static CocoMachine Booted(CocoModel model)
    {
        CocoMachine machine = new(new() { Model = model }, CocoTestRoms.Dragon(model));
        Seconds(machine, 2);
        return machine;
    }

    private static void Seconds(CocoMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * machine.Configuration.Board.ClockHertz));

    private static DragonSerialPort Serial(CocoMachine machine) =>
        machine.Bus.DragonSerial ?? throw new InvalidOperationException("A Dragon 64 has a serial port.");

    /// <summary>
    ///  Each model has 64 KB and its own board: the Dragons' PAL field, and the Tano's NTSC one with artifact colors.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="name">Its name.</param>
    /// <param name="lines">The lines in its field.</param>
    /// <param name="hertz">Its CPU clock.</param>
    [TestMethod]
    [DataRow(CocoModel.Dragon64, "Dragon 64", 312, 888_625)]
    [DataRow(CocoModel.Tano64, "Tano Dragon 64", 262, 894_886)]
    [DataRow(CocoModel.Dragon200, "Dragon 200", 312, 888_625)]
    [DataRow(CocoModel.Dragon200E, "Dragon 200-E", 312, 888_625)]
    public void EachModelHasItsBoard(CocoModel model, string name, int lines, int hertz)
    {
        CocoMachine machine = Blank(model);
        CocoBoard board = machine.Configuration.Board;
        board.Name.Should().Be(name);
        board.LinesPerField.Should().Be(lines);
        board.ArtifactColors.Should().Be(model == CocoModel.Tano64);
        ((IMachineClock)machine).ReferenceHertz.Should().Be(hertz);
        machine.Bus.Ram.Length.Should().Be(0x10000);
        ((IMachine)machine).Id.Should().Be("dragon");
        machine.Devices.Select(device => device.Id).Should().Contain(["printer", "serial"]);
    }

    /// <summary>
    ///  The PIAs answer where A2 is low. Where it is high the ACIA answers below <c>$FF20</c>, every eight bytes, and
    ///  nothing does above it.
    /// </summary>
    [TestMethod]
    public void TheAciaAnswersBetweenThePias()
    {
        CocoBus bus = Blank().Bus;
        byte open = bus.Read(0xFFFF);
        foreach (int at in (int[])[0x00, 0x08, 0x10, 0x18])
        {
            bus.Write((ushort)(Control + at), (byte)(0x10 + at));
            bus.Read(Control).Should().Be((byte)(0x10 + at));
            bus.Peek((ushort)(Control + at)).Should().Be((byte)(0x10 + at));
            bus.Area((ushort)(Control + at)).Should().Be(CocoMemoryArea.Io);
            bus.Write((ushort)(0xFF03 + at), 0x04);
            bus.Read(0xFF03).Should().Be(0x04);
            bus.Write((ushort)(0xFF03 + at), 0x00);

            bus.Read((ushort)(0xFF27 + at)).Should().Be(open);
            bus.Peek((ushort)(0xFF27 + at)).Should().Be(open);
            bus.Area((ushort)(0xFF27 + at)).Should().Be(CocoMemoryArea.None);
            bus.Area((ushort)(0xFF23 + at)).Should().Be(CocoMemoryArea.Io);
            bus.Write((ushort)(0xFF27 + at), 0x04);
            bus.Read(0xFF23).Should().Be(0x00, "nothing took the write");
        }
    }

    /// <summary>
    ///  PIA 1's PB2 low maps the second ROM, its vectors too; high, or as an input, the first. RESET maps the first.
    /// </summary>
    [TestMethod]
    public void Pb2SelectsTheRom()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        byte[] first = Rom(0x00);
        byte[] second = Rom(0x5A);
        Mapped(first);

        // PB2 as an output, low from reset.
        bus.Write(0xFF22, 0x04);
        Mapped(second);
        bus.Write(0xFF23, 0x04);
        bus.Write(0xFF22, 0x04);
        Mapped(first);
        bus.Write(0xFF22, 0x00);
        Mapped(second);
        machine.Reset();
        Mapped(first);

        // As an input it reads its pull-up.
        bus.Write(0xFF23, 0x04);
        (bus.Read(0xFF22) & 0x04).Should().Be(0x04);

        void Mapped(byte[] rom)
        {
            foreach (int at in (int[])[0x0000, 0x1FFF, 0x2000, 0x3FFF])
            {
                bus.Read((ushort)(0x8000 + at)).Should().Be(rom[at]);
                bus.Peek((ushort)(0x8000 + at)).Should().Be(rom[at]);
            }

            for (int at = 0x3FE0; at < 0x4000; at++) { bus.Read((ushort)(0xC000 + at)).Should().Be(rom[at]); }
        }
    }

    /// <summary>
    ///  The ACIA's interrupt drives IRQ, sending goes on with DTR off, and RESET clears the chip.
    /// </summary>
    [TestMethod]
    public void TheSerialPortSendsAndInterrupts()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        DragonSerialPort serial = Serial(machine);

        // 19200 baud, eight bits, the transmitter on and DTR off, as the ROM has it at 1200.
        bus.Write(Control, 0x1F);
        bus.Write(Command, 0x0A);
        bus.Write(Data, (byte)'A');
        for (int cycle = 0; cycle <= serial.CyclesPerCharacter + 1; cycle++) { bus.Tick(2); }
        serial.Device.Held.ToArray().Should().Equal((byte)'A');
        bus.InterruptRequested.Should().BeFalse();

        serial.CanReceive.Should().BeFalse("DTR is off");
        bus.Write(Command, 0x09);
        serial.CanReceive.Should().BeTrue();
        serial.Receive((byte)'B');
        bus.InterruptRequested.Should().BeTrue();
        bus.FastInterruptRequested.Should().BeFalse();
        (bus.Read(Status) & Acia6551.ReceiveFull).Should().NotBe(0);
        bus.InterruptRequested.Should().BeFalse("reading the status clears it");
        bus.Read(Data).Should().Be((byte)'B');

        machine.Reset();
        bus.Read(Control).Should().Be(0);
        bus.Read(Command).Should().Be(0);
    }

    /// <summary>
    ///  The machines refuse other RAM sizes and each other's ROMs.
    /// </summary>
    [TestMethod]
    public void RefusesWhatDoesNotFit()
    {
        CocoRoms two = CocoRoms.ForDragon64(Rom(0), Rom(1));
        CocoConfiguration dragon64 = new() { Model = CocoModel.Dragon64 };
        ((Action[])
        [
            () => _ = new CocoMachine(dragon64 with { RamKilobytes = 32 }, two),
            () => _ = new CocoMachine(dragon64, CocoRoms.ForDragon32(Rom(0))),
            () => _ = new CocoMachine(new() { Model = CocoModel.Dragon32 }, two),
            () => _ = new CocoMachine(new() { Model = CocoModel.Dragon200E }, two),
            () => _ = new CocoMachine(dragon64, CocoRoms.ForDragon64(Rom(0), Rom(1), new byte[CocoRoms.CharacterRomSize])),
            () => CocoRoms.ForDragon64(Rom(0), Rom(1), characters: new byte[1]),
            () => CocoRoms.ForDragon64(Rom(0), basic64: []),
            () => CocoRoms.ForDragon64(basic: [], Rom(0))
        ]).Should().AllSatisfy(build => build.Should().Throw<ArgumentException>());
    }

    /// <summary>
    ///  <c>EXEC 48000</c> starts the 64K mode, keeping the program, and RESET stays in it.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Dragon64)]
    [DataRow(CocoModel.Tano64)]
    [DataRow(CocoModel.Dragon200)]
    [TestCategory("Conformance")]
    public void Exec48000StartsThe64KMode(CocoModel model)
    {
        CocoMachine machine = Booted(model);
        CocoMachineTests.Screen(machine).Should().Contain("(C) 1982 DRAGON DATA LTD").And.Contain("OK");
        CocoMachineTests.Type(machine, "10 PRINT 6*7\rEXEC 48000\r");
        Seconds(machine, 2);
        machine.Bus.Sam.MapType1.Should().BeTrue();
        CocoMachineTests.Type(machine, "CLS:RUN\rPRINT MEM\r");
        Seconds(machine, 1);
        string screen = CocoMachineTests.Screen(machine);
        screen.Should().Contain(" 42");

        // The supplement gives 41241 bytes free with nothing in memory; the program and its line take the rest.
        screen.Should().MatchRegex(@" 412[0-4]\d");

        machine.Reset();
        Seconds(machine, 2);
        machine.Bus.Sam.MapType1.Should().BeTrue();
        CocoMachineTests.Type(machine, "CLS:RUN\r");
        Seconds(machine, 1);
        CocoMachineTests.Screen(machine).Should().Contain(" 42");
    }

    /// <summary>
    ///  <c>POKE &amp;H3FF,1</c> sends <c>LLIST</c> to the serial port and not the printer port, in both modes.
    /// </summary>
    /// <param name="mode64K">Whether to start the 64K mode first.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [TestCategory("Conformance")]
    public void ListsToTheSerialPort(bool mode64K)
    {
        CocoMachine machine = Booted(CocoModel.Dragon64);
        if (mode64K)
        {
            CocoMachineTests.Type(machine, "EXEC\r");
            Seconds(machine, 2);
        }

        CocoMachineTests.Type(machine, "10 PRINT 6*7\rPOKE &H3FF,1\rLLIST\r");
        Seconds(machine, 1);
        Encoding.ASCII.GetString(Serial(machine).Device.Held).Should().Be("10 PRINT 6*7\r");
        (machine.Bus.Printer ?? throw new InvalidOperationException()).Device.Held.ToArray().Should().BeEmpty();
    }

    /// <summary>
    ///  <c>DLOAD</c> always ends in <c>?IO ERROR</c>, as the ROM has it, and loads a program from a host once its fault is
    ///  mended.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   DLOAD takes a clear zero flag from <c>SERIN</c> as a timeout, as the CoCo's serial routine returns it. The Dragon's
    ///   <c>SERIN</c> never times out, and returns the flags it was called with, which are clear from the second byte of a
    ///   block on. Setting the flag first, in the empty bytes at <c>$BFE9</c>, is all it needs.
    ///  </para>
    /// </remarks>
    /// <param name="mended">Whether to mend the ROM.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [TestCategory("Conformance")]
    public void DownloadsOnlyWithTheRomMended(bool mended)
    {
        CocoRoms dump = CocoTestRoms.Dragon(CocoModel.Dragon64);
        byte[] basic = [.. dump.ExtendedBasic.Span, .. dump.ColorBasic.Span];
        if (mended)
        {
            // SERIN's entry, JMP $BE7B, goes by ORCC #$04.
            basic.AsSpan(0x2A, 3).ToArray().Should().Equal(0x7E, 0xBE, 0x7B);
            basic.AsSpan(0x3FE9, 5).ToArray().Should().AllBeEquivalentTo((byte)0);
            ((byte[])[0x7E, 0xBF, 0xE9]).CopyTo(basic, 0x2A);
            ((byte[])[0x1A, 0x04, 0x7E, 0xBE, 0x7B]).CopyTo(basic, 0x3FE9);
        }

        CocoMachine machine = new(new() { Model = CocoModel.Dragon64 }, CocoRoms.ForDragon64(basic, dump.Basic64.Span));
        Seconds(machine, 2);
        DownloadHost host = new(Serial(machine), "10 PRINT \"DOWN\";\"LOADED\"\r"u8.ToArray());
        CocoMachineTests.Type(machine, "DLOAD \"PROG\"\r");
        Seconds(machine, 6);
        host.Asked.Should().Be("PROG    ");
        CocoMachineTests.Screen(machine).Contains("?IO ERROR", StringComparison.Ordinal).Should().Be(!mended);
        CocoMachineTests.Type(machine, "CLS:RUN\r");
        Seconds(machine, 1);
        CocoMachineTests.Screen(machine).Contains("DOWNLOADED", StringComparison.Ordinal).Should().Be(mended);
    }

    /// <summary>
    ///  The supplement's program for receiving a character reads what the other end sends.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ReceivesFromBasic()
    {
        CocoMachine machine = Booted(CocoModel.Dragon64);
        CocoMachineTests.Type(machine, "10 POKE &HFF06,PEEK(&HFF06) OR 1\r");
        CocoMachineTests.Type(machine, "20 IF (PEEK(&HFF05) AND 8)=0 THEN 20\r");
        CocoMachineTests.Type(machine, "30 POKE &HFF06,PEEK(&HFF06) AND &HFE\r");
        CocoMachineTests.Type(machine, "40 PRINT CHR$(PEEK(&HFF04));:GOTO 10\rCLS:RUN\r");
        Serial(machine).Sender.Send("HELLO, DRAGON"u8);
        Seconds(machine, 3);
        CocoMachineTests.Screen(machine).Should().StartWith("HELLO, DRAGON");
    }
}
