// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using Touki.Text;

namespace Retrocore.Tests;

/// <summary>
///  Tests for Phase 2 ("Ports and tapes") of the Sol-20 and Sol-10: the serial port (<c>$F8</c>/<c>$F9</c>), the
///  parallel data interface (<c>$FD</c>/<c>$FA</c>), the CUTS cassette interface (<c>$FA</c>/<c>$FB</c>) with WAV
///  round-tripping at 1200 and 300 baud on both recorders, real staged recordings, and idle zero-allocation stepping
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §7.5.7–7.5.11, §7.9, §8.5.3, §8.5.5; schematics
///  <c>102002</c> Sheets 3 &amp; 5; <em>CUTS Assembly and Test Manual</em>, 1977).
/// </summary>
[TestClass]
public sealed class SolPortsAndTapesTests
{
    private const ushort SolosRomAddress = SolBus.PersonalityBase;
    private const int SolosRomSize = SolBus.PersonalitySize;
    private const int CyclesPerSecond = SolTiming.ClockHertz;

    private static readonly Lazy<AssemblyResult> s_solos = new(AssembleSolos);

    /// <summary>
    ///  Verifies <see cref="SolConfiguration"/> validates <c>S3</c> baud rates and <c>S4</c> data bits, parity, and
    ///  stop bits.
    /// </summary>
    [TestMethod]
    public void ConfigurationValidatesSerialSettings()
    {
        int[] validBaudRates = [0, 75, 110, 150, 300, 600, 1200, 2400, 4800, 9600];
        foreach (int baud in validBaudRates)
        {
            new SolConfiguration { SerialBaudRate = baud }.Validate();
        }

        foreach (int bits in (int[])[5, 6, 7, 8])
        {
            new SolConfiguration { SerialDataBits = bits }.Validate();
        }

        foreach (SolSerialParity parity in Enum.GetValues<SolSerialParity>())
        {
            new SolConfiguration { SerialParity = parity }.Validate();
        }

        new SolConfiguration { SerialStopBits = 1 }.Validate();
        new SolConfiguration { SerialStopBits = 2 }.Validate();
        new SolConfiguration { SerialHalfDuplex = true }.Validate();

        Action badBaud = () => new SolConfiguration { SerialBaudRate = 19200 }.Validate();
        badBaud.Should().Throw<ArgumentException>();

        Action badBitsLow = () => new SolConfiguration { SerialDataBits = 4 }.Validate();
        badBitsLow.Should().Throw<ArgumentException>();

        Action badBitsHigh = () => new SolConfiguration { SerialDataBits = 9 }.Validate();
        badBitsHigh.Should().Throw<ArgumentException>();

        Action badStop = () => new SolConfiguration { SerialStopBits = 3 }.Validate();
        badStop.Should().Throw<ArgumentException>();

        Action badParity = () => new SolConfiguration { SerialParity = (SolSerialParity)99 }.Validate();
        badParity.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies <see cref="SolSerial"/> programs <c>U51</c> from <c>S4</c> switches and computes exact <c>S3</c>
    ///  character timing, including the <c>110</c>-baud <c>19,200/11</c> Hz clock (<c>U84</c> ÷11) and <c>0</c>
    ///  no-clock mode.
    /// </summary>
    [TestMethod]
    public void SerialBaudRatesAndFormatsProgramUartAndTiming()
    {
        SolMachine noClock = CreateSol20(new() { SerialBaudRate = 0 });
        ExpirePhantom(noClock);
        noClock.Serial.CyclesPerCharacter.Should().Be(int.MaxValue);
        noClock.Serial.CanReceive.Should().BeFalse();
        noClock.Serial.WriteData(0x41);
        noClock.Run(10_000);
        noClock.Serial.Device.Held.Length.Should().Be(0, "baud 0 provides no UART clock");
        (noClock.Serial.Status & 0x80).Should().Be(0, "STBE stays clear with no clock to shift the byte out");

        // An attached SerialTerminal must still advance frames even when SerialBaudRate is 0.
        SerialTerminal noClockTerminal = noClock.Serial.ConnectTerminal();
        noClock.Run((ulong)SolTiming.CyclesPerFrame);
        noClockTerminal.Frames.Should().Be(1);

        SolMachine baud110 = CreateSol20(new()
        {
            SerialBaudRate = 110,
            SerialDataBits = 8,
            SerialParity = SolSerialParity.None,
            SerialStopBits = 2,
        });

        ExpirePhantom(baud110);
        // 8N2 = 11 bits = 176 16x clocks; 176 * 22,500,000 / 19,200 = 206,250 CPU cycles exact.
        baud110.Serial.CyclesPerCharacter.Should().Be(206_250);
        baud110.Serial.Uart.WordLength.Should().Be(8);
        baud110.Serial.Uart.ParityEnabled.Should().BeFalse();
        baud110.Serial.Uart.ClocksPerCharacter.Should().Be(176);

        byte transmitted = 0;
        bool gotByte = false;
        baud110.Serial.Transmitted = b =>
        {
            transmitted = b;
            gotByte = true;
        };

        baud110.Serial.WriteData((byte)'Z');
        baud110.Run(206_249);
        gotByte.Should().BeFalse("character frame has not finished before 206,250 cycles");
        baud110.Run(2_000);
        gotByte.Should().BeTrue();
        transmitted.Should().Be((byte)'Z');

        SolMachine fiveBitEven = CreateSol20(new()
        {
            SerialBaudRate = 1200,
            SerialDataBits = 5,
            SerialParity = SolSerialParity.Even,
            SerialStopBits = 2,
        });

        fiveBitEven.Serial.Uart.WordLength.Should().Be(5);
        fiveBitEven.Serial.Uart.ParityEnabled.Should().BeTrue();
        fiveBitEven.Serial.Uart.EvenParity.Should().BeTrue();
        // 1 start + 5 data + 1 parity + 1.5 stop = 8.5 bits = 136 16x clocks.
        fiveBitEven.Serial.Uart.ClocksPerCharacter.Should().Be(136);

        SolMachine sevenBitOdd = CreateSol20(new()
        {
            SerialBaudRate = 9600,
            SerialDataBits = 7,
            SerialParity = SolSerialParity.Odd,
            SerialStopBits = 1,
        });

        sevenBitOdd.Serial.Uart.WordLength.Should().Be(7);
        sevenBitOdd.Serial.Uart.ParityEnabled.Should().BeTrue();
        sevenBitOdd.Serial.Uart.EvenParity.Should().BeFalse();
        // 1 start + 7 data + 1 parity + 1 stop = 10 bits = 160 16x clocks.
        sevenBitOdd.Serial.Uart.ClocksPerCharacter.Should().Be(160);
    }

    /// <summary>
    ///  Verifies port <c>$F8</c> status polarity (active-low <c>SCD</c>/<c>SDSR</c>/<c>SCTS</c>, active-high
    ///  <c>SPE</c>/<c>SFE</c>/<c>SOE</c>/<c>SDR</c>/<c>STBE</c>), <c>OUT $F8</c> <c>SRTS</c>, and half-duplex
    ///  loopback while still driving external <c>J1</c>.
    /// </summary>
    [TestMethod]
    public void SerialStatusControlBitsErrorsAndHalfDuplex()
    {
        SolMachine sol = CreateSol20(new()
        {
            SerialBaudRate = 9600,
            SerialDataBits = 8,
            SerialParity = SolSerialParity.Odd,
            SerialStopBits = 1,
            SerialHalfDuplex = true,
        });

        ExpirePhantom(sol);

        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0xA3);
        sol.Serial.RequestToSend.Should().BeFalse();

        sol.Bus.Out(SolBus.SerialStatusPort, 0x10);
        sol.Serial.RequestToSend.Should().BeTrue();
        sol.Reset();
        ExpirePhantom(sol);
        sol.Serial.RequestToSend.Should().BeFalse("SRTS clears on reset");

        sol.Serial.CarrierDetect = true;
        sol.Serial.DataSetReady = true;
        sol.Serial.ClearToSend = true;
        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0x80, "all modem lines active reads 0; STBE reads 1");

        // Half-duplex loops TX back into RX while also sending externally to Device and Transmitted.
        List<byte> external = [];
        sol.Serial.Transmitted = external.Add;
        sol.Bus.Out(SolBus.SerialDataPort, (byte)'Q');
        sol.Run((ulong)(sol.Serial.CyclesPerCharacter + 500));
        external.Should().Equal([(byte)'Q']);
        (sol.Bus.PeekPort(SolBus.SerialStatusPort) & 0x40).Should().Be(0x40, "SDR set by half-duplex loopback");
        sol.Bus.PeekPort(SolBus.SerialDataPort).Should().Be((byte)'Q');
        sol.Bus.In(SolBus.SerialDataPort).Should().Be((byte)'Q');
        (sol.Bus.PeekPort(SolBus.SerialStatusPort) & 0x40).Should().Be(0, "IN $F9 clears SDR");

        // Framing, parity, and overrun error bits.
        sol.Serial.Receive(0x41, framingError: true, parityError: true);
        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0xCC, "STBE|SDR|SFE|SPE");
        sol.Serial.Receive(0x42, framingError: false, parityError: false);
        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0xD0, "STBE|SDR|SOE after overwriting unread byte");
        sol.Bus.In(SolBus.SerialDataPort).Should().Be(0x42);
        sol.Bus.PeekPort(SolBus.SerialStatusPort).Should().Be(0x90, "SOE persists until next received frame");
    }

    /// <summary>
    ///  Verifies keyboard <c>LOCAL</c> loopback isolates external RX/TX, and held <c>SolKey.Break</c> generates
    ///  external break callbacks or loopback break frames (setting <c>SFE</c>, and <c>SPE</c> under odd parity).
    /// </summary>
    [TestMethod]
    public void SerialLocalAndBreakHardwareLines()
    {
        SolMachine sol = CreateSol20(new()
        {
            SerialBaudRate = 9600,
            SerialDataBits = 8,
            SerialParity = SolSerialParity.Odd,
            SerialStopBits = 1,
        });

        ExpirePhantom(sol);

        List<byte> external = [];
        int externalBreaks = 0;
        sol.Serial.Transmitted = external.Add;
        sol.Serial.BreakSent = () => externalBreaks++;

        // External BREAK while LOCAL is off triggers BreakSent and suppresses TX byte.
        sol.Keyboard.Press(SolKey.Break);
        sol.Bus.Out(SolBus.SerialDataPort, (byte)'X');
        sol.Run((ulong)(sol.Serial.CyclesPerCharacter + 500));
        externalBreaks.Should().BeGreaterThanOrEqualTo(1);
        external.Should().BeEmpty("BREAK suppresses transmitted data bytes");
        sol.Keyboard.Release(SolKey.Break);
        sol.Run(2);
        sol.Serial.IsActive.Should().BeFalse("serial drains _breakCycles and goes idle after BREAK release");

        // Engage LOCAL: external Receive/ReceiveBreak ignored; TX loops back; BREAK sets SFE and SPE (odd parity).
        sol.Keyboard.Press(SolKey.Local);
        sol.Keyboard.Release(SolKey.Local);
        sol.Keyboard.Local.Should().BeTrue();
        sol.Serial.CanReceive.Should().BeFalse();

        sol.Serial.Receive(0x77);
        sol.Serial.ReceiveBreak();
        sol.Serial.Uart.HasData.Should().BeFalse("LOCAL overrides external RX");

        sol.Bus.Out(SolBus.SerialDataPort, (byte)'L');
        sol.Run((ulong)(sol.Serial.CyclesPerCharacter + 500));
        external.Should().BeEmpty("LOCAL must not send to external J1");
        sol.Bus.In(SolBus.SerialDataPort).Should().Be((byte)'L');

        int breaksBefore = externalBreaks;
        sol.Keyboard.Press(SolKey.Break);
        sol.Run((ulong)(sol.Serial.CyclesPerCharacter + 500));
        sol.Keyboard.Release(SolKey.Break);
        externalBreaks.Should().Be(breaksBefore, "LOCAL prevents external BreakSent");
        byte status = sol.Bus.PeekPort(SolBus.SerialStatusPort);
        (status & 0x08).Should().Be(0x08, "loopback BREAK asserts SFE");
        (status & 0x04).Should().Be(0x04, "loopback BREAK under odd parity asserts SPE");
        sol.Bus.In(SolBus.SerialDataPort).Should().Be(0x00);
    }

    /// <summary>
    ///  Connects a <see cref="SerialTerminal"/>, runs SOLOS <c>SET I=1</c>, <c>SET O=1</c>, and <c>TERM</c>, and
    ///  confirms bidirectional serial communication with SOLOS.
    /// </summary>
    [TestMethod]
    public void SerialTerminalWorksWithSolosSetAndTerm()
    {
        SolMachine sol = CreateSol20(new() { SerialBaudRate = 9600 });
        SerialTerminal terminal = sol.Serial.ConnectTerminal();

        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);

        // Redirect SOLOS output to serial port 1 and run DUMP.
        TypeString(sol, "SET O=1\r");
        RunUntilRow(sol, static text => text.Contains("SET O=1", StringComparison.Ordinal), maxCycles: 500_000);
        sol.Run(100_000);

        TypeString(sol, "DUMP C000 C003\r");
        RunUntil(
            sol,
            () => TerminalText(terminal).Contains("C000  00 C3 AF C1", StringComparison.Ordinal),
            maxCycles: 1_500_000);

        // Redirect SOLOS input to serial port 1, type "DUMP C000 C001\r" from the terminal, and verify output.
        TypeString(sol, "SET I=1\r");
        sol.Run(400_000);
        foreach (char ch in "DUMP C000 C001\r")
        {
            terminal.Type((byte)ch);
        }

        RunUntil(
            sol,
            () => TerminalText(terminal).Contains("C000  00 C3 ", StringComparison.Ordinal)
                && TerminalText(terminal).Split("C000").Length >= 3,
            maxCycles: 2_000_000);

        // Restore keyboard input (by resetting) and exercise TERM mode both ways.
        sol.Reset();
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);

        TypeString(sol, "TERM\r");
        sol.Run(400_000);

        TypeString(sol, "HI");
        RunUntil(
            sol,
            () => TerminalText(terminal).Contains("HI", StringComparison.Ordinal),
            maxCycles: 1_000_000);

        terminal.Type((byte)'O');
        terminal.Type((byte)'K');
        RunUntilRow(sol, static text => text.Contains("OK", StringComparison.Ordinal), maxCycles: 1_000_000);
    }

    /// <summary>
    ///  Verifies parallel port <c>$FD</c>/<c>$FA</c>: SOLOS <c>SET O=2</c> printing to <c>Parallel.Device</c> and a
    ///  custom busy-asserting <see cref="IParallelPrinter"/>, unplugged <c>Connected = false</c> behavior,
    ///  <c>LatchInput</c>/<c>SET I=2</c> clearing <c>PDR</c>, and <c>OUT $FA</c> <c>PIE</c>/<c>PUS</c> latches.
    /// </summary>
    [TestMethod]
    public void ParallelPortPrintingBusyBackpressureUnpluggedAndInput()
    {
        SolMachine sol = CreateSol20();
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);

        // Test PIE and PUS latches on OUT $FA and reset clearing.
        sol.Bus.Out(SolBus.SystemStatusPort, 0x18);
        sol.Parallel.InputEnable.Should().BeTrue();
        sol.Parallel.UnitSelect.Should().BeTrue();
        sol.Bus.Out(SolBus.SystemStatusPort, 0x00);
        sol.Parallel.InputEnable.Should().BeFalse();
        sol.Parallel.UnitSelect.Should().BeFalse();

        // SOLOS SET O=2 prints through default Parallel.Device.
        TypeString(sol, "SET O=2\r");
        sol.Run(400_000);
        TypeString(sol, "DUMP C000 C003\r");
        RunUntil(
            sol,
            () => Encoding.ASCII.GetString(sol.Parallel.Device.Held)
                .Contains("C000  00 C3 AF C1", StringComparison.Ordinal),
            maxCycles: 1_500_000);

        // Disconnecting clears any previously latched input-ready state so PDR does not stay stale across reconnects.
        sol.Parallel.LatchInput((byte)'Z');
        sol.Parallel.InputReady.Should().BeTrue();
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x02).Should().Be(0x00, "PDR active before unplug");
        sol.Parallel.Connected = false;
        sol.Parallel.InputReady.Should().BeFalse("unplugging clears pending PDR");
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x02).Should().Be(0x02, "PDR returns idle high when unplugged");
        sol.Parallel.Connected = true;
        sol.Parallel.InputReady.Should().BeFalse("reconnecting does not resurface a stale input-ready latch");
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x02).Should().Be(0x02, "PDR remains idle after reconnect");

        // Unplugged parallel connector floats PXDR high and IN $FD = $FF, without strobing Cable.
        sol.Parallel.Connected = false;
        sol.Parallel.OutputReady.Should().BeFalse();
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x04).Should().Be(0x04, "PXDR floats high when unplugged");
        sol.Parallel.LatchInput(0x55);
        sol.Parallel.InputReady.Should().BeFalse("unplugged LatchInput does not assert PDR");
        sol.Bus.PeekPort(SolBus.ParallelDataPort).Should().Be(0xFF);
        sol.Bus.In(SolBus.ParallelDataPort).Should().Be(0xFF);
        int heldBefore = sol.Parallel.Device.Held.Length;
        sol.Bus.Out(SolBus.ParallelDataPort, 0x7A);
        sol.Parallel.Output.Should().Be(0x7A);
        sol.Parallel.Device.Held.Length.Should().Be(heldBefore, "unplugged write does not strobe Cable");

        // Reconnect and test LatchInput / PDR / SOLOS SET I=2.
        sol.Parallel.Connected = true;
        sol.Parallel.OutputReady.Should().BeTrue();
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x02).Should().Be(0x02, "PDR idle is 1");
        sol.Parallel.LatchInput((byte)'A');
        (sol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x02).Should().Be(0x00, "PDR active is 0");
        sol.Bus.PeekPort(SolBus.ParallelDataPort).Should().Be((byte)'A');
        sol.Parallel.InputReady.Should().BeTrue("PeekPort does not clear PDR");
        sol.Bus.In(SolBus.ParallelDataPort).Should().Be((byte)'A');
        sol.Parallel.InputReady.Should().BeFalse("IN $FD clears PDR");

        sol.Reset();
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);
        TypeString(sol, "SET I=2\r");
        sol.Run(400_000);
        // Feed "DUMP C000 C001\r" via ParallelIn handshaking.
        foreach (char ch in "DUMP C000 C001\r")
        {
            sol.Parallel.LatchInput((byte)ch);
            RunUntil(sol, () => !sol.Parallel.InputReady, maxCycles: 50_000);
        }

        RunUntilRow(sol, static text => text.Contains("C000  00 C3", StringComparison.Ordinal), maxCycles: 1_500_000);

        // Custom IParallelPrinter asserting Busy backpressure holds PXDR = 1 until Advance clears Busy.
        SolMachine busySol = CreateSol20();
        BusyTestPrinter printer = new(busyCycles: 500);
        busySol.Devices.Should().Contain(busySol.Parallel.Device);
        busySol.Parallel.Cable.Connect(printer);
        busySol.Devices.Should().Contain(printer.Device, "Devices reflects the connected printer dynamically");
        busySol.Devices.Should().HaveCount(4);

        printer.Selected = false;
        busySol.Parallel.OutputReady.Should().BeFalse("deselected printer holds PXDR high");
        (busySol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x04).Should().Be(0x04);
        printer.Selected = true;
        busySol.Parallel.OutputReady.Should().BeTrue();

        // ShiftLock key reports IsHeld(SolKey.ShiftLock) while pressed and clears on release.
        busySol.Keyboard.IsHeld(SolKey.ShiftLock).Should().BeFalse();
        busySol.Keyboard.Press(SolKey.ShiftLock).Should().BeTrue();
        busySol.Keyboard.IsHeld(SolKey.ShiftLock).Should().BeTrue();
        busySol.Keyboard.Release(SolKey.ShiftLock);
        busySol.Keyboard.IsHeld(SolKey.ShiftLock).Should().BeFalse();
        busySol.Keyboard.ShiftLock.Should().BeTrue("ShiftLock stays latched after key release");

        RunUntilRow(busySol, static text => text == ">", maxCycles: 500_000);

        busySol.Bus.Out(SolBus.ParallelDataPort, (byte)'!');
        busySol.Parallel.OutputReady.Should().BeFalse();
        (busySol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x04).Should().Be(0x04, "Busy holds PXDR high");
        busySol.Run(499);
        (busySol.Bus.PeekPort(SolBus.SystemStatusPort) & 0x04).Should().Be(0x04);
        busySol.Run(2);
        busySol.Parallel.OutputReady.Should().BeTrue("PXDR returns low once Busy clears");

        TypeString(busySol, "SET O=2\r");
        busySol.Run(400_000);
        TypeString(busySol, "DUMP C000 C003\r");
        RunUntil(
            busySol,
            () => Encoding.ASCII.GetString(printer.Device.Held)
                .Contains("C000  00 C3 AF C1", StringComparison.Ordinal),
            maxCycles: 2_000_000);
    }

    /// <summary>
    ///  Tests SOLOS <c>SAVE</c> and <c>GET</c> round-tripping through <see cref="LevelTape.ToWave"/> and
    ///  <see cref="LevelTape.FromWave"/> at both 1200 baud and 300 baud (<c>SET T=1</c>) on both Recorder 1 and
    ///  Recorder 2.
    /// </summary>
    /// <param name="recorder">Recorder number (<c>1</c> or <c>2</c>).</param>
    /// <param name="slowSpeed"><see langword="true"/> for 300 baud; <see langword="false"/> for 1200 baud.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(1, true)]
    [DataRow(2, false)]
    [DataRow(2, true)]
    public void CassetteSaveAndGetRoundTripViaWave(int recorder, bool slowSpeed)
    {
        SolMachine writer = CreateSol20();
        RunUntilRow(writer, static text => text == ">", maxCycles: 500_000);

        byte[] payload = [0x3E, 0x77, 0x32, 0x00, 0x03, 0xC9, 0x11, 0x22, 0x33, 0x44, 0x55, 0xAA, 0x55, 0x00, 0xFF, 0xC9];
        WriteBytes(writer, 0x0200, payload);

        SolCassetteDrive writeDrive = recorder == 1 ? writer.Cassette1 : writer.Cassette2;
        writeDrive.Record($"test-{recorder}-{(slowSpeed ? 300 : 1200)}.wav");

        if (slowSpeed)
        {
            TypeString(writer, "SET TA 1\r");
            writer.Run(400_000);
        }

        string command = $"SAVE TST/{recorder} 0200 020F\r";
        TypeString(writer, command);
        RunUntilPromptAfter(writer, $"SAVE TST/{recorder} 0200 020F", maxCycles: (slowSpeed ? 20 : 16) * CyclesPerSecond);

        LevelTape recorded = writeDrive.Eject() ?? throw new InvalidOperationException("No tape recorded.");
        byte[] wavBytes = recorded.ToWave();
        wavBytes.Length.Should().BeGreaterThan(1000);

        SolMachine reader = CreateSol20();
        RunUntilRow(reader, static text => text == ">", maxCycles: 500_000);

        SolCassetteDrive readDrive = recorder == 1 ? reader.Cassette1 : reader.Cassette2;
        readDrive.PlayWave(wavBytes, $"test-{recorder}.wav");

        if (slowSpeed)
        {
            TypeString(reader, "SET TA 1\r");
            reader.Run(400_000);
        }

        TypeString(reader, $"GET TST/{recorder}\r");
        RunUntilPromptAfter(reader, "TST", maxCycles: (slowSpeed ? 20 : 16) * CyclesPerSecond);

        for (int index = 0; index < payload.Length; index++)
        {
            reader.Bus.Peek((ushort)(0x0200 + index)).Should().Be(payload[index], $"byte {index}");
        }
    }

    /// <summary>
    ///  Verifies tape framing error (<c>TFE</c>) and overrun error (<c>TOE</c>) cause SOLOS <c>GET</c> to print
    ///  <c>ERROR</c>.
    /// </summary>
    [TestMethod]
    public void CassetteFramingAndOverrunErrorsReportSolosError()
    {
        // Framing error: build a valid 1200-baud leader + 0x01 + corrupt byte with stop bit forced to 0.
        SolMachine framingSol = CreateSol20();
        RunUntilRow(framingSol, static text => text == ">", maxCycles: 500_000);

        LevelTape badStopTape = BuildTapeWithFramingError();
        framingSol.Cassette1.Play(badStopTape, "bad-stop.wav");
        TypeString(framingSol, "GET\r");
        RunUntilRow(
            framingSol,
            static text => text.StartsWith("ERROR", StringComparison.Ordinal),
            maxCycles: 8 * CyclesPerSecond);

        // Overrun error: feed a valid recorded tape, wait until TDR sets inside header, and stall the CPU long enough
        // for a second byte to arrive before SOLOS reads $FB.
        SolMachine writer = CreateSol20();
        RunUntilRow(writer, static text => text == ">", maxCycles: 500_000);
        WriteBytes(writer, 0x0200, [0x01, 0x02, 0x03, 0x04]);
        writer.Cassette1.Record("ovr.wav");
        TypeString(writer, "SAVE OVR/1 0200 0203\r");
        RunUntilPromptAfter(writer, "SAVE OVR/1 0200 0203", maxCycles: 16 * CyclesPerSecond);
        LevelTape validTape = writer.Cassette1.Eject() ?? throw new InvalidOperationException("No tape recorded.");
        byte[] validWav = validTape.ToWave();

        SolMachine overrunSol = CreateSol20();
        RunUntilRow(overrunSol, static text => text == ">", maxCycles: 500_000);
        overrunSol.Cassette1.PlayWave(validWav, "ovr.wav");
        TypeString(overrunSol, "GET\r");

        // Advance until a header data byte ('O') arrives at port $FB, then tick the cassette directly past the next
        // byte so U69 sets TOE before SOLOS polls $FA/$FB.
        bool injected = false;
        for (int step = 0; step < 12 * CyclesPerSecond; step += 100)
        {
            overrunSol.Run(100);
            if (!injected && overrunSol.Cassette.DataReady && overrunSol.Cassette.PeekData() == (byte)'O')
            {
                for (int extra = 0; extra < CyclesPerSecond / 20; extra++)
                {
                    overrunSol.Cassette.Tick();
                    if (overrunSol.Cassette.OverrunError)
                    {
                        injected = true;
                        break;
                    }
                }
            }

            if (Enumerable.Range(0, SolTiming.ActiveRows)
                .Any(r => overrunSol.Display.RowText(r).TrimEnd().StartsWith("ERROR", StringComparison.Ordinal)))
            {
                injected.Should().BeTrue("overrun error must have been triggered");
                return;
            }
        }

        Assert.Fail($"Expected SOLOS ERROR after tape overrun (injected={injected}).\nScreen:\n{ScreenText(overrunSol)}");
    }

    /// <summary>
    ///  When <c>RETROCORE_SOL_MEDIA</c> contains <c>wav/trk80.wav</c>, loads TREK80 through SOLOS on a 48 KB Sol-20
    ///  and verifies it launches and draws its screen.
    /// </summary>
    [TestMethod]
    public void StagedTrk80WavLoadsAndRuns()
    {
        string path = GetOptionalMediaPath(Path.Join("wav", "trk80.wav"));
        byte[] wave = File.ReadAllBytes(path);

        SolMachine sol = CreateSol20();
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);
        sol.Cassette1.PlayWave(wave, "trk80.wav");

        TypeString(sol, "XEQ\r");
        RunUntil(
            sol,
            () => ScreenText(sol).Contains("TREK", StringComparison.OrdinalIgnoreCase)
                || ScreenText(sol).Contains("ORDERS", StringComparison.OrdinalIgnoreCase)
                || ScreenText(sol).Contains("STAR", StringComparison.OrdinalIgnoreCase)
                || ScreenText(sol).Contains("ENTER", StringComparison.OrdinalIgnoreCase),
            maxCycles: 180 * CyclesPerSecond);
    }

    /// <summary>
    ///  When <c>RETROCORE_SOL_MEDIA</c> contains <c>wav/basic5.wav</c>, loads BASIC/5 through SOLOS <c>XEQ</c> on a
    ///  48 KB Sol-20 and executes <c>PRINT 6*7</c>.
    /// </summary>
    [TestMethod]
    public void StagedBasic5WavLoadsAndEvaluatesExpression()
    {
        string path = GetOptionalMediaPath(Path.Join("wav", "basic5.wav"));
        byte[] wave = File.ReadAllBytes(path);

        SolMachine sol = CreateSol20();
        RunUntilRow(sol, static text => text == ">", maxCycles: 500_000);
        sol.Cassette1.PlayWave(wave, "basic5.wav");

        TypeString(sol, "XEQ\r");
        RunUntil(
            sol,
            () => ScreenText(sol).Contains("BASIC", StringComparison.OrdinalIgnoreCase)
                || ScreenText(sol).Contains("READY", StringComparison.OrdinalIgnoreCase),
            maxCycles: 180 * CyclesPerSecond);

        sol.Run(CyclesPerSecond / 2);
        TypeString(sol, "PRINT 6*7\r");
        RunUntil(
            sol,
            () => Enumerable.Range(0, SolTiming.ActiveRows)
                .Any(r => sol.Display.RowText(r).Trim() == "42"),
            maxCycles: 5 * CyclesPerSecond);
    }

    /// <summary>
    ///  Confirms an idle <see cref="SolMachine"/> (with serial, parallel, and cassette idle) allocates 0 bytes in
    ///  <see cref="SolMachine.StepCycle"/>.
    /// </summary>
    [TestMethod]
    public void IdleStepCycleAllocatesZeroBytes()
    {
        SolMachine sol = CreateSol20();
        sol.Run(1_000);

        long allocated = Allocations.During(() =>
        {
            for (int index = 0; index < 10_000; index++)
            {
                sol.StepCycle();
            }
        });

        allocated.Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="SolCassetteDrive"/> <see cref="ITapeDrive"/> / <see cref="IMediumSlot"/> contract:
    ///  <c>Mount</c>, <c>Unmount</c>, <c>Saved</c>, <c>MountGeneration</c>, <c>Media</c>, <c>Activity</c>,
    ///  <c>Transport</c>, and rejecting non-<see cref="LevelTape"/> media.
    /// </summary>
    [TestMethod]
    public void CassetteDriveMediaSlotLifecycle()
    {
        SolMachine sol = CreateSol20();
        ExpirePhantom(sol);
        SolCassetteDrive drive = sol.Cassette1;

        drive.Id.Should().Be("cassette1");
        drive.Kind.Should().Be(DeviceKind.TapeDrive);
        drive.Media.Should().BeNull();
        drive.Activity.Should().Be(DeviceActivity.Idle);
        drive.Transport.Should().Be(new TapeTransport(Motor: false, TapeMode.Stopped, Position: 0, Length: 0));
        int gen0 = drive.MountGeneration;

        Action badMount = () => drive.Mount(new WaveTape(WaveFile.Create(16, 44_100)), "bad.wav", "wav");
        badMount.Should().Throw<ArgumentException>();

        Action badSaved = () => drive.Saved("none.wav", "wav", whole: true);
        badSaved.Should().Throw<InvalidOperationException>();

        LevelTape playTape = BuildFast1200BaudTape([0xAA], speedFactor: 1.0);
        playTape.MarkSaved();
        drive.Mount(playTape, "play.wav", "wav");
        drive.MountGeneration.Should().NotBe(gen0);
        int gen1 = drive.MountGeneration;
        MediaState playMedia = drive.Media ?? throw new InvalidOperationException("Expected mounted media.");
        playMedia.Label.Should().Be("play.wav");
        playMedia.WriteProtected.Should().BeTrue();
        playMedia.Changed.Should().BeFalse();
        drive.Activity.Should().Be(DeviceActivity.Idle, "motor is off");

        sol.Bus.Out(SolBus.SystemStatusPort, 0x80);
        drive.Activity.Should().Be(DeviceActivity.Reading);
        drive.Transport.Motor.Should().BeTrue();
        drive.Transport.Mode.Should().Be(TapeMode.Playing);
        sol.Bus.Out(SolBus.SystemStatusPort, 0x00);
        drive.Activity.Should().Be(DeviceActivity.Idle);

        drive.Unmount().Should().BeSameAs(playTape);
        drive.MountGeneration.Should().NotBe(gen1);
        drive.Media.Should().BeNull();

        LevelTape recordTape = new();
        drive.Record(recordTape, "rec.wav");
        MediaState recMedia = drive.Media ?? throw new InvalidOperationException("Expected recording media.");
        recMedia.WriteProtected.Should().BeFalse();
        sol.Bus.Out(SolBus.SystemStatusPort, 0x80);
        drive.Activity.Should().Be(DeviceActivity.Writing);
        sol.Run(5_000);
        recordTape.IsDirty.Should().BeTrue();
        drive.Media.Should().NotBeNull();
        drive.Media?.Changed.Should().BeTrue();
        drive.Position.Should().Be(recordTape.Frames);
        drive.Length.Should().Be(recordTape.Frames);

        drive.Saved("saved.wav", "wav", whole: true);
        MediaState savedMedia = drive.Media ?? throw new InvalidOperationException("Expected saved media.");
        savedMedia.Label.Should().Be("saved.wav");
        savedMedia.Changed.Should().BeFalse();
        drive.Saved("partial.wav", "wav", whole: false);
        MediaState partialMedia = drive.Media ?? throw new InvalidOperationException("Expected saved media.");
        partialMedia.Label.Should().Be("partial.wav");
        partialMedia.Changed.Should().BeTrue();

        sol.Bus.Out(SolBus.SystemStatusPort, 0x00);
        sol.Run(10_000);
        sol.Cassette.IsActive.Should().BeFalse("cassette drains sub-slot and returns idle after motor stop");
    }

    /// <summary>
    ///  Verifies shared cassette input mux priority (<c>Cassette1</c> wins while active, falling back to
    ///  <c>Cassette2</c> once <c>Cassette1</c> finishes or stops) and non-destructive
    ///  <see cref="SolBus.PeekPort"/> on port <c>$FB</c>.
    /// </summary>
    [TestMethod]
    public void CassetteDualMotorPriorityAndNonDestructivePeek()
    {
        SolMachine sol = CreateSol20();
        ExpirePhantom(sol);

        LevelTape tape1 = BuildFast1200BaudTape([0x3C], speedFactor: 1.0, leadInBits: 30, trailBits: 10);
        LevelTape tape2 = BuildFast1200BaudTape([0xA5], speedFactor: 1.0, leadInBits: 30, trailBits: 10);
        sol.Cassette1.Play(tape1, "t1.wav");
        sol.Cassette2.Play(tape2, "t2.wav");

        // Energize both motors (0xC0): Cassette1 takes priority until it finishes.
        sol.Bus.Out(SolBus.SystemStatusPort, 0xC0);
        RunUntil(sol, () => sol.Cassette.DataReady, maxCycles: CyclesPerSecond);
        sol.Bus.PeekPort(SolBus.TapeDataPort).Should().Be(0x3C);
        sol.Cassette.DataReady.Should().BeTrue("PeekPort($FB) must not clear TDR");
        sol.Bus.In(SolBus.TapeDataPort).Should().Be(0x3C);
        sol.Cassette.DataReady.Should().BeFalse();

        // Once Cassette1 is ejected/inactive while both motors remain on, Cassette2 feeds the demodulator.
        sol.Cassette1.Eject();
        sol.Cassette2.Play(tape2, "t2.wav");
        sol.Bus.Out(SolBus.SystemStatusPort, 0xC0);
        RunUntil(sol, () => sol.Cassette.DataReady, maxCycles: CyclesPerSecond);
        sol.Bus.In(SolBus.TapeDataPort).Should().Be(0xA5);
    }

    /// <summary>
    ///  Verifies the two-stage <c>U113</c>/<c>U112</c>/<c>U100</c> CUTS demodulator decodes 1200-baud bytes with
    ///  <c>1 -> 0 -> 1</c> transitions (including <c>D7 = 0</c>) cleanly at <c>+5%</c> fast playback speed.
    /// </summary>
    [TestMethod]
    public void CassetteTwoStageDemodulatorHandlesFivePercentFast1200Baud()
    {
        SolMachine sol = CreateSol20();
        ExpirePhantom(sol);

        byte[] expected = [0x7F, (byte)'A', 0x55, 0x00, 0xFF, 0x2A];
        LevelTape fastTape = BuildFast1200BaudTape(expected, speedFactor: 1.05, leadInBits: 40, trailBits: 20);
        sol.Cassette1.Play(fastTape, "fast.wav");
        sol.Bus.Out(SolBus.SystemStatusPort, 0x80);

        List<byte> received = [];
        for (int cycle = 0; cycle < CyclesPerSecond && received.Count < expected.Length; cycle += 200)
        {
            sol.Run(200);
            if (sol.Cassette.DataReady)
            {
                sol.Cassette.FramingError.Should().BeFalse($"unexpected framing error on byte {received.Count}");
                received.Add(sol.Bus.In(SolBus.TapeDataPort));
            }
        }

        received.Should().Equal(expected);
    }

    private static SolMachine CreateSol20(SolConfiguration? configuration = null)
    {
        SolConfiguration config = configuration ?? new SolConfiguration();
        config.Model = SolModel.Sol20;
        config.RamKilobytes ??= 48;
        return new(config, GetSolosRoms());
    }

    private static SolRoms GetSolosRoms() => new() { Personality = s_solos.Value.Sections[0].Bytes };

    private static void ExpirePhantom(SolMachine sol)
    {
        while (sol.Bus.IsPhantomActive)
        {
            sol.Bus.Read(0x0000);
        }
    }

    private static void WriteBytes(SolMachine sol, ushort address, ReadOnlySpan<byte> bytes)
    {
        IMemoryInspection inspection = sol;
        for (int index = 0; index < bytes.Length; index++)
        {
            inspection.Poke((uint)(address + index), bytes[index]);
        }
    }

    private static void TypeString(SolMachine sol, string text)
    {
        foreach (char character in text)
        {
            sol.Keyboard.Type(character).Should().BeTrue();
        }
    }

    private static string ScreenText(SolMachine sol)
    {
        Span<char> buffer = stackalloc char[256];
        using ValueStringBuilder builder = new(buffer);
        for (int row = 0; row < SolTiming.ActiveRows; row++)
        {
            builder.Append(sol.Display.RowText(row).TrimEnd());
            builder.AppendLine();
        }

        return builder.ToString();
    }

    private static string TerminalText(SerialTerminal terminal)
    {
        Span<char> buffer = stackalloc char[256];
        using ValueStringBuilder builder = new(buffer);
        for (int row = 0; row < SerialTerminal.Rows; row++)
        {
            builder.Append(terminal.Line(row).TrimEnd());
            builder.AppendLine();
        }

        return builder.ToString();
    }

    private static void RunUntil(SolMachine sol, Func<bool> condition, int maxCycles)
    {
        const int Step = 2_000;
        for (int elapsed = 0; elapsed < maxCycles; elapsed += Step)
        {
            sol.Run(Step);
            if (condition())
            {
                return;
            }
        }

        Assert.Fail($"Condition was not met within {maxCycles:N0} cycles.\nScreen:\n{ScreenText(sol)}");
    }

    private static void RunUntilRow(SolMachine sol, Func<string, bool> match, int maxCycles) =>
        RunUntil(
            sol,
            () =>
            {
                for (int row = 0; row < SolTiming.ActiveRows; row++)
                {
                    if (match(sol.Display.RowText(row).TrimEnd()))
                    {
                        return true;
                    }
                }

                return false;
            },
            maxCycles);

    private static void RunUntilPromptAfter(SolMachine sol, string commandFragment, int maxCycles) =>
        RunUntil(
            sol,
            () =>
            {
                if (sol.Keyboard.Pending != 0)
                {
                    return false;
                }

                for (int row = 0; row < SolTiming.ActiveRows - 1; row++)
                {
                    string current = sol.Display.RowText(row).TrimEnd();
                    if (!current.Contains(commandFragment, StringComparison.Ordinal))
                    {
                        continue;
                    }

                    for (int next = row + 1; next < SolTiming.ActiveRows; next++)
                    {
                        string text = sol.Display.RowText(next).TrimEnd();
                        if (text == ">")
                        {
                            return true;
                        }

                        if (text.Length != 0)
                        {
                            break;
                        }
                    }
                }

                return false;
            },
            maxCycles);

    private static LevelTape BuildTapeWithFramingError()
    {
        const int SubSlotSamples = 9; // ~4900 Hz (~1225 baud, well within receiver tolerance)
        bool level = false;
        LevelTape tape = new();

        void EmitBit(bool bit)
        {
            for (int slot = 0; slot < 4; slot++)
            {
                if (slot == 0 || (slot == 2 && bit))
                {
                    level = !level;
                }

                tape.Append(SubSlotSamples, level);
            }
        }

        void EmitByte(byte value, bool badStop = false)
        {
            EmitBit(bit: false); // start
            for (int bit = 0; bit < 8; bit++)
            {
                EmitBit(((value >> bit) & 1) != 0);
            }

            EmitBit(!badStop); // stop bit 1
            EmitBit(!badStop); // stop bit 2
        }

        // Idle carrier lead-in (~3.75 s at ~1225 baud) so SOLOS's 2.88 s StartMotor delay finishes first.
        for (int i = 0; i < 4_500; i++)
        {
            EmitBit(bit: true);
        }

        // 15 leader zeros + start marker 0x01 + byte with missing stop bits.
        for (int i = 0; i < 15; i++)
        {
            EmitByte(0x00);
        }

        EmitByte(0x01);
        EmitByte(0x55, badStop: true);
        for (int i = 0; i < 40; i++)
        {
            EmitBit(bit: true);
        }

        return tape;
    }

    private static LevelTape BuildFast1200BaudTape(
        ReadOnlySpan<byte> bytes,
        double speedFactor,
        int leadInBits = 20,
        int trailBits = 10)
    {
        // At 1200 baud, nominal sub-slot is 4,800 Hz; at 44,100 Hz sample rate each sub-slot is 9.1875 / speedFactor.
        double samplesPerSubSlot = (LevelTape.RecordingRate / 4800.0) / speedFactor;
        double position = 0;
        long emitted = 0;
        bool level = true;
        LevelTape tape = new();

        void EmitBit(bool bit)
        {
            for (int slot = 0; slot < 4; slot++)
            {
                if (slot == 0 || (slot == 2 && bit))
                {
                    level = !level;
                }

                position += samplesPerSubSlot;
                long target = (long)Math.Round(position);
                if (target > emitted)
                {
                    tape.Append(target - emitted, level);
                    emitted = target;
                }
            }
        }

        void EmitByte(byte value)
        {
            EmitBit(bit: false);
            for (int bit = 0; bit < 8; bit++)
            {
                EmitBit(((value >> bit) & 1) != 0);
            }

            EmitBit(bit: true);
            EmitBit(bit: true);
        }

        for (int i = 0; i < leadInBits; i++)
        {
            EmitBit(bit: true);
        }

        foreach (byte value in bytes)
        {
            EmitByte(value);
        }

        for (int i = 0; i < trailBits; i++)
        {
            EmitBit(bit: true);
        }

        return tape;
    }

    private static string GetOptionalMediaPath(string relativePath)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_SOL_MEDIA");
        if (string.IsNullOrEmpty(folder))
        {
            Assert.Inconclusive($"Set RETROCORE_SOL_MEDIA to the folder containing {relativePath}.");
        }

        string path = Path.Join(folder, relativePath);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Missing {relativePath} in RETROCORE_SOL_MEDIA ({folder}).");
        }

        return path;
    }

    private static AssemblyResult AssembleSolos()
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Sol", "Solos.asm");
        AssemblyOptions options = new(I8080Isa.Name, SolosRomAddress, SolosRomSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(path), path),
            options);

        result.Diagnostics.Should().BeEmpty();
        return result;
    }
}
