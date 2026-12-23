// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  A tape's files in the order that they play, with when each starts and how long it takes.
/// </summary>
internal static class TapeListing
{
    /// <summary>
    ///  Gives a line for each file.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The lines, the first of which is the headings.</returns>
    internal static IReadOnlyList<string> Lines(ITapeVolume tape)
    {
        Dictionary<string, MediaFile> files = tape.List().ToDictionary(file => file.Path);
        List<string> lines = ["  Starts   Lasts  File"];
        foreach (TapePart part in tape.Parts)
        {
            MediaFile file = files[part.Path];
            string name = $"{file.Name,-10}{file.Type}";
            string problem = file.Problem is null ? "" : $"  ! {file.Problem}";
            lines.Add($"{Time(part.Start),8}{Time(part.Length),8}  {name}{problem}");
        }

        return lines;
    }

    /// <summary>
    ///  Gives a time in minutes and seconds.
    /// </summary>
    /// <param name="time">The time.</param>
    /// <returns>The time.</returns>
    internal static string Time(TimeSpan time) => $"{(int)time.TotalMinutes}:{time.Seconds:00}";
}
