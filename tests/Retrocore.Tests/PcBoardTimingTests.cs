// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC board's wait states and memory refresh against a capture with an IBM XT's.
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
