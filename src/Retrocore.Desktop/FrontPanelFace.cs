// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  What a <see cref="FrontPanelView"/> draws, under its buttons, as a canvas draws nothing of its own.
/// </summary>
/// <param name="draw">Draws it.</param>
internal sealed class FrontPanelFace(Action<DrawingContext> draw) : Control
{
    /// <inheritdoc/>
    public override void Render(DrawingContext context) => draw(context);
}
