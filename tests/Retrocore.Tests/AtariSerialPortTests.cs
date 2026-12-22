// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Media.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The 850 Interface Module's serial ports: the handler for <c>R1:</c> to <c>R4:</c> as BASIC uses it, against the 850
///  Technical Manual, and the module's commands.
/// </summary>
[TestClass]
public class AtariSerialPortTests
{
    private const int Memlo = 0x02E7;

    private static readonly TimeSpan s_second = TimeSpan.FromSeconds(1);

    // A machine with the ports and BASIC, at READY, with the handler booted from the module.
    private static AtariMachine Booted(AtariModel model = AtariModel.Atari800)
    {
        AtariMachine template = model.IsXl ? AtariXlTests.Machine(model) : AtariMachineTests.Machine(basic: 'C');
        AtariMachine machine = new(template.Bus.Roms, model, left: template.Bus.Left, serialPorts: true);
        AtariMachineTests.RunToReady(machine);
        return machine;
    }

    private static AtariSerialPort Port(AtariMachine machine, int number)
    {
        machine.Bus.SerialPorts.Should().NotBeNull();
        return machine.Devices.OfType<Machines.Devices.OutputDevice>().Any(device => device.Id == $"serial{number}")
            ? machine.Bus.SerialPorts.Ports[number - 1]
            : throw new AssertFailedException($"R{number}: isn't a device.");
    }

    private static string Sent(AtariSerialPort port) => Encoding.Latin1.GetString(port.Device.Held);

    // The program's lines, then RUN, and what it prints until READY.
    private static string[] Run(AtariMachine machine, double seconds, params string[] lines)
    {
        AtariMachineTests.Type(machine, "NEW\r");
        foreach (string line in lines) { AtariMachineTests.Type(machine, line + "\r"); }

        // CTRL+CLEAR, which leaves only what the program prints.
        AtariMachineTests.Type(machine, "PRINT CHR$(125)\r");
        AtariMachineTests.Type(machine, "RUN\r");
        machine.RunFor(TimeSpan.FromSeconds(seconds));
        return [.. machine.ReadTextScreen().Select(line => line.Trim()).SkipWhile(line => line != "RUN").Skip(1).Where(line => line.Length != 0)];
    }

    private static void Reset(AtariMachine machine)
    {
        machine.Keyboard.SystemReset = true;
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        machine.Keyboard.SystemReset = false;
        machine.RunFor(2 * s_second);
    }

    private static int Word(AtariMachine machine, int address) =>
        machine.Bus.Peek((ushort)address) | (machine.Bus.Peek((ushort)(address + 1)) << 8);

    /// <summary>
    ///  With no disk drive, the OS boots the handler from the module: <c>R:</c> is in HATABS and MEMLO above it, also
    ///  after SYSTEM RESET.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari800)]
    [DataRow(AtariModel.Atari800XL)]
    public void TheHandlerBoots(AtariModel model)
    {
        AtariMachine machine = Booted(model);
        Linked().Should().BeTrue();
        int memlo = Word(machine, Memlo);
        memlo.Should().BeInRange(0x0B00, 0x0E00);

        Reset(machine);
        Linked().Should().BeTrue();
        Word(machine, Memlo).Should().Be(memlo);

        AtariMachine plain = AtariMachineTests.Machine();
        plain.Bus.SerialPorts.Should().BeNull();
        plain.Devices.Should().HaveCount(2);

        bool Linked() => Enumerable.Range(0, 12).Count(entry => machine.Bus.Peek((ushort)(0x031A + (entry * 3))) == 'R') == 1;
    }

    /// <summary>
    ///  Block output: PRINT sends each line as it ends, a carriage return for the end of line, a line feed after it when
    ///  asked, and what is left at XIO 32 and CLOSE; two ports at once keep their own blocks.
    /// </summary>
    [TestMethod]
    public void BlocksGoOut()
    {
        AtariMachine machine = Booted();
        string line = string.Concat(Enumerable.Repeat("1234567890", 5));
        string[] screen = Run(
            machine,
            seconds: 6,
            "10 OPEN #1,8,0,\"R1:\":OPEN #2,8,0,\"R2:\"",
            $"20 PRINT #1;\"{line}\":PRINT #2;\"TWO\";",
            "30 PRINT #1;\"AB\";:XIO 32,#1,0,0,\"R1:\":STOP");

        screen.Should().Contain("STOPPED  AT LINE 30");
        Sent(Port(machine, 1)).Should().Be($"{line}\rAB");
        Sent(Port(machine, 2)).Should().BeEmpty();
        AtariMachineTests.Type(machine, "END\r");
        machine.RunFor(s_second);
        Sent(Port(machine, 2)).Should().Be("TWO");

        Run(machine, seconds: 3, "10 OPEN #1,8,0,\"R3:\":XIO 38,#1,64,0,\"R3:\":PRINT #1;\"A\":PRINT #1;\"B\":CLOSE #1");
        Sent(Port(machine, 3)).Should().Be("A\r\nB\r\n");
    }

    /// <summary>
    ///  Concurrent I/O, as in the manual's modem test: characters go out and come back, a line at a time, and the port
    ///  tells how many wait.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="settings">XIO 36's AUX1: 300, 1200 or 9600 baud.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari800, 0)]
    [DataRow(AtariModel.Atari800, 14)]
    [DataRow(AtariModel.Atari800XL, 10)]
    public void ConcurrentInputAndOutput(AtariModel model, int settings)
    {
        AtariMachine machine = Booted(model);
        AtariSerialPort port = Port(machine, 1);
        port.Transmitted = port.Sender.Send;
        string[] screen = Run(
            machine,
            seconds: 12,
            $"10 DIM A$(100):XIO 36,#2,{settings},0,\"R1:\"",
            "20 OPEN #2,13,0,\"R1:\"",
            "50 XIO 40,#2,0,0,\"R1:\"",
            "60 PRINT #2;\"HELLO\":INPUT #2,A$:PRINT A$",
            "70 STATUS #2,S:PRINT S;\",\";PEEK(746);\",\";PEEK(747);\",\";PEEK(749)",
            "80 PUT #2,65:FOR I=1 TO 100:NEXT I:STATUS #2,S:PRINT PEEK(747):GET #2,C:PRINT C",
            "90 CLOSE #2:LPRINT \"DONE\"");

        screen.Should().Equal(["HELLO", "1,0,0,0", "1", "65", "READY"], string.Join('\n', machine.ReadTextScreen()));
        Sent(port).Should().Be("HELLO\rA");
        Encoding.Latin1.GetString(machine.Bus.PrinterPort.Device.Held).Should().Be("DONE\r", "the bus is SIO's again");
    }

    /// <summary>
    ///  Translation and parity, both ways: heavy translation sends only what ASCII has, light the low 7 bits, and none
    ///  everything; what comes in is checked, translated and, when heavy translation can't, replaced.
    /// </summary>
    [TestMethod]
    public void TranslationAndParity()
    {
        AtariMachine machine = Booted();
        Run(
            machine,
            seconds: 5,
            "10 FOR T=0 TO 2:OPEN #1,8,0,\"R1:\":XIO 38,#1,T*16+T+1,0,\"R1:\"",
            "20 PUT #1,65:PUT #1,193:PUT #1,125:PUT #1,3:PUT #1,155:CLOSE #1:NEXT T");

        // Light with odd parity, heavy with even, and none with bit 7 set.
        Port(machine, 1).Device.Held.ToArray().Should().Equal(
        [
            0xC1, 0xC1, 0xFD, 0x83, 0x0D,
            0x41, 0x8D,
            0xC1, 0xC1, 0xFD, 0x83, 0x9B
        ]);

        // Odd parity in: 65 and 13 have it wrong and right. Then heavy, with 42 for what it can't translate.
        Port(machine, 1).Sender.Send([0x41, 0x0D, 0x03, 0x7D, 0xC1]);
        string[] screen = Run(
            machine,
            seconds: 5,
            "10 OPEN #1,5,0,\"R1:\":XIO 38,#1,4,0,\"R1:\":XIO 40,#1,0,0,\"R1:\"",
            "20 GET #1,A:STATUS #1,S:B=PEEK(746):GET #1,C:STATUS #1,S:PRINT A;\",\";B;\",\";C;\",\";PEEK(746)",
            "30 CLOSE #1");

        screen.Should().Equal("65,32,155,0", "READY");
        Port(machine, 1).Sender.Clear();
        Port(machine, 1).Sender.Send([0x03, 0x7D, 0xC1]);
        screen = Run(
            machine,
            seconds: 5,
            "10 OPEN #1,5,0,\"R1:\":XIO 38,#1,16,42,\"R1:\":XIO 40,#1,0,0,\"R1:\"",
            "20 GET #1,A:GET #1,B:GET #1,C:PRINT A;\",\";B;\",\";C:CLOSE #1");

        screen.Should().Equal("42,42,65", "READY");
    }

    /// <summary>
    ///  The errors of the manual's appendix E that the handler and the module give, except 152, which
    ///  <see cref="InputBuffersFillAndWrap"/> has.
    /// </summary>
    /// <param name="line">The program's line, whose error is printed.</param>
    /// <param name="error">The error.</param>
    [TestMethod]
    [DataRow("OPEN #1,8,0,\"R5:\"", 130)]
    [DataRow("OPEN #1,8,0,\"R1:\":GET #1,A", 131)]
    [DataRow("XIO 33,#1,0,0,\"R1:\"", 132)]
    [DataRow("XIO 40,#1,0,0,\"R1:\"", 133)]
    [DataRow("OPEN #1,5,0,\"R1:\":PUT #1,65", 135)]
    [DataRow("OPEN #1,13,0,\"R1:\":XIO 36,#1,16,0,\"R1:\":XIO 40,#1,0,0,\"R1:\"", 139)]
    [DataRow("OPEN #1,8,0,\"R1:\":OPEN #2,8,0,\"R1:\"", 150)]
    [DataRow("OPEN #1,8,0,\"R1:\":XIO 40,#1,0,0,\"R1:\"", 151)]
    [DataRow("OPEN #1,5,0,\"R1:\":OPEN #2,8,0,\"R2:\":XIO 40,#1,0,0,\"R1:\":PUT #2,65", 153)]
    [DataRow("OPEN #1,13,0,\"R1:\":GET #1,A", 154)]
    public void ErrorsAreTheManuals(string line, int error)
    {
        AtariMachine machine = Booted();
        string[] screen = Run(machine, seconds: 2, "10 TRAP 20:" + line, "20 E=PEEK(195):CLOSE #1:CLOSE #2:PRINT E");

        screen.Should().Equal($"{error}", "READY");
    }

    /// <summary>
    ///  The lines: XIO 34 drives DTR, RTS and a break; STATUS gives the ready lines now and since the last; and XIO 36
    ///  has the module refuse output while one is off, which STATUS then says.
    /// </summary>
    [TestMethod]
    public void LinesAreDrivenAndChecked()
    {
        AtariMachine machine = Booted();
        AtariSerialPort port = Port(machine, 1);
        port.FarEndReady = false;
        string[] screen = Run(
            machine,
            seconds: 4,
            "10 OPEN #1,8,0,\"R1:\":XIO 34,#1,242,0,\"R1:\"",
            "20 FOR I=1 TO 2:STATUS #1,S:PRINT PEEK(747):NEXT I",
            "30 XIO 36,#1,0,4,\"R1:\":TRAP 40:PUT #1,65:XIO 32,#1,0,0,\"R1:\"",
            "40 PRINT PEEK(195):STATUS #1,S:PRINT PEEK(746):STATUS #1,S:PRINT PEEK(746)");

        screen.Should().Equal("85", "1", "139", "4", "0", "READY");

        port.DataTerminalReady.Should().BeTrue();
        port.RequestToSend.Should().BeTrue();
        port.Break.Should().BeTrue();
        Sent(port).Should().BeEmpty();

        // Port 2 has only DSR, whose place in the status is its own.
        AtariSerialPort second = Port(machine, 2);
        second.FarEndReady = false;
        screen = Run(machine, seconds: 3, "10 OPEN #1,8,0,\"R2:\":STATUS #1,S:PRINT PEEK(747):XIO 34,#1,176,0,\"R2:\"");

        screen.Should().Equal("125", "READY");

        second.RequestToSend.Should().BeFalse("port 2 has no RTS");
    }

    /// <summary>
    ///  The handler's own input buffer holds 32 characters and loses the oldest; one the program gives holds what it is
    ///  given, and has to be in memory. BREAK is off while concurrent I/O is active, and comes back.
    /// </summary>
    [TestMethod]
    public void InputBuffersFillAndWrap()
    {
        AtariMachine machine = Booted();
        AtariSerialPort port = Port(machine, 1);
        port.Sender.Send([.. Enumerable.Range(1, 40).Select(value => (byte)value)]);
        string[] screen = Run(
            machine,
            seconds: 6,
            "10 OPEN #1,5,0,\"R1:\":XIO 38,#1,32,0,\"R1:\":XIO 40,#1,0,0,\"R1:\":PRINT PEEK(16)",
            "20 FOR I=1 TO 700:NEXT I:STATUS #1,S:PRINT PEEK(746);\",\";PEEK(747);\",\";PEEK(748)",
            "30 GET #1,A:PRINT A:CLOSE #1:PRINT PEEK(16)");

        screen.Should().Equal("96", "16,32,0", "9", "192", "READY");

        // The manual's USR: PLA, PLA, PLA, TAX, JMP CIOV, with a buffer in page 6.
        port.Sender.Send([.. Enumerable.Range(1, 100).Select(value => (byte)value)]);
        screen = Run(
            machine,
            seconds: 12,
            "10 FOR I=0 TO 6:READ A:POKE 1664+I,A:NEXT I:DATA 104,104,104,170,76,86,228",
            "20 OPEN #1,5,0,\"R1:\":C=832+16:POKE C+2,40:POKE C+4,0:POKE C+5,6:POKE C+8,50:POKE C+9,0",
            "30 POKE C+10,5:A=USR(1664,16):PRINT PEEK(C+3)",
            "40 T=0:FOR I=1 TO 100:GET #1,A:T=T+(A=I):NEXT I:PRINT T:CLOSE #1");

        screen.Should().Equal("1", "100", "READY");

        // No buffer of no bytes, in page 0, or past the end of memory.
        screen = Run(
            machine,
            seconds: 4,
            "10 OPEN #1,5,0,\"R1:\":C=832+16:FOR I=1 TO 3:READ H,L:POKE C+2,40:POKE C+4,2:POKE C+5,H:POKE C+8,L",
            "20 POKE C+9,0:POKE C+10,5:A=USR(1664,16):PRINT PEEK(C+3):NEXT I:CLOSE #1",
            "30 DATA 6,0,0,50,255,255");

        screen.Should().Equal("152", "152", "152", "READY");
    }

    /// <summary>
    ///  SYSTEM RESET ends concurrent I/O, after which it starts and works again.
    /// </summary>
    [TestMethod]
    public void ResetEndsConcurrentInputAndOutput()
    {
        AtariMachine machine = Booted();
        AtariSerialPort port = Port(machine, 1);
        port.Transmitted = port.Sender.Send;
        string[] program =
        [
            "10 OPEN #1,13,0,\"R1:\":XIO 40,#1,0,0,\"R1:\"",
            "20 PUT #1,65:GET #1,A:PRINT A:GET #1,A"
        ];

        Run(machine, seconds: 3, program).Should().Equal("65");
        for (int reset = 0; reset < 2; reset++)
        {
            port.CanReceive.Should().BeTrue();
            Reset(machine);
            port.CanReceive.Should().BeFalse("what the host sends now waits for the next XIO 40");
            Run(machine, seconds: 3, program).Should().Equal("65");
        }

        Sent(port).Should().Be("AAA");
    }

    /// <summary>
    ///  BREAK while XIO 40 gets the module's answer doesn't leave the port on the bus.
    /// </summary>
    [TestMethod]
    public void BreakStopsConcurrentStart()
    {
        AtariMachine machine = Booted();
        AtariSerialPort port = Port(machine, 1);
        AtariMachineTests.Type(machine, "10 FOR I=1 TO 300:NEXT I:OPEN #1,5,0,\"R1:\":XIO 40,#1,0,0,\"R1:\"\r");
        AtariMachineTests.Type(machine, "RUN\r");
        for (int step = 0; step < 20_000 && machine.Bus.Sio.Joined is null; step++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.0001));
        }

        machine.Bus.Sio.Joined.Should().Be(port);
        machine.Keyboard.Break = true;
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        machine.Keyboard.Break = false;
        machine.RunFor(s_second);
        machine.Bus.Sio.Joined.Should().BeNull();
    }

    /// <summary>
    ///  BREAK or SYSTEM RESET while the handler loads has the OS boot it again.
    /// </summary>
    /// <param name="reset">Whether it is SYSTEM RESET.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnInterruptedBootStartsAgain(bool reset)
    {
        AtariMachine template = AtariMachineTests.Machine(basic: 'C');
        AtariMachine machine = new(template.Bus.Roms, left: template.Bus.Left, serialPorts: true);
        const int DeviceBeingAsked = 0x0300;
        for (int step = 0; step < 1_000 && machine.Bus.Peek(DeviceBeingAsked) != 0x50; step++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }

        machine.Bus.Peek(DeviceBeingAsked).Should().Be(0x50);
        machine.RunFor(TimeSpan.FromSeconds(0.3));
        machine.Bus.Peek(0x02E8).Should().Be(0x07, "the handler isn't there yet");
        if (reset) { machine.Keyboard.SystemReset = true; } else { machine.Keyboard.Break = true; }

        // One frame: RESET held is an interrupt every frame, and a second one while the OS clears memory loses the boot.
        machine.RunFor(TimeSpan.FromSeconds(1 / 60.0));
        machine.Keyboard.SystemReset = false;
        machine.Keyboard.Break = false;
        AtariMachineTests.RunToReady(machine);
        Word(machine, Memlo).Should().BeInRange(0x0B00, 0x0E00);
        Run(machine, seconds: 2, "10 OPEN #1,8,0,\"R1:\":PRINT #1;\"A\":CLOSE #1").Should().Equal("READY");
        Sent(Port(machine, 1)).Should().Be("A\r");
    }

    /// <summary>
    ///  A command that BREAK abandons doesn't hold up the next: the bus answers at once while a slow block's time is
    ///  still running.
    /// </summary>
    [TestMethod]
    public void BreakAbandonsASlowBlock()
    {
        AtariMachine machine = Booted();
        string line = new('A', 32);
        AtariMachineTests.Type(machine, $"10 XIO 36,#1,1,0,\"R1:\":OPEN #1,8,0,\"R1:\":PRINT #1;\"{line}\"\r");
        AtariMachineTests.Type(machine, "RUN\r");
        machine.RunFor(s_second);
        machine.Keyboard.Break = true;
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        machine.Keyboard.Break = false;
        machine.RunFor(TimeSpan.FromSeconds(0.2));
        AtariMachineTests.Type(machine, "LPRINT \"X\"\r");
        machine.RunFor(s_second);
        Encoding.Latin1.GetString(machine.Bus.PrinterPort.Device.Held).Should().Be("X\r");
    }

    /// <summary>
    ///  DOS 2.0S's AUTORUN.SYS loads the handler from the module with a disk drive there, and DOS goes on working.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    [DataRow(AtariDiskDriveKind.Atari810)]
    public void AutorunLoadsTheHandler(AtariDiskDriveKind kind)
    {
        byte[] image = AtariDiskTests.MasterDisk();
        AtariMachine template = AtariMachineTests.Machine(basic: 'C');
        AtariMachine machine = new(
            AtariMachineTests.Roms(),
            left: template.Bus.Left,
            diskDrives: 1,
            driveKind: kind,
            serialPorts: true);

        machine.Drives[0].Insert(AtariDisk.Load(image, writeProtected: true), "master.atr");
        for (int second = 0; second < 40 && !machine.ReadTextScreen().Any(line => line.Trim() == "READY"); second++)
        {
            machine.RunFor(s_second);
        }

        // DOS 2.0S's own MEMLO, as Mapping the Atari gives it, is $1CFC.
        Word(machine, Memlo).Should().BeInRange(0x2100, 0x2400);
        Run(
            machine,
            seconds: 12,
            "10 DIM A$(20):OPEN #1,6,0,\"D:DOS.SYS\":INPUT #1,A$:CLOSE #1",
            "20 OPEN #1,8,0,\"R4:\":PRINT #1;A$:CLOSE #1");

        Sent(Port(machine, 4)).Should().Contain("DOS     SYS 039");

        Reset(machine);
        Word(machine, Memlo).Should().BeInRange(0x2100, 0x2400);
        AtariMachineTests.Type(machine, "RUN\r");
        machine.RunFor(12 * s_second);
        Sent(Port(machine, 4)).Split("SYS 039").Should().HaveCount(3, "SYSTEM RESET keeps DOS and the handler");
    }

    /// <summary>
    ///  The module's commands: POLL gives BOOT's device control block, words shorter than 8 bits lose their high bits
    ///  going out and have them set coming in, and what the module can't do it refuses and says why.
    /// </summary>
    [TestMethod]
    public void CommandsAnswer()
    {
        AtariMachine machine = new(AtariMachineTests.Roms(), serialPorts: true);
        AtariSerialPort port = Port(machine, 1);
        IAtariSioDevice device = port;
        device.DeviceId.Should().Be(0x50);
        device.Answers(0x3F).Should().BeTrue();
        ((IAtariSioDevice)Port(machine, 2)).Answers(0x3F).Should().BeFalse();
        device.Execute(0x3F, 0, [], 0).Data.Should().Equal(0x50, 1, 0x21, 0x40, 0, 5, 5, 0, 0, 1, 0, 0);
        device.Execute(0x21, 0, [], 0).Data.Should().HaveCount(256);

        // TEST isn't there, nor a block of more than 64 characters.
        device.Accept(0x20, 0).Should().BeNull();
        device.Execute((byte)'S', 0, [], 0).Data.Should().Equal(0x01, 0xFD);
        device.Accept((byte)'W', 65).Should().BeNull();
        device.Accept((byte)'W', 2).Should().Be(64);

        // 5 bits, 2 stop bits, 45.5 baud: 8 bit times a character.
        device.Execute((byte)'B', 0xB1, [], 0);
        byte[] frame = [0xFF, 0x5F, .. new byte[62]];
        (_, _, int cycles) = device.Execute((byte)'W', 2, frame, 0);
        port.Device.Held.ToArray().Should().Equal(0x1F, 0x1F);
        cycles.Should().BeInRange((int)(16 / 45.5 * 1_789_773), (int)(16 / 45.5 * 1_789_773) + 2_000);

        // Such words come in only at 300 baud or less with the port open for input alone.
        device.Accept((byte)'X', 5).Should().Be(0);
        device.Accept((byte)'X', 13).Should().BeNull();
        device.Execute((byte)'S', 0, [], 0).Data[0].Should().Be(0x09);
        device.Execute((byte)'B', 0x39, [], 0);
        device.Accept((byte)'X', 5).Should().BeNull();

        // 9600 baud: 1,789,773 / (2 x (86 + 7)) is 9,622.
        device.Execute((byte)'B', 14, [], 0);
        device.Execute((byte)'X', 13, [], 0).Data.Should().Equal(86, 0xA0, 0, 0xA0, 86, 0xA0, 0, 0xA0, 0x78);
        machine.PowerOn();
        port.CanReceive.Should().BeFalse();
        port.CyclesPerCharacter.Should().Be(59_659, "300 baud again");
    }

    /// <summary>
    ///  The module poses as disk drive 1 only from the OS's 27th request, only until the bootstrap is read, and not on
    ///  a machine with a drive.
    /// </summary>
    [TestMethod]
    public void TheModulePosesAsADriveOnce()
    {
        AtariMachine machine = new(AtariMachineTests.Roms(), serialPorts: true);
        IAtariSioDevice drive = machine.Bus.Sio.Devices.Single(device => device.DeviceId == 0x31);
        for (int request = 1; request < 27; request++) { drive.Answers((byte)'S').Should().BeFalse(); }
        drive.Answers((byte)'R').Should().BeFalse();
        drive.Answers((byte)'S').Should().BeTrue();
        drive.Answers((byte)'R').Should().BeTrue();
        drive.Accept((byte)'R', 3).Should().BeNull();
        drive.Accept((byte)'W', 1).Should().BeNull();
        drive.Execute((byte)'R', 1, [], 0).Data.Should().HaveCount(128);
        drive.Answers((byte)'R').Should().BeTrue();
        drive.Execute((byte)'R', 2, [], 0);
        drive.Answers((byte)'R').Should().BeTrue("the OS may have to start again");
        machine.RunFor(6 * s_second);
        drive.Answers((byte)'S').Should().BeFalse();
        machine.PowerOn();
        for (int request = 1; request < 27; request++) { drive.Answers((byte)'S').Should().BeFalse(); }
        drive.Answers((byte)'S').Should().BeTrue();

        AtariMachine withDrive = new(
            AtariMachineTests.Roms(),
            diskDrives: 1,
            driveKind: AtariDiskDriveKind.CommandLevel,
            serialPorts: true);

        withDrive.Bus.Sio.Devices.Count(device => device.DeviceId == 0x31).Should().Be(1);
    }

    /// <summary>
    ///  The launch's <c>serialPorts</c> puts the ports in the machine and in the Machine view, and by default they
    ///  aren't there.
    /// </summary>
    [TestMethod]
    public void TheLaunchAddsThePorts()
    {
        using AtariDebugTarget without = Launch(serialPorts: null);
        without.Machine.Bus.SerialPorts.Should().BeNull();
        Row(without).Value.Should().Be("none");

        using AtariDebugTarget target = Launch(serialPorts: true);
        target.Machine.Bus.SerialPorts.Should().NotBeNull();
        Row(target).Devices.Should().Equal("serial1", "serial2", "serial3", "serial4");

        static HardwareRow Row(AtariDebugTarget target) => target.Hardware().Single(item => item.Id == "serial");

        static AtariDebugTarget Launch(bool? serialPorts)
        {
            JsonObject args = new()
            {
                ["roms"] = "sdk",
                ["sound"] = "off",
                ["controllers"] = false
            };

            if (serialPorts is { } value) { args["serialPorts"] = value; }
            return AtariDebugTarget.Launch(args);
        }
    }
}
