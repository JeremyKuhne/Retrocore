// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's bus errors: the long frame, and instructions that go on after the handler (MC68030UM 8.2).
/// </summary>
[TestClass]
public sealed class M68030BusFaultTests
{
    private const uint Program = M68030TestMachine.Program;
    private const uint Stack = M68030TestMachine.Stack;
    private const uint Frame = Stack - 92;
    private const uint Bad = 0x4000;

    /// <summary>
    ///  The frame says which cycle failed, and RTE runs it again.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="status">The special status word.</param>
    /// <param name="address">The fault address.</param>
    [TestMethod]
    [DataRow("MOVE.L [A0],D1", 0x0145, 0x4000)]
    [DataRow("MOVE.B [A0],D1", 0x0155, 0x4000)]
    [DataRow("MOVE.W D0,[A0]", 0x0125, 0x4000)]
    [DataRow("MOVE.L D0,[-2,A0]", 0x0125, 0x4000)]
    [DataRow("TAS [A0]", 0x01D5, 0x4000)]
    public void FrameOfAFailedOperand(string instruction, int status, int address)
    {
        M68030TestMachine machine = Failing(instruction, "NOP");
        machine.Registers = machine.Registers with { A0 = Bad, D0 = 0x8123_4567 };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Registers.A7.Should().Be(Frame);
        machine.ReadLong(Frame + 2).Should().Be(Program);
        machine.ReadWord(Frame + 6).Should().Be(0xB008);
        machine.ReadWord(Frame + 0x0A).Should().Be((ushort)status);
        machine.ReadLong(Frame + 0x10).Should().Be((uint)address);

        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.A7.Should().Be(Stack);
        machine.Registers.ProgramCounter.Should().BeGreaterThan(Program);
        machine.Registers.ProgramCounter.Should().BeLessThan(Program + 8);
        if (instruction.StartsWith("MOVE.L D0", StringComparison.Ordinal))
        {
            machine.ReadLong(Bad - 2).Should().Be(0x8123_4567);
        }
    }

    /// <summary>
    ///  A handler can do a failed read itself: it puts the data in the input buffer and clears the DF bit, and the
    ///  instruction takes that without another cycle.
    /// </summary>
    [TestMethod]
    public void HandlerSuppliesTheData()
    {
        M68030TestMachine machine = Failing("ADD.L [A0]+,D1", "NOP");
        machine.Registers = machine.Registers with { A0 = Bad, D1 = 1 };
        machine.Step();
        machine.Registers.A0.Should().Be(Bad);
        machine.WriteLong(Frame + 0x2C, 0x1000);
        machine.Bus.Memory[Frame + 0x0A] = 0;
        machine.Step();
        machine.Registers.D1.Should().Be(0x1001);
        machine.Registers.A0.Should().Be(Bad + 4);
        machine.Bus.Cycles.Count(cycle => cycle.Address == Bad).Should().Be(1);
    }

    /// <summary>
    ///  MOVEM goes on with the register that failed, and reads the ones before it once.
    /// </summary>
    [TestMethod]
    public void MoveMultipleGoesOn()
    {
        M68030TestMachine machine = Failing("MOVEM.L [A0]+,D0-D4");
        for (uint i = 0; i < 5; i++) { machine.WriteLong(Bad - 8 + (i * 4), 0x100 + i); }

        machine.Registers = machine.Registers with { A0 = Bad - 8 };
        machine.Step();
        machine.Registers.A0.Should().Be(Bad - 8);
        machine.Bus.Respond = null;
        machine.Step();
        M68030Registers registers = machine.Registers;
        registers.A0.Should().Be(Bad + 12);
        (registers.D0, registers.D1, registers.D2, registers.D4).Should().Be((0x100u, 0x101u, 0x102u, 0x104u));
        machine.Bus.Cycles.Count(cycle => cycle.Address == Bad - 8).Should().Be(1);
        machine.Bus.Cycles.Count(cycle => cycle.Address == Bad).Should().Be(2);
    }

    /// <summary>
    ///  A failed instruction word takes the exception only if the program reaches it.
    /// </summary>
    [TestMethod]
    public void InstructionWordsFailWhenTheyAreReached()
    {
        var machine = new M68030TestMachine("MOVEQ #1,D0", "BRA Away", ".byte 0,0,0,0", "Away: MOVEQ #2,D1");
        machine.Bus.Respond = cycle => cycle.Address == Program + 4 ? M68030BusResponse.BusError : null;
        machine.Step(3);
        machine.Registers.D1.Should().Be(2);

        machine = new M68030TestMachine("MOVEQ #1,D0", "MOVEQ #2,D1", "MOVEQ #3,D2");
        machine.Load(M68030TestMachine.Handler(2), "RTE");
        machine.Bus.Respond = cycle => cycle.Address == Program + 4 ? M68030BusResponse.BusError : null;
        machine.Step(3);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        (machine.ReadWord(Frame + 0x0A) & 0xF100).Should().Be(0xB000);
        machine.ReadLong(Frame + 2).Should().Be(Program + 4);
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.D2.Should().Be(3);
    }

    /// <summary>
    ///  A bus error while the first one's frame is written halts the processor until a reset.
    /// </summary>
    [TestMethod]
    public void DoubleFaultHalts()
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0");
        machine.Registers = machine.Registers with { A0 = Bad };
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace || cycle.Address is >= Bad and < Stack
            ? M68030BusResponse.BusError
            : null;

        machine.Step();
        machine.Cpu.IsHalted.Should().BeTrue();
        machine.Step().Should().BePositive();
        machine.Bus.Respond = null;
        machine.Cpu.Reset();
        machine.Cpu.IsHalted.Should().BeFalse();
    }

    private static M68030TestMachine Failing(params string[] lines)
    {
        var machine = new M68030TestMachine(lines);
        machine.Load(M68030TestMachine.Handler(2), "RTE");
        machine.Bus.Respond = cycle => cycle.Address == Bad ? M68030BusResponse.BusError : null;
        return machine;
    }
}
