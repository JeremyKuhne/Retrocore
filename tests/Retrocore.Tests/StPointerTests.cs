// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  <c>atarist/mouse</c> with a place brings TOS's pointer to it, from wherever it was.
/// </summary>
[TestClass]
public sealed class StPointerTests
{
    /// <summary>
    ///  Each version's pointer reaches every edge however the host's came over the picture, and its place after a quick
    ///  sweep, back and forth.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    /// <param name="version">Its version.</param>
    /// <param name="place">Where it has GCURX.</param>
    /// <param name="seconds">When its desktop is up.</param>
    [TestMethod]
    [DataRow("tos100.bin", "1.00", 0x26E0, 8)]
    [DataRow("tos102.bin", "1.02", 0x2740, 10)]
    [DataRow("tos104.bin", "1.04", 0x2882, 8)]
    [DataRow("tos162.bin", "1.62", 0x28C2, 18)]
    [DataRow("tos206.bin", "2.06", 0x26AA, 12)]
    [DataRow("tos205", "2.05", 0x2476, 12)]
    public void PointerReachesTheHosts(string tos, string version, int place, int seconds)
    {
        StModel model = version switch { "1.62" => StModel.Ste, "2.05" or "2.06" => StModel.MegaSte, _ => StModel.St };
        StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Monochrome, model: model);
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");

        // A key ends the wait of TOS 2 for a hard disk.
        if (model == StModel.MegaSte)
        {
            machine.RunTo(2 * StMachine.ClocksPerSecond);
            machine.Bus.Keyboard.Type((byte)' ');
        }

        Follow(machine, version, place, seconds, dot: (1, 1), origin: (0, 0), last: (639, 399));
    }

    /// <summary>
    ///  In color the places count from the border's edge, and low resolution's dots are two of the picture's each way.
    /// </summary>
    [TestMethod]
    public void PointerReachesTheHostsInColor()
    {
        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Color);
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");
        Follow(machine, "1.04", place: 0x2882, seconds: 8, dot: (2, 2), origin: (96, 76), last: (319, 199));
    }

    /// <summary>
    ///  A program that keeps something else where TOS has its pointer gets the host's movements alone.
    /// </summary>
    [TestMethod]
    public void WhatIsNoPlaceOnTheScreenIsNotFollowed()
    {
        string folder = StDebugTargetTests.RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });
            StMachine machine = target.Machine;
            machine.RunTo(StMachine.ClocksPerSecond);
            machine.Bus.TryPoke(0x2882, 0x4E).Should().BeTrue();
            target.Requests["atarist/mouse"](new() { ["dx"] = 6, ["dy"] = 2, ["x"] = 400, ["y"] = 300 });
            (machine.Bus.Keyboard.PendingRight, machine.Bus.Keyboard.PendingDown).Should().Be((3, 1));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static void Follow(
        StMachine machine,
        string version,
        int place,
        int seconds,
        (int X, int Y) dot,
        (int X, int Y) origin,
        (int X, int Y) last)
    {
        StDebugTarget target = new(machine, version, machine.Bus.Shifter.Height == 400 ? StMonitor.Monochrome : StMonitor.Color);
        ulong now = (ulong)seconds * StMachine.ClocksPerSecond;
        machine.RunTo(now);

        // The pointer comes in near the top, far from TOS's, and goes up and out.
        To(100, 20);
        To(100, 0);
        Settle(100, 0);

        // It comes in again elsewhere, as past a pane, and leaves by opposite corners.
        To(last.X - 10, last.Y - 10);
        To(last.X + 500, last.Y + 500);
        Settle(last.X, last.Y);
        To(-500, -500);
        Settle(x: 0, y: 0);

        // It turns back at an edge before TOS's pointer got there.
        To(100, 100);
        Settle(100, 100);
        To(100, 0);
        Wait(milliseconds: 50);
        To(100, 50);
        Wait(milliseconds: 300);
        Pointer().Y.Should().BeInRange(48, 52);

        // It goes away and back at once, and comes in elsewhere.
        Settle(100, 100);
        Wait(milliseconds: 100);
        To(150, 100);
        Wait(milliseconds: 60);
        To(100, 100);
        Settle(x: 40, y: 60);

        // Back and forth, which drops a step at each turn.
        for (int move = 0; move < 40; move++)
        {
            To(100 + (move % 2 * 30), 100 + (move % 3 * 20));
            Wait(milliseconds: 8);
        }

        Settle(120, 90);

        // TOS can miss a report while it reads its disk, so the next move after a pause makes up for it, but for the step
        // that a turn drops.
        void Settle(int x, int y)
        {
            Wait(milliseconds: 1000);
            To(x, y);
            Wait(milliseconds: 200);
            Pointer().X.Should().BeInRange(x - 1, x + 1);
            Pointer().Y.Should().BeInRange(y - 1, y + 1);
        }

        void To(int x, int y) => target.Requests["atarist/mouse"](new()
        {
            ["dx"] = 0,
            ["dy"] = 0,
            ["x"] = origin.X + (x * dot.X),
            ["y"] = origin.Y + (y * dot.Y)
        });

        void Wait(int milliseconds)
        {
            now += (ulong)milliseconds * StMachine.ClocksPerSecond / 1000;
            machine.RunTo(now);
        }

        (int X, int Y) Pointer() => (Word(place), Word(place + 2));
        int Word(int address) => (machine.Peek((uint)address) << 8) | machine.Peek((uint)address + 1);
    }

    /// <summary>
    ///  Where TOS's pointer doesn't follow the mouse, as in a program that reads it itself, the host's movements go to the
    ///  mouse alone, not the way to the place again and again.
    /// </summary>
    [TestMethod]
    public void AProgramsMouseGetsTheMovementsAlone()
    {
        string folder = StDebugTargetTests.RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });
            StKeyboard keyboard = target.Machine.Bus.Keyboard;
            Move();
            for (int pause = 0; pause < 2; pause++)
            {
                target.Machine.RunTo(target.Machine.Clock + (2 * StMachine.ClocksPerSecond));
                (keyboard.PendingRight, keyboard.PendingDown).Should().Be((0, 0));
                Move();
                (keyboard.PendingRight, keyboard.PendingDown).Should().Be((3, 1), "TOS's pointer never moved");
            }

            void Move() => target.Requests["atarist/mouse"](new() { ["dx"] = 6, ["dy"] = 2, ["x"] = 400, ["y"] = 300 });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
