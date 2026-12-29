// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class TrueTypeFont
{
    /// <summary>
    ///  A glyph.
    /// </summary>
    /// <param name="Dots">The middles of all its dots, also of those in its parts.</param>
    /// <param name="Parts">The glyphs that it is made of, and where each is.</param>
    /// <param name="Width">The width of its space.</param>
    /// <param name="Depth">How many glyphs there are inside each other, down to the dot.</param>
    private sealed record Shape(
        IReadOnlyList<(int X, int Y)> Dots,
        IReadOnlyList<(int Glyph, int X, int Y)> Parts,
        int Width,
        int Depth)
    {
        /// <summary>
        ///  Gets whether it is the dot itself.
        /// </summary>
        public bool IsDot => Dots.Count != 0 && Parts.Count == 0;

        /// <summary>
        ///  Gets where its left edge is.
        /// </summary>
        /// <param name="radius">Half a dot's width.</param>
        /// <returns>The place, or 0 without dots.</returns>
        public int Left(int radius) => Dots.Count == 0 ? 0 : Dots.Min(dot => dot.X) - radius;

        /// <summary>
        ///  Gets where its right edge is.
        /// </summary>
        /// <param name="radius">Half a dot's width.</param>
        /// <returns>The place.</returns>
        public int Right(int radius) => Dots.Max(dot => dot.X) + radius;
    }
}
