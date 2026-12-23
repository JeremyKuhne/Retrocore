// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A light on a machine's front panel.
/// </summary>
/// <param name="Name">What it shows, such as <c>A15</c> or <c>WAIT</c>.</param>
/// <param name="X">Its center from the panel's left edge, in the layout's units.</param>
/// <param name="Y">Its center from the panel's top.</param>
internal readonly record struct PanelLight(string Name, double X, double Y);
