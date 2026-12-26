// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  Starts a machine without a window, types its startup script, runs it for a while, and gives back what its screen
///  shows.
/// </summary>
/// <param name="Problem">Why the machine or its script stopped, or null when both went well.</param>
/// <param name="Screen">The text on the screen, a row a line; empty when it has none that can be read.</param>
/// <param name="Picture">The screen as a PNG file, or null when the machine shows no picture.</param>
/// <param name="Seconds">How long it ran, in the machine's own time.</param>
/// <param name="Typed">What was typed, in order.</param>
internal sealed record HeadlessRun(string? Problem, string Screen, byte[]? Picture, double Seconds, IReadOnlyList<string> Typed)
{
    // Between looks at the clock and the typing, short enough for the fastest pace of keys.
    private const int BatchCycles = 4096;

    /// <summary>
    ///  Runs a machine, as fast as it can.
    /// </summary>
    /// <param name="configuration">
    ///  Its launch configuration. A disk that is written directly is changed, so give it copies.
    /// </param>
    /// <param name="script">What to type, or null for nothing.</param>
    /// <param name="after">How long to run once the script is done, in seconds of the machine's own time.</param>
    /// <param name="limit">The longest for the script to take, likewise.</param>
    /// <returns>What came of it.</returns>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    /// <exception cref="IOException">An image or a ROM cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">An image or a ROM cannot be read.</exception>
    /// <exception cref="InvalidDataException">An image cannot be understood.</exception>
    internal static HeadlessRun Run(JsonObject configuration, StartupScript? script, double after, double limit)
    {
        IDebugTarget target = OffMachine.Build(configuration);
        using IDisposable? held = target as IDisposable;
        MediaSpeedPolicy media = new(target);
        media.Set(tape: true, MediaSpeedPolicy.LaunchMode(configuration, tape: true) ?? MediaSpeed.Fast);
        List<string> typed = [];
        IDisplay display = target.StartDisplay;
        StartupRun? startup = script is null ? null : new(script);
        Queue<int> keys = new();
        ulong last = target.MachineTicks;
        ulong due = 0;
        double now = 0;
        double look = 0;
        double end = startup is null ? after : double.MaxValue;
        string? problem = null;
        try
        {
            while (now < end)
            {
                if (startup is not null && now >= look)
                {
                    look = now + StartupRun.Pace;
                    if (startup.Next(target, display, typing: keys.Count != 0) is { } text)
                    {
                        typed.Add(text);
                        foreach (int code in TypedText.Codes(target, text, out _)) { keys.Enqueue(code); }
                    }

                    if (startup.Done)
                    {
                        problem = startup.Failure;
                        startup = null;
                        if (problem is not null) { break; }
                    }
                    else if (now >= limit)
                    {
                        problem = $"The startup script was not done in {limit:0.#} seconds: it waits for {startup.Waiting}.";
                        break;
                    }
                }

                if (keys.Count != 0 && target.MachineTicks >= due) { due = Type(target, keys.Dequeue()); }
                if (startup is null && keys.Count == 0 && end == double.MaxValue) { end = now + after; }
                media.RunWithinMachineTicks((ulong)(target.MachineHertz * StartupRun.Pace), BatchCycles, allowSkip: keys.Count == 0);

                // Added up, as a machine such as the Model 4 changes its clock.
                now += (target.MachineTicks - last) / target.MachineHertz;
                last = target.MachineTicks;
            }
        }
        catch (InvalidOperationException exception)
        {
            // The CPU stopped, as a jammed 6502 does.
            problem = $"The machine stopped: {exception.Message}";
        }

        ReadOnlySpan<byte> pixels = display.Render();
        (int width, int height) = display.Size;
        return new(
            problem,
            StartupRun.ScreenText(display),
            width > 0 && height > 0 && pixels.Length >= width * height * 4 ? PngImage.WriteColors(pixels, width, height) : null,
            now,
            typed);
    }

    // Types a key, and gets when the next can be, as Desktop paces those it pastes: at the machine's own pace, or 30 keys
    // a second and a quarter second for each line.
    private static ulong Type(IDebugTarget target, int code)
    {
        target.Input.Key(code);
        double clock = target.MachineHertz;
        (double key, double line) = target.Input.TypingPace is { } pace
            ? (pace.Key * clock / target.ClockHertz, pace.Line * clock / target.ClockHertz)
            : (clock / 30, clock / 4);

        return target.MachineTicks + (ulong)(code == '\r' ? line : key);
    }
}
