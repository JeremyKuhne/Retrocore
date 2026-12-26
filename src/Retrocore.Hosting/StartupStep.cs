// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  One step of a startup script: what to wait for, then what to type. It waits for all that it names at once.
/// </summary>
/// <param name="Prompt">
///  The screen's last line when the machine waits for it, without its cursor and in any case; or several with <c>|</c>
///  between them. Null for a step that waits for no prompt.
/// </param>
/// <param name="Text">What to type, with its RETURN when it takes one; or null for a step that only waits.</param>
/// <param name="Starts">Whether the line only starts with the prompt.</param>
/// <param name="Again">
///  Whether to type it again while the prompt stays, as on a machine that shows it before it reads its keys.
/// </param>
internal sealed record StartupStep(string? Prompt, string? Text, bool Starts = false, bool Again = false)
{
    /// <summary>
    ///  Gets the text to wait for anywhere on the screen, in any case, or null.
    /// </summary>
    internal string? Screen { get; init; }

    /// <summary>
    ///  Gets the least time to wait, in seconds of the machine's own time since the step before.
    /// </summary>
    internal double Seconds { get; init; }

    /// <summary>
    ///  Gets the longest to wait, in the machine's own time, before the script gives up; or null to wait as long as it takes.
    /// </summary>
    internal double? Limit { get; init; }

    /// <summary>
    ///  Gets whether the machine is at the step's prompt.
    /// </summary>
    /// <param name="line">The screen's last line with text.</param>
    /// <returns>Whether it is, or true for a step that waits for no prompt.</returns>
    internal bool Waits(string line) => Prompt is null || Prompt.Split('|').Any(prompt => Starts
        ? line.StartsWith(prompt, StringComparison.OrdinalIgnoreCase)
        : line.Equals(prompt, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Says what the step waits for.
    /// </summary>
    /// <returns>The words, such as <c>the prompt READY.</c></returns>
    internal string Describe()
    {
        List<string> waits = [];
        if (Prompt is not null) { waits.Add($"the prompt {Prompt.Replace("|", " or ", StringComparison.Ordinal)}"); }
        if (Screen is not null) { waits.Add($"\"{Screen}\" on the screen"); }
        return waits.Count == 0 ? "its time" : string.Join(" and ", waits);
    }
}
