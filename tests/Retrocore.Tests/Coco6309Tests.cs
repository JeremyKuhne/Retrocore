// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using System.Text.Json.Nodes;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer with a Hitachi 6309 in its 6809's place, and what the debugger shows of it.
/// </summary>
[TestClass]
public class Coco6309Tests
{
    // A ROM's start-up: the stack, native mode and the GIME's 32 KB internal ROM with IRQ enabled.
    private const string Start = """
        .cpu HD6309
        .org $8000
        Start:
            lds #$4000
            ldmd #1
            lda #$32
            sta $FF90

        """;

    // The reset vector, and the trap's and IRQ's.
    private const string Vectors = """

            .org $FFF0
            .dbyt Trap
            .org $FFF8
            .dbyt Irq
            .org $FFFE
            .dbyt Start

        """;

    /// <summary>
    ///  In emulation mode, which it resets to, the 6309 runs BASIC's start and typed lines cycle for cycle as the
    ///  6809 does: after the same cycles RAM, the screen and the registers they share are the same.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1)]
    [DataRow(CocoModel.Coco2)]
    [DataRow(CocoModel.Coco3)]
    public void RunsBasicAsThe6809Does(CocoModel model)
    {
        CocoMachine expected = Boot(model, M6809Variant.MC6809);
        CocoMachine machine = Boot(model, M6809Variant.HD6309);
        machine.Processor.Variant.Should().Be(M6809Variant.HD6309);
        CocoMachineTests.Screen(machine).Should().Contain("42").And.Be(CocoMachineTests.Screen(expected));
        machine.Processor.CycleCount.Should().Be(expected.Processor.CycleCount);
        machine.Bus.Ram.SequenceEqual(expected.Bus.Ram).Should().BeTrue("both wrote the same bytes");

        M6809Registers registers = machine.Processor.Registers;
        M6809Registers shared = expected.Processor.Registers;
        (registers.PC, registers.S, registers.U, registers.X, registers.Y, registers.D, registers.DP, registers.CC)
            .Should().Be((shared.PC, shared.S, shared.U, shared.X, shared.Y, shared.D, shared.DP, shared.CC));

        static CocoMachine Boot(CocoModel model, M6809Variant cpu)
        {
            bool coco3 = model == CocoModel.Coco3;
            CocoRoms roms = CocoTestRoms.Load(model, coco3 ? 0 : 12, coco3 ? 0 : 11);
            CocoMachine machine = new(new() { Model = model, Cpu = cpu }, roms);
            machine.Run(3 * (ulong)CocoTiming.ClockHertz);
            CocoMachineTests.Type(machine, "PRINT 6*7\r");
            return machine;
        }
    }

    /// <summary>
    ///  In native mode a program copies 4 KB at a time with <c>TFM</c> while the GIME's timer interrupts it, and each
    ///  copy is whole although the handler uses W, which <c>RTI</c> puts back.
    /// </summary>
    [TestMethod]
    public void BlockTransfersGoOnAfterTheGimesInterrupts()
    {
        CocoMachine machine = Coco3("""
                lda #5
                sta $FF95
                clr $FF94
                lda #$20
                sta $FF92
                lda $FF92
                andcc #$EF
            Loop:
                ldx #$8000
                ldy #$1000
                ldw #$1000
                tfm x+,y+
                inc $3001
                bra Loop
            Irq:
                lda $FF92
                inc $3000
                ldw #1
            Trap:
                rti
            """);

        machine.Run(20_000);
        machine.Processor.Registers.Mode.Should().Be(HD6309Mode.Native);
        machine.Bus.Peek(0x3001).Should().Be(1, "one copy of 12,288 cycles ends");
        machine.Bus.Peek(0x3000).Should().BeInRange(20, 60, "the timer interrupts every seven lines of 57 cycles");
        for (int offset = 0; offset < 0x1000; offset++)
        {
            machine.Bus.Peek((ushort)(0x1000 + offset)).Should().Be(machine.Bus.Peek((ushort)(0x8000 + offset)));
        }
    }

    /// <summary>
    ///  The debugger follows native mode's fourteen-byte frames: a trap's handler returns past the instruction that
    ///  trapped, and an IRQ's to the one it was taken before.
    /// </summary>
    [TestMethod]
    public void NativeFramesAreCalls()
    {
        CocoMachine machine = Coco3("""
                .byte $15
                lda #5
                sta $FF95
                clr $FF94
                lda #$20
                sta $FF92
                andcc #$EF
            Loop:
                bra Loop
            Irq:
                lda $FF92
            Trap:
                rti
            """);

        CocoDebugTarget target = new(machine);
        Step(target, until: () => target.CallStack.Innermost is not null);
        machine.Processor.Registers.Mode.Should().Be(HD6309Mode.Native | HD6309Mode.IllegalInstruction);
        DebugFrame[] frames = target.CallStack.Frames(target.Frame);
        frames.Should().HaveCount(2);
        (frames[1].ProgramCounter, frames[1].StackPointer).Should().Be((0x800Cu, 0x4000));
        machine.Processor.Registers.S.Should().Be(0x4000 - 14);
        Step(target, until: () => target.CallStack.Innermost is null);
        machine.Processor.Registers.PC.Should().Be(0x800D);

        Step(target, until: () => target.CallStack.Innermost is not null);
        frames = target.CallStack.Frames(target.Frame);
        frames.Should().HaveCount(2);
        (frames[1].ProgramCounter, frames[1].StackPointer).Should().Be((0x801Cu, 0x4000), "the program waits there");
        machine.Processor.Registers.S.Should().Be(0x4000 - 14);
        Step(target, until: () => target.CallStack.Innermost is null);
        machine.Processor.Registers.PC.Should().Be(0x801C);
        machine.Processor.Registers.S.Should().Be(0x4000);
    }

    /// <summary>
    ///  The launch's <c>cpu</c> option fits the 6309, whose registers and instructions the debugger then shows; the
    ///  default is the 6809, and another name is refused.
    /// </summary>
    [TestMethod]
    public void CpuIsALaunchOption()
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(new() { ["cpu"] = "6309" });
        target.Machine.Configuration.Cpu.Should().Be(M6809Variant.HD6309);
        target.Cpu.Should().Be("HD6309");
        target.ThreadName.Should().Be("CoCo 2 6309");
        target.InstructionSet.Should().BeSameAs(HD6309Isa.InstructionSet);
        target.Hardware().Single(row => row.Id == "cpu").Value.Should().Be("6309E at 0.895 MHz");

        while (!target.Machine.Processor.IsInstructionBoundary) { target.StepCycle(); }
        M6809Registers registers = target.Machine.Processor.Registers;
        registers.Q = 0x1234_5678;
        registers.X = 0x1111;
        registers.Y = 0x2222;
        registers.U = 0x3333;
        registers.S = 0x4444;
        registers.V = 0x5555;
        registers.DP = 0x66;
        registers.CC = 0x77;
        registers.MD = 1;
        registers.PC = 0x8888;
        target.Machine.Processor.Registers = registers;
        DebugFrame frame = target.Frame;
        target.Registers.Listed.Select(register => $"{register.Name}={target.Registers.Value(frame, register.Name):X}")
            .Should().Equal(
                "A=12", "B=34", "D=1234", "E=56", "F=78", "W=5678", "Q=12345678", "X=1111", "Y=2222", "U=3333", "S=4444",
                "V=5555", "DP=66", "CC=77", "MD=1", "PC=8888");

        CocoDebugTarget original = CocoDebugTarget.Launch([]);
        original.Machine.Configuration.Cpu.Should().Be(M6809Variant.MC6809);
        original.Cpu.Should().Be("M6809");
        original.ThreadName.Should().Be("CoCo 2 6809");
        original.Registers.Listed.Should().HaveCount(10);

        Action launch = () => CocoDebugTarget.Launch(new JsonObject { ["cpu"] = "68B09" });
        launch.Should().Throw<ArgumentException>().WithMessage("cpu must be 6809 or 6309.");
    }

    // A CoCo 3 with a 6309 and a ROM of the start-up code, then the source, and the vectors.
    private static CocoMachine Coco3(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(Start + source + Vectors, "rom.asm"),
            new AssemblyOptions(HD6309Isa.Name, origin: 0x8000, imageSize: CocoRoms.Coco3Size));

        result.Success.Should().BeTrue(string.Join('\n', result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        byte[] rom = new byte[CocoRoms.Coco3Size];
        foreach (AssemblySection section in result.Sections)
        {
            section.Bytes.Span.CopyTo(rom.AsSpan(section.Origin - 0x8000));
        }

        CocoMachine machine = new(
            new() { Model = CocoModel.Coco3, Cpu = M6809Variant.HD6309 },
            CocoRoms.ForCoco3(rom));

        machine.Bus.Write(0x3000, 0);
        machine.Bus.Write(0x3001, 0);
        return machine;
    }

    private static void Step(CocoDebugTarget target, Func<bool> until)
    {
        for (int cycle = 0; cycle < 5000 && !until(); cycle++) { target.StepCycle(); }
        until().Should().BeTrue();
    }
}
