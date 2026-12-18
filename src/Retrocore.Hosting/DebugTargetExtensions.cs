// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What the debugger reads from a target's parts.
/// </summary>
internal static class DebugTargetExtensions
{
    /// <param name="target">The target.</param>
    extension(IDebugTarget target)
    {
        /// <summary>
        ///  Gets the target's banks: its <see cref="IDebugTarget.AddressSpaces"/> that are storage memory references
        ///  name directly, such as the IIe's auxiliary RAM, in order; none on a machine whose addresses each have one
        ///  home.
        /// </summary>
        /// <remarks>
        ///  <para>
        ///   A target built on <see cref="DebugTargetBase"/> returns its <see cref="DebugTargetBase.Banks"/> list
        ///   itself, the banks its address spaces list, so the memory map, which asks at every byte, makes no copy.
        ///  </para>
        /// </remarks>
        public IReadOnlyList<DebugMemoryBank> Banks => target is DebugTargetBase based
            ? based.Banks
            : [.. target.AddressSpaces.Skip(1).OfType<DebugMemoryBank>()];

        /// <summary>
        ///  Gets the target's main display, the first of its <see cref="IDebugTarget.Displays"/>.
        /// </summary>
        public IDisplay MainDisplay => target.Displays[0];

        /// <summary>
        ///  Gets the target's main sound output, the first of its <see cref="IDebugTarget.Audio"/>.
        /// </summary>
        public IAudioOutput MainAudio => target.Audio[0];

        /// <summary>
        ///  Adds the pixels of each display after the main one to its entry in a frame's <c>displays</c>, as base64
        ///  in its <c>video</c> object's <c>pixels</c>; the main display's go in the frame's own <c>video</c>.
        /// </summary>
        /// <param name="frame">A frame from <see cref="IDebugTarget.DisplayState"/>.</param>
        public void AddOtherDisplaysPixels(JsonObject frame)
        {
            IReadOnlyList<IDisplay> displays = target.Displays;
            if (displays.Count < 2 || frame["displays"] is not JsonArray entries)
            {
                return;
            }

            for (int index = 1; index < displays.Count && index < entries.Count; index++)
            {
                if (entries[index]?["video"] is JsonObject video)
                {
                    video["pixels"] = Convert.ToBase64String(displays[index].Render());
                }
            }
        }
    }
}
