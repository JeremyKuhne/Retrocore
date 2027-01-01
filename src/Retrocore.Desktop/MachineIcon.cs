// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Media;
using Path = Avalonia.Controls.Shapes.Path;

namespace Retrocore.Desktop;

/// <summary>
///  The extension's machine icons (<c>extension/media</c>): a small monitor showing the machine's screen while it
///  runs, and dark while it is off, and the activity bar's computer.
/// </summary>
internal static class MachineIcon
{
    /// <summary>
    ///  The frame's colour: the extension's dark and light icons' strokes. The light one is lighter than the theme's
    ///  other icons, to stand apart from a dark screen.
    /// </summary>
    internal const string Frame = "Retrocore.MachineIconFrame";

    // What each machine's screen shows, by the launch's machine option, as the extension's icons draw them: the
    // Model III, 4 and the Altair's, IMSAI's and Model 400's terminals glow white like the Model I, and the Model II and
    // the Kaypro II green like the IIe.
    private static readonly Dictionary<string, (string Glass, string Text)> s_screens = new()
    {
        ["apple2"] = ("#173404", "#97C459"),
        ["apple3"] = ("#173404", "#97C459"),
        ["trs80-model2"] = ("#173404", "#97C459"),
        ["kaypro2"] = ("#173404", "#97C459"),
        ["apple1"] = ("#2C2C2A", "#E6F1FB"),
        ["coco"] = ("#3FB23F", "#0B2A0B"),
        ["dragon"] = ("#3FB23F", "#0B2A0B"),
        ["bbc"] = ("#3FB23F", "#0B2A0B"),
        ["pet"] = ("#2C2C2A", "#E6F1FB"),
        ["vic20"] = ("#3FB23F", "#0B2A0B"),
        ["c64"] = ("#3FB23F", "#0B2A0B"),
        ["c128"] = ("#3FB23F", "#0B2A0B"),
        ["atari800"] = ("#3FB23F", "#0B2A0B"),
        ["colecovision"] = ("#3FB23F", "#0B2A0B"),
        ["apple2gs"] = ("#3FB23F", "#0B2A0B"),
        ["adam"] = ("#3FB23F", "#0B2A0B"),
        ["ti99-4a"] = ("#3FB23F", "#0B2A0B"),
        ["msx"] = ("#3FB23F", "#0B2A0B"),
        ["spectrum"] = ("#3FB23F", "#0B2A0B"),
        ["cpc"] = ("#1B1BB0", "#F0F028"),
        ["ibmpc"] = ("#3FB23F", "#0B2A0B"),
        ["pcjr"] = ("#3FB23F", "#0B2A0B"),
        ["tandy1000"] = ("#3FB23F", "#0B2A0B"),
        ["atarist"] = ("#3FB23F", "#0B2A0B"),
        ["trs80-model1"] = ("#2C2C2A", "#E6F1FB"),
        ["trs80-model3"] = ("#2C2C2A", "#E6F1FB"),
        ["trs80-model4"] = ("#2C2C2A", "#E6F1FB"),
        ["altair"] = ("#2C2C2A", "#E6F1FB"),
        ["imsai"] = ("#2C2C2A", "#E6F1FB"),
        ["sol"] = ("#2C2C2A", "#E6F1FB"),
        ["osi400"] = ("#2C2C2A", "#E6F1FB"),
        ["jupiterace"] = ("#2C2C2A", "#E6F1FB"),

        // The Model 100's LCD: dark dots on a gray-green panel.
        ["trs80-model100"] = ("#A8B498", "#283028"),

        // The Lisa's black on white borrows the Model I's white screen, as the extension's icon does.
        ["lisa"] = ("#2C2C2A", "#E6F1FB"),

        // The ZX81's black on white, the Macintosh's and the Alto's too.
        ["zx81"] = ("#2C2C2A", "#E6F1FB"),
        ["mac128k"] = ("#2C2C2A", "#E6F1FB"),
        ["mac512k"] = ("#2C2C2A", "#E6F1FB"),
        ["macplus"] = ("#2C2C2A", "#E6F1FB"),
        ["macse"] = ("#2C2C2A", "#E6F1FB"),
        ["alto"] = ("#2C2C2A", "#E6F1FB"),
    };

    /// <summary>
    ///  Draws a machine's icon.
    /// </summary>
    /// <param name="machine">The launch's machine option, such as <c>apple2</c>.</param>
    /// <param name="lit">Whether its screen is lit, as while it runs.</param>
    /// <returns>A 16 by 16 icon.</returns>
    internal static Control Create(string machine, bool lit)
    {
        (string glass, string text) = s_screens.TryGetValue(machine, out var screen) ? screen : s_screens["apple2"];
        Canvas canvas = new() { Width = 16, Height = 16, IsHitTestVisible = false };
        canvas.Children.Add(Stroked(new Rectangle
        {
            Width = 13,
            Height = 9.5,
            RadiusX = 2,
            RadiusY = 2,
            Fill = Brush(lit ? glass : "#2C2C2A"),
            [Canvas.LeftProperty] = 1.5,
            [Canvas.TopProperty] = 2.5,
        }));

        if (lit)
        {
            canvas.Children.Add(new Path
            {
                Data = Geometry.Parse("M4 5.5h6M4 7.5h8M4 9.5h4"),
                Stroke = Brush(text),
                StrokeThickness = 1,
            });
        }

        canvas.Children.Add(Stroked(new Path { Data = Geometry.Parse("M5.5 14.5h5") }));
        return canvas;
    }

    /// <summary>
    ///  Draws the activity bar's computer: a monitor on a case with a disk slot.
    /// </summary>
    /// <param name="colour">The theme colour it is drawn in.</param>
    /// <returns>A 24 by 24 icon.</returns>
    internal static Control Activity(string colour)
    {
        Path path = new()
        {
            Data = Geometry.Parse("M5.75 2.75h12.5a2 2 0 0 1 2 2v7.5a2 2 0 0 1 -2 2h-12.5a2 2 0 0 1 -2 -2v-7.5a2 2 0 0 1 2 -2z"
                + "M7 6.5h5M7 9h7M7 11.5h3M3.75 16.75h16.5a1 1 0 0 1 1 1v2.5a1 1 0 0 1 -1 1h-16.5a1 1 0 0 1 -1 -1v-2.5a1 1 0 0 1 1 -1zM14.25 19h4"),
            StrokeThickness = 1.5,
            StrokeLineCap = PenLineCap.Round,
            StrokeJoin = PenLineJoin.Round,
            Width = 24,
            Height = 24,
            IsHitTestVisible = false,
        };

        return path.Themed(Shape.StrokeProperty, colour);
    }

    private static T Stroked<T>(T shape) where T : Shape
    {
        shape.StrokeThickness = 1;
        return shape.Themed(Shape.StrokeProperty, Frame);
    }

    private static SolidColorBrush Brush(string colour) => new(Color.Parse(colour));
}