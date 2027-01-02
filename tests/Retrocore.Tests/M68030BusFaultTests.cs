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
    ///  A handler that does MOVEM's failed read has done that register only.
    /// </summary>
    [TestMethod]
    public void HandlerSuppliesOneRegister()
    {
        M68030TestMachine machine = Failing("MOVEM.L [A0],D0-D2");
        machine.WriteLong(Bad + 4, 0x222);
        machine.WriteLong(Bad - 4, 0x111);
        machine.Registers = machine.Registers with { A0 = Bad - 4 };
        machine.Step();
        machine.WriteLong(Frame + 0x2C, 0x999);
        machine.Bus.Memory[Frame + 0x0A] = 0;
        machine.Step();
        M68030Registers registers = machine.Registers;
        (registers.D0, registers.D1, registers.D2).Should().Be((0x111u, 0x999u, 0x222u));
    }

    /// <summary>
    ///  Only the cycle that failed runs again when an operand takes several, and the frame has the bytes left.
    /// </summary>
    /// <param name="port">The memory's port.</param>
    /// <param name="offset">The operand's start from the address that fails.</param>
    /// <param name="status">The special status word: what is left to read.</param>
    /// <param name="cycles">The cycles in all.</param>
    [TestMethod]
    [DataRow(M68030PortSize.Word, -2, 0x0165, 3)]
    [DataRow(M68030PortSize.Byte, -3, 0x0155, 5)]
    [DataRow(M68030PortSize.Long, -1, 0x0175, 3)]
    public void OnlyTheFailedCycleRunsAgain(M68030PortSize port, int offset, int status, int cycles)
    {
        M68030TestMachine machine = Failing("MOVE.L [A0],D1");
        uint address = Bad + (uint)offset;
        machine.Bus.Port = port;
        machine.WriteLong(address, 0x12345678);
        machine.Registers = machine.Registers with { A0 = address };
        machine.Step();
        machine.ReadWord(Frame + 0x0A).Should().Be((ushort)status);
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.D1.Should().Be(0x12345678);
        machine.Bus.Cycles.Count(cycle => cycle.Address >= address && cycle.Address < address + 4).Should().Be(cycles);
    }

    /// <summary>
    ///  The frame goes under what the instruction has pushed already, and going on gives the stack pointer back.
    /// </summary>
    [TestMethod]
    public void FrameSparesWhatWasPushed()
    {
        // The vector's read fails, with TRAP's own frame written.
        M68030TestMachine machine = Failing("TRAP #0", "NOP");
        machine.Load(M68030TestMachine.Handler(32), "RTE");
        machine.Bus.Respond = cycle => cycle.Address == 0x80 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.A7.Should().Be(Frame - 8);
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(32));
        machine.Registers.A7.Should().Be(Stack - 8);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(Program + 2);

        // TRAP's own frame fails in the middle of its program counter.
        machine = Failing("TRAP #0", "NOP");
        machine.Bus.Respond = cycle => cycle.Address == Stack - 4 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.A7.Should().Be(Frame - 8);
        machine.Bus.Respond = null;
        machine.Step();
        machine.ReadWord(Stack - 8).Should().Be(0x2700);
        machine.ReadLong(Stack - 6).Should().Be(Program + 2);

        // And then the instruction's own word does, before the rest is pushed.
        machine = Failing("TRAP #0", "NOP");
        machine.Bus.Respond = cycle => cycle.Address == Stack - 4 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Bus.Respond = cycle => cycle.Address == Program ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.A7.Should().Be(Frame - 8);
        machine.Bus.Respond = null;
        machine.Step();
        machine.ReadWord(Stack - 8).Should().Be(0x2700);
        machine.ReadLong(Stack - 6).Should().Be(Program + 2);

        // The third of four registers fails.
        machine = Failing("MOVEM.L D0-D3,-[A7]");
        machine.Registers = machine.Registers with { D0 = 10, D1 = 11, D2 = 12, D3 = 13 };
        machine.Bus.Respond = cycle => cycle.Address == Stack - 12 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.A7.Should().Be(Frame - 12);
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.A7.Should().Be(Stack - 16);
        uint[] pushed = [.. Enumerable.Range(1, 4).Select(i => machine.ReadLong(Stack - (uint)(i * 4)))];
        pushed.Should().Equal(13, 12, 11, 10);
    }

    /// <summary>
    ///  A bus error while an interrupt starts says which cycle failed, and the interrupt starts again after it.
    /// </summary>
    [TestMethod]
    public void InterruptThatFails()
    {
        M68030TestMachine machine = Failing("NOP", "NOP");
        machine.Registers = machine.Registers with { StatusRegister = 0x2000 };
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector
            : cycle.Address == 0x68 ? M68030BusResponse.BusError : null;

        machine.Cpu.InterruptLevel = 2;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Registers.A7.Should().Be(Stack - 32);
        machine.ReadWord(Stack - 32 + 0x0A).Should().Be(0x0145);
        machine.ReadLong(Stack - 32 + 0x10).Should().Be(0x68);

        // The mask is still down, so the interrupt comes before the handler, and its second failure doesn't halt.
        machine.Step();
        machine.Cpu.IsHalted.Should().BeFalse();
        machine.Registers.A7.Should().Be(Stack - 64);
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector : null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(26));
    }

    /// <summary>
    ///  A trace exception that fails to start comes after the handler, with its own instruction's address.
    /// </summary>
    [TestMethod]
    public void TraceThatFails()
    {
        M68030TestMachine machine = Failing("MOVEQ #1,D0", "NOP");
        machine.Registers = machine.Registers with { StatusRegister = 0xA700 };
        machine.Bus.Respond = cycle => cycle.Address == 0x24 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.A7.Should().Be(Stack - 12);
        machine.ReadLong(Stack - 10).Should().Be(Program + 2);
        machine.ReadLong(Stack - 4).Should().Be(Program);
    }

    /// <summary>
    ///  RTE checks both ends of a frame, and takes a bus error there. One further in halts the processor.
    /// </summary>
    /// <param name="offset">What fails in the frame.</param>
    /// <param name="halts">Whether the processor halts.</param>
    [TestMethod]
    [DataRow(0x06, false)]
    [DataRow(0x58, false)]
    [DataRow(0x44, true)]
    public void FrameThatCannotBeRead(int offset, bool halts)
    {
        M68030TestMachine machine = Failing("MOVE.L [A0],D0");
        machine.Registers = machine.Registers with { A0 = Bad };
        machine.Step();
        machine.Bus.Respond = cycle => cycle.Address == Frame + offset && !cycle.IsWrite
            ? M68030BusResponse.BusError
            : null;

        machine.Step();
        machine.Cpu.IsHalted.Should().Be(halts);
        if (!halts) { machine.Registers.A7.Should().Be(Frame - 92); }
    }

    /// <summary>
    ///  A handler can supply instruction words, both or only the first one.
    /// </summary>
    /// <param name="status">What it leaves of the special status word's high byte.</param>
    [TestMethod]
    [DataRow(0x80)]
    [DataRow(0x90)]
    public void HandlerSuppliesInstructionWords(int status)
    {
        M68030TestMachine machine = Failing("MOVEQ #1,D0", "MOVEQ #2,D1", "MOVEQ #3,D2", "MOVEQ #4,D3", "NOP", "NOP");
        machine.Bus.Respond = cycle => cycle.Address == Program + 4 ? M68030BusResponse.BusError : null;
        machine.Step(3);
        machine.WriteLong(Frame + 0x0C, 0x7405_7606);
        machine.Bus.Memory[Frame + 0x0A] = (byte)status;
        machine.Step();
        machine.Registers.D2.Should().Be(5);

        machine.Step();
        if (status == 0x80)
        {
            // The second word serves the next instruction.
            machine.Registers.D3.Should().Be(6);
            machine.Registers.ProgramCounter.Should().Be(Program + 8);
            return;
        }

        // The next instruction's word fails by itself.
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.ReadLong(Frame + 2).Should().Be(Program + 6);
    }

    /// <summary>
    ///  What a handler puts in the frame counts, and not what the memory has by then. A loop reads the memory again.
    /// </summary>
    [TestMethod]
    public void SuppliedWordsReplaceMemory()
    {
        M68030TestMachine machine = Failing("MOVEQ #1,D0", "MOVEQ #2,D1", "Loop: MOVEQ #3,D2", "BRA Loop");
        machine.Bus.Respond = cycle => cycle.Address == Program + 4 ? M68030BusResponse.BusError : null;
        machine.Step(3);
        machine.Bus.Respond = null;
        machine.Bus.Memory[Frame + 0x0A] = 0x90;
        machine.WriteLong(Frame + 0x0C, 0x7405_0000);
        machine.Step();
        machine.Registers.D2.Should().Be(5);
        machine.Step(2);
        machine.Registers.D2.Should().Be(3);
    }

    /// <summary>
    ///  TAS that the handler did is done, and its trace comes after the handler.
    /// </summary>
    /// <param name="traced">Whether it was traced.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void HandlerDoesLockedInstruction(bool traced)
    {
        M68030TestMachine machine = Failing("TAS [A0]", "NOP");
        machine.Registers = machine.Registers with
        {
            A0 = Bad,
            StatusRegister = (ushort)(traced ? 0xA700 : 0x2700)
        };

        machine.Step();
        machine.Bus.Memory[Frame + 0x0A] = 0;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(traced ? M68030TestMachine.Handler(9) : Program + 2);
        machine.Registers.A7.Should().Be(traced ? Stack - 12 : Stack);
        if (traced)
        {
            machine.ReadLong(Stack - 10).Should().Be(Program + 2);
            machine.ReadLong(Stack - 4).Should().Be(Program);
        }
    }

    /// <summary>
    ///  After a reset that halted, an instruction's bus error is an ordinary one again.
    /// </summary>
    [TestMethod]
    public void RegistersClearAFailedReset()
    {
        M68030TestMachine machine = Failing("MOVE.L [A0],D0");
        M68030Registers registers = machine.Registers with { A0 = Bad };
        Func<M68030TestCycle, M68030BusResponse?>? respond = machine.Bus.Respond;
        machine.Bus.Respond = cycle => cycle.Address == 0 ? M68030BusResponse.BusError : null;
        machine.Cpu.Reset();
        machine.Step();
        machine.Cpu.IsHalted.Should().BeTrue();
        machine.Bus.Respond = respond;
        machine.Registers = registers;
        machine.Step();
        machine.Registers.A7.Should().Be(Frame);
    }

    /// <summary>
    ///  Half an operand that a double bus fault left doesn't count for the next one.
    /// </summary>
    [TestMethod]
    public void HalfAnOperandBeforeAHalt()
    {
        M68030TestMachine machine = Failing("MOVE.L [A0],D0");
        machine.WriteLong(0, 0x8000);
        machine.WriteLong(4, Program);
        machine.Registers = machine.Registers with { A0 = Bad };
        machine.Bus.Respond = cycle => cycle.Address == Bad || cycle.Address == Frame + 4
            ? M68030BusResponse.BusError
            : null;

        machine.Step();
        machine.Cpu.IsHalted.Should().BeTrue();
        machine.Cpu.Reset();
        machine.Step();
        machine.Registers.A7.Should().Be(0x8000);
        machine.Registers.ProgramCounter.Should().Be(Program);
    }

    /// <summary>
    ///  RTE that starts untraced stays so when a fault stops it with the traced program's status register loaded.
    /// </summary>
    [TestMethod]
    public void UntracedReturnThroughTwoFrames()
    {
        const uint MasterStack = 0x9000;
        M68030TestMachine machine = Failing("NOP", "NOP");
        machine.Load(M68030TestMachine.Handler(26), "RTE");
        machine.Registers = machine.Registers with { StatusRegister = 0xB000 };
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector : null;
        machine.Cpu.InterruptLevel = 2;
        machine.Step();
        machine.Cpu.InterruptLevel = 0;
        machine.Bus.Respond = cycle => cycle.Address == MasterStack - 2 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(Program);
        machine.Registers.StatusRegister.Should().Be(0xB000);
        machine.Registers.MasterStackPointer.Should().Be(MasterStack);
    }

    /// <summary>
    ///  A handler that leaves an odd program counter in the long frame gets an address error.
    /// </summary>
    [TestMethod]
    public void OddAddressInTheFrame()
    {
        M68030TestMachine machine = Failing("MOVE.L [A0],D0");
        machine.Registers = machine.Registers with { A0 = Bad };
        machine.Step();
        machine.WriteLong(Frame + 2, Program + 1);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(3));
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
