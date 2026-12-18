// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The <c>displays</c> array of a frame from <see cref="IDebugTarget.DisplayState"/>: each display's <c>id</c>,
///  <c>name</c> and <c>kind</c>, and for every display after the main one, whose state is the frame's own, its
///  <see cref="IDisplay.State"/> and pixels.
/// </summary>
internal static class DisplayEntries
{
    /// <summary>
    ///  Makes the array, without pixels.
    /// </summary>
    /// <param name="displays">The machine's displays, the main one first.</param>
    /// <returns>A new array.</returns>
    internal static JsonArray Create(IReadOnlyList<IDisplay> displays)
    {
        JsonArray array = [];
        for (int index = 0; index < displays.Count; index++)
        {
            IDisplay display = displays[index];
            JsonObject entry = new()
            {
                ["id"] = display.Id,
                ["name"] = display.Name,
                ["kind"] = KindName(display.Kind)
            };

            if (index > 0)
            {
                foreach (KeyValuePair<string, JsonNode?> pair in display.State().ToArray())
                {
                    if (entry.ContainsKey(pair.Key))
                    {
                        continue;
                    }

                    JsonNode? value = pair.Value;
                    value?.Parent?.AsObject().Remove(pair.Key);
                    entry[pair.Key] = value;
                }
            }

            array.Add((JsonNode)entry);
        }

        return array;
    }

    /// <summary>
    ///  Adds, as base64 in each entry's <c>video</c> object, the pixels of every display after the main one whose
    ///  pixels <paramref name="changed"/> says to send; the main display's go in the frame's own <c>video</c>.
    /// </summary>
    /// <param name="frame">A frame with a <c>displays</c> array from <see cref="Create"/>.</param>
    /// <param name="displays">The same displays.</param>
    /// <param name="changed">Whether to send a display's pixels; null sends them all.</param>
    internal static void AddPixels(
        JsonObject frame,
        IReadOnlyList<IDisplay> displays,
        DisplayPixelsChanged? changed = null)
    {
        if (displays.Count < 2 || frame["displays"] is not JsonArray entries)
        {
            return;
        }

        for (int index = 1; index < displays.Count && index < entries.Count; index++)
        {
            if (entries[index]?["video"] is not JsonObject video)
            {
                continue;
            }

            ReadOnlySpan<byte> pixels = displays[index].Render();
            if (changed is null || changed(index, pixels))
            {
                video["pixels"] = Convert.ToBase64String(pixels);
            }
        }
    }

    // The kind's name in the frame.
    private static string KindName(DisplayKind kind) => kind switch
    {
        DisplayKind.Raster => "raster",
        DisplayKind.Lcd => "lcd",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "The display kind has no name in frames.")
    };
}
