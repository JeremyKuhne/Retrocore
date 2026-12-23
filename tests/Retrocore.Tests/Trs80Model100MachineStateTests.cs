// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using AwesomeAssertions.Equivalency;
using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  A Model 100's state captured and restored: running on from a restore repeats the run from the capture, cycle for
///  cycle, with the 8155's timer sounding the buzzer, the clock interrupting, the panel written, the keyboard typed and
///  a tape playing fast; and a restore refuses once the tape has changed.
/// </summary>
/// <remarks>
///  <para>
///   The media speed is the host's: a fast cassette runs the same cycles unpaced, and
///   <see cref="Trs80Model100DebugTarget"/>'s <c>Accelerated</c> is its fast cassette setting while the deck runs a
///   tape. The deck's motor and mode are the machine's, and are captured. The Model 100 has no tape skip, and a debug
///   session boots no project image on it.
///  </para>
/// </remarks>
[TestClass]
public sealed class Trs80Model100MachineStateTests
{
    // Makes the 8155's ports A and B outputs; has the clock's timing pulse interrupt through RST 7.5, which counts at
    // $F000; runs the cassette's motor; runs the 8155's timer as a square wave on the buzzer; turns panel drivers 0
    // and 2 on. Then, over and over, counts at $F001 and writes the count to the panel, scans keyboard columns 0 and 8
    // into $F002 (which also moves the clock's shift and data inputs, with no strobe) and reads the tape's level, SID,
    // into $F003.
    private const string ActiveRom = """
        .cpu I8085
                .org 0
                lxi sp,$0000
                mvi a,$03
                out $B8
                jmp Start
                .org $003C
                push psw
                lda $F000
                inr a
                sta $F000
                pop psw
                ei
                ret
        Start:  mvi a,$05
                out $B9                     ; the clock's command, TP at 256 Hz, and drivers 0 and 2
                mvi a,$0C
                out $E0                     ; strobe the clock, the cassette's motor on
                mvi a,$08
                out $E0
                mvi a,$39
                out $FE                     ; the selected drivers' display on
                mvi a,$64
                out $BC
                mvi a,$40
                out $BD                     ; the timer: a square wave counting from $64
                mvi a,$C3
                out $B8                     ; start it
                mvi a,$20
                out $BA                     ; the timer's output to the buzzer
                mvi a,$1B
                sim
                ei
        Loop:   lda $F001
                inr a
                sta $F001
                out $FF                     ; to the panel
                mvi a,$FE
                out $B9
                in $E8
                sta $F002                   ; keyboard columns 0 and 8
                mvi a,$05
                out $B9
                rim
                sta $F003                   ; SID, the tape's level
                jmp Loop
        """;

    // An uneven count, so that neither the 8155's timer nor the clock's timing pulse is back where it started at the end.
    private const int Cycles = 612_347;

    /// <summary>
    ///  Captured mid-keystroke with keys queued, the timer sounding, the clock's interrupt counting and the tape
    ///  playing with the fast cassette accelerating it, the machine runs on from a restore just as it ran on from the
    ///  capture: every cycle's bus activity, acceleration, speaker and SID, then RAM, the panel and the registers.
    ///  Before running on, a restore puts back what the run and the host changed since: the bus's ports, the 8155's,
    ///  clock's and panel drivers' state, compared field for field, keys typed, and the power turned off. Restoring
    ///  the same state twice gives the same run again. With a short tape, the tape ends during the run and the fast
    ///  cassette stops.
    /// </summary>
    /// <param name="halves">The tape's half cycles.</param>
    [TestMethod]
    [DataRow(4_000)]
    [DataRow(900)]
    public void RunningOnFromARestoreRepeatsTheRun(int halves)
    {
        (Trs80Model100Machine machine, Trs80Model100DebugTarget target) = Active(halves);
        machine.Run(Trs80Model100Timing.ClockHertz / 10);
        foreach (char key in "AB") { machine.Keyboard.Type((byte)key).Should().BeTrue(); }
        machine.Run(12_345);

        machine.Keyboard.IsTyping.Should().BeTrue("the capture is mid-keystroke");
        target.Accelerated.Should().BeTrue("the fast cassette runs while the motor plays the tape");
        MachineState state = machine.Capture();
        var chips = Chips(machine);
        var ports = Ports(machine);
        state.Ticks.Should().Be(machine.ElapsedCycles);
        var first = Record(machine, target);

        first.Ram[0x7000].Should().NotBe(0, "the clock interrupted");
        first.SpeakerChanges.Should().BeGreaterThan(0, "the timer sounds the buzzer");
        first.SidLevels.Should().Be(3, "the tape played both levels");
        // Each pixel is four bytes, so the panel's distinct pixels, not bytes, show whether any dot is lit.
        MemoryMarshal.Cast<byte, uint>(first.Panel).ToArray().Distinct().Should().HaveCountGreaterThan(1, "the panel shows lit dots");
        if (halves < 1_000) { first.Accelerations.Should().BeInRange(1, Cycles - 1, "the tape ended during the run"); }
        else { first.Accelerations.Should().Be(Cycles); }

        machine.Keyboard.IsTyping.Should().BeFalse("the typed keys went in");
        Change(machine, ports.Speaker, chips, stopTimer: halves >= 1_000);
        machine.IsPoweredOff.Should().BeTrue();
        target.Accelerated.Should().BeFalse("the host stopped the cassette's motor");

        machine.Restore(state);
        machine.ElapsedCycles.Should().Be(state.Ticks);
        machine.IsPoweredOff.Should().BeFalse("the restore turns the power back on");
        target.Accelerated.Should().BeTrue("the restore runs the cassette's motor again");
        Chips(machine).Should().BeEquivalentTo(chips, FieldForField);
        Ports(machine).Should().Be(ports);
        machine.Keyboard.IsTyping.Should().BeTrue("the restore puts back the keys queued at the capture");
        Record(machine, target).Should().BeEquivalentTo(first);

        machine.Restore(state);
        Record(machine, target).Should().BeEquivalentTo(first);
    }

    /// <summary>
    ///  A state restores only on the machine it came from.
    /// </summary>
    [TestMethod]
    public void RestoreRefusesAnotherMachinesState()
    {
        (Trs80Model100Machine machine, _) = Active();
        (Trs80Model100Machine other, _) = Active();
        machine.Invoking(target => target.Restore(other.Capture())).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A restore refuses once the tape has been swapped, ejected, recorded onto or write-protected, and leaves the
    ///  registers and RAM as they were.
    /// </summary>
    /// <param name="change">The change.</param>
    [TestMethod]
    [DataRow("swap")]
    [DataRow("eject")]
    [DataRow("record")]
    [DataRow("protect")]
    public void RestoreRefusesAChangedTape(string change)
    {
        (Trs80Model100Machine machine, _) = Active();
        machine.Run(10_000);
        MachineState state = machine.Capture();
        machine.Run(1_000);
        Trs80Model100CassetteDrive drive = machine.Bus.CassetteDrive;
        switch (change)
        {
            case "swap":
                drive.Play(Tape(), "other.wav");
                break;
            case "eject":
                drive.Eject();
                break;
            case "record":
                drive.Record(new Trs80Model100Tape(), "new.wav");
                break;
            case "protect":
                Trs80Model100Tape tape = drive.Tape ?? throw new AssertFailedException("No tape in the deck.");
                tape.IsWriteProtected = !tape.IsWriteProtected;
                break;
        }

        I8080Registers registers = machine.Processor.Registers;
        byte[] ram = Ram(machine);
        machine.Invoking(target => target.Restore(state)).Should().Throw<InvalidOperationException>()
            .WithMessage($"*{drive.Info.Name}*");

        machine.Processor.Registers.Should().Be(registers);
        Ram(machine).Should().Equal(ram);
    }

    /// <summary>
    ///  The 8155, the clock and a panel driver each refuse a snapshot that their capture did not make.
    /// </summary>
    [TestMethod]
    public void ChipsRefuseADefaultSnapshot()
    {
        (Trs80Model100Machine machine, _) = Active();
        machine.Bus.Pio.Invoking(chip => chip.RestoreState(snapshot: default)).Should().Throw<ArgumentException>();
        machine.Bus.Clock.Invoking(chip => chip.RestoreState(snapshot: default)).Should().Throw<ArgumentException>();
        machine.Bus.Lcd[0].Invoking(chip => chip.RestoreState(snapshot: default)).Should().Throw<ArgumentException>();
    }

    // A Model 100 running the active ROM with a tape of the given half cycles playing in its deck, and its debug target.
    private static (Trs80Model100Machine Machine, Trs80Model100DebugTarget Target) Active(int halves = 4_000)
    {
        AssemblyResult result = new Assembler.Assembler().Assemble(
            new AssemblySource(ActiveRom, "active.asm"),
            new AssemblyOptions(I8080Isa.Name8085, 0, 0x8000));

        result.Diagnostics.Should().BeEmpty(string.Join("; ", result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        byte[] rom = new byte[Trs80Model100Roms.RomSize];
        foreach (AssemblySection section in result.Sections) { section.Bytes.Span.CopyTo(rom.AsSpan(section.Origin)); }

        Trs80Model100Machine machine = new(
            new Trs80Model100Configuration { StartTime = new DateTime(2026, 11, 26, 9, 30, 0) },
            new Trs80Model100Roms(rom));

        machine.Bus.CassetteDrive.Play(Tape(halves), "test.wav");
        return (machine, new Trs80Model100DebugTarget(machine));
    }

    // A tape of half cycles of a few lengths.
    private static Trs80Model100Tape Tape(int halves = 4_000) =>
        new(startsHigh: true, Enumerable.Range(0, halves).Select(index => 300 + ((index * 37) % 500)));

    // What the host changes after a run that the capture did not have: the modem and UART ports; the clock's shift
    // command and bits shifted into its register (which load nothing), its time, set directly, and a new timing pulse
    // command left strobed with its timing pulse and shift clock at the levels the capture did not have; a panel
    // driver's start page, page, column, count direction and read latch, and driver 0's display off; the 8155's RAM,
    // its timer stopped, or run as pulses with a reload and stop pending, its status read and its port inputs; more
    // keys; the speaker at the level opposite the capture's; the cassette's motor; and the power, which port B bit 4
    // turns off.
    private static void Change(
        Trs80Model100Machine machine,
        bool speaker,
        (Pio8155.Snapshot Pio, Rtc1990.Snapshot Clock, Lcd44102.Snapshot[] Drivers) chips,
        bool stopTimer)
    {
        Trs80Model100Bus bus = machine.Bus;
        bus.Out(0xA0, 0x5A);
        bus.Out(0xD0, 0x3C);
        bus.Out(0xB9, 0x01);
        bus.Out(0xE0, 0x0C);
        bus.Out(0xE0, 0x08);
        foreach (byte inputs in (byte[])[0x11, 0x19, 0x01, 0x09, 0x11, 0x19])
        {
            bus.Out(0xB9, inputs);
        }

        bus.Clock.SetTime(new DateTime(2027, 3, 5, 5, 6, 7));
        bus.Out(0xB9, 0x06);
        bus.Out(0xE0, 0x0C);
        while (bus.Clock.TimingPulse == chips.Clock.TimingPulse) { bus.Clock.Tick(); }
        bus.Out(0xB9, (byte)(0x06 | (chips.Clock.Clock ? 0 : 0x08)));
        bus.Lcd[3].Write(data: false, 0x7E);
        bus.Lcd[3].Write(data: false, 0x85);
        bus.Lcd[3].Write(data: true, 0xA5);
        bus.Lcd[3].Write(data: false, 0x85);
        _ = bus.Lcd[3].Read(data: true);
        bus.Lcd[3].Write(data: false, 0x3A);
        bus.Lcd[0].Write(data: false, 0x38);
        bus.Pio.WriteRam(0x10, 0x77);
        for (int tick = 0; tick < 150; tick++) { bus.Pio.Tick(); }
        bus.Pio.Write(0, 0x43);
        bus.Pio.Write(4, 0x13);
        bus.Pio.Write(5, 0xC0);
        bus.Pio.PortAInput = 0x5A;
        bus.Pio.PortBInput = 0xA5;
        bus.Pio.PortCInput = 0x15;
        foreach (char key in "XYZ") { machine.Keyboard.Type((byte)key).Should().BeTrue(); }

        // The speaker to the level the capture did not have, the cassette's motor off for a cycle with the clock's
        // strobe still high, and the power off.
        bus.Out(0xBA, (byte)(speaker ? 0x04 : 0x24));
        bus.Out(0xE0, 0x04);
        machine.StepCycle();

        // After that cycle, which ticks the 8155, its timer:
        if (stopTimer)
        {
            // Stopped, as the capture's timer was not.
            _ = bus.Pio.Read(0);
        }
        else
        {
            // Started as continuous pulses and run to its terminal count's pulse, then a reload and a stop after the
            // terminal count left pending, none of which the capture's square wave had.
            bus.Pio.Write(0, 0xC3);
            for (int tick = 0; tick < 0x13; tick++) { bus.Pio.Tick(); }
            _ = bus.Pio.Read(0);
            bus.Pio.Write(0, 0xC3);
            bus.Pio.Write(0, 0x83);
        }

        bus.Out(0xBA, 0x30);
    }

    // The bus's ports and switches: the modem's and UART's, the speaker, the cassette's motor, the option ROM's
    // switch, and whether the panel is blank.
    private static (byte Modem, byte Uart, bool Speaker, bool Motor, bool Option, bool Blank) Ports(
        Trs80Model100Machine machine)
    {
        Trs80Model100Bus bus = machine.Bus;
        return (bus.ModemControl, bus.Serial.Uart.Control, bus.Speaker, bus.CassetteMotor, bus.OptionRomSelected, bus.Lcd.Blank);
    }

    // Runs on, hashing every cycle's bus activity, acceleration, speaker and SID, and counting the speaker's changes,
    // the SID levels seen and the cycles accelerated, then takes RAM, the panel and the registers.
    private static (ulong BusHash, byte[] Ram, byte[] Panel, I8080Registers Registers, ulong ElapsedCycles,
        int SpeakerChanges, int SidLevels, int Accelerations) Record(Trs80Model100Machine machine, Trs80Model100DebugTarget target)
    {
        ulong hash = 14695981039346656037;
        int speakerChanges = 0;
        int sidLevels = 0;
        int accelerations = 0;
        bool speaker = machine.Bus.Speaker;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            machine.StepCycle();
            ProcessorCycle last = machine.LastCycle;
            bool accelerated = target.Accelerated;
            bool sid = machine.Bus.Cassette.SerialInput;
            if (accelerated) { accelerations++; }
            if (machine.Bus.Speaker != speaker) { speakerChanges++; }
            speaker = machine.Bus.Speaker;
            sidLevels |= sid ? 2 : 1;
            ulong activity = (accelerated ? 1UL << 40 : 0)
                | (speaker ? 1UL << 41 : 0)
                | (sid ? 1UL << 42 : 0)
                | ((ulong)last.Address << 16)
                | ((ulong)last.Value << 8)
                | (ulong)last.Operation;

            hash = (hash ^ activity) * 1099511628211;
        }

        byte[] panel = new byte[Trs80Model100Lcd.Width * Trs80Model100Lcd.Height * 4];
        machine.Bus.Lcd.Render(panel, scanned: false);
        return (hash, Ram(machine), panel, machine.Processor.Registers, machine.ElapsedCycles, speakerChanges, sidLevels,
            accelerations);
    }

    // RAM, $8000 to $FFFF.
    private static byte[] Ram(Trs80Model100Machine machine) =>
        [.. Enumerable.Range(0x8000, 0x8000).Select(address => machine.Bus.Peek((ushort)address))];

    // The 8155's, clock's and panel drivers' own captured state.
    private static (Pio8155.Snapshot Pio, Rtc1990.Snapshot Clock, Lcd44102.Snapshot[] Drivers) Chips(
        Trs80Model100Machine machine)
    {
        Lcd44102.Snapshot[] drivers = [.. Enumerable.Range(0, 10).Select(index => machine.Bus.Lcd[index].CaptureState())];
        return (machine.Bus.Pio.CaptureState(), machine.Bus.Clock.CaptureState(), drivers);
    }

    // Compares the chips' snapshots field for field, internal fields included.
    private static EquivalencyOptions<(Pio8155.Snapshot Pio, Rtc1990.Snapshot Clock, Lcd44102.Snapshot[] Drivers)> FieldForField(
        EquivalencyOptions<(Pio8155.Snapshot Pio, Rtc1990.Snapshot Clock, Lcd44102.Snapshot[] Drivers)> options)
    {
        options.IncludingInternalFields();
        options.ComparingByMembers<Pio8155.Snapshot>();
        options.ComparingByMembers<Rtc1990.Snapshot>();
        options.ComparingByMembers<Lcd44102.Snapshot>();
        return options;
    }
}
