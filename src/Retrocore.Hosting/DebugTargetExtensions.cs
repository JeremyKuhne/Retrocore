// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
        ///  Gets what an area of the machine's memory holds, as <see cref="IDebugProcessor.KindAt"/> names it,
        ///  wherever the area is mapped, as the target's <see cref="IDebugTarget.MemoryInspection"/> says.
        /// </summary>
        /// <param name="area">The area, such as one of <see cref="DebugMemoryBank.Areas"/>.</param>
        /// <returns><c>ram</c>, <c>rom</c>, <c>io</c>, <c>video</c> or <c>none</c>.</returns>
        public string KindOf(Enum area) =>
            IDebugTarget.KindName(target.MemoryInspection.KindOf(area), target.MemoryInspection.IsVideo(area));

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
    }
}
