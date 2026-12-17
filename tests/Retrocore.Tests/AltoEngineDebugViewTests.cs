// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto engine's debug view: its registers by <c>AltoMicrocodeIsa.txt</c>'s names.
/// </summary>
[TestClass]
public class AltoEngineDebugViewTests
{
    /// <summary>
    ///  The instruction set names every register, with octal numbers, and has no encodings.
    /// </summary>
    [TestMethod]
    public void InstructionSetNamesTheRegisters()
    {
        AltoMicrocodeIsa.InstructionSet.Name.Should().Be(AltoMicrocodeIsa.Name);
        AltoMicrocodeIsa.InstructionSet.IsMacroOnly.Should().BeTrue();
        AltoMicrocodeIsa.InstructionSet.AddressBits.Should().Be(10);

        List<string> names = AltoMicrocodeIsa.Description.Registers.Select(register => register.Name).ToList();
        names.Should().HaveCount(12 + 32 + 31 + 16);
        names.Should().Contain(["PC", "BANK", "TASK", "NEXTTASK", "T", "L", "M", "MAR", "IR"]);
        names.Should().Contain(["SKIP", "CARRY", "ALUC0"]);
        names.Should().Contain(["R0", "R7", "R10", "R37", "S1", "S37", "MPC0", "MPC17"]);
        names.Should().NotContain(["R8", "S0", "MPC20"]);
    }

    /// <summary>
    ///  After a reset the emulator's instruction at 0 is about to run, and the view reads where it is.
    /// </summary>
    [TestMethod]
    public void ReadsWhereTheProcessorIs()
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0] = Instruction(0x55, loadL: false);
        rom[0x55] = Instruction(0x66, loadL: true);
        AltoEngine<AltoTestHost> alto = new(AltoControlStoreConfiguration.OneKRam, rom, [], Ones(), new AltoTestHost());
        ICpuDebugView view = alto;

        view.InstructionSet.Should().BeSameAs(AltoMicrocodeIsa.InstructionSet);
        view.Status.Should().Be(ProcessorExecutionStatus.Running);
        view.IsInstructionBoundary.Should().BeTrue();
        view.StackAddress.Should().Be(0u);
        view.ProgramCounter.Should().Be(0u);
        Get(view, "TASK").Should().Be(0u);
        Get(view, "BANK").Should().Be((uint)AltoMicrocodeBank.Rom0);
        Get(view, "MPC0").Should().Be(0x55u);
        Get(view, "MPC3").Should().Be(3u);

        alto.Step();
        view.CycleCount.Should().Be(1ul);
        view.ProgramCounter.Should().Be(0x55u);
        Get(view, "pc").Should().Be(0x55u);
        Get(view, "MPC0").Should().Be(0x66u);

        alto.Step();
        Get(view, "L").Should().Be(0xFFFFu);
        Get(view, "ALUC0").Should().Be(0u);
    }

    /// <summary>
    ///  The data registers read and write through the view, the R and S registers by octal number.
    /// </summary>
    [TestMethod]
    public void SetsAndGetsTheDataRegisters()
    {
        AltoEngine<AltoTestHost> alto = Engine();
        ICpuDebugView view = alto;

        Set(view, "T", 0x1111);
        Set(view, "l", 0x2222);
        Set(view, "M", 0x3333);
        Set(view, "IR", 0x4444);
        Set(view, "SKIP", 1);
        Set(view, "CARRY", 1);
        Set(view, "ALUC0", 1);
        Set(view, "R17", 0x1234);
        Set(view, "R37", 0x5678);
        Set(view, "S5", 0x9ABC);

        alto.T.Should().Be(0x1111);
        alto.L.Should().Be(0x2222);
        alto.M.Should().Be(0x3333);
        alto.IR.Should().Be(0x4444);
        alto.Skip.Should().BeTrue();
        alto.Carry.Should().BeTrue();
        alto.AluCarry.Should().BeTrue();
        alto.R[15].Should().Be(0x1234);
        alto.R[31].Should().Be(0x5678);
        alto.GetS(0, 5).Should().Be(0x9ABC);

        Get(view, "R17").Should().Be(0x1234u);
        Get(view, "S5").Should().Be(0x9ABCu);
        Get(view, "MAR").Should().Be(0u);
        Get(view, "NEXTTASK").Should().Be(0u);
    }

    /// <summary>
    ///  Names outside the set are unknown, whatever the value.
    /// </summary>
    /// <param name="name">The name.</param>
    [TestMethod]
    [DataRow("R40")]
    [DataRow("R8")]
    [DataRow("R07")]
    [DataRow("R")]
    [DataRow("S0")]
    [DataRow("S40")]
    [DataRow("MPC20")]
    [DataRow("MD")]
    [DataRow("A")]
    public void UnknownNamesAreNotRegisters(string name)
    {
        ICpuDebugView view = Engine();
        view.TryGetRegister(name, out _).Should().BeFalse();
        view.TrySetRegister(name, 0).Should().BeFalse();
        view.TrySetRegister(name, uint.MaxValue).Should().BeFalse();
    }

    /// <summary>
    ///  The registers that say where the processor is can't be set, and values must fit.
    /// </summary>
    [TestMethod]
    public void ChecksWhatIsSet()
    {
        ICpuDebugView view = Engine();
        foreach (string name in (string[])["PC", "BANK", "TASK", "NEXTTASK", "MAR", "MPC5"])
        {
            view.Invoking(v => v.TrySetRegister(name, 0)).Should().Throw<InvalidOperationException>();
        }

        view.Invoking(v => v.TrySetRegister("T", 0x10000)).Should().Throw<ArgumentOutOfRangeException>();
        view.Invoking(v => v.TrySetRegister("SKIP", 2)).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Within a step, from a device's function, the view is not at a boundary and can't set registers.
    /// </summary>
    [TestMethod]
    public void IsNotABoundaryWithinAStep()
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];

        // STARTF (F1 17B) is the emulator's function a device carries out.
        rom[0] = Instruction(0, loadL: false, function1: AltoFunction1.StartFunction);
        AltoTestHost host = new();
        AltoEngine<AltoTestHost> alto = new(AltoControlStoreConfiguration.OneKRam, rom, [], Ones(), host);
        ICpuDebugView view = alto;
        bool? boundary = null;
        Exception? thrown = null;
        host.TaskExecute = (_, _) =>
        {
            boundary = view.IsInstructionBoundary;
            thrown = view.Invoking(v => v.TrySetRegister("T", 1))
                .Should().Throw<InvalidOperationException>().Which;
        };

        alto.Step();
        boundary.Should().BeFalse();
        thrown.Should().NotBeNull();
        view.IsInstructionBoundary.Should().BeTrue();
        alto.T.Should().Be(0);
    }

    private static AltoEngine<AltoTestHost> Engine() =>
        new(AltoControlStoreConfiguration.OneKRam, new uint[AltoEngine<AltoTestHost>.BankSize], [], Ones(), new());

    private static uint Instruction(int next, bool loadL, int function1 = 0) =>
        AltoMicroinstruction.Create(0, 0, AltoBusSource.None, function1, 0, loadT: false, loadL, next).Value;

    private static ushort[] Ones() =>
        Enumerable.Repeat((ushort)0xFFFF, AltoEngine<AltoTestHost>.ConstantRomSize).ToArray();

    private static uint Get(ICpuDebugView view, string name)
    {
        view.TryGetRegister(name, out uint value).Should().BeTrue();
        return value;
    }

    private static void Set(ICpuDebugView view, string name, uint value) =>
        view.TrySetRegister(name, value).Should().BeTrue();
}
