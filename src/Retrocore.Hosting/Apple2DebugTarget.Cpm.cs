// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting;

internal sealed partial class Apple2DebugTarget
{
    /// <summary>
    ///  Runs the machine until the SoftCard's CP/M shows its prompt, <c>A&gt;</c> alone on the screen's last row in
    ///  use, and types a command and Return at it.
    /// </summary>
    /// <param name="command">The command, such as a program's name.</param>
    /// <param name="seconds">The most of the machine's seconds to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each fiftieth of a second of machine time with the cycles run so far, to pace the boot, or null.
    /// </param>
    /// <exception cref="TimeoutException">
    ///  CP/M did not show its prompt in time; the message gives the screen.
    /// </exception>
    internal void TypeAtCpmPrompt(string command, double seconds, Action<long>? pace = null)
    {
        // The machine's time is counted in the cycles run, as the 6502's own count stands still while the Z80 has the
        // bus.
        ulong step = (ulong)ClockHertz / 50;
        ulong end = (ulong)(seconds * ClockHertz);
        ulong ran = 0;
        while (!AtCpmPrompt())
        {
            if (ran >= end)
            {
                throw new TimeoutException(
                    $"CP/M did not show its prompt within {seconds} seconds to type {command}; the disk did not boot, or the machine stopped at an error. The screen shows: {string.Join(" | ", Rows().Where(row => row.Length != 0))}");
            }

            _machine.Run(step);
            ran += step;
            pace?.Invoke((long)ran);
        }

        foreach (char character in command) { _machine.Bus.QueueKey((byte)character); }
        _machine.Bus.QueueKey(13);
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // Whether the text screen's last row with text on it is CP/M's prompt, A> and nothing after it.
    private bool AtCpmPrompt() => Rows().LastOrDefault(row => row.Length != 0) == "A>";

    /// <summary>
    ///  Gets the rows of the text screen, or of the Videoterm while the monitor shows it, which CP/M uses for its console.
    /// </summary>
    /// <returns>The rows, their trailing spaces left out.</returns>
    internal List<string> Rows()
    {
        if (ShownVideoterm is { } videoterm) { return [.. VideotermRows(videoterm).Select(row => row.TrimEnd())]; }
        int columns = (_machine.Bus.Switches & Apple2Switches.Column80) != 0 ? 80 : 40;
        return [.. Enumerable.Range(0, 24).Select(row => TextRow(row, columns).TrimEnd())];
    }
}
