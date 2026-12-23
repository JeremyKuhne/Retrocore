// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Something to type once a machine asks for it.
/// </summary>
/// <param name="Prompt">
///  The screen's last line when the machine waits for it, without its cursor and in any case; or several with <c>|</c>
///  between them.
/// </param>
/// <param name="Text">What to type, with its RETURN when it takes one.</param>
/// <param name="Starts">Whether the line only starts with the prompt.</param>
/// <param name="Again">
///  Whether to type it again while the prompt stays, as on a machine that shows it before it reads its keys.
/// </param>
internal sealed record LoadStep(string Prompt, string Text, bool Starts = false, bool Again = false)
{
    /// <summary>
    ///  Gets whether the machine waits for this.
    /// </summary>
    /// <param name="line">The screen's last line with text.</param>
    /// <returns>Whether it does.</returns>
    internal bool Waits(string line) => Prompt.Split('|').Any(prompt => Starts
        ? line.StartsWith(prompt, StringComparison.OrdinalIgnoreCase)
        : line.Equals(prompt, StringComparison.OrdinalIgnoreCase));
}