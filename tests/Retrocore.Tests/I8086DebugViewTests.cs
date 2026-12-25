// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 8086's debugger view: every register by name, its status, and its program counter and stack as 20-bit addresses.
/// </summary>
[TestClass]
public class I8086DebugViewTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  Every register the instruction set lists, set by name in either case, holds its own value.
    /// </summary>
    [TestMethod]
    public void RegistersHoldTheirOwnValues()
    {
        ICpuDebugView view = Create(0x90);
        foreach (IsaRegister register in I8086Isa.Description.Registers)
        {
            bool isByte = register.Bits == 8;
            uint value = register.Name == "FLAGS" ? 0x0AD5u : isByte ? 0xA5u : 0x5AA5u;
            view.TrySetRegister(register.Name, value).Should().BeTrue(register.Name);
            view.TryGetRegister(register.Name.ToLowerInvariant(), out uint actual).Should().BeTrue();
            actual.Should().Be(value, register.Name);
            Action wide = () => view.TrySetRegister(register.Name, isByte ? 0x100u : 0x1_0000u);
            wide.Should().Throw<ArgumentOutOfRangeException>(register.Name);
        }

        view.TryGetRegister("PC", out _).Should().BeFalse();
        view.TrySetRegister("PC", 0x100_0000).Should().BeFalse();
    }

    /// <summary>
    ///  The byte registers are the halves of the word registers, each without the other.
    /// </summary>
    /// <param name="word">The word register.</param>
    /// <param name="low">Its low byte.</param>
    /// <param name="high">Its high byte.</param>
    [TestMethod]
    [DataRow("AX", "AL", "AH")]
    [DataRow("BX", "BL", "BH")]
    [DataRow("CX", "CL", "CH")]
    [DataRow("DX", "DL", "DH")]
    public void ByteRegistersAreHalves(string word, string low, string high)
    {
        ICpuDebugView view = Create(0x90);
        view.TrySetRegister(word, 0x1234);
        view.TryGetRegister(low, out uint value).Should().BeTrue();
        value.Should().Be(0x34u);
        view.TryGetRegister(high, out value).Should().BeTrue();
        value.Should().Be(0x12u);
        view.TrySetRegister(low, 0x56);
        view.TryGetRegister(word, out value).Should().BeTrue();
        value.Should().Be(0x1256u);
        view.TrySetRegister(high, 0x78);
        view.TryGetRegister(word, out value).Should().BeTrue();
        value.Should().Be(0x7856u);
    }

    /// <summary>
    ///  The program counter and the stack are the addresses on the bus, which wrap at 1M, and a new CS or IP is where the
    ///  processor goes on.
    /// </summary>
    [TestMethod]
    public void AddressesComeFromTheSegments()
    {
        I8086Processor<I8086TestBus> cpu = Create(0x90);
        ICpuDebugView view = cpu;
        view.ProgramCounter.Should().Be(Program);
        view.TrySetRegister("SS", 0xFFFF);
        view.TrySetRegister("SP", 0x0020);
        view.StackAddress.Should().Be(0x10u);

        // MOV AL,$42
        cpu.Bus.Memory[0x2_0010] = 0xB0;
        cpu.Bus.Memory[0x2_0011] = 0x42;
        view.TrySetRegister("CS", 0x2000);
        view.TrySetRegister("IP", 0x0010);
        view.ProgramCounter.Should().Be(0x2_0010u);
        cpu.StepInstruction();
        view.TryGetRegister("AL", out uint value).Should().BeTrue();
        value.Should().Be(0x42u);
        view.ProgramCounter.Should().Be(0x2_0012u);
        view.CycleCount.Should().Be(cpu.ClockCount);
    }

    /// <summary>
    ///  HLT waits, and the registers can't be set until an interrupt ends it.
    /// </summary>
    [TestMethod]
    public void StatusFollowsTheProcessor()
    {
        I8086Processor<I8086TestBus> cpu = Create(0xF4);
        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(I8086Isa.InstructionSet);
        view.IsInstructionBoundary.Should().BeTrue();
        view.Status.Should().Be(ProcessorExecutionStatus.Running);
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        view.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        Action set = () => view.TrySetRegister("AX", 0);
        set.Should().Throw<InvalidOperationException>();
    }

    private static I8086Processor<I8086TestBus> Create(params byte[] program)
    {
        I8086TestBus bus = new();
        program.CopyTo(bus.Memory, (int)Program);
        I8086Processor<I8086TestBus> cpu = new(I8086Model.I8088, bus);
        cpu.Registers = new() { CS = (ushort)(Program >> 4), SP = 0x100 };
        return cpu;
    }
}
