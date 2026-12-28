// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class TrueTypeFont
{
    /// <summary>
    ///  What a feature of a font does: it puts other glyphs in the places of some that follow each other.
    /// </summary>
    /// <param name="First">The first of the glyphs that it changes.</param>
    /// <param name="Count">How many it changes.</param>
    /// <param name="Other">The glyph for the first one, which those for the others follow.</param>
    private readonly record struct Substitution(int First, int Count, int Other);
}
