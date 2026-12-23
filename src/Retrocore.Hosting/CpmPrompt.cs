// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  Types a command at CP/M's prompt on a machine whose console is a serial terminal: the Altair and the IMSAI.
/// </summary>
internal static class CpmPrompt
{
    /// <summary>
    ///  Runs a machine until CP/M shows its prompt, <c>A&gt;</c> alone on the screen's last line in use, and types a
    ///  command and Return at it.
    /// </summary>
    /// <param name="terminal">The machine's terminal.</param>
    /// <param name="screen">Gets the lines on the machine's screen: the terminal's, or a video board's.</param>
    /// <param name="command">The command, such as a program's name.</param>
    /// <param name="seconds">The most of the machine's seconds to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each fiftieth of a second of machine time with the cycles run so far, to pace the boot, or null.
    /// </param>
    /// <param name="clockHertz">The machine's clock.</param>
    /// <param name="busy">
    ///  Gets whether the disk is in use, or null. The CCP shows its prompt before it reads each line of a <c>SUBMIT</c>
    ///  file, so on a disk whose CP/M starts with one, only a prompt with the disk idle for a second takes a command.
    /// </param>
    /// <param name="run">Runs the machine for a number of its cycles.</param>
    /// <exception cref="TimeoutException">CP/M did not show its prompt in time.</exception>
    internal static void Type(
        SerialTerminal terminal,
        Func<string[]> screen,
        string command,
        double seconds,
        Action<long>? pace,
        int clockHertz,
        Func<bool>? busy,
        Action<int> run)
    {
        long ran = 0;
        long most = (long)(seconds * clockHertz);
        int slice = clockHertz / 50;
        int settle = busy is null ? 0 : clockHertz;
        int idle = 0;
        while (true)
        {
            if (!IsShown(screen()) || (busy?.Invoke() ?? false)) { idle = 0; }
            else if (idle >= settle) { break; }
            else { idle += slice; }

            if (ran >= most)
            {
                throw new TimeoutException(
                    $"CP/M did not show its prompt within {seconds} seconds to type {command}; is a system disk in drive 0?");
            }

            run(slice);
            ran += slice;
            pace?.Invoke(ran);
        }

        foreach (char character in command) { terminal.Type((byte)character); }
        terminal.Type(13);
    }

    /// <summary>
    ///  Gets the lines on a terminal's screen.
    /// </summary>
    /// <param name="terminal">The terminal.</param>
    /// <returns>The lines.</returns>
    internal static string[] Lines(SerialTerminal terminal) =>
        [.. Enumerable.Range(0, SerialTerminal.Rows).Select(terminal.Line)];

    // Whether the last line with text on it is CP/M's prompt, A> and nothing after it.
    private static bool IsShown(string[] lines) =>
        lines.LastOrDefault(line => !string.IsNullOrWhiteSpace(line))?.TrimEnd() == "A>";
}
