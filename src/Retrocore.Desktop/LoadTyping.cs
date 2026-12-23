// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Types a Commodore's load command once its BASIC is ready, then <c>RUN</c> once the program has loaded, by what the
///  screen shows, as docs/C64.md has a person do it.
/// </summary>
/// <param name="command">The command, such as <c>LOAD"*",8,1</c>.</param>
/// <remarks>
///  <para>
///   A program that starts itself, as many games do, takes the screen and never comes back to <c>READY.</c>, so nothing
///   more is typed; nor is it after an error, which stays on the screen.
///  </para>
/// </remarks>
internal sealed class LoadTyping(string command)
{
    private const string Ready = "READY.";
    private bool _typed;
    private bool _seen;

    /// <summary>
    ///  Gets the command it types.
    /// </summary>
    internal string Command => command;

    /// <summary>
    ///  Gets whether there is nothing more to type.
    /// </summary>
    internal bool Done { get; private set; }

    /// <summary>
    ///  Gets what to type now.
    /// </summary>
    /// <param name="screen">The machine's screen, a line each row.</param>
    /// <returns>The text, with its RETURN, or null to wait.</returns>
    internal string? Next(string screen)
    {
        if (Done) { return null; }
        string[] lines = [.. screen.Split('\n').Select(line => line.Trim()).Where(line => line.Length != 0)];
        bool ready = lines.LastOrDefault() == Ready;
        if (!_typed)
        {
            if (!ready) { return null; }
            _typed = true;
            return command + "\n";
        }

        int at = Array.FindLastIndex(lines, line => line == command);
        if (at < 0)
        {
            // Typed but not on the screen yet; or gone from it, as the program took the screen.
            Done = _seen;
            return null;
        }

        _seen = true;
        if (!ready || at == lines.Length - 1) { return null; }
        Done = true;
        return lines[at..].Any(line => line.EndsWith("ERROR", StringComparison.Ordinal)) ? null : "RUN\n";
    }
}
