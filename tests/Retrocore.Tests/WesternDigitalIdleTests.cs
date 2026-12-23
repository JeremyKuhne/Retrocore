// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Western Digital controller that counts its idle T-states and runs them only when something reads or changes
///  it, against <see cref="ReferenceWesternDigitalFloppyDiskController"/>, which ticks them one at a time: the same
///  random commands (but on a clock too slow to transfer at), selects, motor controls, index pulses, disk changes
///  and captures and restores of the state, with runs of T-states between, short and long enough for the disk to
///  turn many times and timed motors to stop.
/// </summary>
[TestClass]
public class WesternDigitalIdleTests
{
    /// <summary>
    ///  The lines the machines read every T-state, compared on every one, and the whole state, which settles the
    ///  idle T-states, compared now and then.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    /// <param name="clockHertz">The controller's clock.</param>
    /// <param name="wd179x">Whether it is a 179x.</param>
    /// <param name="eightInch">Whether its drives are 8-inch.</param>
    /// <param name="rpm">The disks' speed, or 0 for the drives' usual.</param>
    /// <param name="wired">Whether its index, ready and track 0 lines are wired, as all but the 810's are.</param>
    [TestMethod]
    [DataRow(1, 100_000, false, false, 6000, true)]
    [DataRow(2, 100_000, true, false, 6000, true)]
    [DataRow(3, 200_000, true, true, 0, true)]
    [DataRow(4, 50_000, false, false, 6000, false)]
    [DataRow(5, 100_000, true, false, 3000, true)]

    // A 1 kHz clock turns the disk in 10 or 20 T-states and shows the index for 4, so runs end at every point of a
    // turn.
    [DataRow(6, 1000, false, false, 6000, true)]
    [DataRow(7, 1000, true, false, 3000, true)]
    [DataRow(8, 1000, false, false, 6000, false)]
    public void IdleTStatesMatchTickingEveryOne(
        int seed,
        int clockHertz,
        bool wd179x,
        bool eightInch,
        int rpm,
        bool wired)
    {
        Random random = new(seed);
        bool slow = !wired;
        WesternDigitalFloppyDiskController lazy = new(clockHertz, wd179x, eightInch, rpm, wired, slow);
        ReferenceWesternDigitalFloppyDiskController reference = new(clockHertz, wd179x, eightInch, rpm, wired, slow);
        for (int drive = 0; drive < 2; drive++)
        {
            lazy.Insert(drive, Disk(drive));
            reference.Insert(drive, Disk(drive));
        }

        long ticks = 0;
        WesternDigitalFloppyDiskController.Snapshot? saved = null;
        ReferenceWesternDigitalFloppyDiskController.Snapshot? savedReference = null;
        for (int operation = 0; operation < 1500; operation++)
        {
            string done;
            if (random.Next(30) == 0)
            {
                // A state captured with idle T-states pending, or one restored over them, which they must not reach.
                if (saved is { } snapshot && savedReference is { } referenceSnapshot && random.Next(2) == 0)
                {
                    lazy.RestoreState(snapshot);
                    reference.RestoreState(referenceSnapshot);
                    done = "restore";
                }
                else
                {
                    saved = lazy.CaptureState();
                    savedReference = reference.CaptureState();
                    done = "capture";
                }
            }
            else
            {
                done = Operate(random, lazy, reference, commands: clockHertz >= 31_250);
            }

            int run = random.Next(10) switch
            {
                0 => random.Next(400_000),
                1 or 2 => random.Next(30_000),
                _ => random.Next(200)
            };

            for (int tick = 0; tick < run; tick++)
            {
                lazy.Tick();
                reference.Tick();
                ticks++;

                // Compared plainly, as a message for every T-state would cost more than the run.
                if (lazy.InterruptRequest != reference.InterruptRequest
                    || lazy.DataRequest != reference.DataRequest
                    || lazy.MotorOn != reference.MotorOn
                    || lazy.IsBusy != reference.IsBusy)
                {
                    string at = $"T-state {ticks}, {tick} after {done}";
                    lazy.InterruptRequest.Should().Be(reference.InterruptRequest, at);
                    lazy.DataRequest.Should().Be(reference.DataRequest, at);
                    lazy.MotorOn.Should().Be(reference.MotorOn, at);
                    lazy.IsBusy.Should().Be(reference.IsBusy, at);
                }
            }

            if (random.Next(4) == 0)
            {
                CompareState(lazy, reference, $"operation {operation}, {done}, at T-state {ticks}");
            }
        }

        CompareState(lazy, reference, "the end");
    }

    // Does one random thing to both: a command, a register access, a select, the motor, the index pulse or a disk. Too
    // slow a clock has no byte time for a command to transfer at, so it is given none.
    private static string Operate(
        Random random,
        WesternDigitalFloppyDiskController lazy,
        ReferenceWesternDigitalFloppyDiskController reference,
        bool commands)
    {
        int drive = random.Next(5) - 1;
        int side = random.Next(2);
        bool doubleDensity = random.Next(2) == 0;
        switch (random.Next(100))
        {
            case < 25 when commands:
                // Restore, seek, step, read and write sector, read address, read and write track, force interrupt.
                byte[] codes = [0x00, 0x13, 0x18, 0x40, 0x58, 0x60, 0x80, 0x88, 0xA0, 0xC0, 0xE0, 0xF0, 0xD0, 0xD8];
                byte command = (byte)(codes[random.Next(codes.Length)] | (random.Next(4) == 0 ? random.Next(4) : 0));
                lazy.Write(0, command);
                reference.Write(0, command);
                return $"command ${command:X2}";
            case < 35:
                int register = 1 + random.Next(3);
                byte value = (byte)random.Next(register == 1 ? 40 : register == 2 ? 20 : 256);
                lazy.Write(register, value);
                reference.Write(register, value);
                return $"write {register} = ${value:X2}";
            case < 55:
                int read = random.Next(4);
                lazy.Read(read).Should().Be(reference.Read(read), $"register {read}");
                return $"read {read}";
            case < 65:
                int peek = random.Next(4);
                lazy.Peek(peek).Should().Be(reference.Peek(peek), $"register {peek}");
                return $"peek {peek}";
            case < 77:
                bool motor = random.Next(3) != 0;
                lazy.Control(drive, side, motor, doubleDensity);
                reference.Control(drive, side, motor, doubleDensity);
                return $"control drive {drive} motor {motor}";
            case < 87:
                lazy.SelectTimed(drive, side, doubleDensity);
                reference.SelectTimed(drive, side, doubleDensity);
                return $"select drive {drive}";
            case < 95:
                bool index = !reference.IndexPulse;
                lazy.IndexPulse = index;
                reference.IndexPulse = index;
                return $"index pulse {index}";
            default:
                int slot = random.Next(4);
                bool empty = random.Next(3) == 0;
                lazy.Insert(slot, empty ? null : Disk(slot));
                reference.Insert(slot, empty ? null : Disk(slot));
                return $"disk in drive {slot}: {!empty}";
        }
    }

    // A small disk with numbered sectors on its first cylinders, in both densities on both sides.
    private static FloppyDisk Disk(int seed)
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 4; cylinder++)
        {
            for (int side = 0; side < 2; side++)
            {
                for (int sector = 0; sector < 5; sector++)
                {
                    byte[] data = new byte[128];
                    data.AsSpan().Fill((byte)(seed + cylinder + sector));
                    bool doubleDensity = (sector & 1) != 0;
                    disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)sector, data, doubleDensity));
                }
            }
        }

        return disk;
    }

    private static object? Plain(object? value) => value is Enum ? Convert.ToInt64(value) : value;

    private static void CompareState(
        WesternDigitalFloppyDiskController lazy,
        ReferenceWesternDigitalFloppyDiskController reference,
        string after)
    {
        object mine = lazy.CaptureState().State;
        object theirs = reference.CaptureState().State;
        foreach (FieldInfo field in mine.GetType().GetFields(BindingFlags.Public | BindingFlags.Instance))
        {
            // The reference predates the drives' disk change latch, the track 0 line of a sensor outside, the WD1772 and
            // weakly recorded data.
            if (field.Name is "Cylinders"
                or "DoorsOpened"
                or "TrackZeroLine"
                or "MotorPulses"
                or "SpunUp"
                or "InterruptLatched"
                or "Noise")
            {
                continue;
            }

            // The two classes' phases are enums of their own, so they are compared by value.
            object? expected = Plain(theirs.GetType().GetField(field.Name)?.GetValue(theirs));
            Plain(field.GetValue(mine)).Should().Be(expected, $"{field.Name} after {after}");
        }

        for (int drive = 0; drive < WesternDigitalFloppyDiskController.DriveCount; drive++)
        {
            lazy.Cylinder(drive).Should().Be(reference.Cylinder(drive), $"drive {drive}'s cylinder after {after}");
        }
    }
}
