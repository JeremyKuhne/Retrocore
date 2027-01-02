// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A switch on a machine's front panel: one of the 16 that stay where they are put, or a spring-return one with an
///  action for each way.
/// </summary>
/// <param name="Id">Its id, such as <c>a15</c> or <c>examine</c>.</param>
/// <param name="X">Its center from the panel's left edge, in the layout's units.</param>
/// <param name="Y">Its center from the panel's top.</param>
/// <param name="Up">The lettering above it, such as <c>EXAMINE</c>, or for one of the 16 its name; else empty.</param>
/// <param name="Down">The lettering below it, such as <c>EXAMINE NEXT</c>; empty when none.</param>
/// <param name="Color">
///  Its color: <c>blue</c> or <c>red</c> for a paddle, and <c>metal</c>, <c>red</c>, <c>green</c>, <c>white</c> or
///  <c>yellow</c> for a bat.
/// </param>
/// <param name="Bit">The bit of the 16 switches that it sets, or null for a spring-return switch.</param>
/// <param name="Rest">Where a switch that is not one of the 16 stands: up, down, or null for its middle.</param>
/// <param name="UpAction">What pushing it up does.</param>
/// <param name="DownAction">What pushing it down does.</param>
internal readonly record struct PanelSwitch(
    string Id,
    double X,
    double Y,
    string Up,
    string Down,
    string Color,
    int? Bit = null,
    bool? Rest = null,
    PanelSwitchAction UpAction = PanelSwitchAction.None,
    PanelSwitchAction DownAction = PanelSwitchAction.None)
{
    /// <summary>
    ///  Gets what pushing the switch one way does.
    /// </summary>
    /// <param name="up">Whether it is pushed up.</param>
    /// <returns>The action.</returns>
    internal PanelSwitchAction Action(bool up) => up ? UpAction : DownAction;
}
