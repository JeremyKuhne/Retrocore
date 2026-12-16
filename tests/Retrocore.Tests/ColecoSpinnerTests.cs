// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The spinners of the Super Action, Roller and Driving Controllers, timed as MAME's <c>coleco.cpp</c> times them, and
///  the Super Action Controller's two more buttons.
/// </summary>
[TestClass]
public sealed class ColecoSpinnerTests
{
    // 500 ms over a speed of 100 is 5 ms between pulses.
    private const int Period = 5 * ColecoTiming.ClockHertz / 1000;

    /// <summary>
    ///  The 20 ms sample takes the speed; the first pulse comes a period later, setting bit 7 in both halves for
    ///  500 µs, INT for 11 µs and, in the joystick half, bit 4 clear for a positive turn, and the next a period after.
    /// </summary>
    [TestMethod]
    public void PulsesFollowTheSpeed()
    {
        ColecoBus bus = Machine().Bus;
        ColecoController first = bus.Controller1;
        first.Spinner = 100;
        Run(bus, ColecoTiming.SpinnerSampleCycles - 1);
        first.InterruptRequest.Should().BeFalse("the speed waits for the 20 ms sample");
        Run(bus, 1);
        Run(bus, Period - 1);
        bus.InterruptRequest.Should().BeFalse();
        Run(bus, 1);
        bus.InterruptRequest.Should().BeTrue("the pulse raises INT");
        first.Read(keypad: false).Should().Be(0xEF, "bit 7 set and bit 4 clear for a positive turn");
        first.Read(keypad: true).Should().Be(0xFF, "bit 7 in the keypad half too");
        bus.Controller2.Read(keypad: false).Should().Be(0x7F, "the other port is still");

        Run(bus, ColecoTiming.SpinnerInterruptCycles);
        bus.InterruptRequest.Should().BeFalse("INT lasts 11 µs");
        first.Read(keypad: false).Should().Be(0xEF);
        Run(bus, ColecoTiming.SpinnerBitCycles - ColecoTiming.SpinnerInterruptCycles);
        first.Read(keypad: false).Should().Be(0x7F, "bit 7 and the direction last 500 µs");

        Run(bus, Period - ColecoTiming.SpinnerBitCycles);
        bus.InterruptRequest.Should().BeTrue("the next pulse a period on");
    }

    /// <summary>
    ///  A negative turn clears bits 4 and 5; a still spinner pulses on until the sample that finds it still, and stops
    ///  at the next pulse after it.
    /// </summary>
    [TestMethod]
    public void NegativeTurnsAndStopping()
    {
        ColecoBus bus = Machine().Bus;
        ColecoController second = bus.Controller2;
        second.Spinner = -128;
        const int period = 10_738; // 500 / 128 is 3 whole ms.
        Run(bus, ColecoTiming.SpinnerSampleCycles + period);
        second.InterruptRequest.Should().BeTrue();
        second.Read(keypad: false).Should().Be(0xCF, "bits 4 and 5 clear for a negative turn");

        second.Spinner = 0;
        CountPulses(bus, ColecoTiming.SpinnerSampleCycles - period).Should().Be(5, "pulses run on to the next sample");
        CountPulses(bus, ColecoTiming.SpinnerSampleCycles).Should().Be(0, "the pulse timed after the sample doesn't come");

        Action fast = () => second.Spinner = 128;
        fast.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  The pulses are the Z80's INT: an IM 1 handler counts one for each pulse, 36 in the 201 ms after power-on at
    ///  a speed of 100 (the first at 25 ms, then every 5 ms to 200 ms).
    /// </summary>
    [TestMethod]
    public void PulsesInterruptTheZ80()
    {
        // IM 1; EI; loop: HALT; JR loop. At $38: PUSH AF; LD A,($6000); INC A; LD ($6000),A; POP AF; EI; RETI.
        byte[] program = new byte[0x50];
        program[0] = 0xED;
        program[1] = 0x56;
        program[2] = 0xFB;
        program[3] = 0x76;
        program[4] = 0x18;
        program[5] = 0xFD;
        byte[] handler = [0xF5, 0x3A, 0x00, 0x60, 0x3C, 0x32, 0x00, 0x60, 0xF1, 0xFB, 0xED, 0x4D];
        handler.CopyTo(program, 0x38);
        ColecoVisionMachine machine = Machine(program);
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x7000 };
        machine.Bus.Controller1.Spinner = 100;
        machine.Run((ulong)((ColecoTiming.ClockHertz / 5) + (ColecoTiming.ClockHertz / 1000)));
        machine.Bus.Read(0x6000).Should().Be(36);
        (machine.Processor.Signals & Z80Signals.InterruptRequest).Should().Be(Z80Signals.None);
    }

    /// <summary>
    ///  The Super Action Controller's blue and purple buttons read on the keypad's lines as codes 4 and 8.
    /// </summary>
    [TestMethod]
    public void SuperActionButtons()
    {
        ColecoController controller = new();
        controller.Press(ColecoButton.Blue);
        controller.Read(keypad: true).Should().Be(0x74);
        controller.Release(ColecoButton.Blue);
        controller.Press(ColecoButton.Purple);
        controller.Read(keypad: true).Should().Be(0x78);
        controller.Read(keypad: false).Should().Be(0x7F, "the joystick half doesn't show them");
    }

    private static void Run(ColecoBus bus, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { bus.Tick(); }
    }

    // The pulses' rising edges of INT within some T-states.
    private static int CountPulses(ColecoBus bus, int cycles)
    {
        int pulses = 0;
        bool was = bus.InterruptRequest;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            bus.Tick();
            if (bus.InterruptRequest && !was) { pulses++; }
            was = bus.InterruptRequest;
        }

        return pulses;
    }

    private static ColecoVisionMachine Machine(byte[]? program = null)
    {
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        program?.CopyTo(os7, 0);
        return new(new(os7));
    }
}
