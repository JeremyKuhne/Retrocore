// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Where everything on a machine's front panel is, in units of its own, for the extension and the Desktop to draw the
///  same panel.
/// </summary>
/// <param name="Name">The machine's name.</param>
/// <param name="Width">The panel's width.</param>
/// <param name="Height">The panel's height.</param>
/// <param name="Background">The panel's color, as <c>#rrggbb</c>.</param>
/// <param name="Style">How its switches look.</param>
/// <param name="Lights">Its lights, in the order that <see cref="MachinePanel.Levels"/> gives them.</param>
/// <param name="Switches">Its switches.</param>
/// <param name="Texts">What is printed on it.</param>
/// <param name="Bars">The rules on it, in the text's color.</param>
/// <param name="Bands">The light bands on it, drawn under all else.</param>
internal sealed record PanelLayout(
    string Name,
    double Width,
    double Height,
    string Background,
    PanelSwitchStyle Style,
    IReadOnlyList<PanelLight> Lights,
    IReadOnlyList<PanelSwitch> Switches,
    IReadOnlyList<PanelText> Texts,
    IReadOnlyList<PanelBar> Bars,
    IReadOnlyList<PanelBar> Bands)
{
    /// <summary>
    ///  Writes the layout for <c>retro/panel</c>.
    /// </summary>
    /// <returns>A new object.</returns>
    internal JsonObject ToJson() => new()
    {
        ["name"] = Name,
        ["width"] = Width,
        ["height"] = Height,
        ["background"] = Background,
        ["style"] = Style == PanelSwitchStyle.Paddle ? "paddle" : "bat",
        ["lights"] = Lights.Select(light => new JsonObject
        {
            ["name"] = light.Name,
            ["x"] = light.X,
            ["y"] = light.Y
        }).ToJsonArray(),
        ["switches"] = Switches.Select(item => new JsonObject
        {
            ["id"] = item.Id,
            ["x"] = item.X,
            ["y"] = item.Y,
            ["up"] = item.Up,
            ["down"] = item.Down,
            ["color"] = item.Color,
            ["bit"] = item.Bit,
            ["rest"] = item.Rest
        }).ToJsonArray(),
        ["texts"] = Texts.Select(text => new JsonObject
        {
            ["text"] = text.Text,
            ["x"] = text.X,
            ["y"] = text.Y,
            ["size"] = text.Size,
            ["centered"] = text.Centered,
            ["bold"] = text.Bold,
            ["dark"] = text.Dark
        }).ToJsonArray(),
        ["bars"] = Rectangles(Bars),
        ["bands"] = Rectangles(Bands)
    };

    private static JsonArray Rectangles(IReadOnlyList<PanelBar> bars) => bars.Select(bar => new JsonObject
    {
        ["x"] = bar.X,
        ["y"] = bar.Y,
        ["width"] = bar.Width,
        ["height"] = bar.Height
    }).ToJsonArray();
}
