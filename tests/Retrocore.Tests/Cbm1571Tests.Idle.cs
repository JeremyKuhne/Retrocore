// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

public partial class Cbm1571Tests
{
    /// <summary>
    ///  An idle drive catches up to the same cycle as a stepped one when an edge of the bus wakes it, in each of its modes.
    /// </summary>
    /// <param name="fast">Whether the drive is in its 1571 mode.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ASleepingDriveTakesSerialEdgesAtTheRightCycle(bool fast)
    {
        SerialBus[] buses = [new(), new()];
        Cbm1571[] units = [new(Roms(), buses[0]), new(Roms(), buses[1])];
        SerialPort[] hosts = [buses[0].Attach(), buses[1].Attach()];
        long time = 0;
        units[1].IdleSleepEnabled = false;
        Run(4_500_000);
        if (fast)
        {
            foreach (Cbm1571 unit in units) { unit.Bus.Write(0x180F, (byte)(unit.Bus.Peek(0x180F) | 0x20)); }
            units[0].IdleSleepEnabled = true;
        }

        Run(100_000);
        units[0].FastMode.Should().Be(fast);
        long slept = 0;
        Run(200_000, () => slept += units[0].IsAsleep ? 1 : 0);
        slept.Should().BeGreaterThan(100_000, "a drive with nothing to do sleeps most of the time");

        foreach (SerialLines line in (SerialLines[])[SerialLines.Clock, SerialLines.Data, SerialLines.Srq, SerialLines.Atn])
        {
            foreach (int offset in (int[])[1, 37, 223, 467, 1283])
            {
                Until(asleep: false);
                Until(asleep: true);
                Run(offset);
                for (int side = 0; side < 2; side++)
                {
                    buses[side].Time = time + 2;
                    hosts[side].Pull(line, low: true);
                }

                Run(2);
                units[0].IsAsleep.Should().BeFalse("a sampled change of the bus ends the repeat");
                Same(units);
                foreach (SerialPort host in hosts) { host.Pull(line, low: false); }
                Run(30_000);
            }
        }

        // An MFM disk put in and taken out, and its protection.
        FloppyDisk[] disks = [new(), new()];
        foreach (int side in (int[])[0, 1]) { units[side].InsertFloppy(disks[side]).Should().BeNull(); }
        Run(3);
        Same(units);
        Run(200_000);
        Until(asleep: false);
        Until(asleep: true);
        Run(99);
        foreach (FloppyDisk disk in disks) { disk.IsWriteProtected = true; }
        Run(1);
        units[0].IsAsleep.Should().BeFalse("the write protect sensor ends the repeat");
        Same(units);

        // The WD1770 goes on with a seek, its slowest, while the drive sleeps.
        foreach (Cbm1571 unit in units)
        {
            unit.Bus.Write(0x2001, 0);
            unit.Bus.Write(0x2003, 80);
            unit.Bus.Write(0x2000, 0x1B);
        }

        units[0].IdleSleepEnabled = true;
        HashSet<int> busy = [];
        slept = 0;
        for (int look = 0; look < 40; look++)
        {
            Run(100_003, () => slept += units[0].IsAsleep ? 1 : 0);
            busy.Add(units[0].Controller.Peek(0) & 1);
            Same(units);
        }

        busy.Should().HaveCount(2);
        slept.Should().BeGreaterThan(100_000, "the drive sleeps once its own motor has stopped");
        Run(50_000);
        Until(asleep: true);
        foreach (int side in (int[])[0, 1]) { units[side].InsertFloppy(disk: null).Should().BeSameAs(disks[side]); }
        Run(1000);
        Same(units);
        Run(200_000);
        Until(asleep: true);
        foreach (Cbm1571 unit in units) { unit.Reset(); }
        Run(1000);
        Same(units);

        void Until(bool asleep)
        {
            for (int cycle = 0; units[0].IsAsleep != asleep; cycle++)
            {
                cycle.Should().BeLessThan(6_000_000);
                Run(1);
            }
        }

        void Run(int cycles, Action? each = null)
        {
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                time += 2;
                for (int side = 0; side < 2; side++)
                {
                    buses[side].Time = time;
                    buses[side].ReadTime = time - 1;
                    units[side].StepCycle();
                }

                each?.Invoke();
                if (buses[0].Low != buses[1].Low || units[0].ActivityLight != units[1].ActivityLight)
                {
                    Assert.Fail($"The drives differ at {time}.");
                }
            }
        }
    }

    /// <summary>
    ///  In a 128, a drive that sleeps loads a directory, runs a command and saves over the fast bus as one that never does.
    /// </summary>
    [TestMethod]
    public void ASleepingDriveKeepsUpWithThe128()
    {
        C128Machine[] machines = [C128MachineTests.Machine(), C128MachineTests.Machine()];
        Cbm1571[] units = [machines[0].AddDisk(Roms()), machines[1].AddDisk(Roms())];
        units[1].IdleSleepEnabled = false;
        long slept = 0;
        Run(7_000_000);
        slept.Should().BeGreaterThan(500_000);
        byte[] image = FormattedD64();
        foreach (Cbm1571 unit in units) { Insert(unit, image); }
        Run(1000);
        Observe();
        Type("DIRECTORY\r");
        Run(6_000_000);
        Observe();
        C128TapeTests.Screen(machines[0]).Should().Contain("RETROCORE");
        Type("10 PRINT6*7;\"HELLO\"\rDSAVE\"PROG\"\r");
        Run(8_000_000);
        Observe();
        Type("NEW\rRUN\"PROG\"\r");
        Run(5_000_000);
        Observe();
        C128TapeTests.Screen(machines[0]).Should().Contain("42 HELLO");
        units[0].FastMode.Should().BeTrue();

        void Type(string text)
        {
            foreach (C128Machine machine in machines)
            {
                foreach (char key in text) { machine.Bus.Keyboard.Main.Type((byte)key).Should().BeTrue(); }
            }
        }

        void Observe()
        {
            machines[0].Processor.Registers.Should().Be(machines[1].Processor.Registers);
            C128TapeTests.Screen(machines[0]).Should().Be(C128TapeTests.Screen(machines[1]));
            Same(units);
        }

        void Run(int steps)
        {
            for (int step = 0; step < steps; step++)
            {
                machines[0].StepCycle();
                machines[1].StepCycle();
                if (units[0].IsAsleep) { slept++; }
                if (machines[0].Bus.Serial.Low != machines[1].Bus.Serial.Low)
                {
                    Assert.Fail($"The serial buses differ at {machines[0].Cycles}.");
                }
            }
        }
    }

    // Compares two drives, of which the first may have slept and then may again.
    private static void Same(Cbm1571[] units)
    {
        (Cbm1571 actual, Cbm1571 expected) = (units[0], units[1]);
        Processor<Cbm1571Bus> processor = actual.Processor;
        processor.CycleCount.Should().Be(expected.Processor.CycleCount);
        processor.Registers.Should().Be(expected.Processor.Registers);
        processor.Signals.Should().Be(expected.Processor.Signals);
        processor.IsInstructionBoundary.Should().Be(expected.Processor.IsInstructionBoundary);
        processor.LastCycle.Should().Be(expected.Processor.LastCycle);
        actual.Ram.SequenceEqual(expected.Ram).Should().BeTrue();
        for (int register = 0; register < 16; register++)
        {
            actual.Via1.Peek((byte)register).Should().Be(expected.Via1.Peek((byte)register));
            actual.Via2.Peek((byte)register).Should().Be(expected.Via2.Peek((byte)register));
            actual.Cia.Peek((byte)register).Should().Be(expected.Cia.Peek((byte)register));
        }

        actual.Via1.NextEventCycle.Should().Be(expected.Via1.NextEventCycle);
        actual.Via2.NextEventCycle.Should().Be(expected.Via2.NextEventCycle);
        actual.Cia.NextEventCycle.Should().Be(expected.Cia.NextEventCycle);
        actual.Controller.Peek(0).Should().Be(expected.Controller.Peek(0));
        Mechanism(actual).Should().Be(Mechanism(expected));
        actual.IdleSleepEnabled = true;

        static object Mechanism(Cbm1571 unit) => (
            unit.GateArray.ReadData,
            unit.GateArray.Sync,
            unit.GateArray.ByteReady,
            unit.GateArray.Zone,
            unit.Drive.Position,
            unit.Drive.Angle,
            unit.Drive.Motor,
            unit.FastMode,
            unit.Side);
    }
}
