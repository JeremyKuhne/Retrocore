// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Media.TextFormatting;
using Avalonia.Platform;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A machine's front panel, drawn from its layout with the lights as bright as the machine makes them, and a button
///  over each way that each switch goes.
/// </summary>
internal sealed class FrontPanelView : Canvas
{
    private static readonly IBrush s_print = Brush.Parse("#e6ddc8");
    private static readonly IBrush s_darkPrint = Brush.Parse("#26262a");
    private static readonly IBrush s_ring = Gradient(0.4, 0.35, ("#111111", 0), ("#1a1a1a", 0.72), ("#8d8f8e", 0.78), ("#565857", 0.9), ("#2a2b2b", 1));
    private static readonly IBrush s_hole = Gradient(0.5, 0.5, ("#000000", 0), ("#0b0b0b", 0.8), ("#1c1c1c", 1));
    private static readonly IBrush s_rim = Brush.Parse("#0c0c0c");
    private static readonly IBrush s_unlit = Gradient(0.45, 0.62, ("#b3202c", 0), ("#7c0d17", 0.45), ("#4a060c", 0.85), ("#250205", 1));
    private static readonly IBrush s_lit = Gradient(0.5, 0.5, ("#ffd9c4", 0), ("#ff6a4c", 0.3), ("#fb2f22", 0.75), ("#b8140f", 1));
    private static readonly IBrush s_halo = Gradient(0.5, 0.5, ("#9eff3a28", 0), ("#42ff3020", 0.35), ("#00ff2a1a", 1));
    private static readonly IBrush s_shine = Brush.Parse("#70ffffff");
    private static readonly IBrush s_shade = Brush.Parse("#59000000");
    private static readonly IBrush s_shadow = Brush.Parse("#26000000");
    private static readonly IBrush s_sheen = Down(("#1e000000", 0), ("#00000000", 0.5), ("#14ffffff", 1));
    private static readonly Pen s_bandEdge = new(Brush.Parse("#0c0c0c"), 2);
    private static readonly Dictionary<string, (IBrush Bright, IBrush Dim)> s_colors = new()
    {
        ["blue"] = (Brush.Parse("#2b8fd6"), Brush.Parse("#1c5f9c")),
        ["red"] = (Brush.Parse("#e02a3c"), Brush.Parse("#9c1a2a"))
    };

    // A bat's end and its side: bare metal, or a colored cap.
    private static readonly Dictionary<string, (IBrush End, IBrush Side)> s_bats = new()
    {
        ["metal"] = (
            Gradient(0.36, 0.32, ("#ffffff", 0), ("#d9dddf", 0.3), ("#83888a", 0.75), ("#4b4f50", 1)),
            Across(("#6f7274", 0), ("#f4f6f7", 0.22), ("#c3c7c9", 0.42), ("#5d6163", 0.7), ("#a5a9ab", 1))),
        ["red"] = Cap("#ff8a84", "#d3262b", "#7d0d12"),
        ["green"] = Cap("#8fe6c4", "#1f9e78", "#0b5a42"),
        ["white"] = Cap("#ffffff", "#dedcd6", "#96938c"),
        ["yellow"] = Cap("#fff0a0", "#dcb62c", "#8a6c0c")
    };

    // The case's frame: its top, bottom, left and right, each lit from above.
    private static readonly IBrush[] s_frame =
    [
        Down(("#6db3ee", 0), ("#4b9be0", 0.45), ("#1f5fa0", 1)),
        Down(("#5aa9ea", 0), ("#3f8fd6", 0.35), ("#235f9c", 1)),
        Across(("#3c8ad0", 0), ("#3580c6", 0.6), ("#1b4f86", 1)),
        Across(("#1f5a96", 0), ("#3580c6", 0.4), ("#5aa6e6", 1))
    ];

    private static readonly Typeface s_face = new("Helvetica, Arial, Liberation Sans, sans-serif");
    private static readonly Typeface s_boldFace = new(s_face.FontFamily, weight: FontWeight.Bold);

    // How big a light is, on a panel with bats and on one with paddles, which has less room.
    private const double BatLight = 12.5;
    private const double PaddleLight = 9;

    // How far a switch's paddle or bat, and the button over each half of it, reach from its middle.
    private const double PaddleHalf = 46;
    private const double PaddleWidth = 58;
    private const double BatHalf = 40;
    private const double BatWidth = 52;

    // The width of a control's button, with the longest name by it, such as UNPROTECT.
    private const double BatControlWidth = 124;

    // How far a bat's buttons reach past its middle, and how much further for each line of the name above or below it.
    private const double BatLabel = 32;
    private const double LabelLine = 20;

    private readonly MachineHost _host;
    private readonly PanelLayout _layout;
    private readonly IBrush _background;
    private readonly List<(TextLayout Text, Point At)> _texts = [];
    private readonly List<(Geometry Path, IBrush? Fill, Pen? Line)> _shapes = [];
    private readonly IReadOnlyList<(WriteableBitmap Metal, Rect At)> _bands;
    private readonly Dictionary<int, FlatButton> _toggles = [];
    private readonly byte[] _levels;
    private readonly FrontPanelFace _shadows;
    private readonly FrontPanelFace _face;
    private int _switches = -1;

    // The spring-return switch being pushed and which way, until it springs back.
    private (string Id, bool Up)? _pushed;
    private readonly DispatcherTimer _spring = new() { Interval = TimeSpan.FromMilliseconds(150) };

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="layout">Its front panel's layout.</param>
    internal FrontPanelView(MachineHost host, PanelLayout layout)
    {
        _host = host;
        _layout = layout;
        _background = Brush.Parse(layout.Background);
        _levels = new byte[layout.Lights.Count];
        Width = layout.Width;
        Height = layout.Height;
        AutomationProperties.SetName(this, $"{layout.Name} front panel");
        foreach (PanelText text in layout.Texts)
        {
            TextLayout shaped = new(
                text.Text,
                text.Bold ? s_boldFace : s_face,
                text.Size,
                text.Dark ? s_darkPrint : s_print,
                letterSpacing: text.Spacing);

            // The last letter has the spacing after it too.
            double width = shaped.Width - text.Spacing;
            _texts.Add((shaped, new(text.Centered ? text.X - (width / 2) : text.X, text.Y - (shaped.Height / 2))));
        }

        foreach (PanelShape shape in layout.Shapes)
        {
            IBrush color = Brush.Parse(shape.Color);
            _shapes.Add((Geometry.Parse(shape.Path), shape.Stroke == 0 ? color : null, shape.Stroke == 0 ? null : new Pen(color, shape.Stroke)));
        }

        _bands = [.. layout.Bands.Select(band => (BrushedMetal((int)band.Width, (int)band.Height), RectangleOf(band)))];

        // The drawing is under the buttons, which are drawn over it only where the pointer or the focus is. Only the
        // lights change often, so what is under them is drawn apart: the panel, the switches' shadows and the print.
        _shadows = Face(DrawShadows);
        _face = Face(DrawLightsAndSwitches);
        Children.AddRange([Face(DrawPanel), _shadows, Face(DrawPrint), _face]);
        foreach (PanelSwitch item in layout.Switches) { AddButtons(item); }
        _spring.Tick += (_, _) =>
        {
            _spring.Stop();
            _pushed = null;
            _shadows.InvalidateVisual();
            _face.InvalidateVisual();
        };

        Refresh();

        FrontPanelFace Face(Action<DrawingContext> draw) => new(draw) { Width = layout.Width, Height = layout.Height };
    }

    /// <summary>
    ///  Draws the lights and switches as they are now.
    /// </summary>
    internal void Refresh()
    {
        int switches = _host.TakePanel(_levels);
        if (switches != _switches)
        {
            _switches = switches;
            _shadows.InvalidateVisual();
            foreach ((int bit, FlatButton button) in _toggles)
            {
                AutomationProperties.SetName(button, $"Switch A{bit}, {((switches >> bit & 1) != 0 ? "up" : "down")}");
            }
        }

        _face.InvalidateVisual();
    }

    private void DrawPanel(DrawingContext context)
    {
        Rect panel = new Rect(0, 0, _layout.Width, _layout.Height).Deflate(_layout.Frame);
        context.FillRectangle(_background, panel);
        if (_layout.Frame != 0)
        {
            context.FillRectangle(s_sheen, panel);

            // The frame stands out from the panel, and shades its top and left edges.
            context.FillRectangle(s_shade, panel.WithHeight(12));
            context.FillRectangle(s_shade, panel.WithWidth(7));
            DrawFrame(context, panel);
        }

        foreach ((WriteableBitmap metal, Rect at) in _bands)
        {
            context.DrawImage(metal, at);
            context.DrawLine(s_bandEdge, at.TopLeft, at.TopRight);
            context.DrawLine(s_bandEdge, at.BottomLeft, at.BottomRight);
            context.FillRectangle(s_shade, new Rect(at.BottomLeft, new Size(at.Width, 6)));
        }
    }

    // Four boards, each cut at a slant where it meets the next.
    private void DrawFrame(DrawingContext context, Rect panel)
    {
        Rect outside = new(0, 0, _layout.Width, _layout.Height);
        Board(s_frame[0], outside.TopLeft, outside.TopRight, panel.TopRight, panel.TopLeft);
        Board(s_frame[1], outside.BottomLeft, outside.BottomRight, panel.BottomRight, panel.BottomLeft);
        Board(s_frame[2], outside.TopLeft, panel.TopLeft, panel.BottomLeft, outside.BottomLeft);
        Board(s_frame[3], outside.TopRight, panel.TopRight, panel.BottomRight, outside.BottomRight);

        void Board(IBrush brush, params Point[] corners) =>
            context.DrawGeometry(brush, pen: null, new PolylineGeometry(corners, isFilled: true));
    }

    private void DrawShadows(DrawingContext context)
    {
        if (_layout.Style == PanelSwitchStyle.Paddle) { return; }
        foreach (PanelLight light in _layout.Lights) { Shadow(new(light.X + 2, light.Y + 4), new(5, 17), 21); }
        foreach (PanelSwitch item in _layout.Switches)
        {
            double length = Way(item) switch { null => 54, true => 44, false => 62 };
            Shadow(new(item.X + 2, item.Y + 8), new(length * 0.27, length), BatSize(item) * 1.5);
        }

        // Soft at its edge: each of four lines is wider and darkens it a little.
        void Shadow(Point from, Point reach, double width)
        {
            for (int index = 0; index < 4; index++)
            {
                Pen pen = new(s_shadow, width - 4 + (index * 2.5), lineCap: PenLineCap.Round);
                context.DrawLine(pen, from, from + reach);
            }
        }
    }

    private void DrawPrint(DrawingContext context)
    {
        foreach (PanelBar bar in _layout.Bars) { context.FillRectangle(s_print, RectangleOf(bar)); }
        foreach ((Geometry path, IBrush? fill, Pen? line) in _shapes) { context.DrawGeometry(fill, line, path); }
        foreach ((TextLayout text, Point at) in _texts) { text.Draw(context, at); }
    }

    private void DrawLightsAndSwitches(DrawingContext context)
    {
        double size = _layout.Style == PanelSwitchStyle.Paddle ? PaddleLight : BatLight;
        for (int index = 0; index < _levels.Length; index++)
        {
            Point center = new(_layout.Lights[index].X, _layout.Lights[index].Y);
            context.DrawEllipse(s_rim, pen: null, center.WithY(center.Y + 1.5), size + 2.5, size + 2.5);
            context.DrawEllipse(s_unlit, pen: null, center, size, size);
            if (_levels[index] != 0)
            {
                // A light's level is the part of the time that it is on. The eye sees one that is on a tenth of the time
                // as far more than a tenth as bright, so the opacity is nearer the level's square root.
                using (context.PushOpacity(Math.Pow(_levels[index] / 255.0, 0.45)))
                {
                    context.DrawEllipse(s_halo, pen: null, center, size * 3.4, size * 3.4);
                    context.DrawEllipse(s_lit, pen: null, center, size, size);
                }
            }

            context.DrawEllipse(s_shine, pen: null, center + new Point(-0.32 * size, -0.4 * size), size * 0.28, size * 0.19);
        }

        foreach (PanelSwitch item in _layout.Switches)
        {
            if (_layout.Style == PanelSwitchStyle.Paddle) { DrawPaddle(context, item, Way(item)); }
            else { DrawBat(context, item, Way(item)); }
        }
    }

    // Which way a switch is: up, down, or neither, for one that springs back to its middle.
    private bool? Way(PanelSwitch item)
    {
        if (item.Bit is { } bit) { return (_switches >> bit & 1) != 0; }
        return _pushed is { } pushed && pushed.Id == item.Id ? pushed.Up : item.Rest;
    }

    // Pushed one way, that end of the paddle goes in, and the other stands out in the light.
    private static void DrawPaddle(DrawingContext context, PanelSwitch item, bool? up)
    {
        (IBrush bright, IBrush dim) = s_colors[item.Color];
        double fold = up is null ? item.Y - (PaddleHalf * 0.2) : item.Y;
        double left = item.X - (PaddleWidth / 2);
        context.FillRectangle(up == true ? bright : dim, new Rect(new Point(left, item.Y - PaddleHalf), new Point(left + PaddleWidth, fold)));
        context.FillRectangle(up == true ? dim : bright, new Rect(new Point(left, fold), new Point(left + PaddleWidth, item.Y + PaddleHalf)));
    }

    private static void DrawBat(DrawingContext context, PanelSwitch item, bool? up)
    {
        Point center = new(item.X, item.Y);
        (IBrush end, IBrush side) = s_bats[item.Color];
        double size = BatSize(item);
        context.DrawEllipse(s_ring, pen: null, center, 17.5, 17.5);
        context.DrawEllipse(s_hole, pen: null, center, 12, 12);

        // One at its middle points straight out, seen from a little above.
        double reach = up switch { null => -3, true => -24, false => 24 };
        if (up is null) { context.DrawEllipse(side, pen: null, center.WithY(item.Y + 4), size * 0.9, size * 0.9); }
        else
        {
            PolylineGeometry bat = new(
                [
                    new(item.X - (size * 0.62), item.Y),
                    new(item.X - (size * 0.95), item.Y + reach),
                    new(item.X + (size * 0.95), item.Y + reach),
                    new(item.X + (size * 0.62), item.Y)
                ],
                isFilled: true);

            context.DrawGeometry(side, pen: null, bat);
        }

        context.DrawEllipse(end, pen: null, center.WithY(item.Y + reach), size, size);
    }

    // A colored cap is thicker than the bare bat.
    private static double BatSize(PanelSwitch item) => item.Color == "metal" ? 9 : 12;

    // Aluminum brushed from side to side: noise, smeared along each row.
    private static unsafe WriteableBitmap BrushedMetal(int width, int height)
    {
        WriteableBitmap bitmap = new(new(width, height), new(96, 96), PixelFormat.Bgra8888, AlphaFormat.Opaque);
        using ILockedFramebuffer pixels = bitmap.Lock();
        Random random = new(8800);
        for (int y = 0; y < height; y++)
        {
            uint* row = (uint*)(pixels.Address + (y * pixels.RowBytes));
            double down = (double)y / height;
            double light = 212 - (38 * down) + (random.NextDouble() * 8);
            double streak = 0;
            for (int x = 0; x < width; x++)
            {
                streak = (streak * 0.985) + ((random.NextDouble() - 0.5) * 5);
                uint value = (uint)Math.Clamp(light + streak, 0, 255);
                row[x] = 0xFF000000 | value << 16 | value << 8 | (value - Math.Min(value, 2));
            }
        }

        return bitmap;
    }

    private static (IBrush End, IBrush Side) Cap(string light, string color, string dark) => (
        Gradient(0.36, 0.3, (light, 0), (color, 0.35), (dark, 1)),
        Across((dark, 0), (light, 0.3), (color, 0.5), (dark, 1)));

    // Shaded out to its edge from a point that is nearer the light.
    private static IBrush Gradient(double x, double y, params (string Color, double At)[] stops) => new RadialGradientBrush
    {
        GradientOrigin = new(x, y, RelativeUnit.Relative),
        GradientStops = Stops(stops)
    }.ToImmutable();

    private static IBrush Down(params (string Color, double At)[] stops) => new LinearGradientBrush
    {
        StartPoint = new(0, 0, RelativeUnit.Relative),
        EndPoint = new(0, 1, RelativeUnit.Relative),
        GradientStops = Stops(stops)
    }.ToImmutable();

    private static IBrush Across(params (string Color, double At)[] stops) => new LinearGradientBrush
    {
        StartPoint = new(0, 0, RelativeUnit.Relative),
        EndPoint = new(1, 0, RelativeUnit.Relative),
        GradientStops = Stops(stops)
    }.ToImmutable();

    private static GradientStops Stops((string Color, double At)[] stops) =>
        [.. stops.Select(stop => new GradientStop(Color.Parse(stop.Color), stop.At))];

    private static Rect RectangleOf(PanelBar bar) => new(bar.X, bar.Y, bar.Width, bar.Height);

    // One button over a switch that stays where it is put, which moves it the other way, or one over each way that a
    // spring-return switch does something.
    private void AddButtons(PanelSwitch item)
    {
        bool paddle = _layout.Style == PanelSwitchStyle.Paddle;
        double half = paddle ? PaddleHalf : BatHalf;
        double width = paddle ? PaddleWidth : item.Bit is null ? BatControlWidth : BatWidth;

        // The name by a bat is what it does, and as easily clicked. Paddles' names stand together, away from them.
        double above = paddle ? half : BatLabel + (LabelLines(item.Up) * LabelLine);
        double below = paddle ? half : BatLabel + (LabelLines(item.Down) * LabelLine);
        if (item.Bit is { } bit)
        {
            _toggles[bit] = Add(item.Y - above, above + half, $"Switch {item.Up}", () =>
            {
                _host.PressPanel(item, up: (_switches >> bit & 1) == 0);
                Refresh();
            });

            return;
        }

        if (item.Up.Length != 0) { Add(item.Y - above, above, item.Up, () => Push(item, up: true)); }
        if (item.Down.Length != 0) { Add(item.Y, below, item.Down, () => Push(item, up: false)); }

        static int LabelLines(string label) => label.Count(letter => letter == ' ') + 1;

        FlatButton Add(double top, double height, string name, Action press)
        {
            FlatButton button = new(new Panel(), name, rest: null, Palette.ToolbarHover)
            {
                Width = width,
                Height = height
            };

            button.Click += (_, _) => press();
            SetLeft(button, item.X - (width / 2));
            SetTop(button, top);
            Children.Add(button);
            return button;
        }
    }

    private void Push(PanelSwitch item, bool up)
    {
        _host.PressPanel(item, up);
        _pushed = (item.Id, up);
        _shadows.InvalidateVisual();
        _spring.Stop();
        _spring.Start();
        Refresh();
    }
}
