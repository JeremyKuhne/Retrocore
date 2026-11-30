// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Touki;

namespace Retrocore.Perf;

/// <summary>
///  A machine under measurement: built as a launch builds it (from the SDK's ROM sources, unless it needs dumps or a
///  ROM variable names some), booted from power-on to its prompt, and stepped either untracked (the timed path) or
///  as the debugger steps it.
/// </summary>
internal abstract class MachineLoop : DisposableBase
{
    /// <summary>
    ///  The emulated seconds a machine runs after its last boot key unless its case says otherwise, long enough for
    ///  those that boot from ROM to show their prompts.
    /// </summary>
    internal const int SettleSeconds = 6;

    // The emulated seconds between boot keys, so each question is on the screen before its answer.
    private const int SecondsPerKey = 2;

    // The emulated seconds between the keys of text typed at a prompt, as quickly as a fast typist.
    private const double SecondsPerTypedKey = 0.1;

    /// <summary>
    ///  Gets the cycles counted since power-on.
    /// </summary>
    internal abstract ulong CycleCount { get; }

    /// <summary>
    ///  Gets the CPU clock, in cycles a second.
    /// </summary>
    internal abstract int ClockHertz { get; }

    /// <summary>
    ///  Takes steps without the debugger's tracking, the path measured: each a CPU cycle, which some machines count
    ///  as more than one.
    /// </summary>
    /// <param name="cycles">The steps.</param>
    internal abstract void Run(int cycles);

    /// <summary>
    ///  Takes one step as the debugger does, for the comparison with <see cref="Run"/>.
    /// </summary>
    internal abstract void Step();

    /// <summary>
    ///  Presses a key.
    /// </summary>
    /// <param name="key">The key's character.</param>
    internal abstract void Key(char key);

    /// <summary>
    ///  Gets the screen's text, a string a row.
    /// </summary>
    /// <returns>The rows.</returns>
    internal abstract string[] Rows();

    /// <summary>
    ///  Reads the CPU's address space without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal abstract byte Peek(ushort address);

    /// <summary>
    ///  Writes a byte of the CPU's address space, as the debugger does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal virtual void Poke(ushort address, byte value) =>
        throw new NotSupportedException("This machine's benchmark cannot change its memory.");

    /// <summary>
    ///  Gets whether a disk drive reports itself busy now: reading, writing or seeking, or its motor running.
    /// </summary>
    internal virtual bool DiskBusy => false;

    /// <summary>
    ///  Renders the picture.
    /// </summary>
    /// <returns>The RGBA pixels.</returns>
    internal abstract byte[] Picture();

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
    }

    /// <summary>
    ///  Boots the machine: runs the case's lead, then <see cref="SecondsPerKey"/> before each boot key, then types
    ///  the case's text at its prompt, then runs the case's settling time.
    /// </summary>
    /// <param name="machine">The keys the boot asks for, and what to change once it is at its prompt.</param>
    /// <param name="stepped">Whether to step as the debugger does rather than run untracked.</param>
    internal void Boot(MachineLoopCase machine, bool stepped)
    {
        double second = machine.Lead;
        foreach (char key in machine.Keys)
        {
            second += SecondsPerKey;
            RunTo((ulong)(second * ClockHertz), stepped);
            Key(key);
        }

        // Each piece of text follows the last once it has had time to act, as a command that loads BASIC needs.
        foreach (string text in machine.Typed)
        {
            second += machine.TypedPause;
            foreach (char key in text)
            {
                second += SecondsPerTypedKey;
                RunTo((ulong)(second * ClockHertz), stepped);
                Key(key);
            }
        }

        RunTo((ulong)((second + machine.Settle) * ClockHertz), stepped);
        foreach ((ushort address, byte value) in machine.Pokes) { Poke(address, value); }
    }

    /// <summary>
    ///  Gets whether a row of the screen, without its surrounding spaces, starts with the prompt.
    /// </summary>
    /// <param name="prompt">The prompt, such as <c>READY</c>.</param>
    /// <returns>Whether it is shown.</returns>
    internal bool Shows(string prompt) => Rows().Any(row => row.Trim().StartsWith(prompt, StringComparison.Ordinal));

    /// <summary>
    ///  Gets whether the prompt shows within about the next five emulated seconds, running until it does: a program
    ///  that keeps a drive busy shows its output only now and then, as the screen clears or scrolls.
    /// </summary>
    /// <param name="prompt">The prompt, or what the program shows.</param>
    /// <returns>Whether it showed.</returns>
    internal bool ShowsWithin(string prompt)
    {
        // About five emulated seconds, looked at every fiftieth: a slow drive's listing can clear the screen for
        // seconds.
        int step = Math.Max(1, ClockHertz / 50);
        for (int look = 0; look < 250; look++)
        {
            if (Shows(prompt)) { return true; }
            Run(step);
        }

        return Shows(prompt);
    }

    /// <summary>
    ///  Gets whether a disk drive reports itself busy within the next two million cycles, looked at every 5,000.
    /// </summary>
    /// <returns>Whether one did.</returns>
    internal bool DiskBusyWithin()
    {
        for (int look = 0; look < 400; look++)
        {
            if (DiskBusy) { return true; }
            Run(5_000);
        }

        return DiskBusy;
    }

    /// <summary>
    ///  Gets a fingerprint of the whole machine as the CPU sees it: the cycle count, all 64K and the picture.
    /// </summary>
    /// <returns>The fingerprint.</returns>
    internal string Fingerprint()
    {
        byte[] memory = new byte[0x10000];
        for (int address = 0; address < memory.Length; address++) { memory[address] = Peek((ushort)address); }
        return FormattableString.Invariant(
            $"cycle {CycleCount}, memory {Convert.ToHexString(SHA256.HashData(memory))[..16]}, picture {Convert.ToHexString(SHA256.HashData(Picture()))[..16]}");
    }

    // Runs or steps to the first step that reaches the cycle, so both ways end on the same step. A step can count
    // more than one cycle (the BBC's, stretched for a 1 MHz device), so a call of many steps could pass the cycle.
    // No machine's step counts more than three, so a run of 10,000 steps, taken only while more than 40,000 cycles
    // are left, ends at least 10,000 short; the rest is run a step at a time.
    private void RunTo(ulong cycle, bool stepped)
    {
        while (CycleCount < cycle)
        {
            if (stepped) { Step(); }
            else { Run(cycle - CycleCount > 40_000 ? 10_000 : 1); }
        }
    }
}
