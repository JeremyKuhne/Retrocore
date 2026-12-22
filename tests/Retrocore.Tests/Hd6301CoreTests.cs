// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Debug.Language;
using Retrocore.Isa;
using Retrocore.Perf;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The HD6301V1 model: its added instructions, its cycle counts, its bus activity, sleep and TRAP, as Hitachi's
///  HD6301/HD6303 Series Handbook (1989) describes them.
/// </summary>
[TestClass]
public class Hd6301CoreTests
{
    private const BusOperation R = BusOperation.Read;
    private const BusOperation W = BusOperation.Write;

    /// <summary>
    ///  Every documented encoding runs for its documented duration, and has hover documentation.
    /// </summary>
    [TestMethod]
    public void EveryDocumentedOpcodeRetiresAtItsCycleCount()
    {
        InstructionSet set = M6800Isa.HD6301InstructionSet;
        set.Encodings.Count.Should().Be(M6800Isa.M6801InstructionSet.Encodings.Count + 10);
        foreach (IsaEncoding encoding in set.Encodings)
        {
            byte opcode = encoding.OpcodeByte(0);
            M6800Processor<RamBus> cpu = Create(opcode, 0x20, 0x00);
            cpu.Registers = new() { S = 0x4000, X = 0x5000, A = 0x42, B = 0x81 };
            if (opcode == 0x1A)
            {
                // A masked request, so that SLP goes on to its last cycle.
                cpu.Registers = new() { S = 0x4000, CC = 0x10 };
                cpu.Signals = M6800Signals.InterruptRequest;
            }

            ProcessorExecutionResult result = cpu.StepInstruction();

            result.Cycles.Should().Be(encoding.Cycles, $"opcode ${opcode:X2}");
            result.Stop.Should().Be(opcode == 0x3E ? StepStop.Waiting : StepStop.InstructionRetired);
            cpu.IsInstructionBoundary.Should().BeTrue();
            InstructionDocs.Brief(set.MnemonicName(encoding.Mnemonic), set).Should().NotBeNull();
        }
    }

    /// <summary>
    ///  The counts are those of the handbook's Tables 3-2-1 to 3-2-4.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <param name="cycles">The HD6301V1's count.</param>
    [TestMethod]
    [DataRow(0x01, 1)]
    [DataRow(0x08, 1)]
    [DataRow(0x18, 2)]
    [DataRow(0x19, 2)]
    [DataRow(0x1A, 4)]
    [DataRow(0x32, 3)]
    [DataRow(0x36, 4)]
    [DataRow(0x38, 4)]
    [DataRow(0x39, 5)]
    [DataRow(0x3B, 10)]
    [DataRow(0x3C, 5)]
    [DataRow(0x3D, 7)]
    [DataRow(0x3E, 9)]
    [DataRow(0x3F, 12)]
    [DataRow(0x61, 7)]
    [DataRow(0x6B, 5)]
    [DataRow(0x6D, 4)]
    [DataRow(0x6F, 5)]
    [DataRow(0x71, 6)]
    [DataRow(0x7B, 4)]
    [DataRow(0x7C, 6)]
    [DataRow(0x83, 3)]
    [DataRow(0x8D, 5)]
    [DataRow(0x9D, 5)]
    [DataRow(0xAD, 5)]
    [DataRow(0xBD, 6)]
    [DataRow(0xE3, 5)]
    public void CycleCountsMatchTheHandbook(int opcode, int cycles)
    {
        M6800Isa.HD6301InstructionSet.TryDecode([(byte)opcode, 0, 0], out int encoding).Should().BeTrue();
        M6800Isa.HD6301InstructionSet.GetEncoding(encoding).Cycles.Should().Be((byte)cycles);
    }

    /// <summary>
    ///  Bus activity follows Table 3-3-1, whose first cycle is the second here.
    /// </summary>
    [TestMethod]
    public void BusActivityFollowsTheHandbook()
    {
        // AIM #$0F,$40, then OIM #$80,$10,X.
        Trace(6, 0x71, 0x0F, 0x40).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x0040), (R, 0xFFFF), (W, 0x0040));

        Trace(7, 0x62, 0x80, 0x10).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0xFFFF), (R, 0x3010), (R, 0xFFFF), (W, 0x3010));

        // TIM #$80,$10,X.
        Trace(5, 0x6B, 0x80, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0xFFFF), (R, 0x3010));

        // CLR $10,X reads the byte it clears; INC $1234 reads $FFFF between its read and its write.
        Trace(5, 0x6F, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (R, 0x3010), (W, 0x3010));
        Trace(6, 0x7C, 0x12, 0x34).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (R, 0xFFFF), (W, 0x1234));

        // JSR in its three modes, and BSR.
        Trace(5, 0x9D, 0x40).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (W, 0x2000), (W, 0x1FFF));
        Trace(5, 0xAD, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (W, 0x2000), (W, 0x1FFF));
        Trace(6, 0xBD, 0x12, 0x34).Should().Equal(
            (R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0xFFFF), (W, 0x2000), (W, 0x1FFF));

        Trace(5, 0x8D, 0x10).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (W, 0x2000), (W, 0x1FFF));

        // PSHX, PULX, RTS.
        Trace(5, 0x3C).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (W, 0x2000), (W, 0x1FFF));
        Trace(4, 0x38).Should().Equal((R, 0x0000), (R, 0xFFFF), (R, 0x2001), (R, 0x2002));
        Trace(5, 0x39).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0xFFFF), (R, 0x2001), (R, 0x2002));

        // STD $40, ADDD $1234.
        Trace(4, 0xDD, 0x40).Should().Equal((R, 0x0000), (R, 0x0001), (W, 0x0040), (W, 0x0041));
        Trace(5, 0xF3, 0x12, 0x34).Should().Equal((R, 0x0000), (R, 0x0001), (R, 0x0002), (R, 0x1234), (R, 0x1235));
    }

    /// <summary>
    ///  AIM, OIM, EIM and TIM set N and Z, clear V and leave C; TIM leaves memory alone.
    /// </summary>
    /// <param name="opcode">The direct opcode.</param>
    /// <param name="value">The byte left in memory.</param>
    /// <param name="flags">N, Z, V and C after it.</param>
    [TestMethod]
    [DataRow(0x71, 0x80, 0x09)]
    [DataRow(0x72, 0xE5, 0x09)]
    [DataRow(0x75, 0x65, 0x01)]
    [DataRow(0x7B, 0xA4, 0x09)]
    public void BitInstructionsWorkOnMemory(int opcode, int value, int flags)
    {
        // Both operands, $C1 and $A4, have bit 7 set.
        foreach (bool indexed in (bool[])[false, true])
        {
            M6800Processor<RamBus> cpu = Create((byte)(indexed ? opcode - 0x10 : opcode), 0xC1, 0x40);
            cpu.Bus.Memory[0x40] = 0xA4;
            cpu.Bus.Memory[0x3040] = 0xA4;
            cpu.Registers = new() { X = 0x3000, CC = 0x0F };
            cpu.StepInstruction();
            cpu.Bus.Memory[indexed ? 0x3040 : 0x40].Should().Be((byte)value);
            (cpu.Registers.CC & 0x0F).Should().Be(flags);
            cpu.Registers.PC.Should().Be(3);
        }
    }

    /// <summary>
    ///  XGDX exchanges D and X without touching the flags, and MUL's product and carry are the MC6801's.
    /// </summary>
    [TestMethod]
    public void RegisterInstructionsWork()
    {
        M6800Processor<RamBus> cpu = Create(0x18, 0x3D);
        cpu.Registers = new() { A = 0x12, B = 0x34, X = 0xABCD, CC = 0x0F };
        cpu.StepInstruction();
        cpu.Registers.X.Should().Be(0x1234);
        cpu.Registers.A.Should().Be(0xAB);
        cpu.Registers.B.Should().Be(0xCD);
        (cpu.Registers.CC & 0x0F).Should().Be(0x0F);
        cpu.StepInstruction();
        ((cpu.Registers.A << 8) | cpu.Registers.B).Should().Be(0xAB * 0xCD);
        (cpu.Registers.CC & 1).Should().Be(1);
    }

    /// <summary>
    ///  SLP stops the processor until a request comes: an interrupt when the I bit is clear, or only the next
    ///  instruction when it is set.
    /// </summary>
    /// <param name="masked">Whether the I bit is set.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SleepEndsWithARequest(bool masked)
    {
        M6800Processor<RamBus> cpu = Create(0x1A, 0x4C);
        cpu.Bus.Memory[0xFFF8] = 0x20;
        cpu.Registers = new() { S = 0x2000, CC = masked ? (byte)0x10 : (byte)0 };
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.IsSleeping.Should().BeTrue();
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        cpu.StepInstruction().Cycles.Should().Be(0);
        cpu.Run(100);
        cpu.IsSleeping.Should().BeTrue();

        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepInstruction().Cycles.Should().Be(1, "SLP's last cycle follows the request");
        cpu.IsSleeping.Should().BeFalse();
        cpu.StepInstruction();
        cpu.Registers.PC.Should().Be(masked ? (ushort)2 : (ushort)0x2000);
        cpu.Registers.A.Should().Be(masked ? (byte)1 : (byte)0);
    }

    /// <summary>
    ///  An undefined opcode takes the TRAP vector whatever the I bit is, and stacks its own address.
    /// </summary>
    [TestMethod]
    public void UndefinedOpcodeTraps()
    {
        M6800Processor<RamBus> cpu = Create(0x01, 0x02);
        cpu.Bus.Memory[0xFFEE] = 0x20;
        cpu.Bus.Memory[0x2000] = 0x3B;
        cpu.Registers = new() { S = 0x1000, CC = 0x10 };
        cpu.StepInstruction();
        ProcessorExecutionResult trap = cpu.StepInstruction();
        trap.Cycles.Should().Be(12);
        trap.Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x2000);
        cpu.Bus.Memory[0x1000].Should().Be(0x01);
        cpu.Bus.Memory[0x0FFF].Should().Be(0x00);
        cpu.StepInstruction();
        cpu.Registers.PC.Should().Be(1, "RTI goes back to the opcode that trapped");
    }

    /// <summary>
    ///  Two cycles must pass between CLI and SEI for an interrupt to be taken, so CLI, NOP, SEI shuts it out and a
    ///  second NOP lets it in (the handbook's question on CLI and interrupts).
    /// </summary>
    /// <param name="nops">How many NOPs follow CLI.</param>
    /// <param name="taken">Whether the interrupt is taken.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(2, true)]
    public void InterruptsNeedTwoCyclesAfterCli(int nops, bool taken)
    {
        byte[] program = [0x0E, .. Enumerable.Repeat((byte)0x01, nops), 0x0F, 0x20, 0xFE];
        M6800Processor<RamBus> cpu = Create(program);
        cpu.Bus.Memory[0xFFF8] = 0x20;
        cpu.Bus.Memory[0x2000] = 0x20;
        cpu.Bus.Memory[0x2001] = 0xFE;
        cpu.Registers = new() { S = 0x1000, CC = 0x10 };
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.Run(40);
        (cpu.Registers.PC >= 0x2000).Should().Be(taken);
    }

    /// <summary>
    ///  Every opcode disassembles to source that assembles to the same bytes.
    /// </summary>
    [TestMethod]
    public void AssemblesAndExportsEveryOpcode()
    {
        new NativeAssembler().Assemble(
                new AssemblySource(".cpu HD6301\nTIM #$80,$11\nOIM #1,5,X\nXGDX\n", "test.asm"),
                new AssemblyOptions(M6800Isa.HD6301Name, origin: 0x1000, imageSize: 7))
            .Sections[0].Bytes.ToArray().Should().Equal(0x7B, 0x80, 0x11, 0x62, 0x01, 0x05, 0x18);

        InstructionSet set = M6800Isa.HD6301InstructionSet;
        byte[] image = [.. set.Encodings.SelectMany(encoding => (byte[])[encoding.OpcodeByte(0), .. Operands(set, encoding)])];
        DisassemblyResult result = Disassembler.Disassemble(image, 0x2000, set);
        string source = result.ExportSource();
        AssemblyResult assembled = new NativeAssembler().Assemble(new AssemblySource(source, "export.asm"), result.Options);
        assembled.Diagnostics.Should().BeEmpty(source);
        assembled.Sections[0].Bytes.ToArray().Should().Equal(image);
    }

    private static byte[] Operands(InstructionSet set, IsaEncoding encoding) =>
        set.GetForm(encoding.Form).Name switch
        {
            "Implied" => [],
            "Extended" or "Immediate16" => [0x20, 0x10],
            "ImmediateDirect" or "ImmediateIndexed" => [0x81, 0x12],
            _ => [0x10]
        };

    private static M6800Processor<RamBus> Create(params byte[] program)
    {
        RamBus bus = new(new byte[65536]);
        program.CopyTo(bus.Memory, 0);
        return new(bus, M6800Model.Hd6301V1);
    }

    private static (BusOperation Operation, ushort Address)[] Trace(int cycles, params byte[] program)
    {
        M6800Processor<RamBus> cpu = Create(program);
        cpu.Registers = new() { S = 0x2000, X = 0x3000 };
        (BusOperation, ushort)[] result = new (BusOperation, ushort)[cycles];
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            cpu.StepCycle();
            ProcessorCycle activity = cpu.LastCycle;
            result[cycle] = (activity.Operation, activity.Operation == BusOperation.None ? (ushort)0 : (ushort)activity.Address);
        }

        cpu.IsInstructionBoundary.Should().BeTrue();
        return result;
    }
}
