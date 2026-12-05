// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Debug;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.OhioScientific;

namespace Retrocore.Tests;

/// <summary>
///  The Model 400's 412A memory map, interfaces and serial monitor.
/// </summary>
[TestClass]
public sealed class Osi400MachineTests
{
    /// <summary>
    ///  The basic 412A mirrors its RAM and PROM, and decodes only A0 for the ACIA's two registers.
    /// </summary>
    [TestMethod]
    public void BasicBoardDecodesRamPromAndSerialMirrors()
    {
        Osi400Machine machine = NewMachine();
        Osi400Bus bus = machine.Bus;
        bus.Write(0x0001, 0x5A);
        bus.Read(0x0401).Should().Be(0x5A);
        bus.Read(0xE801).Should().Be(0x5A);
        bus.Write(0xEFFF, 0xC3);
        bus.Peek(0x03FF).Should().Be(0xC3);
        bus.Area(0xEFFF).Should().Be(Osi400MemoryArea.Ram);
        bus.Area(0xF000).Should().Be(Osi400MemoryArea.None);
        bus.Area(0xFBFF).Should().Be(Osi400MemoryArea.None);
        bus.Area(0xFD00).Should().Be(Osi400MemoryArea.None);
        bus.Read(0xF000).Should().Be(0xFF);

        bus.Write(0xFCFE, 0x15);
        bus.Acia.Control.Should().Be(0x15);
        bus.Acia.Receive((byte)'K');
        bus.Peek(0xFCFF).Should().Be((byte)'K');
        (bus.Peek(0xFC00) & Acia6850.ReceiveFull).Should().Be(Acia6850.ReceiveFull);
        bus.Read(0xFC01).Should().Be((byte)'K');
        (bus.Peek(0xFC00) & Acia6850.ReceiveFull).Should().Be(0);

        bus.Read(0xFE00).Should().Be(bus.Read(0xFF00));
        bus.Read(0xFEFC).Should().Be(bus.Read(0xFFFC));
        byte before = bus.Peek(0xFE00);
        bus.Write(0xFE00, 0x00);
        bus.Peek(0xFE00).Should().Be(before);
    }

    /// <summary>
    ///  The optional second PROM supplies the upper page and the reset vector, without changing the first PROM.
    /// </summary>
    [TestMethod]
    public void SecondPromReplacesTheMirrorAndIsCopied()
    {
        byte[] lower = new byte[256];
        byte[] upper = new byte[256];
        lower[0] = 0x11;
        upper[0] = 0x22;
        upper[0xFC] = 0x34;
        upper[0xFD] = 0x12;
        Osi400Roms roms = new(lower, upper);
        lower[0] = 0;
        upper[0] = 0;
        Osi400Machine machine = new(new(), roms);
        machine.Bus.Read(0xFE00).Should().Be(0x11);
        machine.Bus.Read(0xFF00).Should().Be(0x22);
        machine.Bus.Area(0xFF00).Should().Be(Osi400MemoryArea.UpperProm);
        machine.Run(7);
        machine.Processor.Registers.ProgramCounter.Should().Be(0x1234);

        Action shortMonitor = () => _ = new Osi400Roms(new byte[255]);
        Action shortUpper = () => _ = new Osi400Roms(new byte[256], new byte[255]);
        shortMonitor.Should().Throw<ArgumentException>();
        shortUpper.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Program loading is atomic and refuses to overwrite a physical RAM byte through a mirror.
    /// </summary>
    [TestMethod]
    public void LoadingChecksPhysicalRamAndEveryAddressFirst()
    {
        Osi400Bus bus = NewMachine().Bus;
        bus.Write(0x03FF, 0xA5);
        Action tooLong = () => bus.Load(0, new byte[1025]);
        Action crossesIo = () => bus.Load(0xEFFF, [1, 2]);
        tooLong.Should().Throw<ArgumentException>();
        crossesIo.Should().Throw<ArgumentException>();
        bus.Read(0x03FF).Should().Be(0xA5);

        byte[] wholeRam = [.. Enumerable.Range(0, 1024).Select(value => (byte)value)];
        bus.Load(0x0100, wholeRam);
        bus.Read(0x0100).Should().Be(0);
        bus.Read(0x00FF).Should().Be(0xFF);
    }

    /// <summary>
    ///  A multi-section load validates every section atomically, while separate loads remain independent.
    /// </summary>
    [TestMethod]
    public void LoadingSectionsRejectsAliasesWithoutWriting()
    {
        Osi400Bus bus = NewMachine().Bus;
        bus.Load(0x0200, [0xA5]);
        Action alias = () => bus.LoadSections([(0x0200, new byte[] { 0x11 }), (0x0600, new byte[] { 0x22 })], []);
        Action device = () => bus.LoadSections([(0x0200, new byte[] { 0x11 }), (0xFC00, new byte[] { 0x22 })], []);
        Action reservedAlias = () => bus.LoadSections([(0x0200, new byte[] { 0x11 })], [(0x0600, 1)]);
        Action reservedAliases = () => bus.LoadSections([], [(0x0200, 1), (0x0600, 1)]);
        alias.Should().Throw<ArgumentException>().WithMessage("*physical RAM*");
        device.Should().Throw<ArgumentException>().WithMessage("*not RAM*");
        reservedAlias.Should().Throw<ArgumentException>().WithMessage("*physical RAM*");
        reservedAliases.Should().Throw<ArgumentException>().WithMessage("*physical RAM*");
        bus.Peek(0x0200).Should().Be(0xA5);

        bus.Load(0x0600, [0x33]);
        bus.Peek(0x0200).Should().Be(0x33);
        bus.Load(0x0201, [0xA6]);
        bus.LoadSections([(0x03FF, new byte[] { 0x44 }), (0x0400, new byte[] { 0x55 })], [(0x0201, 1)]);
        bus.Peek(0x03FF).Should().Be(0x44);
        bus.Peek(0x0000).Should().Be(0x55);
        bus.Peek(0x0201).Should().Be(0xA6);
    }

    /// <summary>
    ///  A fitted PIA answers its mirrored registers and can request an interrupt.
    /// </summary>
    [TestMethod]
    public void OptionalPiaHasMirroredRegistersAndInterrupts()
    {
        Osi400Machine machine = NewMachine(new() { Pia = true });
        Pia6821 pia = machine.Bus.Pia ?? throw new InvalidOperationException("The PIA was not fitted.");
        machine.Bus.Area(0xFDFF).Should().Be(Osi400MemoryArea.Pia);
        machine.Bus.Write(0xFD01, 0x07);
        machine.Bus.Peek(0xFD05).Should().Be(0x07);
        pia.CA1 = false;
        pia.CA1 = true;
        machine.Bus.Interrupt.Should().BeTrue();
        machine.StepCycle();
        machine.Processor.Signals.Should().HaveFlag(ProcessorSignals.InterruptRequest);
        machine.Bus.Read(0xFD04);
        machine.StepCycle();
        machine.Processor.Signals.Should().NotHaveFlag(ProcessorSignals.InterruptRequest);
    }

    /// <summary>
    ///  The 6800 board ends a PIA pulse after the cycle of the port access.
    /// </summary>
    [TestMethod]
    public void M6800PiaPulseEndsOnTheNextCycle()
    {
        Osi400M6800Machine machine = new(new() { Pia = true }, new(new byte[256]));
        Pia6821 pia = machine.Bus.Pia ?? throw new InvalidOperationException("The PIA was not fitted.");
        machine.Bus.Write(0xFD01, 0x2C);
        machine.Bus.Read(0xFD00);
        pia.CA2Output.Should().BeFalse();
        machine.StepCycle();
        pia.CA2Output.Should().BeTrue();
    }

    /// <summary>
    ///  The 6800 board reports reset, interrupt, instruction and wait boundaries as distinct stops.
    /// </summary>
    [TestMethod]
    public void M6800InstructionStepsNameTheCompletedSequence()
    {
        byte[] prom = new byte[256];
        prom[0] = 0x01;
        prom[1] = 0x01;
        prom[0x20] = 0x01;
        prom[0x21] = 0x3E;
        prom[0xFC] = 0xFE;
        prom[0xFD] = 0x20;
        prom[0xFE] = 0xFE;
        prom[0xFF] = 0x00;
        Osi400M6800Machine machine = new(new(), new(prom));

        ProcessorExecutionResult partialReset = machine.StepInstruction(1);
        partialReset.Stop.Should().Be(StepStop.BudgetExhausted);
        ProcessorExecutionResult reset = machine.StepInstruction();
        reset.Stop.Should().Be(StepStop.ResetCompleted);
        (partialReset.Cycles + reset.Cycles).Should().Be(5);
        machine.Processor.Registers = machine.Processor.Registers with { S = 0x03FF };
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        ProcessorExecutionResult interrupt = machine.StepInstruction();
        interrupt.Stop.Should().Be(StepStop.InterruptEntered);
        interrupt.Cycles.Should().Be(12);
        machine.Processor.Signals &= ~M6800Signals.NonMaskableInterrupt;
        machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
    }

    /// <summary>
    ///  A real 6502 interrupt handler receives an ACIA character and clears the request by reading the data.
    /// </summary>
    /// <param name="restore">Whether to restore CPU state after the ACIA has asserted IRQ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SerialReceiveInterruptReachesThe6502(bool restore)
    {
        byte[] prom = new byte[256];
        byte[] start =
        [
            0xA2, 0xFF, 0x9A,             // LDX #$FF; TXS
            0xA9, 0x95, 0x8D, 0x00, 0xFC, // LDA #$95; STA $FC00
            0x58,                         // CLI
            0xEA, 0x4C, 0x09, 0xFE        // NOP; JMP $FE09
        ];

        byte[] handler = [0xAD, 0x01, 0xFC, 0x8D, 0x00, 0x02, 0x40]; // read $FC01, store $0200, RTI
        start.CopyTo(prom, 0);
        handler.CopyTo(prom, 0x40);
        prom[0xFC] = 0x00;
        prom[0xFD] = 0xFE;
        prom[0xFE] = 0x40;
        prom[0xFF] = 0xFE;
        Osi400Machine machine = new(new(), new(prom));
        machine.Run(100);
        var snapshot = machine.Processor.CaptureState();
        machine.Terminal.Type((byte)'K');
        if (restore)
        {
            for (int cycle = 0; cycle < 5_000 && !machine.Bus.Interrupt; cycle++) { machine.StepCycle(); }
            machine.Bus.Interrupt.Should().BeTrue();
            machine.StepCycle();
            machine.Processor.Signals.Should().HaveFlag(ProcessorSignals.InterruptRequest);
            machine.Processor.RestoreState(snapshot);
        }

        machine.Run(5_000);
        machine.Bus.Peek(0x0200).Should().Be((byte)'K');
        machine.Bus.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The MC6800 also services an ACIA receive interrupt through its own vector and stack.
    /// </summary>
    /// <param name="restore">Whether to restore CPU state after the ACIA has asserted IRQ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SerialReceiveInterruptReachesTheM6800(bool restore)
    {
        byte[] prom = new byte[256];
        byte[] start =
        [
            0x8E, 0x03, 0xFF,             // LDS #$03FF
            0x86, 0x95, 0xB7, 0xFC, 0x00, // LDAA #$95; STAA $FC00
            0x0E,                         // CLI
            0x01, 0x7E, 0xFE, 0x09        // NOP; JMP $FE09
        ];

        byte[] handler = [0xB6, 0xFC, 0x01, 0xB7, 0x02, 0x00, 0x3B]; // read $FC01, store $0200, RTI
        start.CopyTo(prom, 0);
        handler.CopyTo(prom, 0x40);
        prom[0xF8] = 0xFE;
        prom[0xF9] = 0x40;
        prom[0xFE] = 0xFE;
        prom[0xFF] = 0x00;
        Osi400M6800Machine machine = new(new(), new(prom));
        machine.Run(100);
        var snapshot = machine.Processor.CaptureState();
        machine.Terminal.Type((byte)'K');
        if (restore)
        {
            for (int cycle = 0; cycle < 5_000 && !machine.Bus.Interrupt; cycle++) { machine.StepCycle(); }
            machine.Bus.Interrupt.Should().BeTrue();
            machine.StepCycle();
            machine.Processor.Signals.Should().HaveFlag(M6800Signals.InterruptRequest);
            machine.Processor.RestoreState(snapshot);
        }

        machine.Run(5_000);
        machine.Bus.Peek(0x0200).Should().Be((byte)'K');
        machine.Bus.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Restoring an asserted CPU IRQ does not keep it high after the peripheral releases it.
    /// </summary>
    [TestMethod]
    public void Restored6502IrqFollowsThePeripheral()
    {
        Osi400Machine machine = NewMachine();
        machine.Bus.Write(0xFC00, 0x95);
        machine.Bus.Acia.Receive((byte)'K');
        machine.Processor.Signals |= ProcessorSignals.NonMaskableInterrupt;
        machine.StepCycle();
        var snapshot = machine.Processor.CaptureState();
        machine.Bus.Read(0xFC01);
        machine.StepCycle();
        machine.Processor.RestoreState(snapshot);
        machine.StepCycle();
        machine.Processor.Signals.Should().NotHaveFlag(ProcessorSignals.InterruptRequest);
        machine.Processor.Signals.Should().HaveFlag(ProcessorSignals.NonMaskableInterrupt);
    }

    /// <summary>
    ///  The 6800 IRQ line likewise follows the peripheral after a CPU-state restore.
    /// </summary>
    [TestMethod]
    public void RestoredM6800IrqFollowsThePeripheral()
    {
        Osi400M6800Machine machine = new(new(), new(new byte[256]));
        machine.Bus.Write(0xFC00, 0x95);
        machine.Bus.Acia.Receive((byte)'K');
        machine.Processor.Signals |= M6800Signals.NonMaskableInterrupt;
        machine.StepCycle();
        var snapshot = machine.Processor.CaptureState();
        machine.Bus.Read(0xFC01);
        machine.StepCycle();
        machine.Processor.RestoreState(snapshot);
        machine.StepCycle();
        machine.Processor.Signals.Should().NotHaveFlag(M6800Signals.InterruptRequest);
        machine.Processor.Signals.Should().HaveFlag(M6800Signals.NonMaskableInterrupt);
    }

    /// <summary>
    ///  The independently written monitor starts, reads and writes memory, rejects bad digits, and runs a program.
    /// </summary>
    [TestMethod]
    public void ReplacementMonitorWorksThroughTheSerialTerminal()
    {
        Osi400Machine machine = NewMachine();
        machine.Run(50_000);
        machine.Terminal.Line(1).TrimEnd().Should().Be(">");
        machine.Bus.Acia.Control.Should().Be(0x15);

        Type(machine, "w0200a5\r");
        machine.Bus.Peek(0x0200).Should().Be(0xA5);
        Type(machine, "R0200\r");
        machine.Terminal.Line(1).TrimEnd().Should().Be(">W0200A5");
        machine.Terminal.Line(2).TrimEnd().Should().Be(">R0200A5");

        Type(machine, "W0200Z0\r");
        machine.Bus.Peek(0x0200).Should().Be(0xA5);

        // LDA #$5A; STA $10; JMP $FE00.
        machine.Bus.Load(0x0200, [0xA9, 0x5A, 0x85, 0x10, 0x4C, 0x00, 0xFE]);
        Type(machine, "G0200\r");
        machine.Bus.Peek(0x0010).Should().Be(0x5A);
        machine.Reset();
        machine.Run(50_000);
        machine.Bus.Peek(0x0010).Should().Be(0x5A);
        machine.Terminal.Line(1).TrimEnd().Should().Be(">W0200A5");
    }

    /// <summary>
    ///  The OSI 65A monitor loads hex bytes through the terminal's character-timed ACIA.
    /// </summary>
    [TestMethod]
    public void Osi65AMonitorLoadsHexThroughTheSerialTerminal()
    {
        string source = Path.Join(AppContext.BaseDirectory, "Inputs", "Osi", "Monitor65A.asm");
        byte[] monitor = Osi400SdkModules.AssembleMonitor(source).Sections[0].Bytes.ToArray();
        Osi400Machine machine = new(new(), new(monitor));
        machine.Run(50_000);
        Type(machine, "L0200A5R");

        machine.Bus.Peek(0x0200).Should().Be(0xA5);
        machine.Terminal.Line(1).Should().Contain("L0200A5");
    }

    /// <summary>
    ///  The serial line accepts only ASCII through the keyboard capability.
    /// </summary>
    [TestMethod]
    public void TerminalKeysUseAsciiAndReportPendingInput()
    {
        Osi400Machine machine = NewMachine();
        IKeyboard keyboard = machine;
        keyboard.Type(128).Should().BeFalse();
        keyboard.Type('x').Should().BeTrue();
        keyboard.Pending.Should().Be(1);
        machine.Run(50_000);
        keyboard.Pending.Should().Be(0);
    }

    private static Osi400Machine NewMachine(Osi400Configuration? configuration = null)
    {
        string source = Path.Join(AppContext.BaseDirectory, "Inputs", "OhioScientific", Osi400SdkModules.MonitorSource);
        byte[] monitor = Osi400SdkModules.AssembleMonitor(source).Sections[0].Bytes.ToArray();
        return new(configuration ?? new(), new(monitor));
    }

    private static void Type(Osi400Machine machine, string text)
    {
        foreach (char character in text) { machine.Terminal.Type((byte)character); }
        machine.Run(100_000);
    }
}
