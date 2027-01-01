// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC's cassette port and its recorder.
/// </summary>
[TestClass]
public sealed class PcCassetteTests
{
    private const uint PortB = 0x61;
    private const uint PortC = 0x62;
    private const byte MotorOn = 0x44;
    private const byte MotorOff = 0x4C;
    private const byte CassetteData = 0x10;

    /// <summary>
    ///  The motor runs while port B's bit 3 is 0; then the tape moves 44,100 samples a second, and port C's bit 4 is its
    ///  level.
    /// </summary>
    [TestMethod]
    public void ATapePlaysWhileTheMotorRuns()
    {
        PcMachine machine = Ready();
        LevelTape tape = new();
        tape.Append(441, high: true);
        tape.Append(441, high: false);
        tape.Append(4410, high: true);
        PcCassetteDrive drive = PcMachineTests.Deck(machine);
        drive.Play(tape, "tape");
        drive.Activity.Should().Be(DeviceActivity.Idle);
        Clock(machine, PcTiming.ClockHertz / 100);
        drive.Transport.Should().Be(new TapeTransport(Motor: false, TapeMode.Playing, Position: 0, Length: 5292));

        Write(machine, PortB, MotorOn);
        drive.Activity.Should().Be(DeviceActivity.Reading);
        Clock(machine, PcTiming.ClockHertz / 200);
        Data(machine).Should().BeTrue();
        Clock(machine, PcTiming.ClockHertz / 100);
        Data(machine).Should().BeFalse();
        drive.Transport.Position.Should().BeInRange(661, 662);
        Clock(machine, PcTiming.ClockHertz / 100);
        Data(machine).Should().BeTrue();

        Clock(machine, PcTiming.ClockHertz / 5);
        drive.Cassette.AtEnd.Should().BeTrue();
        drive.Activity.Should().Be(DeviceActivity.Idle);
        Data(machine).Should().BeFalse("a tape that ran out has no signal");
        (drive.Media?.WriteProtected).Should().BeTrue();
        drive.Eject().Should().BeSameAs(tape);
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  A tape records the timer's counter 2, whose square wave of 1 kHz is one level for half a millisecond.
    /// </summary>
    [TestMethod]
    public void ATapeRecordsTheTimer()
    {
        PcMachine machine = Ready();
        LevelTape tape = new();
        PcMachineTests.Deck(machine).Record(tape, "tape");
        Write(machine, 0x43, 0xB6);
        Write(machine, 0x42, 1193 & 0xFF);
        Write(machine, 0x42, 1193 >> 8);
        Write(machine, PortB, MotorOn | 1);
        PcMachineTests.Deck(machine).Activity.Should().Be(DeviceActivity.Writing);
        Clock(machine, PcTiming.ClockHertz / 10);
        Write(machine, PortB, MotorOff | 1);
        Clock(machine, PcTiming.ClockHertz / 10);
        tape.Frames.Should().BeInRange(4409, 4411);
        tape.IsDirty.Should().BeTrue();
        int changes = Enumerable.Range(1, 4400).Count(frame => tape.Level(frame) != tape.Level(frame - 1));
        changes.Should().BeInRange(198, 201);
    }

    /// <summary>
    ///  With the motor off the relay gives the machine its own output, inverted, with a tape in the recorder or none, and
    ///  with it on an empty recorder is silent.
    /// </summary>
    [TestMethod]
    public void TheRelayReturnsTheOutput()
    {
        PcMachine machine = Ready();
        LevelTape tape = new();
        tape.Append(4410, high: true);

        // Counter 2 in mode 0 is low from its mode to the end of its count.
        foreach (bool hasTape in (ReadOnlySpan<bool>)[false, true])
        {
            if (hasTape) { PcMachineTests.Deck(machine).Play(tape, "tape"); }
            Write(machine, PortB, MotorOff | 1);
            Write(machine, 0x43, 0xB0);
            Data(machine).Should().BeTrue();
            Write(machine, 0x42, 10);
            Write(machine, 0x42, 0);
            Clock(machine, 100);
            Data(machine).Should().BeFalse();
        }

        PcMachineTests.Deck(machine).Eject();
        Write(machine, 0x43, 0xB0);
        Write(machine, PortB, MotorOn);
        Data(machine).Should().BeFalse();
    }

    /// <summary>
    ///  A tape put back, as Undo and the recovery journal do, plays, and nothing but a tape goes in.
    /// </summary>
    [TestMethod]
    public void OnlyTapesMount()
    {
        IMediumSlot slot = PcMachineTests.Deck(Ready());
        int generation = slot.MountGeneration;
        LevelTape tape = new();
        slot.Mount(tape, "back", "WAV");
        slot.MountGeneration.Should().NotBe(generation);
        slot.Medium.Should().BeSameAs(tape);
        Action other = () => slot.Mount(new CassetteImage(), "other", "CAS");
        other.Should().Throw<ArgumentException>().WithMessage("Cassette does not take a CassetteImage.*");
        slot.Unmount().Should().BeSameAs(tape);
    }

    // A machine whose 8255 has its ports set as the BIOS sets them.
    private static PcMachine Ready()
    {
        PcMachine machine = new(PcMachineTests.EmptyRoms);
        Write(machine, 0x63, 0x99);
        Write(machine, PortB, MotorOff);
        return machine;
    }

    private static bool Data(PcMachine machine)
    {
        I8086BusAccess access = new() { Cycle = I8086BusCycle.IoRead };
        ((ISignaledBus<uint, ushort, I8086BusAccess>)machine.Bus).Read(PortC, access, out ushort value);
        return (value & CassetteData) != 0;
    }

    private static void Clock(PcMachine machine, int clocks)
    {
        for (int clock = 0; clock < clocks; clock++)
        {
            machine.Bus.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
        }
    }

    // The timer takes a write on a whole pulse of its clock, up to four of the processor's later.
    private static void Write(PcMachine machine, uint port, byte value)
    {
        PcMachineTests.Write(machine, port, value);
        Clock(machine, 4);
    }
}
