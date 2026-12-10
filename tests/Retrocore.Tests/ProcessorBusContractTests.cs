// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Cpu.M6809;
using Retrocore.Cpu.Z80;

namespace Retrocore.Tests;

/// <summary>
///  Tests the contracts every processor keeps with its bus: which processors honor <see cref="IOpcodeFetchBus{TAddress, TData}"/>,
///  and that a class bus cannot be replaced behind the machine's back.
/// </summary>
[TestClass]
public class ProcessorBusContractTests
{
    /// <summary>
    ///  Verifies the 6502 tells a class bus its opcode fetches, and only its opcode fetches.
    /// </summary>
    [TestMethod]
    public void M6502CallsReadOpcodeOnAClassBus()
    {
        OpcodeFetchBus bus = new();
        Processor<OpcodeFetchBus> cpu = new(bus);
        cpu.StepInstruction();
        cpu.StepInstruction();
        bus.OpcodeFetches.Should().Equal((ushort)0x0000, (ushort)0x0001);
    }

    /// <summary>
    ///  Verifies the 6502 rejects a struct bus that implements <see cref="IOpcodeFetchBus{TAddress, TData}"/>, which it cannot tell
    ///  of its fetches, instead of silently reading them through <see cref="IBus{TAddress, TData}.Read"/>.
    /// </summary>
    [TestMethod]
    public void M6502RejectsAStructOpcodeFetchBus()
    {
        Action create = () => new Processor<OpcodeFetchStructBus>(bus: default);
        create.Should().Throw<ArgumentException>().WithParameterName("bus");
    }

    /// <summary>
    ///  Verifies the processors that do not call <see cref="IOpcodeFetchBus{TAddress, TData}.ReadOpcode"/> reject a bus that expects
    ///  them to.
    /// </summary>
    [TestMethod]
    public void OtherProcessorsRejectAnOpcodeFetchBus()
    {
        Action z80 = () => new Z80Processor<OpcodeFetchBus>(new());
        z80.Should().Throw<ArgumentException>().WithParameterName("bus");
        Action i8080 = () => new I8080Processor<OpcodeFetchBus>(new());
        i8080.Should().Throw<ArgumentException>().WithParameterName("bus");
        Action m6809 = () => new M6809Processor<OpcodeFetchBus>(new());
        m6809.Should().Throw<ArgumentException>().WithParameterName("bus");
    }

    /// <summary>
    ///  Verifies no processor lets a class bus be replaced, which would detach it from the machine's bus.
    /// </summary>
    [TestMethod]
    public void RestoreBusRejectsAClassBus()
    {
        RecordingBus<ushort, byte> bus = new();
        Processor<RecordingBus<ushort, byte>> m6502 = new(bus);
        Action restore6502 = () => m6502.RestoreBus(new());
        restore6502.Should().Throw<InvalidOperationException>();
        m6502.Bus.Should().BeSameAs(bus);

        Z80Processor<Z80TestBus> z80 = new(new());
        Action restoreZ80 = () => z80.RestoreBus(new());
        restoreZ80.Should().Throw<InvalidOperationException>();

        I8080Processor<Z80TestBus> i8080 = new(new());
        Action restore8080 = () => i8080.RestoreBus(new());
        restore8080.Should().Throw<InvalidOperationException>();

        M6809Processor<M6809TestBus> m6809 = new(new());
        Action restore6809 = () => m6809.RestoreBus(new());
        restore6809.Should().Throw<InvalidOperationException>();
    }
}
