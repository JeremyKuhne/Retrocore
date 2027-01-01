// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Sol;

namespace Retrocore.Desktop;

/// <summary>
///  One physical key cap on the rendered Sol-20 or Sol-10 capacitive keyboard.
/// </summary>
/// <param name="Key">The <see cref="SolKey"/> value sent when clicked.</param>
/// <param name="Top">The upper legend (shifted or primary label).</param>
/// <param name="Bottom">The lower legend (unshifted label), or empty for single-legend keys.</param>
/// <param name="X">Left edge in view coordinates.</param>
/// <param name="Y">Top edge in view coordinates.</param>
/// <param name="Width">Key width in view coordinates.</param>
/// <param name="Height">Key height in view coordinates.</param>
/// <param name="HasLed">
///  Whether the cap includes an indicator LED (<c>SHIFT LOCK</c>, <c>UPPER CASE</c>, <c>LOCAL</c>).
/// </param>
/// <param name="Holdable">Whether right-click latches the key held down.</param>
/// <param name="Tone">The physical key cap color.</param>
internal sealed record SolKeyCap(
    SolKey Key,
    string Top,
    string Bottom,
    double X,
    double Y,
    double Width,
    double Height,
    bool HasLed = false,
    bool Holdable = false,
    SolKeyTone Tone = SolKeyTone.Grey)
{
    /// <summary>
    ///  Gets the accessible label for this key cap.
    /// </summary>
    internal string AccessibleName => Bottom.Length == 0 ? Top : $"{Bottom} / {Top}";
}
