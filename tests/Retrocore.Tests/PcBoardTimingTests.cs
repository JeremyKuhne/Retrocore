// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC board's wait states, memory refresh and timer interrupt against captures of an XT's and a PC's.
/// </summary>
[TestClass]
public class PcBoardTimingTests
{
    private const string Pin8088 = "d9d99b76bad5457042fff1ac946c03901f2dc045";

    /// <summary>
    ///  The CPU test of the demo 8088 MPH programs the timer's refresh counter itself and then runs for 6,676 clocks.
    ///  The capture is of an 8088 whose READY was driven as an XT's board does, and its length is that of a trace of an
    ///  XT. The board makes the processor wait in the same clocks, from one of the four places that the timer's clock can
    ///  be at when the test starts.
    /// </summary>
    [TestMethod]
    public void RefreshAndPortsWaitLikeAnXt()
    {
        List<I8086SingleStepTest> tests =
            I8086SingleStepFile.Read(ExternalTestData.Read(Pin8088, "v3/8088mph/8088mph.MOO.gz"));

        string[] results = [.. Enumerable.Range(0, 4).Select(phase => Run(tests[0], phase))];
        results.Should().Contain("", string.Join(Environment.NewLine, results));
    }

    /// <summary>
    ///  With refresh, video waits and port cycles together, the board's signals stay as they were when Retrocore was
    ///  found to match the recording of Area 5150. The number is a hash of Retrocore's own signals.
    /// </summary>
    [TestMethod]
    public void MixedBusCyclesStayTheSame()
    {
        // MOV AX,B800h; MOV DS,AX; then repeatedly read and write video memory and read ports 40h and 61h.
        PcMachine machine = Start(
            refresh: 18,
            0xB8, 0x00, 0xB8, 0x8E, 0xD8, 0xA0, 0x00, 0x00, 0xA2, 0x01, 0x00,
            0xE4, 0x40, 0xE4, 0x61, 0xEB, 0xF4);

        PcMachineTests.Write(machine, 0x3D8, 0x29);
        PcBus bus = machine.Bus;
        ulong trace = 14695981039346656037;
        for (int clock = 0; clock < 25_000; clock++)
        {
            machine.StepCycle();
            Mix((int)machine.Processor.BusState);
            Mix((int)machine.Processor.BusCycle);
            Mix((int)bus.Signals);
            Mix((int)bus.Dma.State);
            Mix(bus.Dma.Ready ? 1 : 0);
            Mix(bus.Dma.HoldRequest ? 1 : 0);
            Mix(bus.Dma.HoldAcknowledge ? 1 : 0);
            Mix(bus.Dma.Address);
        }

        trace.Should().Be(3927504675143498966UL);
        void Mix(int value) => trace = (trace ^ (uint)value) * 1099511628211;
    }

    /// <summary>
    ///  With a refresh asked for every 8 clocks, those that come while the 8237 acknowledges one are lost. REP LODSW
    ///  then settles to a word every 24 clocks, its bytes in 6 and 9, from which Area 5150 knows where the timer's clock
    ///  is. The numbers are from the recording of Area 5150 on an IBM PC (docs/IbmPc.md).
    /// </summary>
    [TestMethod]
    public void AFastRefreshLocksTheProcessorToTheTimer()
    {
        // XOR AX,AX; MOV DS,AX; MOV SI,AX; MOV CX,200; CLD; REP LODSW; JMP $
        PcMachine machine = Start(
            refresh: 2, 0x33, 0xC0, 0x8E, 0xD8, 0x8B, 0xF0, 0xB9, 0xC8, 0x00, 0xFC, 0xF3, 0xAD, 0xEB, 0xFE);

        List<(int Start, int Length)> reads = Cycles(machine, I8086BusCycle.MemoryRead, clocks: 6_000);
        reads.Count.Should().Be(400);
        for (int index = 100; index < 398; index += 2)
        {
            reads[index].Length.Should().Be(6);
            reads[index + 1].Length.Should().Be(9);
            (reads[index + 1].Start - reads[index].Start).Should().Be(6);
            (reads[index + 2].Start - reads[index].Start).Should().Be(24);
        }
    }

    /// <summary>
    ///  A port cycle beside a refresh takes as long as in the recording of Area 5150: 5 clocks without one, and 8 to 11
    ///  with one, since the 8288 holds the command back after AEN BRD and the port's wait state comes after that.
    /// </summary>
    [TestMethod]
    public void ARefreshBesideAPortCycleTakesUpTo11Clocks()
    {
        HashSet<int> lengths = [];
        for (int count = 0; count < 4; count++)
        {
            // MOV DX,300h; then for ever INC CL, SHR BX,CL, which takes longer each time, NOPs, and OUT DX,AX, which is
            // two cycles in a row.
            byte[] nops = new byte[count];
            nops.AsSpan().Fill(0x90);
            PcMachine machine = Start(
                refresh: 19, [0xBA, 0x00, 0x03, 0xFE, 0xC1, 0xD3, 0xEB, .. nops, 0xEF, 0xEB, (byte)(0xF9 - count)]);

            lengths.UnionWith(Cycles(machine, I8086BusCycle.IoWrite, clocks: 25_000).Select(cycle => cycle.Length));
        }

        lengths.Should().BeEquivalentTo([5, 8, 9, 10, 11]);
    }

    /// <summary>
    ///  The acknowledge of a timer interrupt that ends HLT starts 8 clocks after the timer's clock falls, as it does
    ///  each time in the recording of Area 5150.
    /// </summary>
    [TestMethod]
    public void TheTimerEndsHaltAfter8Clocks()
    {
        // The 8259 and counter 0, which counts 1,000 in mode 0; then STI and HLT.
        PcMachine machine = Start(
            refresh: 18,
            0xB0, 0x13, 0xE6, 0x20, 0xB0, 0x08, 0xE6, 0x21, 0xB0, 0x09, 0xE6, 0x21, 0xB0, 0xFE, 0xE6, 0x21,
            0xB0, 0x30, 0xE6, 0x43, 0xB0, 0xE8, 0xE6, 0x40, 0xB0, 0x03, 0xE6, 0x40, 0xFB, 0xF4);

        ClocksUntil(machine, () => machine.Processor.IsHalted);
        ClocksUntil(machine, () => machine.Bus.Timer.Output(0));

        // The clock falls as the clock above ends, so the next is the first with it low.
        int clocks = ClocksUntil(machine, () => machine.Processor.BusCycle == I8086BusCycle.InterruptAcknowledge) - 1;
        clocks.Should().Be(8);
    }

    /// <summary>
    ///  The timer's interrupt is on its way for 2 clocks, and comes though the timer is written meanwhile.
    /// </summary>
    [TestMethod]
    public void AWriteToTheTimerDoesNotTakeAnInterruptBack()
    {
        PcMachine machine = new(PcMachineTests.EmptyRoms);
        PcMachineTests.Write(machine, 0x20, 0x13);
        PcMachineTests.Write(machine, 0x21, 0x08);
        PcMachineTests.Write(machine, 0x21, 0x09);
        PcMachineTests.Write(machine, 0x21, 0xFE);
        PcMachineTests.Write(machine, 0x43, 0x30);
        PcMachineTests.Write(machine, 0x40, 0x10);
        PcMachineTests.Write(machine, 0x40, 0x00);
        PcBus bus = machine.Bus;
        for (int clock = 0; clock < 1_000 && !bus.Timer.Output(0); clock++) { Idle(); }
        bus.Interrupts.Interrupt.Should().BeFalse();
        PcMachineTests.Write(machine, 0x43, 0x30);
        bus.Timer.Output(0).Should().BeFalse();
        Idle();
        bus.Interrupts.Interrupt.Should().BeTrue();

        void Idle() => bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
    }

    private static int ClocksUntil(PcMachine machine, Func<bool> condition)
    {
        int clocks = 0;
        while (!condition())
        {
            clocks.Should().BeLessThan(20_000);
            machine.StepCycle();
            clocks++;
        }

        return clocks;
    }

    // A machine whose reset jumps to a program, with the BIOS's refresh but counter 1's count its own. The jump is a
    // far one: a short one back from FFFF:0 wraps round to RAM.
    private static PcMachine Start(byte refresh, params ReadOnlySpan<byte> program)
    {
        byte[] bios = new byte[PcRoms.BiosSize];
        program.CopyTo(bios);
        new byte[] { 0xEA, 0x00, 0xE0, 0x00, 0xF0 }.CopyTo(bios, PcRoms.BiosSize - 16);
        PcMachine machine = new(new PcRoms(bios, [], new byte[PcRoms.CharacterSize]));
        PcMachineTests.Write(machine, 0x43, 0x54);
        PcMachineTests.Write(machine, 0x41, refresh);
        PcMachineTests.Write(machine, 0x0B, 0x58);
        PcMachineTests.Write(machine, 0x01, 0xFF);
        PcMachineTests.Write(machine, 0x01, 0xFF);
        PcMachineTests.Write(machine, 0x0A, 0x00);
        return machine;
    }

    private static List<(int Start, int Length)> Cycles(PcMachine machine, I8086BusCycle kind, int clocks)
    {
        List<(int Start, int Length)> cycles = [];
        int start = -1;
        for (int clock = 0; clock < clocks; clock++)
        {
            machine.StepCycle();
            I8086BusState state = machine.Processor.BusState;
            if (state == I8086BusState.T1) { start = machine.Processor.BusCycle == kind ? clock : -1; }
            if (state != I8086BusState.T4 || start < 0) { continue; }
            cycles.Add((start, clock - start + 1));
            start = -1;
        }

        return cycles;
    }

    private static string Run(I8086SingleStepTest test, int phase)
    {
        PcMachine machine = new(PcMachineTests.EmptyRoms);
        foreach ((uint address, byte value) in test.Initial.Memory) { machine.Bus.Poke(address, value); }

        // The BIOS's refresh: counter 1 in mode 2, and channel 0 of the 8237. The first one is over before the test.
        Write(0x43, 0x54);
        Write(0x41, 18);
        Write(0x08, 0x00);
        Write(0x0B, 0x58);
        Write(0x01, 0xFF);
        Write(0x01, 0xFF);
        Write(0x0A, 0x00);
        for (int clock = 0; clock < 100 + phase; clock++)
        {
            machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
        }

        machine.Processor.LoadState(test.Initial.Registers, test.Initial.Queue);
        for (int index = 0; index < test.Clocks.Count; index++)
        {
            machine.StepCycle();
            I8086SingleStepClock expected = test.Clocks[index];
            bool isNotReady = (machine.Processor.Signals & I8086Signals.NotReady) != 0;
            bool wasNotReady = (expected.Signals & I8086Signals.NotReady) != 0;
            if (machine.Processor.BusState != expected.BusState || isNotReady != wasNotReady)
            {
                return $"phase {phase}, clock {index}: {machine.Processor.BusState}, not ready {isNotReady}; "
                    + $"expected {expected.BusState}, {wasNotReady}";
            }
        }

        return "";

        void Write(uint port, byte value) => PcMachineTests.Write(machine, port, value);

    }
}
