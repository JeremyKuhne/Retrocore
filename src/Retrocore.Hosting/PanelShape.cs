// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A shape printed on a front panel, such as a maker's emblem or a line with bends.
/// </summary>
/// <param name="Path">The shape, as SVG path data in the panel's units.</param>
/// <param name="Color">Its color, as <c>#rrggbb</c>.</param>
/// <param name="Stroke">How wide a line to draw along it, or 0 to fill it, by the even-odd rule.</param>
internal readonly record struct PanelShape(string Path, string Color, double Stroke = 0);
