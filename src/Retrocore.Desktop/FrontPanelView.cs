// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Media;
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
    private static readonly IBrush s_band = Brush.Parse("#c9c6bd");
    private static readonly IBrush s_socket = Brush.Parse("#4a1216");
    private static readonly IBrush s_glow = Brush.Parse("#ff4a36");
    private static readonly IBrush s_bushing = Brush.Parse("#5c5c60");
    private static readonly Pen s_edge = new(Brush.Parse("#2a2a2c"), 3);
    private static readonly Dictionary<string, (IBrush Bright, IBrush Dim)> s_colors = new()
    {
        ["blue"] = (Brush.Parse("#2b8fd6"), Brush.Parse("#1c5f9c")),
        ["red"] = (Brush.Parse("#e02a3c"), Brush.Parse("#9c1a2a")),
        ["metal"] = (Brush.Parse("#d9d9dc"), Brush.Parse("#8f8f95")),
    };

    private static readonly Typeface s_face = new("Helvetica, Arial, Liberation Sans, sans-serif");
    private static readonly Typeface s_boldFace = new(s_face.FontFamily, weight: FontWeight.Bold);

    // How far a switch's paddle or bat, and the button over each half of it, reach from its middle.
    private const double PaddleHalf = 46;
    private const double PaddleWidth = 58;
    private const double BatHalf = 40;
    private const double BatWidth = 52;

    // The width of a control's button, with the longest name by it, such as UNPROTECT.
    private const double BatControlWidth = 124;

    // How far a bat's middle is from the nearest edge of the name above or below it, and room for each of its lines.
    private const double BatLabel = 48;
    private const double LabelLine = 20;

    private readonly MachineHost _host;
    private readonly PanelLayout _layout;
    private readonly IBrush _background;
    private readonly List<(FormattedText Text, Point At)> _texts = [];
    private readonly Dictionary<int, FlatButton> _toggles = [];
    private readonly byte[] _levels;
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
            FormattedText shaped = new(
                text.Text,
                CultureInfo.InvariantCulture,
                FlowDirection.LeftToRight,
                text.Bold ? s_boldFace : s_face,
                text.Size,
                text.Dark ? s_darkPrint : s_print);

            _texts.Add((shaped, new(text.Centered ? text.X - (shaped.Width / 2) : text.X, text.Y - (shaped.Height / 2))));
        }

        // The drawing is under the buttons, which are drawn over it only where the pointer or the focus is.
        _face = new(Draw) { Width = layout.Width, Height = layout.Height };
        Children.Add(_face);
        foreach (PanelSwitch item in layout.Switches) { AddButtons(item); }
        _spring.Tick += (_, _) =>
        {
            _spring.Stop();
            _pushed = null;
            _face.InvalidateVisual();
        };

        Refresh();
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
            foreach ((int bit, FlatButton button) in _toggles)
            {
                AutomationProperties.SetName(button, $"Switch A{bit}, {((switches >> bit & 1) != 0 ? "up" : "down")}");
            }
        }

        _face.InvalidateVisual();
    }

    /// <summary>
    ///  Draws the panel again as it is.
    /// </summary>
    internal void Redraw() => _face.InvalidateVisual();

    private void Draw(DrawingContext context)
    {
        context.FillRectangle(_background, new Rect(0, 0, _layout.Width, _layout.Height));
        foreach (PanelBar band in _layout.Bands) { context.FillRectangle(s_band, RectangleOf(band)); }
        foreach (PanelBar bar in _layout.Bars) { context.FillRectangle(s_print, RectangleOf(bar)); }
        foreach ((FormattedText text, Point at) in _texts) { context.DrawText(text, at); }
        for (int index = 0; index < _levels.Length; index++)
        {
            Point center = new(_layout.Lights[index].X, _layout.Lights[index].Y);
            context.DrawEllipse(s_socket, pen: null, center, 9, 9);
            if (_levels[index] == 0) { continue; }

            // A light's level is the part of the time that it is on. The eye sees one that is on a tenth of the time as
            // far more than a tenth as bright, so the opacity is nearer the level's square root.
            using (context.PushOpacity(Math.Pow(_levels[index] / 255.0, 0.45)))
            {
                using (context.PushOpacity(0.3)) { context.DrawEllipse(s_glow, pen: null, center, 16, 16); }
                context.DrawEllipse(s_glow, pen: null, center, 9, 9);
            }
        }

        foreach (PanelSwitch item in _layout.Switches)
        {
            bool? up = _pushed is { } pushed && pushed.Id == item.Id ? pushed.Up : item.Rest;
            if (item.Bit is { } bit) { up = (_switches >> bit & 1) != 0; }

            if (_layout.Style == PanelSwitchStyle.Paddle) { DrawPaddle(context, item, up); }
            else { DrawBat(context, item, up); }
        }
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
        context.DrawEllipse(s_bushing, s_edge, center, 17, 17);
        Pen bat = new(s_colors[item.Color].Bright, 15, lineCap: PenLineCap.Round);
        context.DrawLine(bat, center, center.WithY(item.Y + (up switch { null => 0.1, true => -28, false => 28 })));
    }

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
        _spring.Stop();
        _spring.Start();
        Refresh();
    }
}
