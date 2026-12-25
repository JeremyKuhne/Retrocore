// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Types what loads and starts a program as the machine asks for it, by what the screen shows.
/// </summary>
/// <param name="script">What to type.</param>
/// <remarks>
///  <para>
///   A program that starts itself, as many games do, takes the screen and never comes back to the prompt, so nothing
///   more is typed; nor is it after an error, which stays on the screen.
///  </para>
/// </remarks>
internal sealed class LoadTyping(LoadScript script)
{
    // What a machine shows as its cursor, after its prompt.
    private static readonly char[] s_cursors = ['_', '\u2592', '\u2588', ' '];
    private const string Commodore = "READY.";

    // How many times the screen is looked at before a prompt that stays is answered again, a second or two in the window.
    private const int Patience = 20;
    private int _next;
    private bool _shown;
    private string[] _answeredAt = [];
    private int _waited;

    /// <summary>
    ///  Gets whether there is nothing more to type.
    /// </summary>
    internal bool Done => _next >= script.Steps.Count;

    /// <summary>
    ///  Gets what to type now.
    /// </summary>
    /// <param name="screen">The machine's screen, a line each row.</param>
    /// <returns>The text, with its RETURN, or null to wait.</returns>
    internal string? Next(string screen)
    {
        if (Done) { return null; }
        string[] lines =
        [
            .. screen.Split('\n')
                .Select(line => line.Trim().TrimEnd(s_cursors))
                .Where(line => line.Length != 0
                    && (script.Footer is not { } footer || !line.StartsWith(footer, StringComparison.Ordinal)))
        ];

        string last = lines.LastOrDefault() ?? "";
        LoadStep step = script.Steps[_next];
        bool waits = step.Waits(last);
        if (_next > 0)
        {
            LoadStep answered = script.Steps[_next - 1];

            // A Commodore keeps the command on its screen until the program takes it.
            bool shown = lines.Contains(answered.Text.TrimEnd());
            _shown |= shown;
            if (step.Prompt == Commodore && _shown && !shown) { return Stop(); }

            // Atari BASIC says ERROR- and a number, and reads the next line without a READY (Roms/AtariBasic/Devices.asm).
            if (last.StartsWith("ERROR-", StringComparison.Ordinal)) { return Stop(); }

            // The prompt that was answered shows, with nothing else new, until the answer does.
            if (step.Prompt == answered.Prompt && lines.SequenceEqual(_answeredAt)) { return null; }
            if (!waits)
            {
                return answered.Again && answered.Waits(last) && ++_waited % Patience == 0 ? answered.Text : null;
            }

            // The error is above the prompt, and above READY where that is another line.
            if (lines[^Math.Min(lines.Length, 3)..].Any(line => line.EndsWith("ERROR", StringComparison.OrdinalIgnoreCase)))
            {
                return Stop();
            }
        }

        if (!waits) { return null; }
        _next++;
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