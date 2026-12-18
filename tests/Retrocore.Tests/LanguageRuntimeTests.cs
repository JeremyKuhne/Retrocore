// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  A machine lists the languages it can host in <see cref="IDebugTarget.Runtimes"/>: its BASIC, read from what the
///  target says about it, with no dialect while none is in memory, and on the Apple II and III, Apple Pascal.
/// </summary>
[TestClass]
public sealed class LanguageRuntimeTests
{
    /// <summary>
    ///  The Apple IIe's BASIC is its first runtime, hosted by the target's own processor, whose memory it reads.
    /// </summary>
    [TestMethod]
    public void BasicRuntimeReadsTheTargetsBasic()
    {
        using Apple2DebugTarget target = new(Apple2(), Apple2Model.IIeEnhanced);
        IBasicRuntime basic = target.Runtimes[0].Should().BeAssignableTo<IBasicRuntime>().Subject;
        basic.Language.Should().Be("basic");
        basic.Dialect.Should().BeSameAs(target.Basic);
        basic.Name.Should().Be("AppleSoft");
        basic.Host.Should().BeSameAs(target);
        basic.Reads.Should().ContainSingle().Which.Should().BeSameAs(target.Memory);
        basic.Active.Should().BeTrue();

        basic.Memory.Write(0x0800, 0x5A);
        target.BasicPeek(0x0800).Should().Be(0x5A);
        basic.Memory.Read(0x0800).Should().Be(0x5A);
    }

    /// <summary>
    ///  The Apple IIe lists Apple Pascal after its BASIC, hosted by the 6502 and not active until a look for its
    ///  interpreter has found it.
    /// </summary>
    [TestMethod]
    public void ApplePascalFollowsTheBasic()
    {
        using Apple2DebugTarget target = new(Apple2(), Apple2Model.IIeEnhanced);
        target.Runtimes.Should().HaveCount(2);
        target.Runtimes[0].Should().BeAssignableTo<IBasicRuntime>();
        PascalRuntime pascal = target.Runtimes[1].Should().BeOfType<PascalRuntime>().Subject;
        pascal.Should().BeSameAs(target.Pascal);
        pascal.Language.Should().Be("pascal");
        pascal.Name.Should().Be("Apple Pascal");
        pascal.Host.Should().BeSameAs(target);
        pascal.Reads.Should().ContainSingle().Which.Should().BeSameAs(target.Memory);
        pascal.Active.Should().BeFalse("nothing has looked for the interpreter");
        target.Runtimes.Should().BeSameAs(target.Runtimes, "the list is made once");
    }

    /// <summary>
    ///  The SoftCard's Z80 view lists the machine's languages, as its host gives them, each still hosted by the 6502.
    /// </summary>
    [TestMethod]
    public void SoftCardListsTheMachinesRuntimes()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Runtimes.Should().BeSameAs(target.Runtimes);
        softCard.Runtimes.Should().HaveCount(2);
        softCard.Runtimes.Should().AllSatisfy(runtime => runtime.Host.Should().BeSameAs(target));
    }

    /// <summary>
    ///  An Apple-1 lists its BASIC before BASIC is loaded, with no dialect and not active; once the interpreter is
    ///  in its high RAM, the same runtime names it.
    /// </summary>
    [TestMethod]
    public void BasicRuntimeFollowsBasicBeingLoaded()
    {
        using Apple1DebugTarget target = new(new Apple1Machine(new(), Apple1MachineTests.Roms));
        target.Runtimes.Should().ContainSingle();
        IBasicRuntime basic = target.Runtimes[0].Should().BeAssignableTo<IBasicRuntime>().Subject;
        basic.Dialect.Should().BeNull();
        basic.Name.Should().Be("BASIC");
        basic.Active.Should().BeFalse();
        basic.InDirectMode.Should().BeTrue();

        byte[] table = IntegerBasicSyntax.Apple1.Table;
        for (int index = 0; index < table.Length; index++)
        {
            target.Poke((uint)(0xEC00 + index), table[index]);
        }

        // The target looks for BASIC's syntax table again after a few thousand cycles at the Monitor's prompt.
        target.RunCycles(5_000);
        target.Runtimes.Should().ContainSingle().Which.Should().BeSameAs(basic);
        basic.Dialect.Should().Be(BasicDialect.Apple1);
        basic.Active.Should().BeTrue();
    }

    /// <summary>
    ///  A machine that hosts no BASIC the debugger knows, the Altair, lists no runtime.
    /// </summary>
    [TestMethod]
    public void MachineWithoutBasicListsNoRuntime()
    {
        using AltairDebugTarget target = new(new AltairMachine(new AltairConfiguration()));
        target.Runtimes.Should().BeEmpty();
    }

    // An Apple IIe with blank ROMs.
    private static Apple2Machine Apple2() =>
        new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
}
