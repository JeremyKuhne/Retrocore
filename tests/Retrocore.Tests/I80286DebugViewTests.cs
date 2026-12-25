// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 80286's debugger view: every register by name, its status, and its program counter and stack as 24-bit
///  addresses.
/// </summary>
[TestClass]
public class I80286DebugViewTests
{
    private const uint Program = 0x1_0000;

    /// <summary>
    ///  Every register the instruction set lists, set by name in either case, holds its own value.
    /// </summary>
    [TestMethod]
    public void RegistersHoldTheirOwnValues()
    {
        ICpuDebugView view = Create(0x90);
        foreach (IsaRegister register in I80286Isa.Description.Registers)
        {
            bool isByte = register.Bits == 8;
            uint value = register.Name switch
            {
                "FLAGS" => 0x0AD5u,
                "MSW" => 0x000Eu,
                _ => isByte ? 0xA5u : 0x5AA5u
            };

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
    ///  The program counter and the stack are the addresses on the bus, which go past 1M in real mode, and a new CS or IP
    ///  is where the processor goes on.
    /// </summary>
    [TestMethod]
    public void AddressesComeFromTheSegments()
    {
        I80286Processor<I80286TestBus> cpu = Create(0x90);
        ICpuDebugView view = cpu;
        view.ProgramCounter.Should().Be(Program);
        view.TrySetRegister("SS", 0xFFFF);
        view.TrySetRegister("SP", 0x0020);
        view.StackAddress.Should().Be(0x10_0010u);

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
        I80286Processor<I80286TestBus> cpu = Create(0xF4);
        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(I80286Isa.InstructionSet);
        view.IsInstructionBoundary.Should().BeTrue();
        view.Status.Should().Be(ProcessorExecutionStatus.Running);
        while (!cpu.IsHalted) { cpu.StepCycle(); }
        view.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        Action set = () => view.TrySetRegister("AX", 0);
        set.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  In protected mode the addresses come from the descriptors' bases, no segment register takes another selector, and
    ///  MSW keeps PE.
    /// </summary>
    [TestMethod]
    public void ProtectedModeUsesTheDescriptors()
    {
        I80286ProtectedMachine machine = new();
        machine.Begin(level: 3, I80286Flags.None, 0x90, 0x90);
        ICpuDebugView view = machine.Cpu;
        I80286Registers registers = machine.Cpu.Registers;
        uint code = machine.Cpu.GetSegment(I80286Segment.Code).Base;
        uint stack = machine.Cpu.GetSegment(I80286Segment.Stack).Base;
        code.Should().NotBe((uint)registers.CS << 4);
        view.ProgramCounter.Should().Be(code + registers.IP);
        view.StackAddress.Should().Be(stack + registers.SP);

        Action load = () => view.TrySetRegister("DS", I80286ProtectedMachine.KernelData);
        load.Should().Throw<InvalidOperationException>();
        view.TrySetRegister("DS", registers.DS).Should().BeTrue();
        view.TrySetRegister("MSW", 8).Should().BeTrue();
        view.TryGetRegister("MSW", out uint status).Should().BeTrue();
        status.Should().Be(9u);
        machine.Cpu.IsProtected.Should().BeTrue();

        // From real mode MSW turns protected mode on, as LMSW does.
        I80286Processor<I80286TestBus> real = Create(0x90);
        ((ICpuDebugView)real).TrySetRegister("MSW", 1).Should().BeTrue();
        real.IsProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A shutdown stops the processor.
    /// </summary>
    [TestMethod]
    public void ShutdownStops()
    {
        // LIDT [$0100], which loads a limit of 0, too short for any vector / INT3
        I80286Processor<I80286TestBus> cpu = Create(0x0F, 0x01, 0x1E, 0x00, 0x01, 0xCC);
        ICpuDebugView view = cpu;
        for (int clock = 0; clock < 500 && !cpu.IsShutDown; clock++) { cpu.StepCycle(); }
        view.Status.Should().Be(ProcessorExecutionStatus.Stopped);
    }

    private static I80286Processor<I80286TestBus> Create(params byte[] program)
    {
        I80286TestBus bus = new();
        program.CopyTo(bus.Memory, (int)Program);
        I80286Processor<I80286TestBus> cpu = new(bus);
        cpu.Registers = new() { CS = (ushort)(Program >> 4), SP = 0x100 };
        return cpu;
    }
}
