// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Osi;

namespace Retrocore.Tests;

/// <summary>
///  The Ohio Scientific Model 400: its decoding, PROMs, ACIA and optional PIA, and OSI's 65A, 68A 8K and 68A2
///  monitors, built from the SDK's sources, run through the serial terminal.
/// </summary>
[TestClass]
public sealed class Osi400MachineTests
{
    /// <summary>
    ///  The 1 KB of RAM answers every 1 KB through $EFFF, and nothing answers $F000-$FBFF or, without the PIA, $FDxx:
    ///  reads see $FF and writes are lost, so the 68A2's power-on writes to $F700 reach no RAM.
    /// </summary>
    [TestMethod]
    public void RamIsMirroredThroughEFFFAndTheRestOfFxxxIsUnanswered()
    {
        Osi400Bus bus = Blank6502().Bus;
        bus.Write(0x0001, 0x5A);
        bus.Read(0x0401).Should().Be(0x5A);
        bus.Read(0xEC01).Should().Be(0x5A);
        bus.Write(0xEFFF, 0xC3);
        bus.Read(0x03FF).Should().Be(0xC3);
        bus.Area(0xEFFF).Should().Be(Osi400MemoryArea.Ram);

        bus.Write(0x0300, 0x11);
        foreach (ushort address in (ushort[])[0xF000, 0xF700, 0xFBFF, 0xFD00, 0xFDFF])
        {
            bus.Area(address).Should().Be(Osi400MemoryArea.None);
            bus.Write(address, 0x22);
            bus.Read(address).Should().Be(0xFF);
        }

        bus.Read(0x0300).Should().Be(0x11);
    }

    /// <summary>
    ///  The ACIA answers $FC00-$FCFF with only A0 selecting its register: control and status at even addresses, data at
    ///  odd ones.
    /// </summary>
    [TestMethod]
    public void AciaAnswersFCxxWithA0SelectingTheRegister()
    {
        Osi400M6502Machine machine = Blank6502();
        Osi400Bus bus = machine.Bus;
        bus.Area(0xFC00).Should().Be(Osi400MemoryArea.Acia);
        bus.Area(0xFCFF).Should().Be(Osi400MemoryArea.Acia);

        bus.Write(0xFCFE, 0x03);
        bus.Write(0xFC80, 0xB1);
        bus.Acia.Control.Should().Be(0xB1);

        bus.Acia.Receive((byte)'K');
        (bus.Peek(0xFC42) & Acia6850.ReceiveFull).Should().Be(Acia6850.ReceiveFull);
        bus.Peek(0xFC03).Should().Be((byte)'K');
        bus.Read(0xFCFF).Should().Be((byte)'K');
        (bus.Peek(0xFC00) & Acia6850.ReceiveFull).Should().Be(0);

        bus.Write(0xFC55, (byte)'Z');
        machine.Run((ulong)Osi400Timing.CyclesPerCharacter(Osi400Configuration.MaximumBaudRate) + 10);
        machine.Terminal.Line(0)[0].Should().Be('Z');
    }

    /// <summary>
    ///  One PROM answers both $FExx and $FFxx, so its last six bytes are the vectors; a second PROM takes $FFxx, and
    ///  its vectors start the CPU. The PROMs are copies, and can't be written.
    /// </summary>
    [TestMethod]
    public void OnePromAnswersBothPagesUntilASecondTakesFFxx()
    {
        byte[] first = new byte[Osi400Roms.PromSize];
        byte[] second = new byte[Osi400Roms.PromSize];
        first[0x10] = 0x11;
        second[0x10] = 0x22;
        second[0xFC] = 0x34;
        second[0xFD] = 0x12;

        Osi400Bus one = new Osi400M6502Machine(new(), new(first)).Bus;
        one.Area(0xFF10).Should().Be(Osi400MemoryArea.Prom);
        one.Read(0xFF10).Should().Be(0x11);
        one.Write(0xFE10, 0x00);
        one.Read(0xFE10).Should().Be(0x11);

        Osi400Roms roms = new(first, second);
        first[0x10] = 0;
        second[0x10] = 0;
        Osi400M6502Machine machine = new(new(), roms);
        machine.Bus.Area(0xFE10).Should().Be(Osi400MemoryArea.Prom);
        machine.Bus.Area(0xFF10).Should().Be(Osi400MemoryArea.SecondProm);
        machine.Bus.Read(0xFE10).Should().Be(0x11);
        machine.Bus.Read(0xFF10).Should().Be(0x22);
        machine.Run(7);
        machine.Processor.Registers.ProgramCounter.Should().Be(0x1234);

        Action shortProm = () => _ = new Osi400Roms(new byte[255]);
        Action shortSecond = () => _ = new Osi400Roms(new byte[256], new byte[255]);
        shortProm.Should().Throw<ArgumentException>();
        shortSecond.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  With only the second PROM fitted, nothing answers the empty first socket's $FExx: reads see the pull-ups' $FF,
    ///  writes are lost and the memory map shows nothing there, while the second PROM answers $FFxx and starts the CPU.
    ///  A board needs a PROM in one socket or both.
    /// </summary>
    [TestMethod]
    public void EmptyFirstSocketReadsFFAndOnlyTheSecondPromAnswers()
    {
        byte[] second = new byte[Osi400Roms.PromSize];
        second[0x10] = 0x22;
        second[0xFC] = 0x10;
        second[0xFD] = 0xFF;

        Osi400Roms roms = new([], second);
        roms.Prom.IsEmpty.Should().BeTrue();
        Osi400M6502Machine machine = new(new(), roms);
        Osi400Bus bus = machine.Bus;
        bus.Area(0xFE00).Should().Be(Osi400MemoryArea.None);
        bus.Area(0xFEFF).Should().Be(Osi400MemoryArea.None);
        bus.Area(0xFF10).Should().Be(Osi400MemoryArea.SecondProm);
        bus.Read(0xFE10).Should().Be(0xFF);
        bus.Peek(0xFE10).Should().Be(0xFF);
        bus.Write(0xFE10, 0x00);
        bus.Read(0xFE10).Should().Be(0xFF);
        bus.Read(0xFF10).Should().Be(0x22);

        IMemoryInspection inspection = machine;
        inspection.KindAt(0xFE10).Should().Be(MemoryKind.None);
        inspection.KindAt(0xFF10).Should().Be(MemoryKind.Rom);
        ((IMachine)machine).AreaKind(((IMachine)machine).MemoryArea(0xFE10)).Should().Be(MemoryKind.None);

        // The vector at $FFFC points at $FF10, so the CPU starts in the second PROM.
        machine.Run(7);
        machine.Processor.Registers.ProgramCounter.Should().Be(0xFF10);

        Action neither = () => _ = new Osi400Roms([], []);
        neither.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A fitted PIA answers $FD00-$FDFF with A0 and A1 selecting its four registers, and resets with the CPU.
    /// </summary>
    [TestMethod]
    public void OptionalPiaAnswersFDxxAndResetsWithTheCpu()
    {
        Osi400M6502Machine machine = Blank6502(new() { Pia = true });
        Pia6821 pia = machine.Bus.Pia ?? throw new InvalidOperationException("The PIA isn't fitted.");
        machine.Bus.Area(0xFD00).Should().Be(Osi400MemoryArea.Pia);
        machine.Bus.Area(0xFDFF).Should().Be(Osi400MemoryArea.Pia);

        machine.Bus.Write(0xFD01, 0x04);
        machine.Bus.Write(0xFD07, 0x04);
        pia.ControlA.Should().Be(0x04);
        pia.ControlB.Should().Be(0x04);
        machine.Bus.Peek(0xFDF5).Should().Be(0x04);

        machine.Reset();
        pia.ControlA.Should().Be(0);
        Blank6502().Bus.Pia.Should().BeNull();
    }

    /// <summary>
    ///  A guard that the machine never drives the CPU's IRQ, for either CPU, even while the ACIA and the PIA assert
    ///  theirs: the schematic leaves the ACIA's IRQ unconnected, and the PIA's is taken to be (see
    ///  <see cref="Osi400Bus"/>).
    /// </summary>
    [TestMethod]
    public void MachineNeverDrivesTheCpuIrq()
    {
        Osi400M6502Machine machine = Blank6502(new() { Pia = true });
        AssertInterfaceInterrupts(machine.Bus);
        machine.Run(10);
        machine.Processor.Signals.Should().NotHaveFlag(ProcessorSignals.InterruptRequest);

        // NOPs at $FE00, where the reset vector points.
        byte[] nops = new byte[Osi400Roms.PromSize];
        nops.AsSpan().Fill(0x01);
        nops[0xFE] = 0xFE;
        nops[0xFF] = 0x00;
        Osi400M6800Machine m6800 = new(new() { Pia = true }, new(nops));
        AssertInterfaceInterrupts(m6800.Bus);
        m6800.Run(10);
        m6800.Processor.Signals.Should().NotHaveFlag(M6800Signals.InterruptRequest);
    }

    /// <summary>
    ///  The 6502's 65A monitor, built from its source, sets up the ACIA, then loads a program and its registers with L,
    ///  dumps it with P and runs it with G, all through the terminal, which shows what it echoes and prints.
    /// </summary>
    [TestMethod]
    public void Monitor65ALoadsDumpsAndRunsThroughTheTerminal()
    {
        Osi400M6502Machine machine = new(new(), new(OsiRomSourceTests.Build("Monitor65A.asm", "Mos6502", 0xFE00)));
        Settle(machine);
        machine.Bus.Acia.Control.Should().Be(0xB1);
        machine.Terminal.CursorRow.Should().Be(1);

        // LDA #$5A; STA $10; JMP $0204. Then Y, X, A, the status, the stack and the address for G. The R that ends a
        // load restarts the monitor, whose master reset of the ACIA drops R's echo from the line.
        Type(machine, "L0200A9 5A 85 10 4C 04 02R");
        Type(machine, "L012900 00 00 04 FF 02 00R");
        Type(machine, "P0200");
        machine.Run(40_000);
        Type(machine, "G");
        machine.Run(100_000);

        machine.Bus.Peek(0x0010).Should().Be(0x5A);
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0x0204, 0x0206);
        string screen = Screen(machine);
        screen.Should().Contain("L0200A9 5A 85 10 4C 04 02\n").And.Contain("P0200\nA9 5A 85 10 4C 04 02 00\n");
    }

    /// <summary>
    ///  The 6800's monitor, built from its source as the 68A 8K at $FE00 or the 68A2 at $FF00, alone in the socket that
    ///  answers both pages or as the second PROM beside an empty first socket, boots without its power-on writes to
    ///  $F700 reaching RAM, then loads, dumps and runs a program.
    /// </summary>
    /// <param name="page">The monitor's page: $FE for the 68A 8K, $FF for the 68A2.</param>
    /// <param name="second">Whether the monitor is the second PROM, at $FF00, with the first socket empty.</param>
    [TestMethod]
    [DataRow(0xFE, false)]
    [DataRow(0xFF, false)]
    [DataRow(0xFF, true)]
    public void Monitor68ALoadsDumpsAndRunsThroughTheTerminal(int page, bool second)
    {
        Dictionary<string, long> symbols = new() { ["MONITOR_PAGE"] = page };
        byte[] monitor = OsiRomSourceTests.Build("Monitor68A2.asm", "M6800", page << 8, symbols);
        Osi400Roms roms = second ? new([], monitor) : new(monitor);
        Osi400M6800Machine machine = new(new(), roms);
        Settle(machine);
        machine.Bus.Acia.Control.Should().Be(0xB1);
        machine.Terminal.CursorRow.Should().Be(1);
        // Power-on writes 0 to $F700 and 4 to $F701, the 500's PIA, so only $0301 would show a RAM mirror there.
        machine.Bus.Peek(0x0301).Should().Be(0);

        // LDAA #$5A; STAA $10; BRA *. Then CC, B, A, X and the address for G, in page $1F, which on a 400 mirrors
        // $0300-$03FF, the last page of its only 1 KB. The R that ends a load restarts the monitor, whose master reset
        // of the ACIA drops both the echo still shifting out and R's, waiting behind it.
        Type(machine, "L0200 86 5A 97 10 20 FER");
        Type(machine, "L1F29 D0 00 00 0000 0200R");
        Type(machine, "P0200");
        machine.Run(40_000);
        Type(machine, "G");
        machine.Run(100_000);

        machine.Bus.Peek(0x0010).Should().Be(0x5A);
        machine.Processor.Registers.PC.Should().BeInRange(0x0204, 0x0206);
        string screen = Screen(machine);
        screen.Should().Contain("L 0200 86 5A 97 10 20 F\n").And.Contain("P 0200\n86 5A 97 10 20 FE 00 ");
    }

    /// <summary>
    ///  The baud rate is from 1 to 9600, and sets the ACIA's character time.
    /// </summary>
    [TestMethod]
    public void ConfigurationIsChecked()
    {
        byte[] prom = new byte[Osi400Roms.PromSize];
        Action slow = () => _ = new Osi400M6502Machine(new() { BaudRate = 0 }, new(prom));
        Action fast = () => _ = new Osi400M6800Machine(new() { BaudRate = 9601 }, new(prom));
        slow.Should().Throw<ArgumentOutOfRangeException>();
        fast.Should().Throw<ArgumentOutOfRangeException>();

        new Osi400M6502Machine(new() { BaudRate = 300 }, new(prom)).Bus.Acia.CyclesPerCharacter.Should().Be(36_666);
    }

    /// <summary>
    ///  Each machine is named by its CPU.
    /// </summary>
    [TestMethod]
    public void MachinesAreNamedByTheirCpu()
    {
        byte[] prom = new byte[Osi400Roms.PromSize];
        ((IMachine)new Osi400M6502Machine(new(), new(prom))).Id.Should().Be("osi400-6502");
        ((IMachine)new Osi400M6800Machine(new(), new(prom))).Id.Should().Be("osi400-6800");
    }

    /// <summary>
    ///  The terminal types ASCII, and a key counts as pending until a program reads it from the ACIA.
    /// </summary>
    [TestMethod]
    public void KeysAreAsciiAndPendingUntilRead()
    {
        Osi400M6502Machine machine = Blank6502();
        IKeyboard keyboard = machine;
        keyboard.Type(0x80).Should().BeFalse();
        keyboard.Type('x').Should().BeTrue();
        keyboard.Pending.Should().Be(1);
        machine.Bus.Write(0xFC00, 0xB1);
        machine.Run(100);
        keyboard.Pending.Should().Be(1, "the key is in the ACIA");
        machine.Terminal.PendingKeys.Should().Be(0);
        (machine.Bus.Acia.Status & Acia6850.ReceiveFull).Should().Be(Acia6850.ReceiveFull);
        machine.Bus.Read(0xFC01).Should().Be((byte)'x');
        keyboard.Pending.Should().Be(0);
    }

    /// <summary>
    ///  RESET drops the keys the terminal hasn't sent, but not one already in the ACIA, nor the screen.
    /// </summary>
    [TestMethod]
    public void ResetDropsTheKeysTheTerminalHasNotSent()
    {
        Osi400M6800Machine machine = new(new(), new(new byte[Osi400Roms.PromSize]));
        machine.Bus.Write(0xFC00, 0xB1);
        machine.Bus.Write(0xFC01, (byte)'Z');
        machine.Terminal.Type((byte)'a');
        machine.Terminal.Type((byte)'b');
        for (int cycle = 0; cycle < Osi400Timing.CyclesPerCharacter(Osi400Configuration.MaximumBaudRate) + 10; cycle++)
        {
            machine.Bus.Tick();
        }

        machine.Terminal.PendingKeys.Should().Be(1, "the first key is in the ACIA");
        machine.Reset();
        machine.Terminal.PendingKeys.Should().Be(0);
        ((IKeyboard)machine).Pending.Should().Be(1);
        machine.Bus.Peek(0xFC01).Should().Be((byte)'a');
        machine.Terminal.Line(0)[0].Should().Be('Z');
    }

    /// <summary>
    ///  The 6800's clock stretches the cycles above $7FFF to 1.5 microseconds, while the terminal's runs on; the 6502's
    ///  doesn't change.
    /// </summary>
    [TestMethod]
    public void The6800RunsSlowerAbove7FFF()
    {
        // $FE00: BRA *.
        byte[] prom = new byte[Osi400Roms.PromSize];
        prom[0] = 0x20;
        prom[1] = 0xFE;
        prom[0xFE] = 0xFE;
        Osi400M6800Machine machine = new(new(), new(prom));
        TicksOf1000Cycles(machine).Should().Be(3000);

        // The same in RAM, at $0000.
        Osi400M6800Machine low = new(new(), new(new byte[Osi400Roms.PromSize]));
        low.Bus.Write(0, 0x20);
        low.Bus.Write(1, 0xFE);
        TicksOf1000Cycles(low).Should().Be(2000);
        TicksOf1000Cycles(Blank6502()).Should().Be(2000);

        ulong frames = machine.Terminal.Frames;
        machine.RunFor(TimeSpan.FromSeconds(1));
        (machine.Terminal.Frames - frames).Should().BeInRange(59, 61);
    }

    // The clock's ticks in 1000 cycles, once the reset is done.
    private static ulong TicksOf1000Cycles(Osi400Machine machine)
    {
        IMachineClock clock = machine;
        machine.Run(100);
        ulong start = clock.Ticks;
        machine.Run(1000);
        return clock.Ticks - start;
    }

    // Has the ACIA's receiver and the PIA's CA1 assert their interrupt requests.
    private static void AssertInterfaceInterrupts(Osi400Bus bus)
    {
        Pia6821 pia = bus.Pia ?? throw new InvalidOperationException("The PIA isn't fitted.");
        bus.Write(0xFC00, 0x95);
        bus.Acia.Receive((byte)'K');
        bus.Write(0xFD01, 0x01);
        pia.CA1 = true;
        pia.CA1 = false;
        bus.Acia.Interrupt.Should().BeTrue();
        pia.InterruptA.Should().BeTrue();
    }

    private static Osi400M6502Machine Blank6502(Osi400Configuration? configuration = null) =>
        new(configuration ?? new(), new(new byte[Osi400Roms.PromSize]));

    // Runs until the monitor has set up the ACIA and is waiting for a key.
    private static void Settle(IMachine machine)
    {
        for (int cycle = 0; cycle < 20_000; cycle++) { machine.StepCycle(); }
    }

    // Types text, runs until the terminal has handed the last key to the ACIA, then runs 10,000 cycles more, which is
    // enough for the monitors to take the key and echo it at 9600 baud.
    private static void Type(IMachine machine, string text)
    {
        SerialTerminal terminal = Terminal(machine);
        foreach (char character in text) { terminal.Type((byte)character); }
        for (int cycle = 0; cycle < 2_000_000 && terminal.PendingKeys != 0; cycle++) { machine.StepCycle(); }
        terminal.PendingKeys.Should().Be(0);
        for (int cycle = 0; cycle < 10_000; cycle++) { machine.StepCycle(); }
    }

    private static SerialTerminal Terminal(IMachine machine) =>
        machine.Video as SerialTerminal ?? throw new InvalidOperationException("The machine has no serial terminal.");

    private static string Screen(IMachine machine)
    {
        SerialTerminal terminal = Terminal(machine);
        return string.Join('\n', Enumerable.Range(0, SerialTerminal.Rows).Select(row => terminal.Line(row).TrimEnd()));
    }
}
