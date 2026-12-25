// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using System.Globalization;

namespace Retrocore.Tests;

/// <summary>
///  The R800: its instruction times against the table in the "MSX turbo R Technical Handbook" (appendix A), its
///  multiplications, and the rest of its instructions against the Z80 core's.
/// </summary>
[TestClass]
public sealed class R800CoreTests
{
    // Every row of the table: the instruction's bytes, with zeros or an address for its operands, and its clocks. A row
    // for a register or a pair stands here as one or two of them. The conditions' rows run with F clear, so NZ, NC, PO
    // and P are taken, with the lower of the clocks printed, and the others not.
    private const string Table = """
        41 1  0600 2  46 2  DD4600 5  FD4600 5  70 2  DD7000 5  FD7000 5
        DD44 2  FD6D 2  DD2600 3  FD2E00 3  3600 3  DD360000 5  FD360000 5
        ED57 2  ED5F 2  ED47 2  ED4F 2  0A 2  1A 2  3A0080 4  02 2  12 2  320080 4
        010000 3  310000 3  DD210000 4  FD210000 4  F9 1  DDF9 2  FDF9 2
        ED4B0080 6  ED7B0080 6  2A0080 5  DD2A0080 6  FD2A0080 6
        ED430080 6  ED730080 6  220080 5  DD220080 6  FD220080 6
        EB 1  08 1  E3 5  DDE3 6  FDE3 6  D9 1
        C5 4  F5 4  DDE5 5  FDE5 5  C1 3  F1 3  DDE1 4  FDE1 4
        EDA0 4  EDA8 4  EDB0 4  EDB8 4  EDA1 4  EDA9 4  EDB1 5  EDB9 5
        EDC1 14  EDC9 14  EDD1 14  EDD9 14  EDC3 36  EDF3 36
        80 1  DD84 2  FD85 2  86 2  DD8600 5  FD8600 5  C600 2
        88 1  DD8C 2  FD8D 2  8E 2  DD8E00 5  FD8E00 5  CE00 2  ED4A 2  ED7A 2  09 1  39 1  DD09 2  FD39 2
        04 1  DD24 2  FD2C 2  34 4  DD3400 7  FD3400 7  03 1  33 1  DD23 2  FD23 2
        90 1  DD94 2  FD95 2  96 2  DD9600 5  FD9600 5  D600 2
        98 1  DD9C 2  FD9D 2  9E 2  DD9E00 5  FD9E00 5  DE00 2  ED42 2  ED72 2
        05 1  DD25 2  FD2D 2  35 4  DD3500 7  FD3500 7  0B 1  3B 1  DD2B 2  FD2B 2
        A0 1  DDA4 2  FDA5 2  A6 2  DDA600 5  FDA600 5  E600 2
        B0 1  DDB4 2  FDB5 2  B6 2  DDB600 5  FDB600 5  F600 2
        A8 1  DDAC 2  FDAD 2  AE 2  DDAE00 5  FDAE00 5  EE00 2
        B8 1  DDBC 2  FDBD 2  BE 2  DDBE00 5  FDBE00 5  FE00 2
        CB40 2  CB46 3  DDCB0046 5  FDCB0046 5
        CBC0 2  CBC6 5  DDCB00C6 7  FDCB00C6 7  CB80 2  CB86 5  DDCB0086 7  FDCB0086 7
        07 1  0F 1  17 1  1F 1
        CB00 2  CB06 5  DDCB0006 7  FDCB0006 7  CB08 2  CB0E 5  DDCB000E 7  FDCB000E 7
        CB10 2  CB16 5  DDCB0016 7  FDCB0016 7  CB18 2  CB1E 5  DDCB001E 7  FDCB001E 7  ED6F 5  ED67 5
        CB20 2  CB26 5  DDCB0026 7  FDCB0026 7  CB38 2  CB3E 5  DDCB003E 7  FDCB003E 7
        CB28 2  CB2E 5  DDCB002E 7  FDCB002E 7
        C30080 3  C20080 3  CA0080 3  D20080 3  DA0080 3  E20080 3  EA0080 3  F20080 3  FA0080 3
        E9 1  DDE9 2  FDE9 2  1800 3  2800 2  2000 3  3800 2  3000 3  1000 2
        CD0080 5  CC0080 3  C40080 5  DC0080 3  D40080 5  EC0080 3  E40080 5  FC0080 3  F40080 5
        C9 3  C8 1  C0 3  D8 1  D0 3  E8 1  E0 3  F8 1  F0 3  ED4D 5  ED45 5  C7 4  FF 4
        DB00 3  ED40 3  ED70 3  EDA2 4  EDAA 4  EDB2 4  EDBA 4
        D300 3  ED41 3  EDA3 4  EDAB 4  EDB3 4  EDBB 4
        27 1  2F 1  ED44 2  3F 1  37 1  00 1  76 2  F3 2  FB 1  ED46 3  ED56 3  ED5E 3
        """;

    /// <summary>
    ///  Every instruction takes the handbook's clocks.
    /// </summary>
    [TestMethod]
    public void InstructionsTakeTheHandbooksClocks()
    {
        string[] words = Table.Split([' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        List<string> failures = [];
        for (int index = 0; index < words.Length; index += 2)
        {
            Z80Processor<Z80TestBus> cpu = Create(Convert.FromHexString(words[index]));
            cpu.Registers = Start with { F = 0 };
            int clocks = (int)cpu.StepInstruction().Cycles;
            if (clocks != int.Parse(words[index + 1], CultureInfo.InvariantCulture))
            {
                failures.Add($"{words[index]} takes {clocks}, not {words[index + 1]}");
            }
        }

        failures.Should().BeEmpty();
        words.Length.Should().BeGreaterThan(400);
    }

    /// <summary>
    ///  Every opcode, prefixed or not, does what the Z80's does with the same accesses in the same order, but for
    ///  the multiplications and SLL.
    /// </summary>
    [TestMethod]
    public void OtherInstructionsDoWhatTheZ80Does()
    {
        Random random = new(800);
        List<string> failures = [];
        byte[][] prefixes = [[], [0xCB], [0xED], [0xDD], [0xFD], [0xDD, 0xCB, 0x7F], [0xFD, 0xCB, 0x80]];
        foreach (byte[] prefix in prefixes)
        {
            for (int opcode = 0; opcode < 0x100; opcode++)
            {
                bool multiplies = prefix is [0xED] && opcode >= 0xC0 && (opcode & 0x0F) is (1 or 3 or 9);
                bool shifts = prefix is ([0xCB] or [_, 0xCB, _]) && (opcode & 0xF8) == 0x30;
                bool leads = prefix is ([] or [0xDD or 0xFD]) && opcode is (0xCB or 0xDD or 0xED or 0xFD);
                if (multiplies || shifts || leads) { continue; }
                byte[] memory = new byte[0x10000];
                random.NextBytes(memory);
                Z80Registers registers = new()
                {
                    AF = (ushort)random.Next(0x10000),
                    BC = (ushort)random.Next(0x10000),
                    DE = (ushort)random.Next(0x10000),
                    HL = (ushort)random.Next(0x10000),
                    IX = (ushort)random.Next(0x10000),
                    IY = (ushort)random.Next(0x10000),
                    SP = (ushort)random.Next(0x10000),
                    AlternateAF = (ushort)random.Next(0x10000),
                    AlternateBC = (ushort)random.Next(0x10000),
                    AlternateDE = (ushort)random.Next(0x10000),
                    AlternateHL = (ushort)random.Next(0x10000),
                    I = (byte)random.Next(0x100),
                    R = (byte)random.Next(0x100),
                    PC = 0x4000,
                    Iff2 = true
                };

                prefix.CopyTo(memory, 0x4000);
                memory[0x4000 + prefix.Length] = (byte)opcode;
                string expected = Trace(Z80Model.Z80, memory, registers);
                string actual = Trace(Z80Model.R800, memory, registers);
                if (actual != expected)
                {
                    failures.Add($"{Convert.ToHexString(prefix)}{opcode:X2}: {actual}\n  the Z80: {expected}");
                }
            }
        }

        failures.Should().BeEmpty();
    }

    // An instruction's accesses with their values, then the registers and latches it leaves.
    private static string Trace(Z80Model model, byte[] memory, Z80Registers registers)
    {
        Z80TestBus bus = new() { InputHandler = port => (byte)(port >> 3) };
        memory.CopyTo(bus.Memory, 0);
        Z80Processor<Z80TestBus> cpu = new(bus, model) { Registers = registers };
        List<string> text = [];
        do
        {
            cpu.StepCycle();
            ProcessorCycle cycle = cpu.LastCycle;
            if (cycle.Operation is not (BusOperation.None or BusOperation.Refresh))
            {
                text.Add($"{cycle.Operation}{(cpu.FetchedOpcode ? "!" : "")} {cycle.Address:X4} {cpu.LastBusValue:X2}");
            }
        }
        while (!cpu.IsInstructionBoundary);

        Z80Registers r = cpu.Registers;
        text.Add($"{r.AF:X4} {r.BC:X4} {r.DE:X4} {r.HL:X4} {r.IX:X4} {r.IY:X4} {r.SP:X4} {r.PC:X4} {r.I:X2} {r.R:X2}");
        text.Add($"{r.AlternateAF:X4} {r.AlternateBC:X4} {r.AlternateDE:X4} {r.AlternateHL:X4}");
        text.Add($"{r.Iff1} {r.Iff2} {r.InterruptMode} {cpu.IsWaiting}");
        Z80Latches latches = cpu.Latches;
        text.Add($"{latches.WZ:X4} {latches.Q:X2} {latches.AfterEnable} {latches.AfterLoadInterrupt}");
        return string.Join(", ", text);
    }

    /// <summary>
    ///  MULUB multiplies A by a register into HL: S and P/V clear, H and N stay, Z and the carry tell of the product.
    /// </summary>
    /// <param name="a">A.</param>
    /// <param name="b">B.</param>
    /// <param name="flags">The flags it leaves, from all set.</param>
    [TestMethod]
    [DataRow(0xFF, 0xFF, 0x3B)]
    [DataRow(0x10, 0x10, 0x3B)]
    [DataRow(0x0F, 0x11, 0x3A)]
    [DataRow(0x00, 0x55, 0x7A)]
    public void MultipliesBytes(int a, int b, int flags)
    {
        Z80Processor<Z80TestBus> cpu = Create(0xED, 0xC1);
        cpu.Registers = Start with { A = (byte)a, B = (byte)b, F = 0xFF };
        cpu.StepInstruction();
        cpu.Registers.HL.Should().Be((ushort)(a * b));
        cpu.Registers.F.Should().Be((byte)flags);
    }

    /// <summary>
    ///  MULUW multiplies HL by BC or SP into DE:HL.
    /// </summary>
    /// <param name="opcode">The opcode after ED.</param>
    /// <param name="hl">HL.</param>
    /// <param name="other">The pair.</param>
    /// <param name="flags">The flags it leaves, from all clear.</param>
    [TestMethod]
    [DataRow(0xC3, 0xFFFF, 0xFFFF, 0x01)]
    [DataRow(0xF3, 0x1234, 0x5678, 0x01)]
    [DataRow(0xC3, 0x00FF, 0x0101, 0x00)]
    [DataRow(0xF3, 0x1234, 0x0000, 0x40)]
    public void MultipliesWords(int opcode, int hl, int other, int flags)
    {
        Z80Processor<Z80TestBus> cpu = Create(0xED, (byte)opcode);
        cpu.Registers = Start with { HL = (ushort)hl, BC = (ushort)other, SP = (ushort)other, F = 0 };
        cpu.StepInstruction();
        uint product = (uint)hl * (uint)other;
        ((uint)((cpu.Registers.DE << 16) | cpu.Registers.HL)).Should().Be(product);
        cpu.Registers.F.Should().Be((byte)flags);
    }

    /// <summary>
    ///  The multiplications are the R800's: to a Z80 their opcodes do nothing.
    /// </summary>
    [TestMethod]
    public void TheZ80DoesNotMultiply()
    {
        Z80TestBus bus = new();
        new byte[] { 0xED, 0xC1 }.CopyTo(bus.Memory, 0);
        Z80Processor<Z80TestBus> cpu = new(bus);
        cpu.Model.Should().Be(Z80Model.Z80);
        cpu.Registers = Start with { HL = 0x1234 };
        cpu.StepInstruction().Cycles.Should().Be(8);
        cpu.Registers.HL.Should().Be(0x1234);
    }

    /// <summary>
    ///  SLL shifts a 0 into bit 0, as SLA does.
    /// </summary>
    [TestMethod]
    public void ShiftLeftLogicalClearsBitZero()
    {
        Z80Processor<Z80TestBus> cpu = Create(0xCB, 0x30);
        cpu.Registers = Start with { B = 0xC1 };
        cpu.StepInstruction();
        cpu.Registers.B.Should().Be(0x82);
        cpu.Registers.F.Should().Be((byte)(Z80Flags.S | Z80Flags.PV | Z80Flags.C));
    }

    /// <summary>
    ///  A repeating instruction takes its clocks each time round, and an interrupt can come between.
    /// </summary>
    [TestMethod]
    public void BlockInstructionsRepeat()
    {
        Z80Processor<Z80TestBus> cpu = Create(0xED, 0xB0);
        cpu.Registers = Start with { BC = 3, HL = 0x9000, DE = 0xA000 };
        cpu.Bus.Memory[0x9002] = 0x5A;
        cpu.StepInstruction().Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(0);
        cpu.Registers = cpu.Registers with { Iff1 = true, InterruptMode = 1 };
        cpu.Signals = Z80Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Bus.Memory[cpu.Registers.SP].Should().Be(0);

        // RET
        cpu.Bus.Memory[0x38] = 0xC9;
        cpu.StepInstruction();
        cpu.StepInstruction().Cycles.Should().Be(4);
        cpu.StepInstruction().Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(2);
        cpu.Bus.Memory[0xA002].Should().Be(0x5A);
    }

    /// <summary>
    ///  A mode 1 interrupt is taken after the instruction that follows EI, out of HALT too, in an RST's 4 clocks.
    /// </summary>
    [TestMethod]
    public void InterruptEndsHalt()
    {
        // IM 1 / EI / HALT
        Z80Processor<Z80TestBus> cpu = Create(0xED, 0x56, 0xFB, 0x76);
        cpu.StepInstruction();
        cpu.Signals = Z80Signals.InterruptRequest;
        cpu.StepInstruction();
        cpu.NextPhase.Should().Be(Z80BusPhase.Memory);
        cpu.AccessSamplingWait.Should().Be(Z80MemoryAccess.OpcodeFetch);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.IsWaiting.Should().BeTrue();
        cpu.AccessSamplingWait.Should().Be(Z80MemoryAccess.None);
        cpu.NextPhase.Should().Be(Z80BusPhase.Memory, "the acknowledge comes next");
        cpu.Signals = Z80Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.NextPhase.Should().Be(Z80BusPhase.Idle);
        cpu.NextAddress.Should().Be(3, "the bus keeps the opcode's");
        cpu.Signals = Z80Signals.InterruptRequest;
        ProcessorExecutionResult result = cpu.StepInstruction();
        result.Stop.Should().Be(StepStop.InterruptEntered);
        result.Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(0x0038);
        cpu.Bus.Memory[cpu.Registers.SP].Should().Be(4);
    }

    /// <summary>
    ///  Mode 2 reads its vector in 2 clocks more, mode 0 runs the device's opcode, and an NMI takes as long as an RST.
    /// </summary>
    [TestMethod]
    public void OtherInterruptsTakeTheirPlace()
    {
        Z80Processor<Z80TestBus> cpu = Create(0x00);
        cpu.Bus.Memory[0x8010] = 0x34;
        cpu.Bus.Memory[0x8011] = 0x12;
        cpu.InterruptData = 0x10;
        cpu.Registers = Start with { I = 0x80, InterruptMode = 2, Iff1 = true };
        cpu.Signals = Z80Signals.InterruptRequest;
        cpu.StepInstruction().Cycles.Should().Be(6);
        cpu.Registers.PC.Should().Be(0x1234);

        cpu.InterruptData = 0xEF;
        cpu.Registers = Start with { Iff1 = true };
        ProcessorExecutionResult result = cpu.StepInstruction();
        result.Stop.Should().Be(StepStop.InterruptEntered);
        result.Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(0x0028);

        // A NOP from the device ends with its acknowledge.
        cpu.InterruptData = 0x00;
        cpu.Registers = Start with { Iff1 = true };
        result = cpu.StepInstruction();
        result.Stop.Should().Be(StepStop.InterruptEntered);
        result.Cycles.Should().Be(1);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);

        cpu.Registers = Start with { Iff1 = true, Iff2 = true };
        cpu.Signals = Z80Signals.NonMaskableInterrupt;
        cpu.NextPhase.Should().Be(Z80BusPhase.Idle);
        cpu.StepInstruction().Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(0x0066);
        cpu.Registers.Iff1.Should().BeFalse();
        cpu.Registers.Iff2.Should().BeTrue();
    }

    /// <summary>
    ///  Before each access the machine can see its kind and address, and WAIT holds it.
    /// </summary>
    [TestMethod]
    public void WaitHoldsTheAccessThatIsAnnounced()
    {
        // LD [HL],$5A / OUT [$98],A / INC [HL]
        Z80Processor<Z80TestBus> cpu = Create(0x36, 0x5A, 0xD3, 0x98, 0x34);
        cpu.Registers = Start with { A = 0x12, HL = 0x9000 };
        (Z80BusPhase, Z80MemoryAccess, int)[] expected =
        [
            (Z80BusPhase.Memory, Z80MemoryAccess.OpcodeFetch, 0x0000),
            (Z80BusPhase.Memory, Z80MemoryAccess.Read, 0x0001),
            (Z80BusPhase.Memory, Z80MemoryAccess.Write, 0x9000),
            (Z80BusPhase.Memory, Z80MemoryAccess.OpcodeFetch, 0x0002),
            (Z80BusPhase.Memory, Z80MemoryAccess.Read, 0x0003),
            (Z80BusPhase.Port, Z80MemoryAccess.None, 0x1298),
            (Z80BusPhase.Memory, Z80MemoryAccess.OpcodeFetch, 0x0004),
            (Z80BusPhase.Memory, Z80MemoryAccess.Read, 0x9000),
            (Z80BusPhase.Idle, Z80MemoryAccess.None, 0x9000),
            (Z80BusPhase.Memory, Z80MemoryAccess.Write, 0x9000)
        ];

        foreach ((Z80BusPhase phase, Z80MemoryAccess access, int address) in expected)
        {
            if (phase != Z80BusPhase.Idle)
            {
                cpu.Signals = Z80Signals.Wait;
                cpu.StepCycle();
                cpu.IsHeld.Should().BeTrue();
                cpu.LastCycle.IsStalled.Should().BeTrue();
                cpu.IsInstructionBoundary.Should().BeFalse();
                cpu.Signals = Z80Signals.None;
            }

            cpu.NextPhase.Should().Be(phase);
            cpu.AccessSamplingWait.Should().Be(access);
            cpu.NextAddress.Should().Be((ushort)address);
            cpu.OutputSamplingWait.Should().Be(phase == Z80BusPhase.Port ? (ushort)address : null);
            cpu.StepCycle();
            cpu.IsHeld.Should().BeFalse();
        }

        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.CycleCount.Should().Be(19);
        cpu.Bus.Memory[0x9000].Should().Be(0x5B);
        cpu.Bus.Outputs.Should().Equal([(0x1298, 0x12)]);
    }

    /// <summary>
    ///  A bus request takes the bus after the access it comes with, and nothing is announced until it is back.
    /// </summary>
    [TestMethod]
    public void BusRequestReleasesTheBus()
    {
        // OUT [$98],A
        Z80Processor<Z80TestBus> cpu = Create(0xD3, 0x98);
        cpu.StepCycle();
        cpu.Signals = Z80Signals.BusRequest;
        cpu.StepCycle();
        cpu.IsBusReleased.Should().BeTrue();
        cpu.StepCycle();
        cpu.NextPhase.Should().Be(Z80BusPhase.Idle);
        cpu.NextAddress.Should().Be(1, "the bus keeps the operand's");
        cpu.OutputSamplingWait.Should().BeNull();
        cpu.Bus.Outputs.Should().BeEmpty();
        cpu.Signals = Z80Signals.None;
        cpu.StepCycle();
        cpu.IsBusReleased.Should().BeFalse();
        cpu.NextPhase.Should().Be(Z80BusPhase.Port);
        cpu.OutputSamplingWait.Should().Be(0xFF98);
        cpu.StepCycle();
        cpu.Bus.Outputs.Should().ContainSingle();
    }

    /// <summary>
    ///  A snapshot taken inside an instruction resumes it.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesAnInstruction()
    {
        Z80Processor<Z80TestBus> cpu = Create(0xED, 0xC3);
        cpu.Registers = Start with { HL = 300, BC = 500 };
        for (int index = 0; index < 20; index++) { cpu.StepCycle(); }
        Z80Snapshot snapshot = cpu.CaptureState();
        cpu.StepInstruction().Cycles.Should().Be(16);
        cpu.StepInstruction();
        cpu.RestoreState(snapshot);
        cpu.StepInstruction().Cycles.Should().Be(16);
        ((cpu.Registers.DE << 16) | cpu.Registers.HL).Should().Be(150_000);
    }

    // Registers whose pairs point at RAM.
    private static Z80Registers Start => new()
    {
        BC = 0x0502,
        DE = 0xA000,
        HL = 0x9000,
        IX = 0x9100,
        IY = 0x9200,
        SP = 0xB000
    };

    private static Z80Processor<Z80TestBus> Create(params ReadOnlySpan<byte> code)
    {
        Z80TestBus bus = new();
        code.CopyTo(bus.Memory);
        return new(bus, Z80Model.R800);
    }
}
