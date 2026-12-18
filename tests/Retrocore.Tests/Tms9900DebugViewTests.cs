// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9900's debugger view: PC, WP and ST by name, its status and its workspace as the stack.
/// </summary>
[TestClass]
public class Tms9900DebugViewTests
{
    /// <summary>
    ///  PC, WP, ST and STF, set by name in either case, hold their own values; ST keeps only its implemented bits.
    /// </summary>
    [TestMethod]
    public void RegistersHoldTheirOwnValues()
    {
        Tms9900TestCore core = new(0x1000);
        ICpuDebugView view = core.Processor;
        view.TrySetRegister("pc", 0x6000).Should().BeTrue();
        view.TrySetRegister("Wp", 0x83E0).Should().BeTrue();
        view.TrySetRegister("ST", 0xFFFF).Should().BeTrue();

        Tms9900Registers registers = core.Processor.Registers;
        registers.ProgramCounter.Should().Be((ushort)0x6000);
        registers.WorkspacePointer.Should().Be((ushort)0x83E0);
        registers.Status.Should().Be(Tms9900Status.Implemented);

        view.TryGetRegister("PC", out uint pc).Should().BeTrue();
        pc.Should().Be(0x6000u);
        view.ProgramCounter.Should().Be(0x6000u);
        view.TryGetRegister("wp", out uint wp).Should().BeTrue();
        wp.Should().Be(0x83E0u);
        view.StackAddress.Should().Be(0x83E0u);
        view.TryGetRegister("st", out uint status).Should().BeTrue();
        status.Should().Be(Tms9900Status.Implemented);

        // STF is ST's high byte: setting it keeps the mask.
        view.TrySetRegister("STF", 0x20).Should().BeTrue();
        view.TryGetRegister("STF", out uint flags).Should().BeTrue();
        flags.Should().Be(0x20u);
        core.Processor.Registers.Status.Should().Be((ushort)0x200F);
        Action wideFlags = () => view.TrySetRegister("STF", 0x100);
        wideFlags.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Names the TMS 9900 has no register for are refused, the workspace registers included, and a value too
    ///  wide for a register is out of range.
    /// </summary>
    [TestMethod]
    public void UnknownNamesAndWideValuesAreRefused()
    {
        ICpuDebugView view = new Tms9900TestCore(0x1000).Processor;
        view.TryGetRegister("R0", out _).Should().BeFalse();
        view.TrySetRegister("R0", 0x10000).Should().BeFalse();
        view.TrySetRegister("SP", 0).Should().BeFalse();
        Action wide = () => view.TrySetRegister("PC", 0x10000);
        wide.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  The view reports the instruction set, the clocks and the idle state, and throws on setting a register while
    ///  idle or with a RESET pending.
    /// </summary>
    [TestMethod]
    public void StatusFollowsTheProcessor()
    {
        // IDLE.
        Tms9900TestCore core = new(0x0340);
        ICpuDebugView view = core.Processor;
        view.InstructionSet.Should().BeSameAs(Tms9900Isa.InstructionSet);
        view.IsInstructionBoundary.Should().BeTrue();
        view.Status.Should().Be(ProcessorExecutionStatus.Running);

        core.Processor.Step();
        view.CycleCount.Should().Be(core.Processor.Clocks);
        view.CycleCount.Should().BeGreaterThan(0UL);
        view.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        Action idle = () => view.TrySetRegister("PC", 0);
        idle.Should().Throw<InvalidOperationException>();

        core.Processor.Reset();
        Action reset = () => view.TrySetRegister("PC", 0);
        reset.Should().Throw<InvalidOperationException>();
    }
}
