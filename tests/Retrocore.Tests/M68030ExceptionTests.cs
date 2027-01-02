// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's exceptions: their frames, the three stacks, tracing and interrupts (MC68030UM section 8).
/// </summary>
[TestClass]
public sealed class M68030ExceptionTests
{
    private const uint Program = M68030TestMachine.Program;
    private const uint Stack = M68030TestMachine.Stack;

    /// <summary>
    ///  Reset reads the stack pointer and the program counter as supervisor program words, and turns the caches off.
    /// </summary>
    [TestMethod]
    public void ResetStartsFromTheVectors()
    {
        var machine = new M68030TestMachine("NOP");
        machine.WriteLong(0, 0x6000);
        machine.WriteLong(4, Program);
        machine.Registers = machine.Registers with { CacheControl = 0x0101, VectorBase = 0x4000, StatusRegister = 0 };
        machine.Cpu.Reset();
        machine.Step();
        M68030Registers registers = machine.Registers;
        registers.InterruptStackPointer.Should().Be(0x6000);
        registers.ProgramCounter.Should().Be(Program);
        registers.StatusRegister.Should().Be(0x2700);
        registers.VectorBase.Should().Be(0);
        registers.CacheControl.Should().Be(0);
        machine.Bus.Cycles[0].Access.FunctionCode.Should().Be(M68000FunctionCode.SupervisorProgram);
    }

    /// <summary>
    ///  An instruction's exception writes a four-word frame, or a six-word one that also has the instruction's address,
    ///  and RTE goes on from either.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="vector">Its vector.</param>
    /// <param name="format">The frame's format.</param>
    /// <param name="next">How far on the program counter in the frame is.</param>
    [TestMethod]
    [DataRow("TRAP #3", 35, 0, 2)]
    [DataRow("ILLEGAL", 4, 0, 0)]
    [DataRow("BKPT #1", 4, 0, 0)]
    [DataRow(".byte $A1,$23", 10, 0, 0)]
    [DataRow(".byte $FF,$FF", 11, 0, 0)]
    [DataRow("DIVU D0,D1", 5, 2, 2)]
    [DataRow("DIVS.L D0,D1", 5, 2, 4)]
    [DataRow("CHK D0,D2", 6, 2, 2)]
    [DataRow("TRAPT.W #$1234", 7, 2, 4)]
    public void InstructionExceptions(string instruction, int vector, int format, int next)
    {
        var machine = new M68030TestMachine(instruction);
        machine.Load(M68030TestMachine.Handler((uint)vector), "RTE");
        machine.Registers = machine.Registers with { D2 = 5, StatusRegister = 0x0010 };

        // No device answers BKPT's cycle.
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.BusError : null;
        machine.Step();

        uint size = format == 2 ? 12u : 8u;
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler((uint)vector));
        machine.Registers.A7.Should().Be(Stack - size);
        (machine.ReadWord(Stack - size) & 0xFF10).Should().Be(0x0010);
        machine.ReadLong(Stack - size + 2).Should().Be(Program + (uint)next);
        machine.ReadWord(Stack - size + 6).Should().Be((ushort)((format << 12) | (vector * 4)));
        if (format == 2) { machine.ReadLong(Stack - 4).Should().Be(Program); }

        if (next == 0) { return; }
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(Program + (uint)next);
        machine.Registers.InterruptStackPointer.Should().Be(Stack);
        (machine.Registers.StatusRegister & 0xFF10).Should().Be(0x0010);
    }

    /// <summary>
    ///  The system's instructions are refused in user mode, MOVE from SR too, and MOVE from CCR isn't.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="refused">Whether it takes the privilege violation exception.</param>
    [TestMethod]
    [DataRow("MOVE SR,D0", true)]
    [DataRow("MOVE D0,SR", true)]
    [DataRow("MOVE A0,USP", true)]
    [DataRow("MOVEC VBR,D0", true)]
    [DataRow("MOVES.L D0,[A0]", true)]
    [DataRow("ANDI #$2700,SR", true)]
    [DataRow("RESET", true)]
    [DataRow("RTE", true)]
    [DataRow("STOP #$2000", true)]
    [DataRow("MOVE CCR,D0", false)]
    [DataRow("ANDI #$00,CCR", false)]
    public void PrivilegedInstructions(string instruction, bool refused)
    {
        var machine = new M68030TestMachine(instruction);
        machine.Registers = machine.Registers with { StatusRegister = 0 };
        machine.Step();
        (machine.Registers.ProgramCounter == M68030TestMachine.Handler(8)).Should().Be(refused);
        if (refused) { machine.ReadLong(Stack - 6).Should().Be(Program); }
    }

    /// <summary>
    ///  T1 traces every instruction, and T0 only those that go elsewhere.
    /// </summary>
    /// <param name="status">The status register.</param>
    /// <param name="steps">The instructions until the trace exception.</param>
    /// <param name="next">The address in its frame.</param>
    [TestMethod]
    [DataRow(0xA700, 1, 0x1002)]
    [DataRow(0x6700, 2, 0x1006)]
    public void Tracing(int status, int steps, int next)
    {
        var machine = new M68030TestMachine("MOVEQ #1,D0", "BRA.W On", "On: NOP");
        machine.Registers = machine.Registers with { StatusRegister = (ushort)status };
        machine.Step(steps);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.StatusRegister.Should().Be(0x2700);
        machine.ReadWord(Stack - 12).Should().Be((ushort)status);
        machine.ReadLong(Stack - 10).Should().Be((uint)next);
        machine.ReadWord(Stack - 6).Should().Be(0x2024);
        machine.ReadLong(Stack - 4).Should().Be(steps == 1 ? 0x1000u : 0x1002u);
    }

    /// <summary>
    ///  A traced TRAP takes its own exception first and the trace exception on top of it (8.1.12).
    /// </summary>
    [TestMethod]
    public void TraceOfATrap()
    {
        var machine = new M68030TestMachine("TRAP #0");
        machine.Registers = machine.Registers with { StatusRegister = 0xA000 };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.A7.Should().Be(Stack - 20);
        machine.ReadLong(Stack - 18).Should().Be(M68030TestMachine.Handler(32));
        machine.ReadLong(Stack - 6).Should().Be(Program + 2);
    }

    /// <summary>
    ///  An interrupt is acknowledged in CPU space at its level's address, and takes the device's vector or the
    ///  autovector.
    /// </summary>
    /// <param name="ending">How the acknowledge cycle ends.</param>
    /// <param name="vector">The vector taken.</param>
    [TestMethod]
    [DataRow(BusEnding.Acknowledged, 0x40)]
    [DataRow(BusEnding.Peripheral, 27)]
    [DataRow(BusEnding.BusError, 24)]
    public void Interrupts(BusEnding ending, int vector)
    {
        var machine = new M68030TestMachine("NOP", "NOP");
        machine.Registers = machine.Registers with { StatusRegister = 0x2300 };
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace
            ? new M68030BusResponse(0, M68030PortSize.Long, ending)
            : null;

        // The mask lets only higher levels through.
        machine.Cpu.InterruptLevel = 3;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(Program + 2);

        // The device's vector comes from the mirrored RAM at the top of the address space.
        machine.Registers = machine.Registers with { StatusRegister = 0x2200 };
        machine.Bus.Memory[0xFFFF7] = 0x40;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler((uint)vector));
        machine.Registers.StatusRegister.Should().Be(0x2300);
        machine.Bus.Cycles.Single(cycle => cycle.Access.IsCpuSpace).Address.Should().Be(0xFFFFFFF7);
        machine.ReadWord(Stack - 8).Should().Be(0x2200);
        machine.ReadWord(Stack - 2).Should().Be((ushort)(vector * 4));
    }

    /// <summary>
    ///  A device puts its vector on the lowest data lines of its port, whatever the level.
    /// </summary>
    /// <param name="port">The device's port.</param>
    /// <param name="level">The level.</param>
    [TestMethod]
    [DataRow(M68030PortSize.Long, 2)]
    [DataRow(M68030PortSize.Long, 3)]
    [DataRow(M68030PortSize.Word, 4)]
    [DataRow(M68030PortSize.Byte, 6)]
    public void VectorOnEachPort(M68030PortSize port, int level)
    {
        var machine = new M68030TestMachine("NOP");
        machine.Registers = machine.Registers with { StatusRegister = 0x2000 };
        uint address = 0xFFFFFFF1 | ((uint)level << 1);

        // The bus reads the whole port from the mirrored RAM.
        uint lowest = port switch
        {
            M68030PortSize.Long => address | 3,
            M68030PortSize.Word => address | 1,
            _ => address
        };

        machine.Bus.Memory[lowest & 0xFFFFF] = 0x41;
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? new M68030BusResponse(0, port) : null;
        machine.Bus.Port = port;
        machine.Cpu.InterruptLevel = level;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(0x41));
    }

    /// <summary>
    ///  A debugger's hardware answers BKPT with the instruction to run, in two cycles on an 8-bit port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="cycles">The cycles.</param>
    [TestMethod]
    [DataRow(M68030PortSize.Long, 1)]
    [DataRow(M68030PortSize.Word, 1)]
    [DataRow(M68030PortSize.Byte, 2)]
    public void BreakpointReplacement(M68030PortSize port, int cycles)
    {
        var machine = new M68030TestMachine("BKPT #2");
        machine.Bus.Port = port;
        machine.WriteLong(8, 0x7633_0000);
        machine.Step();
        machine.Registers.D3.Should().Be(0x33);
        machine.Registers.ProgramCounter.Should().Be(Program + 2);
        machine.Bus.Cycles.Count(cycle => cycle.Access.IsCpuSpace).Should().Be(cycles);
    }

    /// <summary>
    ///  Level 7 interrupts once each time the level rises to it, whatever the mask.
    /// </summary>
    [TestMethod]
    public void LevelSevenIsAnEdge()
    {
        var machine = new M68030TestMachine("NOP");
        machine.Load(M68030TestMachine.Handler(31), "NOP", "NOP", "NOP");
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector : null;
        machine.Cpu.InterruptLevel = 7;
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(31) + 2);
        machine.Cpu.InterruptLevel = 0;
        machine.Cpu.InterruptLevel = 7;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(31));
        machine.Registers.A7.Should().Be(Stack - 16);
    }

    /// <summary>
    ///  In master mode an interrupt writes its frame on the master stack and a throwaway one on the interrupt stack,
    ///  and one RTE takes both off (8.1.9).
    /// </summary>
    [TestMethod]
    public void InterruptFromTheMasterStack()
    {
        var machine = new M68030TestMachine("NOP", "NOP");
        machine.Load(M68030TestMachine.Handler(26), "RTE");
        machine.Registers = machine.Registers with { StatusRegister = 0x3000 };
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector : null;
        machine.Cpu.InterruptLevel = 2;
        machine.Step();
        M68030Registers registers = machine.Registers;
        registers.StatusRegister.Should().Be(0x2200);
        registers.InterruptStackPointer.Should().Be(Stack - 8);
        registers.MasterStackPointer.Should().Be(0x9000 - 8);
        machine.ReadWord(0x9000 - 2).Should().Be(0x0068);
        machine.ReadWord(Stack - 2).Should().Be(0x1068);
        machine.ReadWord(Stack - 8).Should().Be(0x3000);

        machine.Cpu.InterruptLevel = 0;
        machine.Step();
        registers = machine.Registers;
        registers.ProgramCounter.Should().Be(Program);
        registers.StatusRegister.Should().Be(0x3000);
        registers.InterruptStackPointer.Should().Be(Stack);
        registers.MasterStackPointer.Should().Be(0x9000);
    }

    /// <summary>
    ///  RTE refuses a frame whose format it doesn't know, and leaves it under the new one.
    /// </summary>
    [TestMethod]
    public void FormatError()
    {
        var machine = new M68030TestMachine("RTE");
        machine.Registers = machine.Registers with { InterruptStackPointer = Stack - 8 };
        machine.Bus.Memory[Stack - 2] = 0x50;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(14));
        machine.Registers.A7.Should().Be(Stack - 16);
        machine.ReadLong(Stack - 14).Should().Be(Program);
    }

    /// <summary>
    ///  STOP waits, at the clocks of idle steps, until an interrupt comes, which returns after it.
    /// </summary>
    [TestMethod]
    public void StopWaitsForAnInterrupt()
    {
        var machine = new M68030TestMachine("STOP #$2000", "NOP");
        machine.Bus.Respond = cycle => cycle.Access.IsCpuSpace ? M68030BusResponse.Autovector : null;
        machine.Step();
        machine.Cpu.IsStopped.Should().BeTrue();
        int step = machine.Step(10);
        ulong clocks = machine.Cpu.Clocks;
        machine.Cpu.TryIdle(10).Should().BeTrue();
        (machine.Cpu.Clocks - clocks).Should().Be((ulong)step);
        machine.Cpu.InterruptLevel = 1;
        machine.Cpu.TryIdle(10).Should().BeFalse();
        machine.Step();
        machine.Cpu.IsStopped.Should().BeFalse();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(25));
        machine.ReadLong(Stack - 6).Should().Be(Program + 4);
    }

    /// <summary>
    ///  A jump to an odd address takes the address error exception, with the address in its sixteen-word frame.
    /// </summary>
    [TestMethod]
    public void OddAddress()
    {
        var machine = new M68030TestMachine("JMP [A0]");
        machine.Registers = machine.Registers with { A0 = 0x2001 };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(3));
        machine.Registers.A7.Should().Be(Stack - 32);
        machine.ReadWord(Stack - 32 + 6).Should().Be(0xA00C);
        machine.ReadLong(Stack - 32 + 0x10).Should().Be(0x2001);
        machine.Cpu.IsHalted.Should().BeFalse();
    }

    /// <summary>
    ///  A traced jump to an odd address is traced once, after the handler has put the address right.
    /// </summary>
    [TestMethod]
    public void OddAddressTraced()
    {
        var machine = new M68030TestMachine("JMP [A0]");
        machine.Load(M68030TestMachine.Handler(3), "RTE");
        machine.Registers = machine.Registers with { A0 = 0x2001, StatusRegister = 0xA700 };
        machine.Step();
        machine.WriteLong(Stack - 32 + 2, 0x2000);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.A7.Should().Be(Stack - 12);
        machine.ReadLong(Stack - 10).Should().Be(0x2000);
        machine.ReadLong(Stack - 4).Should().Be(Program);

        // The same, with a bus error for the handler's RTE, and with an address that is odd again.
        machine = new M68030TestMachine("JMP [A0]");
        machine.Load(M68030TestMachine.Handler(2), "RTE");
        machine.Load(M68030TestMachine.Handler(3), "RTE");
        machine.Registers = machine.Registers with { A0 = 0x2001, StatusRegister = 0xA700 };
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(3));
        machine.WriteLong(Stack - 32 + 2, 0x2000);
        machine.Bus.Respond = cycle => cycle.Address == Stack - 4 ? M68030BusResponse.BusError : null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Bus.Respond = null;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.A7.Should().Be(Stack - 12);
        machine.ReadWord(Stack - 12).Should().Be(0xA700);
        machine.ReadLong(Stack - 10).Should().Be(0x2000);
        machine.ReadLong(Stack - 4).Should().Be(Program);

        // The trace handler's own odd address isn't the instruction's.
        machine = new M68030TestMachine("MOVEQ #1,D0", "NOP");
        machine.Load(M68030TestMachine.Handler(3), "RTE");
        machine.WriteLong(9 * 4, M68030TestMachine.Handler(9) + 1);
        machine.Registers = machine.Registers with { StatusRegister = 0xA700 };
        machine.Step();
        machine.WriteLong(Stack - 44 + 2, M68030TestMachine.Handler(9));
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Registers.A7.Should().Be(Stack - 12);
    }

    /// <summary>
    ///  MOVEC reaches the three stack pointers, and A7 is the one that the status register names.
    /// </summary>
    [TestMethod]
    public void StackPointers()
    {
        var machine = new M68030TestMachine(
            "MOVEC D0,MSP",
            "MOVEC D1,ISP",
            "MOVEC D2,USP",
            "MOVE.L A7,D3",
            "ORI #$1000,SR",
            "MOVE.L A7,D4",
            "MOVE D5,SR",
            "MOVE.L A7,D6");

        machine.Registers = machine.Registers with { D0 = 0x1110, D1 = 0x2220, D2 = 0x3330 };
        machine.Step(8);
        M68030Registers registers = machine.Registers;
        (registers.D3, registers.D4, registers.D6).Should().Be((0x2220u, 0x1110u, 0x3330u));
    }

    /// <summary>
    ///  MOVES takes its function codes from SFC and DFC.
    /// </summary>
    [TestMethod]
    public void AlternateSpaces()
    {
        var machine = new M68030TestMachine("MOVES.L [A0],D0", "MOVES.W D0,[A0]");
        machine.Registers = machine.Registers with { A0 = 0x4000, SourceFunctionCode = 1, DestinationFunctionCode = 3 };
        machine.Step(2);
        machine.Bus.Cycles.Where(cycle => cycle.Address == 0x4000).Select(cycle => (int)cycle.Access.FunctionCode)
            .Should().Equal(1, 3);
    }
}
