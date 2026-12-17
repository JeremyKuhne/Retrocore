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
    ///  The instruction set lists the registers a debug frame shows, no more than it holds, and has no encodings.
    /// </summary>
    [TestMethod]
    public void InstructionSetNamesTheRegisters()
    {
        AltoMicrocodeIsa.InstructionSet.Name.Should().Be(AltoMicrocodeIsa.Name);
        AltoMicrocodeIsa.InstructionSet.IsMacroOnly.Should().BeTrue();
        AltoMicrocodeIsa.InstructionSet.AddressBits.Should().Be(10);

        List<string> names = AltoMicrocodeIsa.Description.Registers.Select(register => register.Name).ToList();
        names.Should().Equal("PC", "BANK", "TASK", "NEXTTASK", "T", "L", "M", "MAR", "IR", "SKIP", "CARRY", "ALUC0");
        FluentActions.Invoking(() => new Retrocore.Hosting.DebugRegisters(AltoMicrocodeIsa.Description))
            .Should().NotThrow();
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

        // ALUF 0 (BUS) gives no carry, so loading L clears ALUC0.
        Set(view, "ALUC0", 1);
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

        Get(view, "T").Should().Be(0x1111u);
        Get(view, "L").Should().Be(0x2222u);
        Get(view, "M").Should().Be(0x3333u);
        Get(view, "IR").Should().Be(0x4444u);
        Get(view, "SKIP").Should().Be(1u);
        Get(view, "CARRY").Should().Be(1u);
        Get(view, "ALUC0").Should().Be(1u);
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
    ///  Setting PC or BANK fetches the microinstruction there to run next, its NEXT the task's micro program counter;
    ///  TASK, NEXTTASK, MAR and the MPCs set only themselves.
    /// </summary>
    [TestMethod]
    public void SetsWhereTheProcessorIs()
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0x10] = Instruction(0x20, loadL: true);
        AltoEngine<AltoTestHost> alto = new(AltoControlStoreConfiguration.OneKRam, rom, [], Ones(), new AltoTestHost());
        alto.Ram(0)[0x10] = Instruction(0x30, loadL: false);
        ICpuDebugView view = alto;

        Set(view, "PC", 0x10);
        alto.InstructionAddress.Should().Be(0x10);
        alto.Instruction.Value.Should().Be(rom[0x10]);
        Get(view, "MPC0").Should().Be(0x20u);

        Set(view, "BANK", (uint)AltoMicrocodeBank.Ram0);
        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Ram0);
        alto.Instruction.Value.Should().Be(alto.Ram(0)[0x10]);
        alto.GetMicrocodeBank(0).Should().Be(AltoMicrocodeBank.Ram0);
        Get(view, "MPC0").Should().Be(0x30u);

        Set(view, "MPC5", 0x123);
        Set(view, "NEXTTASK", 5);
        Set(view, "MAR", 0x4321);
        alto.GetMicroProgramCounter(5).Should().Be(0x123);
        alto.CurrentTask.Should().Be(5);
        alto.Mar.Should().Be(0x4321);

        Set(view, "TASK", 7);
        alto.InstructionTask.Should().Be(7);
        alto.InstructionAddress.Should().Be(0x10);
    }

    /// <summary>
    ///  Each configuration's banks can be set.
    /// </summary>
    /// <param name="configuration">The control store.</param>
    /// <param name="bank">One of its banks.</param>
    [TestMethod]
    [DataRow(AltoControlStoreConfiguration.OneKRam, AltoMicrocodeBank.Ram0)]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, AltoMicrocodeBank.Rom1)]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, AltoMicrocodeBank.Ram0)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Ram1)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Ram2)]
    public void SetsTheConfigurationsBanks(AltoControlStoreConfiguration configuration, AltoMicrocodeBank bank)
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        uint[] rom1 = configuration == AltoControlStoreConfiguration.TwoKRom ? rom : [];
        AltoEngine<AltoTestHost> alto = new(configuration, rom, rom1, Ones(), new AltoTestHost());
        Set(alto, "BANK", (uint)bank);
        alto.InstructionBank.Should().Be(bank);
        Get(alto, "BANK").Should().Be((uint)bank);
    }

    /// <summary>
    ///  Values must fit their registers, and a bank must be one the control store has.
    /// </summary>
    /// <param name="name">The register.</param>
    /// <param name="value">A value it can't hold.</param>
    [TestMethod]
    [DataRow("T", 0x10000u)]
    [DataRow("R37", 0x10000u)]
    [DataRow("SKIP", 2u)]
    [DataRow("PC", 0x400u)]
    [DataRow("MPC17", 0x400u)]
    [DataRow("TASK", 16u)]
    [DataRow("NEXTTASK", 16u)]
    [DataRow("BANK", 5u)]
    [DataRow("BANK", 1u)]
    [DataRow("BANK", 3u)]
    public void ChecksWhatIsSet(string name, uint value)
    {
        ICpuDebugView view = Engine();
        view.Invoking(v => v.TrySetRegister(name, value)).Should().Throw<ArgumentOutOfRangeException>();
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
