// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Runs a startup script: types what loads and starts a program as the machine asks for it, by what the screen shows.
/// </summary>
/// <param name="script">What to type.</param>
/// <remarks>
///  <para>
///   A program that starts itself, as many games do, takes the screen and never comes back to the prompt, so nothing
///   more is typed; nor is it after an error, which stays on the screen.
///  </para>
/// </remarks>
internal sealed class StartupRun(StartupScript script)
{
    // What a machine shows as its cursor, after its prompt.
    private static readonly char[] s_cursors = ['_', '\u2592', '\u2588', ' '];

    // How many times the screen is looked at before a prompt that stays is answered again, about five seconds in the window.
    private const int Patience = 20;
    private int _next;
    private bool _shown;
    private string[] _answeredAt = [];
    private int _waited;

    // The machine's time when the script started, when the step before was done, and now, in seconds.
    private double _since;
    private double _now;
    private ulong? _ticks;

    /// <summary>
    ///  Gets whether there is nothing more to type.
    /// </summary>
    internal bool Done => _next >= script.Steps.Count;

    /// <summary>
    ///  Gets why the script gave up, or null.
    /// </summary>
    internal string? Failure { get; private set; }

    /// <summary>
    ///  Gets what the script waits for, or null when it is done.
    /// </summary>
    internal string? Waiting => Done ? null : script.Steps[_next].Describe();

    /// <summary>
    ///  How long the debugger leaves between looks at the machine, in seconds of its own time.
    /// </summary>
    internal const double Pace = 1.0 / 30;

    /// <summary>
    ///  Reads a machine's screen as its rows of text, or on a machine that has only a bitmap, such as a Spectrum or a CPC,
    ///  as they can be read from that.
    /// </summary>
    /// <param name="display">The display.</param>
    /// <returns>The rows, one a line; empty when the screen has no text that can be read.</returns>
    internal static string ScreenText(IDisplay display) => display.State()["rows"] is JsonArray rows
        ? string.Join('\n', rows.Select(row => row?.GetValue<string>() ?? ""))
        : string.Join('\n', display.ReadTextSurface("visibleText")?.Rows ?? []);

    /// <summary>
    ///  Gets what to type now into a machine that runs.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <param name="display">The display it is shown on.</param>
    /// <param name="typing">Whether keys typed before still wait to go in.</param>
    /// <returns>The text, with its RETURN, or null to wait.</returns>
    internal string? Next(IDebugTarget target, IDisplay display, bool typing)
    {
        // Added up, as a machine such as the Model 4 changes its clock.
        ulong ticks = target.MachineTicks;
        if (_ticks is { } before && ticks > before) { _now += (ticks - before) / target.MachineHertz; }
        _ticks = ticks;
        return Next(ScreenText(display), _now, typing);
    }

    /// <summary>
    ///  Gets what to type now.
    /// </summary>
    /// <param name="screen">The machine's screen, a line each row.</param>
    /// <param name="now">The machine's own time, in seconds since the script started.</param>
    /// <param name="typing">Whether keys typed before still wait to go in.</param>
    /// <returns>The text, with its RETURN, or null to wait.</returns>
    internal string? Next(string screen, double now = 0, bool typing = false)
    {
        if (Done) { return null; }
        StartupStep waiting = script.Steps[_next];
        string? text = Step(screen, now, typing);
        if (!Done && ReferenceEquals(script.Steps[_next], waiting) && now - _since >= waiting.Limit)
        {
            Failure = $"The startup script stopped at step {_next + 1}, which waited {waiting.Limit:0.#} seconds for {waiting.Describe()}.";
            _next = script.Steps.Count;
        }

        return text;
    }

    private string? Step(string screen, double now, bool typing)
    {
        string[] lines =
        [
            .. screen.Split('\n')
                .Select(line => line.Trim().TrimEnd(s_cursors))
                .Where(line => line.Length != 0
                    && (script.Footer is not { } footer || !line.StartsWith(footer, StringComparison.Ordinal)))
        ];

        string last = lines.LastOrDefault() ?? "";
        StartupStep step = script.Steps[_next];
        bool waits = step.Waits(last);
        if (_next > 0)
        {
            StartupStep answered = script.Steps[_next - 1];

            // A Commodore keeps the command on its screen until the program takes it.
            bool shown = answered.Text is { } typed && lines.Contains(typed.TrimEnd());
            _shown |= shown;
            if (script.EndsWhenTaken && _shown && !shown) { return Stop(); }

            // A step that waits for no prompt may be what answers an error.
            bool prompted = step.Prompt is not null;

            // Atari BASIC says ERROR- and a number, and reads the next line without a READY (Roms/AtariBasic/Devices.asm).
            if (prompted && last.StartsWith("ERROR-", StringComparison.Ordinal)) { return Stop(); }

            // The prompt that was answered shows, with nothing else new, until the answer does. Once it has, an answer that
            // clears the screen can leave it as it was.
            if (prompted && !_shown && answered.Text is not null && step.Prompt == answered.Prompt && lines.SequenceEqual(_answeredAt))
            {
                return null;
            }

            if (!waits)
            {
                return answered.Again && answered.Waits(last) && ++_waited % Patience == 0 ? answered.Text : null;
            }

            // The error is above the prompt, and above READY where that is another line.
            if (prompted && lines[^Math.Min(lines.Length, 3)..].Any(line =>
                line.EndsWith("ERROR", StringComparison.OrdinalIgnoreCase)))
            {
                return Stop();
            }
        }

        if (!waits
            || now - _since < step.Seconds
            || (step.Screen is { } wanted && !screen.Contains(wanted, StringComparison.OrdinalIgnoreCase))
            || (typing && step.Prompt is null))
        {
            return null;
        }

        _next++;
        _since = now;
        _shown = false;
        _answeredAt = lines;
        return step.Text;
    }

    private string? Stop()
    {
        _next = script.Steps.Count;
        return null;
    }
}