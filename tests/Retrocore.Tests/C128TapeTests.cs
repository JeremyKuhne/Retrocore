// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The 128's Datasette, through each mode's kernal tape routines: the 8502's port senses the keys, runs the motor and
///  writes, and CIA 1's FLAG reads (the guide's chapter 16, <em>Mapping</em>'s <c>$01</c> and its CIA 1 entry).
/// </summary>
/// <remarks>
///  <para>
///   The C64 mode tests run on the 64's ROMs, the dumps or the SDK's build
///   (<see cref="C128MachineTests.SixtyFourRoms"/>); the C128 mode one on the 128's, the dumps or the SDK's builds.
///  </para>
/// </remarks>
[TestClass]
public class C128TapeTests
{
    private const string Program = "10 PRINT \"TAPE\";6*7\r";

    // About a minute of 1 MHz cycles, enough for a short program's two copies of header and data.
    private const ulong Minute = 60_000_000;

    /// <summary>
    ///  In C64 mode a program saved to tape loads back and runs, through the 64's kernal.
    /// </summary>
    [TestMethod]
    public void C64ModeSavesAndLoads()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        machine.Mmu.WriteIo(5, 0xF7);
        WaitForReady(machine);
        SaveAndLoad(machine);
    }

    /// <summary>
    ///  In C128 mode a program saved to tape loads back and runs, through the 128's kernal.
    /// </summary>
    [TestMethod]
    public void C128ModeSavesAndLoads()
    {
        C128Machine machine = C128MachineTests.ReadyMachine();
        SaveAndLoad(machine);
    }

    /// <summary>
    ///  The Datasette's keys reach the port's bit 4, low while PLAY is down (<em>Mapping</em>'s <c>$01</c>), and the
    ///  motor runs while bit 5 drives low, as the kernal's interrupt does while a key is down.
    /// </summary>
    [TestMethod]
    public void PortSensesTheKeysAndRunsTheMotor()
    {
        C128Machine machine = new(C128MachineTests.SixtyFourRoms());
        machine.Mmu.WriteIo(5, 0xF7);
        WaitForReady(machine);
        C128Bus bus = machine.Bus;
        bus.Cassette.Insert(new CommodoreTape(), "blank", "TAP");
        Assert.AreEqual(0x10, bus.Read(1) & 0x10, "No key is down.");
        Assert.IsFalse(bus.Cassette.Motor, "The kernal leaves the motor off.");

        bus.Cassette.Play();
        Assert.AreEqual(0, bus.Read(1) & 0x10, "PLAY is down.");
        machine.RunUntil(static m => m.Bus.Cassette.Motor, 200_000);
        Assert.IsTrue(bus.Cassette.Motor, "The kernal runs the motor while a key is down.");
        Assert.AreEqual(0, bus.Read(1) & 0x20);

        bus.Cassette.Stop();
        machine.RunUntil(static m => !m.Bus.Cassette.Motor, 200_000);
        Assert.IsFalse(bus.Cassette.Motor, "The kernal stops it once the keys are up.");
    }

    // Types the program, saves it as PROG onto a blank tape, then loads it back after NEW and runs it.
    private static void SaveAndLoad(C128Machine machine)
    {
        C128Bus bus = machine.Bus;
        CommodoreTape tape = new();
        bus.Cassette.Insert(tape, "blank", "TAP", changed: true);
        Type(machine, Program);
        bus.Cassette.Record();
        Type(machine, "SAVE \"PROG\"\r");
        WaitForReady(machine);
        bus.Cassette.Stop();
        Assert.IsTrue(tape.Pulses.Count > 0, "SAVE wrote the tape.");

        Type(machine, "NEW\r");
        bus.Cassette.Rewind();
        bus.Cassette.Play();
        Type(machine, "LOAD \"PROG\"\r");
        WaitForReady(machine);
        StringAssert.Contains(Screen(machine), "FOUND PROG");
        Type(machine, "RUN\r");
        Assert.IsTrue(machine.RunUntil(static m => Shows(m, "TAPE 42"), 2_000_000), Screen(machine));
    }

    /// <summary>
    ///  Types text through the keyboard's matrix, a key at a time, and waits for the typing to finish.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    internal static void Type(C128Machine machine, string text)
    {
        foreach (char c in text)
        {
            Assert.IsTrue(machine.Bus.Keyboard.Main.Type((byte)c), $"No key for {c}.");
        }

        Assert.IsTrue(machine.RunUntil(static m => !m.Bus.Keyboard.Main.IsTyping, 30_000_000), "Typing never ended.");
        machine.RunUntil(static _ => false, 500_000);
    }

    /// <summary>
    ///  Runs until <c>READY.</c> is the last line on the 40-column screen, as after a command finishes.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal static void WaitForReady(C128Machine machine)
    {
        bool ready = machine.RunUntil(static m => m.Cycles % 50_000 == 0 && AtReady(m), 3 * Minute);
        Assert.IsTrue(ready, Screen(machine));
    }

    private static bool AtReady(C128Machine machine)
    {
        string[] screen = machine.ReadTextScreen();
        int last = Array.FindLastIndex(screen, static line => line.Trim().Length != 0);
        return last >= 0 && screen[last].StartsWith("READY.", StringComparison.Ordinal);
    }

    private static bool Shows(C128Machine machine, string text) =>
        Screen(machine).Contains(text, StringComparison.Ordinal);

    /// <summary>
    ///  Gets the 40-column screen's text, a line to a row.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The text.</returns>
    internal static string Screen(C128Machine machine) => string.Join("\n", machine.ReadTextScreen());
}
