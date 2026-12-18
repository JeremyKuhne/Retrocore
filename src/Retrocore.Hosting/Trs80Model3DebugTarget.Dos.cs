// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model3DebugTarget
{
    /// <summary>
    ///  The date a launch gives a DOS that asks for one, as its tests give it: one every DOS here takes.
    /// </summary>
    internal const string DosDate = "11/14/86";

    /// <summary>
    ///  Gets drive 0, which the DOS boots, or null when the machine has no disk controller.
    /// </summary>
    internal FloppyDrive? BootDrive => _machine.Bus.HasDiskController ? _machine.Drives[0] : null;

    /// <summary>
    ///  Runs the machine as its DOS boots from drive 0, answering the DOS's questions as a user would, and at its
    ///  prompt types a command and Return.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The DOSes ask the date (<c>Date ?</c>), which gets <see cref="DosDate"/>, and TRSDOS 6 and LS-DOS the time
    ///   (<c>Time ?</c>), which gets Return, before their prompt shows <c>Ready</c>: <c>LDOS Ready</c>,
    ///   <c>TRSDOS Ready</c> or <c>LS-DOS Ready</c>. The screen is read from the video RAM, as the Model 4's 80
    ///   columns are not in the address space the Z80 sees under TRSDOS 6. Each answer waits half a second of the
    ///   machine's time after its prompt shows, as TRSDOS 6 clears keys typed ahead of its line input. The machine's
    ///   time is its devices', which a T-state at the Model 4's fast clock, as TRSDOS 6 runs it, takes half of.
    ///  </para>
    ///  <para>
    ///   CP/M on the Model 4 asks nothing: its prompt is <c>A&gt;</c> alone on the last row in use, once it has listed
    ///   the disk.
    ///  </para>
    /// </remarks>
    /// <param name="command">The command, such as a program's name.</param>
    /// <param name="seconds">The most of the machine's seconds to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each step with the machine's time so far, as T-states of its normal clock,
    ///  <see cref="Trs80Model3Timing.ClockHertz"/>, to pace the boot; or null.
    /// </param>
    /// <param name="cpm">Whether the DOS is CP/M, whose prompt is <c>A&gt;</c>.</param>
    /// <returns>The machine's seconds the boot took.</returns>
    /// <exception cref="TimeoutException">The prompt did not show in time.</exception>
    internal double TypeAtDosPrompt(string command, double seconds, Action<long>? pace = null, bool cpm = false)
    {
        const int Step = Trs80Model3Timing.ClockHertz / 50;
        double elapsed = 0;
        bool dated = false;
        bool timed = false;

        // When each prompt began to show, or null while it does not.
        double? ready = null;
        double? date = null;
        double? time = null;

        // Whether a prompt has shown for a while: TRSDOS 6 clears the keys typed ahead as its line input starts, so
        // the keys wait half a second of the machine's time after the prompt shows, and begin again if it goes.
        bool Settled(ref double? shown, bool showing)
        {
            if (!showing)
            {
                shown = null;
                return false;
            }

            shown ??= elapsed;
            return elapsed - shown.Value >= 0.5;
        }

        while (true)
        {
            string screen = DosScreen();
            bool prompt = cpm ? CpmPrompt(screen) : screen.Contains("Ready", StringComparison.Ordinal);
            if (Settled(ref ready, prompt)) { break; }
            if (cpm)
            {
                // CP/M asks nothing.
            }
            else if (!dated && Settled(ref date, screen.Contains("Date", StringComparison.Ordinal)))
            {
                Type(DosDate + "\r");
                dated = true;
            }
            else if (dated && !timed && Settled(ref time, screen.Contains("Time", StringComparison.Ordinal)))
            {
                Type("\r");
                timed = true;
            }

            if (elapsed >= seconds)
            {
                throw new TimeoutException(
                    $"{(cpm ? "CP/M" : "the DOS")} did not show its prompt within {seconds} seconds to type {command}; is a system disk in drive 0?");
            }

            // A step's T-states at the fast clock take half the devices' time.
            double share = _machine.Bus.Fast ? 0.5 : 1;
            _machine.Run(Step);
            elapsed += share * Step / Trs80Model3Timing.ClockHertz;
            pace?.Invoke((long)(elapsed * Trs80Model3Timing.ClockHertz));
        }

        Type(command + "\r");
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
        return elapsed;
    }

    /// <summary>
    ///  Gets the screen's text from the video RAM, in the mode the machine shows: 64 by 16, or the Model 4's 80 by 24.
    /// </summary>
    /// <returns>The characters, row after row, each in its low 7 bits.</returns>
    internal string DosScreen()
    {
        Trs80Model3Video video = _machine.Bus.Video;
        int cells = (video.Eighty ? 80 : 64) * video.Rows;
        return new([.. Enumerable.Range(0, cells).Select(cell => (char)(video.Read(cell) & 0x7F))]);
    }

    // Whether the screen's last row with text on it is CP/M's prompt, A> and nothing after it, as a command typed at
    // an earlier prompt is not.
    private bool CpmPrompt(string screen)
    {
        int columns = _machine.Bus.Video.Eighty ? 80 : 64;
        for (int row = (screen.Length / columns) - 1; row >= 0; row--)
        {
            string line = screen.Substring(row * columns, columns).TrimEnd();
            if (line.Length != 0) { return line == "A>"; }
        }

        return false;
    }

    // Types keys as the keyboard would take them, an uppercase letter with shift.
    private void Type(string keys)
    {
        foreach (char key in keys) { _machine.Bus.Keyboard.Type((byte)key); }
    }
}
