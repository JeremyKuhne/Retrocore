// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A line of text printed on a machine's front panel.
/// </summary>
/// <param name="Text">The text.</param>
/// <param name="X">Where it starts from the panel's left edge, or its middle when <paramref name="Centered"/>.</param>
/// <param name="Y">Its middle from the panel's top.</param>
/// <param name="Size">The font's size, in the layout's units.</param>
/// <param name="Centered">Whether <paramref name="X"/> is the text's middle.</param>
/// <param name="Bold">Whether it is bold, as the maker's name is.</param>
/// <param name="Dark">Whether it is dark on a light band, rather than light on the panel.</param>
/// <param name="Spacing">How much further apart than usual its letters are.</param>
internal readonly record struct PanelText(
    string Text,
    double X,
    double Y,
    double Size,
    bool Centered = true,
    bool Bold = false,
    bool Dark = false,
    double Spacing = 0);
