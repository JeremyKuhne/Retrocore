// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The debug target base's defaults follow the target's instruction set, and the targets written by hand take the
///  largest key code from their machine. <see cref="LisaDebugTargetTests"/> checks the same defaults on a 24-bit
///  address space.
/// </summary>
[TestClass]
public sealed class DebugTargetDefaultsTests
{
    /// <summary>
    ///  A Z80 target's stack wraps within its 16-bit address space, from the base's default.
    /// </summary>
    [TestMethod]
    public void StackMaskFollowsTheAddressWidth()
    {
        using Trs80DebugTarget target = new(Trs80MachineTests.Create(new()), revision: null);
        target.StackMask.Should().Be((int)target.InstructionSet.AddressMask);
    }

    /// <summary>
    ///  A register as wide as an address points into memory, masked to its width; a narrower one points nowhere, and
    ///  the Z80's AF never points.
    /// </summary>
    [TestMethod]
    public void AddressWideRegisterPointsIntoTheAddressSpace()
    {
        using Trs80DebugTarget target = new(Trs80MachineTests.Create(new()), revision: null);
        target.PointsTo(new IsaRegister("HL", 16), 0x1_2345).Should().Be(0x2345);
        target.PointsTo(new IsaRegister("A", 8), 0x45).Should().BeNull();
        target.PointsTo(new IsaRegister("AF", 16), 0x1234).Should().BeNull();
    }

    /// <summary>
    ///  The Apple II's 6502 stack points into page one, and other address-wide registers through the base.
    /// </summary>
    [TestMethod]
    public void SixFiveOhTwoStackPointsIntoPageOne()
    {
        using Apple2DebugTarget target = new(Apple2(), Apple2Model.IIeEnhanced);
        target.StackMask.Should().Be(0xFF);
        target.PointsTo(new IsaRegister("S", 8), 0xF3).Should().Be(0x1F3);
        target.PointsTo(new IsaRegister("PC", 16), 0xC600).Should().Be(0xC600);
        target.PointsTo(new IsaRegister("X", 8), 0x12).Should().BeNull();
    }

    /// <summary>
    ///  The Apple II target and its SoftCard take the largest key code from the Apple's keyboard.
    /// </summary>
    [TestMethod]
    public void MaximumKeyComesFromTheKeyboard()
    {
        Apple2Machine machine = Apple2();
        machine.Bus.InstallSoftCard(slot: 4);
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        int keyboard = ((IKeyboard)machine).MaximumCode;
        target.MaximumKey.Should().Be(keyboard);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        softCard.MaximumKey.Should().Be(keyboard);
    }

    /// <summary>
    ///  The machine's CPU is its first processor, and a SoftCard's Z80 joins the list while the card is installed;
    ///  the SoftCard's view lists the same processors and the same one with the bus.
    /// </summary>
    [TestMethod]
    public void SoftCardJoinsTheProcessors()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        target.Processors.Should().Equal(target);

        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        target.Processors.Should().Equal(target, softCard);
        softCard.Processors.Should().Equal(target, softCard);
        target.ActiveProcessor.Should().BeSameAs(target, "the 6502 has the bus until the Z80 takes it");
        softCard.ActiveProcessor.Should().BeSameAs(target);
    }

    /// <summary>
    ///  While the Z80 holds the bus, it is the active processor, for the machine and the SoftCard's view alike, and
    ///  the 6502 is held.
    /// </summary>
    [TestMethod]
    public void Z80WithTheBusIsTheActiveProcessor()
    {
        Apple2Machine machine = Apple2();
        Z80Card card = machine.Bus.InstallSoftCard(slot: 4);
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        target.ActiveProcessor.Should().BeSameAs(target);

        card.TakeBus();
        target.ActiveProcessor.Should().BeSameAs(softCard);
        softCard.ActiveProcessor.Should().BeSameAs(softCard);
        target.IsHeld.Should().BeTrue();
    }

    // An Apple IIe with blank ROMs.
    private static Apple2Machine Apple2() =>
        new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
}
