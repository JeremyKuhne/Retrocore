// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Cpu.I8086;
using Retrocore.Cpu.V30;

namespace Retrocore.Tests;

/// <summary>
///  The V30's 8080 mode: how it is entered and left, by NEC's V20/V30 User's Manual (October 1986, section 8), and
///  that its instructions do what the 8080 core's do.
/// </summary>
/// <remarks>
///  <para>
///   Where the two processors differ, in DAA and in the auxiliary carry of subtractions and AND, the values are those that
///   the document docs/8080_emulation.md of SingleStepTests' V30 repository gives. There are no captures of the mode.
///  </para>
/// </remarks>
[TestClass]
public class V30EmulationTests
{
    private const ushort NativeSegment = 0x1000;
    private const ushort EmulationSegment = 0x3000;
    private const ushort StackSegment = 0x4000;
    private const int VectorType = 0x40;

    private const I8086Flags Arithmetic =
        I8086Flags.Sign | I8086Flags.Zero | I8086Flags.Auxiliary | I8086Flags.Parity | I8086Flags.Carry;

    // The 8080 runs these as other instructions. ED is the V30's prefix; at the others the chip runs on into other
    // instructions still, and this core does nothing.
    private static readonly int[] s_undocumented =
        [0x08, 0x10, 0x18, 0x20, 0x28, 0x30, 0x38, 0xCB, 0xD9, 0xDD, 0xED, 0xFD];

    /// <summary>
    ///  Every documented instruction but HLT leaves the registers, flags and memory as the 8080 does, whatever the
    ///  operands.
    /// </summary>
    [TestMethod]
    public void InstructionsMatchThe8080()
    {
        Random random = new(8080);
        List<string> failures = [];
        Z80TestBus bus8080 = new();
        I8080Processor<Z80TestBus> cpu8080 = new(bus8080);
        I8086TestBus bus = new();
        Span<byte> memory = bus.Memory.AsSpan(EmulationSegment << 4, 0x1_0000);
        random.NextBytes(memory);
        for (int opcode = 0; opcode < 256; opcode++)
        {
            if (opcode == 0x76 || s_undocumented.Contains(opcode)) { continue; }
            for (int test = 0; test < 200 && failures.Count < 20; test++)
            {
                byte flags = (byte)(random.Next(256) & (int)Arithmetic);
                I8086Registers before = new()
                {
                    AX = (ushort)random.Next(0x1_0000),
                    BX = (ushort)random.Next(0x1_0000),
                    CX = (ushort)random.Next(0x1_0000),
                    DX = (ushort)random.Next(0x1_0000),
                    BP = (ushort)random.Next(0x1_0000),
                    SP = 0x100,
                    CS = EmulationSegment,
                    DS = EmulationSegment,
                    SS = StackSegment,
                    IP = (ushort)random.Next(0x1_0000),
                    Flags = (I8086Flags)flags
                };

                memory[before.IP] = (byte)opcode;
                memory.CopyTo(bus8080.Memory);
                V30Processor<I8086TestBus> cpu = new(bus);
                cpu.LoadState(before, []);
                cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
                cpu8080.Registers = new()
                {
                    A = (byte)before.AX,
                    F = flags,
                    BC = before.CX,
                    DE = before.DX,
                    HL = before.BX,
                    SP = before.BP,
                    PC = before.IP
                };

                cpu8080.StepInstruction();
                I8080Registers expected = cpu8080.Registers;
                I8086Registers after = cpu.Registers;
                (byte a, I8086Flags expectedFlags) = Adjust(opcode, before, expected, bus8080.Memory);
                bool matches = (byte)after.AX == a
                    && after.AX >> 8 == before.AX >> 8
                    && (after.Flags & Arithmetic) == expectedFlags
                    && after.CX == expected.BC
                    && after.DX == expected.DE
                    && after.BX == expected.HL
                    && after.BP == expected.SP
                    && after.IP == expected.PC
                    && after.SP == before.SP
                    && !cpu.IsNative
                    && memory.SequenceEqual(bus8080.Memory);

                if (!matches)
                {
                    failures.Add(
                        $"{opcode:X2} from {before}: {after} instead of {expected.PSW:X4} {expected.BC:X4} "
                            + $"{expected.DE:X4} {expected.HL:X4} {expected.SP:X4} {expected.PC:X4}");
                }

                foreach ((uint address, I8086BusAccess _, ushort _) in bus.Cycles)
                {
                    (address >> 16).Should().BeInRange(0, 3);
                }

                bus.ClearCycles();
            }
        }

        failures.Should().BeEmpty();
    }

    // A and the flags that the V30 leaves where the 8080 leaves others.
    private static (byte A, I8086Flags Flags) Adjust(int opcode, I8086Registers before, I8080Registers expected, byte[] memory)
    {
        I8086Flags flags = (I8086Flags)expected.F & Arithmetic;
        bool isSubtraction = (opcode & 0xC7) == 0x05
            || opcode is (>= 0x90 and <= 0x9F) or (>= 0xB8 and <= 0xBF) or 0xD6 or 0xDE or 0xFE;

        if (isSubtraction) { return (expected.A, flags ^ I8086Flags.Auxiliary); }
        if (opcode is (>= 0xA0 and <= 0xA7) or 0xE6) { return (expected.A, flags & ~I8086Flags.Auxiliary); }
        if (opcode != 0x27) { return (expected.A, flags); }

        // The V30 has the x86's DAA.
        byte a = (byte)before.AX;
        bool hasAuxiliary = (before.Flags & I8086Flags.Auxiliary) != 0;
        bool low = hasAuxiliary || (a & 15) > 9;
        bool high = (before.Flags & I8086Flags.Carry) != 0 || a > (hasAuxiliary ? 0x9F : 0x99);
        a += (byte)((low ? 6 : 0) + (high ? 0x60 : 0));
        flags = I8086Flags.None;
        if ((a & 0x80) != 0) { flags |= I8086Flags.Sign; }
        if (a == 0) { flags |= I8086Flags.Zero; }
        if ((System.Numerics.BitOperations.PopCount(a) & 1) == 0) { flags |= I8086Flags.Parity; }
        if (low) { flags |= I8086Flags.Auxiliary; }
        if (high) { flags |= I8086Flags.Carry; }
        return (a, flags);
    }

    /// <summary>
    ///  BRKEM pushes a frame and starts 8080 code at its vector; CALLN calls native code, whose IRET goes back to it;
    ///  and RETEM returns to the instruction after BRKEM. IF stays as it is throughout.
    /// </summary>
    [TestMethod]
    public void ModeIsEnteredAndLeft()
    {
        // BRKEM 40h / INC AX
        V30Processor<I8086TestBus> cpu = Create(0x0F, 0xFF, VectorType, 0x40);
        SetVector(cpu, VectorType, EmulationSegment, 0x0200);
        SetVector(cpu, 0x41, 0x5000, 0x0010);

        // MVI A,5 / CALLN 41h / INR A / RETEM
        byte[] emulated = [0x3E, 0x05, 0xED, 0xED, 0x41, 0x3C, 0xED, 0xFD];
        emulated.CopyTo(cpu.Bus.Memory, (EmulationSegment << 4) + 0x200);

        // PUSHF / POPF / ADD AL,10h / IRET
        byte[] handler = [0x9C, 0x9D, 0x04, 0x10, 0xCF];
        handler.CopyTo(cpu.Bus.Memory, 0x5_0010);
        cpu.Registers = cpu.Registers with { Flags = V30Flags.Native | I8086Flags.InterruptEnable };

        Step(cpu, EmulationSegment, 0x0200, isNative: false).Flags.Should().Be(I8086Flags.InterruptEnable);
        Stack(cpu, 0).Should().Be(3);
        Stack(cpu, 1).Should().Be(NativeSegment);
        Stack(cpu, 2).Should().Be(0xF202);
        Step(cpu, EmulationSegment, 0x0202, isNative: false);
        Step(cpu, 0x5000, 0x0010, isNative: true).Flags.Should().Be(V30Flags.Native | I8086Flags.InterruptEnable);
        Stack(cpu, 0).Should().Be(0x0205);
        Stack(cpu, 1).Should().Be(EmulationSegment);
        Stack(cpu, 2).Should().Be(0x7202, "the frame has the mode that it returns to");
        Step(cpu, 0x5000, 0x0011, isNative: true);
        Step(cpu, 0x5000, 0x0012, isNative: true);
        Step(cpu, 0x5000, 0x0014, isNative: true);
        Step(cpu, EmulationSegment, 0x0205, isNative: false);
        Step(cpu, EmulationSegment, 0x0206, isNative: false);
        I8086Registers registers = Step(cpu, NativeSegment, 0x0003, isNative: true);
        registers.SP.Should().Be(0x0100);
        ((byte)registers.AX).Should().Be(0x16);
        registers.Flags.Should().Be(V30Flags.Native | I8086Flags.InterruptEnable);
        Step(cpu, NativeSegment, 0x0004, isNative: true).AX.Should().Be(0x17);
    }

    /// <summary>
    ///  POPF can't clear MD, unless 8080 code has been entered and not left.
    /// </summary>
    [TestMethod]
    public void ModeIsProtectedInNativeCode()
    {
        // PUSH 0202h / POPF / NOP
        V30Processor<I8086TestBus> cpu = Create(0x68, 0x02, 0x02, 0x9D, 0x90);
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.IsNative.Should().BeTrue();
        cpu.Registers.Flags.Should().Be(V30Flags.Native | I8086Flags.InterruptEnable);

        // The 8080 mode entered and left through the registers doesn't leave it writable.
        cpu.Registers = cpu.Registers with { Flags = I8086Flags.None };
        cpu.IsNative.Should().BeFalse();
        cpu.Registers = cpu.Registers with { IP = 0, Flags = V30Flags.Native };
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.IsNative.Should().BeTrue();
    }

    /// <summary>
    ///  An interrupt during 8080 code runs native code on the native stack, and HLT waits for it. DI holds it off.
    /// </summary>
    [TestMethod]
    public void InterruptsRunNativeCode()
    {
        V30Processor<I8086TestBus> cpu = Create();

        // DI / EI / NOP / HLT / NOP
        byte[] emulated = [0xF3, 0xFB, 0x00, 0x76, 0x00];
        emulated.CopyTo(cpu.Bus.Memory, EmulationSegment << 4);
        SetVector(cpu, 0x20, 0x5000, 0x0010);
        cpu.Bus.Memory[0x5_0010] = 0xCF;
        cpu.Registers = cpu.Registers with { CS = EmulationSegment, IP = 0, Flags = I8086Flags.InterruptEnable };
        Step(cpu, EmulationSegment, 1, isNative: false).Flags.Should().Be(I8086Flags.None);
        Step(cpu, EmulationSegment, 2, isNative: false);
        Step(cpu, EmulationSegment, 3, isNative: false);
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.IsHalted.Should().BeTrue();
        cpu.Signals = I8086Signals.InterruptRequest;
        while (cpu.Registers.CS != 0x5000) { cpu.StepInstruction().Stop.Should().NotBe(StepStop.BudgetExhausted); }
        cpu.IsNative.Should().BeTrue();
        cpu.Signals = I8086Signals.None;
        cpu.Registers.Flags.Should().Be(V30Flags.Native);
        Stack(cpu, 0).Should().Be(4);
        Stack(cpu, 1).Should().Be(EmulationSegment);
        Stack(cpu, 2).Should().Be(0x7202);
        Step(cpu, EmulationSegment, 4, isNative: false);
    }

    private static I8086Registers Step(V30Processor<I8086TestBus> cpu, ushort segment, ushort offset, bool isNative)
    {
        cpu.StepInstruction();
        I8086Registers registers = cpu.Registers;
        registers.CS.Should().Be(segment);
        registers.IP.Should().Be(offset);
        cpu.IsNative.Should().Be(isNative);
        return registers;
    }

    private static V30Processor<I8086TestBus> Create(params byte[] program)
    {
        I8086TestBus bus = new();
        program.CopyTo(bus.Memory, NativeSegment << 4);
        return new(bus)
        {
            Registers = new()
            {
                CS = NativeSegment,
                DS = EmulationSegment,
                SS = StackSegment,
                SP = 0x0100,
                BP = 0x8000,
                Flags = V30Flags.Native
            }
        };
    }

    private static void SetVector(V30Processor<I8086TestBus> cpu, int type, ushort segment, ushort offset)
    {
        byte[] vector = [(byte)offset, (byte)(offset >> 8), (byte)segment, (byte)(segment >> 8)];
        vector.CopyTo(cpu.Bus.Memory, type * 4);
    }

    private static ushort Stack(V30Processor<I8086TestBus> cpu, int index)
    {
        int address = (StackSegment << 4) + cpu.Registers.SP + (2 * index);
        return (ushort)(cpu.Bus.Memory[address] | cpu.Bus.Memory[address + 1] << 8);
    }
}
