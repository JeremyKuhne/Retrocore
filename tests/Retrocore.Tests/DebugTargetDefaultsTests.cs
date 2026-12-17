// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;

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

    /// <summary>
    ///  The CPU's memory is the first address space, the IIe's banks follow it, and the SoftCard Z80's bank is the
    ///  space the Z80 runs in.
    /// </summary>
    [TestMethod]
    public void AddressSpacesStartWithTheCpusMemory()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IAddressSpace cpu = target.Memory;
        cpu.Name.Should().Be("cpu");
        cpu.UnitBits.Should().Be(8);
        cpu.AddressBits.Should().Be(16);
        target.AddressSpaces[0].Should().BeSameAs(cpu);
        string[] names = [.. target.Banks.Select(bank => bank.Name).Prepend("cpu")];
        target.AddressSpaces.Select(space => space.Name).Should().Equal(names);
        target.AddressSpaces[1].Should().BeSameAs(target.Banks[0], "a bank is its own space");

        cpu.Write(0x0300, 0xA5).Should().BeTrue();
        cpu.Read(0x0300).Should().Be(0xA5);
        target.Peek(0x0300).Should().Be(0xA5);
        cpu.Read(0x1_0300).Should().BeNull("the address is past 16 bits");
        cpu.Write(0x1_0300, 0x5A).Should().BeFalse();
        cpu.Write(0x0300, 0x1A5).Should().BeFalse("the value is wider than a byte");
        cpu.Read(0x0300).Should().Be(0xA5);

        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        target.AddressSpaces[^1].Should().BeSameAs(softCard.Memory);
        softCard.Memory.Should().BeSameAs(softCard.Bank, "the Z80's bank is the space it runs in");
        IDebugTarget machineView = target;
        machineView.Banks.Should().BeSameAs(target.Banks, "the extension hands back the target's own list");
        ((IDebugTarget)softCard).Banks.Should().BeSameAs(target.Banks);
        softCard.AddressSpaces.Should().HaveSameCount(target.AddressSpaces);
        for (int index = 0; index < target.AddressSpaces.Count; index++)
        {
            softCard.AddressSpaces[index].Should().BeSameAs(target.AddressSpaces[index]);
        }
    }

    /// <summary>
    ///  A bank's space has bytes only within the bank's ranges, so the Apple III's banks, whose readers index their
    ///  storage from where the bank starts, read nothing below it.
    /// </summary>
    [TestMethod]
    public void BankSpaceReadsOnlyItsRanges()
    {
        Apple3Machine machine = new(new Apple3Roms(new byte[0x1000], new byte[256]));
        using Apple3DebugTarget target = new(machine);
        foreach (IAddressSpace space in target.AddressSpaces.Skip(1))
        {
            DebugMemoryBank bank = space.Should().BeOfType<DebugMemoryBank>().Subject;
            // Every range's edges, and each page.
            IEnumerable<uint> edges = bank.Ranges.SelectMany(Edges);
            IEnumerable<uint> pages = Enumerable.Range(0, 0x100).Select(page => (uint)page << 8);
            foreach (uint address in edges.Concat(pages).Where(address => address <= ushort.MaxValue))
            {
                bool held = bank.AreaOf((ushort)address) is not null;
                (space.Read(address) is not null).Should().Be(held, $"{space.Name} at {address:X4}");
            }
        }
    }

    /// <summary>
    ///  A bank refuses a write outside its ranges, a value wider than a byte, and any write to a read-only bank.
    /// </summary>
    [TestMethod]
    public void BankWritesKeepToWhatItCanChange()
    {
        byte[] storage = new byte[0x100];
        byte? Peek(ushort address) => storage[address - 0x200];
        bool Poke(ushort address, byte value)
        {
            storage[address - 0x200] = value;
            return true;
        }

        DebugMemoryBank ram = new("ram", "RAM", [DayOfWeek.Monday], [(0x0200, 0x100)], Peek, Poke);
        ram.Write(0x0210, 0x42).Should().BeTrue();
        storage[0x10].Should().Be(0x42);
        ram.Read(0x0210).Should().Be(0x42);
        ram.Write(0x01FF, 0x42).Should().BeFalse("below the bank");
        ram.Write(0x0300, 0x42).Should().BeFalse("past the bank");
        ram.Write(0x0210, 0x142).Should().BeFalse("wider than a byte");
        ram.Read(0x01FF).Should().BeNull();

        DebugMemoryBank rom = ram with { Name = "rom", Poke = null };
        rom.Write(0x0210, 0x24).Should().BeFalse("the bank is read-only");
        storage[0x10].Should().Be(0x42);
    }

    // The addresses on each side of a range's start and end.
    private static uint[] Edges((ushort Start, int Length) range) =>
    [
        (uint)range.Start - 1,
        range.Start,
        (uint)(range.Start + range.Length - 1),
        (uint)(range.Start + range.Length)
    ];

    // An Apple IIe with blank ROMs.
    private static Apple2Machine Apple2() =>
        new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
}
