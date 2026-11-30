// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  A Model I's state captured and restored: running on from a restore repeats the run from the capture, cycle for
///  cycle, and a restore refuses once a medium has changed.
/// </summary>
[TestClass]
public class Trs80MachineStateTests
{
    // Takes the Expansion Interface's 40 Hz interrupt, restarts on the reset button's NMI, reads sectors from drive 0
    // into video memory one after another, and on the way scans the keyboard, reads the cassette and writes the
    // cassette port's motor and 32-character bits.
    private const string ActiveRom = """
        .cpu Z80
                .org 0
                DI
                JP   Start
                .org $38
        Tick:   PUSH AF
                LD   A,[$37E0]          ; reading the latch acknowledges the clock
                LD   A,[$37EC]          ; and reading the status, the disk's interrupt
                LD   A,[$4001]
                INC  A
                LD   [$4001],A
                POP  AF
                EI
                RETI
                .org $66
        Reset:  JP   Start              ; the reset button's NMI starts again
                .org $100
        Start:  LD   SP,$8000
                IM   1
                EI
                LD   E,0
                LD   HL,$3C00
        Next:   LD   A,1
                LD   [$37E1],A          ; drive 0, motor on
                LD   A,E
                LD   [$37EE],A
                LD   A,$88
                LD   [$37EC],A          ; read the sector
        Wait:   LD   A,[$38FF]          ; every row of the keyboard
                LD   [$4002],A
                IN   A,[$FF]
                LD   [$4003],A
                LD   A,[$4001]
                AND  $0C
                OUT  [$FF],A            ; the cassette motor and 32-character mode follow the clock
                LD   A,[$37EC]
                BIT  1,A
                JR   Z,Status
                LD   A,[$37EF]
                LD   [HL],A
                INC  HL
                LD   A,H
                CP   $40
                JR   NZ,Status
                LD   H,$3C
        Status: LD   A,[$37EC]
                BIT  0,A
                JR   NZ,Wait
                INC  E
                LD   A,E
                CP   10
                JR   NZ,Next
                LD   E,0
                JR   Next
        """;

    private const int Cycles = 600_000;

    /// <summary>
    ///  Captured mid-frame, mid-sector, mid-keystroke, with the clock's interrupt latched, the reset button just
    ///  pressed and a tape playing, the machine runs on from a restore just as it ran on from the capture: every
    ///  cycle's bus activity, all 64K, the frame and the registers. Restoring the same state twice gives the same run
    ///  again.
    /// </summary>
    [TestMethod]
    public void RunningOnFromARestoreRepeatsTheRun()
    {
        Trs80Machine machine = Active();
        machine.Run(Trs80Timing.CyclesPerFrame * 3);
        foreach (char key in "LIST") { machine.Bus.Keyboard.Type((byte)key); }
        machine.Run((Trs80Timing.ClockHertz / 10) + 12_345);

        // On to a cycle where the clock's interrupt is latched and not yet taken.
        while ((machine.Bus.Peek(0x37E0) & 0x80) == 0) { machine.StepCycle(); }

        // And the reset button just pressed, before the Z80 has seen its NMI.
        machine.Reset();

        machine.Bus.Video.CycleInFrame.Should().NotBe(0, "the capture is mid-frame");
        machine.Bus.Disks.IsBusy.Should().BeTrue("the capture is mid-sector");
        machine.Drives[0].Activity.Should().Be(DeviceActivity.Reading, "the sector's bytes are coming in");
        machine.Bus.InterruptRequested.Should().BeTrue("the clock's interrupt is latched");
        machine.Bus.Keyboard.IsTyping.Should().BeTrue("the capture is mid-keystroke");

        byte ticks = machine.Bus.Peek(0x4001);
        MachineState state = machine.Capture();
        state.Ticks.Should().Be(machine.Processor.CycleCount);
        var first = Record(machine);

        first.Memory[0x4001].Should().NotBe(ticks, "the clock interrupted after the capture");
        machine.Bus.Keyboard.IsTyping.Should().BeFalse("the typed keys went in");
        machine.Bus.Video.Frames.Should().BeGreaterThan(5);

        // A key typed since the capture is dropped with the rest of the run.
        machine.Bus.Keyboard.Type((byte)'Z');
        machine.Restore(state);
        machine.Processor.CycleCount.Should().Be(state.Ticks);
        Record(machine).Should().BeEquivalentTo(first);

        machine.Restore(state);
        Record(machine).Should().BeEquivalentTo(first);
    }

    /// <summary>
    ///  A state restores only on the machine it came from.
    /// </summary>
    [TestMethod]
    public void RestoreRefusesAnotherMachinesState()
    {
        Trs80Machine machine = Active();
        Trs80Machine other = Active();
        machine.Invoking(target => target.Restore(other.Capture())).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A restore refuses once a disk has been swapped, ejected, reinserted, written or write-protected, a disk has
    ///  gone into an empty drive or another tape into the recorder, and leaves the registers and memory as they were.
    /// </summary>
    /// <param name="change">The change.</param>
    [TestMethod]
    [DataRow("swap")]
    [DataRow("eject")]
    [DataRow("reinsert")]
    [DataRow("insert")]
    [DataRow("protect")]
    [DataRow("write")]
    [DataRow("tape")]
    public void RestoreRefusesAChangedMedium(string change)
    {
        Trs80Machine machine = Active();
        machine.Run(Trs80Timing.ClockHertz / 10);
        MachineState state = machine.Capture();
        machine.Run(1_000);
        FloppyDisk disk = machine.Drives[0].Disk ?? throw new AssertFailedException("No disk in drive 0.");
        switch (change)
        {
            case "swap":
                machine.Drives[0].Insert(Jv1(), "other", "JV1");
                break;
            case "eject":
                machine.Drives[0].Eject();
                break;
            case "reinsert":
                machine.Drives[0].Insert(machine.Drives[0].Eject() ?? disk, "test", "JV1");
                break;
            case "insert":
                machine.Drives[1].Insert(Jv1(), "other", "JV1");
                break;
            case "protect":
                disk.IsWriteProtected = true;
                break;
            case "write":
                disk.Write(disk.Track(0, 0)[0], new byte[256], dataAddressMark: 0xFB);
                break;
            case "tape":
                machine.Cassette.Play(new CassetteImage([0xA5]), "other");
                break;
        }

        Z80Registers registers = machine.Processor.Registers;
        Z80Latches latches = machine.Processor.Latches;
        byte[] memory = [.. Enumerable.Range(0, 0x10000).Select(address => machine.Bus.Peek((ushort)address))];
        machine.Invoking(target => target.Restore(state)).Should().Throw<InvalidOperationException>()
            .WithMessage(change == "tape" ? "*Cassette*" : change == "insert" ? "*Drive 1*" : "*Drive 0*");

        machine.Processor.Registers.Should().Be(registers);
        machine.Processor.Latches.Should().Be(latches);
        Enumerable.Range(0, 0x10000).Select(address => machine.Bus.Peek((ushort)address)).Should().Equal(memory);
    }

    // A Model I running the active ROM, with a disk in drive 0 and a tape playing.
    private static Trs80Machine Active()
    {
        Trs80Machine machine = Trs80MachineTests.Create(new(), Trs80MachineTests.AssembleRom(ActiveRom));
        machine.Drives[0].Insert(Jv1(), "test", "JV1");
        byte[] tape = [.. Enumerable.Range(0, 64).Select(index => (byte)(index * 37))];
        machine.Cassette.Play(new CassetteImage(tape), "test");
        return machine;
    }

    // Runs on, hashing every cycle's bus activity, then takes all 64K, the frame and the registers.
    private static (ulong BusHash, byte[] Memory, byte[] Frame, Z80Registers Registers, ulong CycleCount, ulong Frames)
        Record(Trs80Machine machine)
    {
        ulong hash = 14695981039346656037;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            machine.StepCycle();
            ProcessorCycle last = machine.LastCycle;
            ulong activity = ((ulong)last.Address << 16) | ((ulong)last.Value << 8) | (ulong)last.Operation;
            hash = (hash ^ activity) * 1099511628211;
        }

        IMachine view = machine;
        byte[] memory = [.. Enumerable.Range(0, 0x10000).Select(address => view.Peek((ushort)address))];
        byte[] frame = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        machine.Bus.Video.Render(frame, scanned: true);
        return (
            hash,
            memory,
            frame,
            machine.Processor.Registers,
            machine.Processor.CycleCount,
            machine.Bus.Video.Frames);
    }

    // Ten sectors of 256 bytes on each of 35 tracks, each sector's bytes counting up from its number on the disk.
    private static FloppyDisk Jv1()
    {
        byte[] image = new byte[35 * 2560];
        for (int index = 0; index < image.Length; index++) { image[index] = (byte)((index / 256) + index); }
        return Jv1Format.Read(image);
    }
}
