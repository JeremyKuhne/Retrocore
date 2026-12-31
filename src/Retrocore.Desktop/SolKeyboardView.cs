// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Retrocore.Machines.Sol;

namespace Retrocore.Desktop;

/// <summary>
///  The Processor Technology Sol-20 (85-key) or Sol-10 (70-key) capacitive keyboard (<em>Sol Systems Manual</em>,
///  730000, 4th printing, Feb 1978, §7.6, Table 7-4, photo <c>X-20</c>, schematic <c>104002</c> p. X-22; <em>Sol
///  Terminal Computer User's Manual</em>, 1978, §5.3 &amp; Fig. 5-1, pp. 5-3..5-4), with live LEDs for
///  <c>SHIFT LOCK</c>, <c>UPPER CASE</c> and <c>LOCAL</c>, left-click press/release, and right-click sticky hold on
///  modifier keys (<c>CTRL</c>, <c>SHIFT</c>, <c>UPPER CASE</c>, <c>REPEAT</c>, <c>BREAK</c>).
/// </summary>
internal sealed class SolKeyboardView : Canvas
{
    private const double Unit = 52;
    private const double Gap = 4;
    private const double Pad = 18;
    private const double HeaderHeight = 28;
    private const double KeyHeight = 48;
    private const double KeypadGap = 26;
    private const double KeypadKeyWidth = 53;

    private static readonly IBrush s_chassis = Brush.Parse("#23252a");
    private static readonly IBrush s_bezel = Brush.Parse("#141518");
    private static readonly IBrush s_walnut = Brush.Parse("#6b3f23");
    private static readonly IBrush s_keyGrey = Brush.Parse("#454850");
    private static readonly IBrush s_keyBlack = Brush.Parse("#1e2026");
    private static readonly IBrush s_keyWhite = Brush.Parse("#e3ded0");
    private static readonly IBrush s_keyPressed = Brush.Parse("#646a78");
    private static readonly IBrush s_keyWhitePressed = Brush.Parse("#c2bcb0");
    private static readonly IBrush s_keyLatched = Brush.Parse("#3c5e8a");
    private static readonly IBrush s_legend = Brush.Parse("#f0eadb");
    private static readonly IBrush s_dimLegend = Brush.Parse("#b8b3a6");
    private static readonly IBrush s_darkLegend = Brush.Parse("#1c1e24");
    private static readonly IBrush s_ledOff = Brush.Parse("#4a1216");
    private static readonly IBrush s_ledOn = Brush.Parse("#ff4a36");
    private static readonly Pen s_keyEdge = new(Brush.Parse("#111215"), 1.5);
    private static readonly Pen s_latchedEdge = new(Brush.Parse("#8ec5ff"), 2);
    private static readonly Typeface s_face = new("Helvetica, Arial, Liberation Sans, sans-serif");
    private static readonly Typeface s_boldFace = new(s_face.FontFamily, weight: FontWeight.Bold);

    private readonly MachineHost _host;
    private readonly bool _isSol20;
    private readonly IReadOnlyList<SolKeyCap> _caps;
    private readonly HashSet<SolKey> _pressed = [];
    private readonly HashSet<SolKey> _latched = [];
    private readonly FrontPanelFace _face;
    private SolKey? _pointerKey;
    private (bool UpperCase, bool ShiftLock, bool Local) _leds;

    /// <summary>
    ///  Creates the keyboard view for a Sol-20 or Sol-10 host.
    /// </summary>
    /// <param name="host">The Sol machine host.</param>
    internal SolKeyboardView(MachineHost host)
    {
        _host = host;
        _isSol20 = host.IsSol20Keyboard;
        _caps = BuildLayout(_isSol20);
        double maxX = _caps.Max(cap => cap.X + cap.Width);
        Width = maxX + Pad;
        Height = HeaderHeight + Pad + (5 * Unit) - Gap + Pad;
        AutomationProperties.SetName(this, _isSol20 ? "Sol-20 keyboard" : "Sol-10 keyboard");

        _face = new(Draw) { Width = Width, Height = Height };
        Children.Add(_face);
        foreach (SolKeyCap cap in _caps) { AddKeyButton(cap); }
        Refresh();
    }

    /// <summary>
    ///  Gets the physical key caps laid out on this keyboard (85 on Sol-20, 70 on Sol-10).
    /// </summary>
    internal IReadOnlyList<SolKeyCap> Caps => _caps;

    /// <summary>
    ///  Gets whether the given key is latched down by right-click.
    /// </summary>
    /// <param name="key">The physical key.</param>
    /// <returns>Whether the key is sticky-held.</returns>
    internal bool IsLatched(SolKey key) => _latched.Contains(key);

    /// <summary>
    ///  Builds the physical 5-row Sol keyboard layout matching Fig. 5-1 / photo <c>X-20</c>.
    /// </summary>
    /// <param name="includeKeypad">Whether to include the Sol-20's 15-key right arithmetic keypad.</param>
    /// <returns>The 85 key caps for Sol-20 or 70 key caps for Sol-10.</returns>
    internal static IReadOnlyList<SolKeyCap> BuildLayout(bool includeKeypad)
    {
        List<SolKeyCap> caps = [];
        double top = HeaderHeight + Pad;

        void AddRow(
            int row,
            (SolKey Key, string Top, string Bottom, double Units, bool Led, bool Hold, SolKeyTone Tone)[] keys)
        {
            double x = Pad;
            double y = top + (row * Unit);
            foreach ((SolKey key, string upper, string lower, double units, bool led, bool hold, SolKeyTone tone) in keys)
            {
                double width = (units * Unit) - Gap;
                caps.Add(new(key, upper, lower, x, y, width, KeyHeight, led, hold, tone));
                x += units * Unit;
            }
        }

        // Row 1 (16 keys, 16.5 units — 0.5u step inset on the top right per Fig. 5-1 / PCB 104002)
        AddRow(0,
        [
            (SolKey.Escape, "ESCAPE", "", 1.5, false, false, SolKeyTone.Black),
            (SolKey.D1, "!", "1", 1, false, false, SolKeyTone.Grey),
            (SolKey.D2, "\"", "2", 1, false, false, SolKeyTone.Grey),
            (SolKey.D3, "#", "3", 1, false, false, SolKeyTone.Grey),
            (SolKey.D4, "$", "4", 1, false, false, SolKeyTone.Grey),
            (SolKey.D5, "%", "5", 1, false, false, SolKeyTone.Grey),
            (SolKey.D6, "&", "6", 1, false, false, SolKeyTone.Grey),
            (SolKey.D7, "'", "7", 1, false, false, SolKeyTone.Grey),
            (SolKey.D8, "(", "8", 1, false, false, SolKeyTone.Grey),
            (SolKey.D9, ")", "9", 1, false, false, SolKeyTone.Grey),
            (SolKey.D0, "", "Ø", 1, false, false, SolKeyTone.Grey),
            (SolKey.Minus, "=", "-", 1, false, false, SolKeyTone.Grey),
            (SolKey.Caret, "~", "^", 1, false, false, SolKeyTone.Grey),
            (SolKey.LeftBracket, "{", "[", 1, false, false, SolKeyTone.Grey),
            (SolKey.Backslash, "|", "\\", 1, false, false, SolKeyTone.Grey),
            (SolKey.RightBracket, "}", "]", 1, false, false, SolKeyTone.Grey),
        ]);

        // Row 2 (16 keys, 17.0 units)
        AddRow(1,
        [
            (SolKey.Break, "BREAK", "", 1.0, false, true, SolKeyTone.White),
            (SolKey.Tab, "TAB", "", 1.25, false, false, SolKeyTone.Black),
            (SolKey.Q, "Q", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.W, "W", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.E, "E", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.R, "R", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.T, "T", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.Y, "Y", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.U, "U", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.I, "I", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.O, "O", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.P, "P", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.At, "`", "@", 1, false, false, SolKeyTone.Grey),
            (SolKey.Return, "RETURN", "", 1.75, false, false, SolKeyTone.Black),
            (SolKey.LineFeed, "LINE\nFEED", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Load, "LOAD", "", 1.0, false, false, SolKeyTone.White),
        ]);

        // Row 3 (16 keys, 17.0 units — _ over DEL sits after :/∗ before REPEAT)
        AddRow(2,
        [
            (SolKey.Control, "CTRL", "", 1.25, false, true, SolKeyTone.Black),
            (SolKey.ShiftLock, "SHIFT\nLOCK", "", 1.5, true, false, SolKeyTone.Grey),
            (SolKey.A, "A", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.S, "S", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.D, "D", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.F, "F", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.G, "G", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.H, "H", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.J, "J", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.K, "K", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.L, "L", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.Semicolon, "+", ";", 1, false, false, SolKeyTone.Grey),
            (SolKey.Colon, "*", ":", 1, false, false, SolKeyTone.Grey),
            (SolKey.Delete, "_", "DEL", 1, false, false, SolKeyTone.Grey),
            (SolKey.Repeat, "REPEAT", "", 1.25, false, true, SolKeyTone.Black),
            (SolKey.RightControl, "CTRL", "", 1.0, false, true, SolKeyTone.Black),
        ]);

        // Row 4 (14 keys, 17.0 units)
        AddRow(3,
        [
            (SolKey.UpperCase, "UPPER\nCASE", "", 1.5, true, true, SolKeyTone.White),
            (SolKey.Shift, "SHIFT", "", 1.75, false, true, SolKeyTone.Grey),
            (SolKey.Z, "Z", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.X, "X", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.C, "C", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.V, "V", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.B, "B", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.N, "N", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.M, "M", "", 1, false, false, SolKeyTone.Grey),
            (SolKey.Comma, "<", ",", 1, false, false, SolKeyTone.Grey),
            (SolKey.Period, ">", ".", 1, false, false, SolKeyTone.Grey),
            (SolKey.Slash, "?", "/", 1, false, false, SolKeyTone.Grey),
            (SolKey.RightShift, "SHIFT", "", 2.0, false, true, SolKeyTone.Grey),
            (SolKey.ModeSelect, "MODE\nSELECT", "", 1.75, false, false, SolKeyTone.White),
        ]);

        // Row 5 (8 keys, 17.0 units)
        AddRow(4,
        [
            (SolKey.Local, "LOCAL", "", 1.5, true, false, SolKeyTone.White),
            (SolKey.Up, "↑", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Left, "←", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Space, "SPACE", "", 9.5, false, false, SolKeyTone.Grey),
            (SolKey.Right, "→", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Down, "↓", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Home, "HOME\nCURSOR", "", 1.0, false, false, SolKeyTone.Black),
            (SolKey.Clear, "CLEAR", "", 1.0, false, false, SolKeyTone.Black),
        ]);

        if (includeKeypad)
        {
            double keypadLeft = Pad + (17.0 * Unit) - Gap + KeypadGap;
            (SolKey Key, string Label, SolKeyTone Tone)[,] pad =
            {
                {
                    (SolKey.KeypadMinus, "-", SolKeyTone.Black),
                    (SolKey.KeypadAsterisk, "*", SolKeyTone.Black),
                    (SolKey.KeypadSlash, "÷", SolKeyTone.Black)
                },
                {
                    (SolKey.Keypad7, "7", SolKeyTone.Grey),
                    (SolKey.Keypad8, "8", SolKeyTone.Grey),
                    (SolKey.Keypad9, "9", SolKeyTone.Grey)
                },
                {
                    (SolKey.Keypad4, "4", SolKeyTone.Grey),
                    (SolKey.Keypad5, "5", SolKeyTone.Grey),
                    (SolKey.Keypad6, "6", SolKeyTone.Grey)
                },
                {
                    (SolKey.Keypad1, "1", SolKeyTone.Grey),
                    (SolKey.Keypad2, "2", SolKeyTone.Grey),
                    (SolKey.Keypad3, "3", SolKeyTone.Grey)
                },
                {
                    (SolKey.Keypad0, "0", SolKeyTone.Grey),
                    (SolKey.KeypadPeriod, ".", SolKeyTone.Black),
                    (SolKey.KeypadPlus, "+", SolKeyTone.Black)
                },
            };

            for (int row = 0; row < 5; row++)
            {
                for (int column = 0; column < 3; column++)
                {
                    (SolKey key, string label, SolKeyTone tone) = pad[row, column];
                    double x = keypadLeft + (column * (KeypadKeyWidth + Gap));
                    double y = top + (row * Unit);
                    caps.Add(new(key, label, "", x, y, KeypadKeyWidth, KeyHeight, Tone: tone));
                }
            }
        }

        return caps;
    }

    /// <summary>
    ///  Polls the three keyboard indicator LEDs and redraws when they change.
    /// </summary>
    internal void Refresh()
    {
        (bool UpperCase, bool ShiftLock, bool Local) leds = _host.SolKeyboardLeds();
        if (leds != _leds)
        {
            _leds = leds;
            _face.InvalidateVisual();
        }
    }

    /// <summary>
    ///  Presses a key cap programmatically or from a pointer press.
    /// </summary>
    /// <param name="key">The key to press.</param>
    /// <returns>Whether the press triggered a hardware restart (<c>UPPER CASE</c> + <c>REPEAT</c>).</returns>
    internal bool Press(SolKey key)
    {
        bool restarted = false;
        if (_pressed.Add(key) && !_latched.Contains(key))
        {
            restarted = _host.PressSolKey(key, down: true);
        }

        _leds = _host.SolKeyboardLeds();
        _face.InvalidateVisual();
        return restarted;
    }

    /// <summary>
    ///  Releases a key cap unless it is sticky-latched by right-click.
    /// </summary>
    /// <param name="key">The key to release.</param>
    internal void Release(SolKey key)
    {
        if (_pressed.Remove(key) && !_latched.Contains(key))
        {
            _host.PressSolKey(key, down: false);
        }

        _leds = _host.SolKeyboardLeds();
        _face.InvalidateVisual();
    }

    /// <summary>
    ///  Toggles the sticky right-click latch for a holdable modifier key.
    /// </summary>
    /// <param name="key">The holdable key to toggle.</param>
    /// <returns>Whether the toggle triggered a hardware restart (<c>UPPER CASE</c> + <c>REPEAT</c>).</returns>
    internal bool ToggleHold(SolKey key)
    {
        bool restarted = false;
        if (_latched.Remove(key))
        {
            if (!_pressed.Contains(key))
            {
                _host.PressSolKey(key, down: false);
            }
        }
        else
        {
            _latched.Add(key);
            if (!_pressed.Contains(key))
            {
                restarted = _host.PressSolKey(key, down: true);
            }
        }

        _leds = _host.SolKeyboardLeds();
        _face.InvalidateVisual();
        return restarted;
    }

    /// <summary>
    ///  Releases any momentary pointer presses (such as when the window loses focus), keeping right-click sticky
    ///  modifiers latched.
    /// </summary>
    internal void ReleaseMomentary()
    {
        if (_pressed.Count == 0 && _pointerKey is null) { return; }
        HashSet<SolKey> toRelease = [.. _pressed];
        _pressed.Clear();
        _pointerKey = null;
        foreach (SolKey key in toRelease)
        {
            if (!_latched.Contains(key))
            {
                _host.PressSolKey(key, down: false);
            }
        }

        _leds = _host.SolKeyboardLeds();
        _face.InvalidateVisual();
    }

    /// <summary>
    ///  Releases every key currently pressed or sticky-held.
    /// </summary>
    internal void ReleaseAll()
    {
        HashSet<SolKey> toRelease = [.. _pressed, .. _latched];
        _pressed.Clear();
        _latched.Clear();
        _pointerKey = null;
        foreach (SolKey key in toRelease)
        {
            _host.PressSolKey(key, down: false);
        }

        _leds = _host.SolKeyboardLeds();
        _face.InvalidateVisual();
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        Point point = e.GetPosition(this);
        if (HitTest(point) is not { } cap) { return; }

        PointerPointProperties props = e.GetCurrentPoint(this).Properties;
        if (props.IsRightButtonPressed && cap.Holdable)
        {
            ToggleHold(cap.Key);
            e.Handled = true;
            return;
        }

        if (props.IsLeftButtonPressed)
        {
            _pointerKey = cap.Key;
            e.Pointer.Capture(this);
            Press(cap.Key);
            e.Handled = true;
        }
    }

    /// <inheritdoc/>
    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (_pointerKey is { } key)
        {
            _pointerKey = null;
            e.Pointer.Capture(control: null);
            Release(key);
            e.Handled = true;
        }
    }

    /// <inheritdoc/>
    protected override void OnPointerCaptureLost(PointerCaptureLostEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        if (_pointerKey is { } key)
        {
            _pointerKey = null;
            Release(key);
        }
    }

    private void AddKeyButton(SolKeyCap cap)
    {
        FlatButton button = new(new Panel(), cap.AccessibleName, rest: null, Palette.ToolbarHover)
        {
            Width = cap.Width,
            Height = cap.Height,
            CornerRadius = new CornerRadius(5)
        };

        // Keyboard activation (Space/Enter) and automation Invoke pulse a regular key or toggle a holdable modifier.
        button.Click += (_, _) =>
        {
            if (cap.Holdable)
            {
                ToggleHold(cap.Key);
            }
            else
            {
                Press(cap.Key);
                Release(cap.Key);
            }
        };

        // Keep right-click sticky hold and momentary press-and-release pointer behavior intact over each key cap.
        button.AddHandler(PointerPressedEvent, (_, e) =>
        {
            PointerPointProperties props = e.GetCurrentPoint(button).Properties;
            if (props.IsRightButtonPressed && cap.Holdable)
            {
                ToggleHold(cap.Key);
                e.Handled = true;
            }
            else if (props.IsLeftButtonPressed)
            {
                _pointerKey = cap.Key;
                e.Pointer.Capture(this);
                Press(cap.Key);
                e.Handled = true;
            }
        }, Avalonia.Interactivity.RoutingStrategies.Tunnel);

        SetLeft(button, cap.X);
        SetTop(button, cap.Y);
        Children.Add(button);
    }

    private SolKeyCap? HitTest(Point point)
    {
        for (int index = 0; index < _caps.Count; index++)
        {
            SolKeyCap cap = _caps[index];
            if (point.X >= cap.X
                && point.X <= cap.X + cap.Width
                && point.Y >= cap.Y
                && point.Y <= cap.Y + cap.Height)
            {
                return cap;
            }
        }

        return null;
    }

    private void Draw(DrawingContext context)
    {
        // Outer walnut side trim + dark Sol bezel.
        context.FillRectangle(s_walnut, new Rect(0, 0, Width, Height));
        context.FillRectangle(s_chassis, new Rect(10, 0, Width - 20, Height));
        context.FillRectangle(s_bezel, new Rect(Pad - 6, HeaderHeight + Pad - 6, Width - (2 * Pad) + 12, (5 * Unit) - Gap + 12));

        FormattedText heading = new(
            _isSol20 ? "SOL-20 TERMINAL COMPUTER · 85 KEYS" : "SOL-10 TERMINAL COMPUTER · 70 KEYS",
            CultureInfo.InvariantCulture,
            FlowDirection.LeftToRight,
            s_boldFace,
            12,
            s_legend);

        context.DrawText(heading, new Point(Pad, 9));

        FormattedText hint = new(
            "Right-click modifiers (CTRL, SHIFT, UPPER CASE, REPEAT, BREAK) to hold",
            CultureInfo.InvariantCulture,
            FlowDirection.LeftToRight,
            s_face,
            10.5,
            s_dimLegend);

        context.DrawText(hint, new Point(Width - Pad - hint.Width, 10));

        for (int index = 0; index < _caps.Count; index++)
        {
            DrawCap(context, _caps[index]);
        }
    }

    private void DrawCap(DrawingContext context, SolKeyCap cap)
    {
        bool latched = _latched.Contains(cap.Key);
        bool pressed = _pressed.Contains(cap.Key);
        IBrush baseFill = cap.Tone switch
        {
            SolKeyTone.Black => s_keyBlack,
            SolKeyTone.White => s_keyWhite,
            _ => s_keyGrey
        };

        IBrush fill = latched
            ? s_keyLatched
            : pressed
                ? (cap.Tone == SolKeyTone.White ? s_keyWhitePressed : s_keyPressed)
                : baseFill;

        IBrush primaryBrush = !latched && cap.Tone == SolKeyTone.White ? s_darkLegend : s_legend;
        IBrush secondaryBrush = !latched && cap.Tone == SolKeyTone.White ? s_darkLegend : s_dimLegend;

        Pen edge = latched ? s_latchedEdge : s_keyEdge;
        Rect rect = new(cap.X, cap.Y, cap.Width, cap.Height);
        context.DrawRectangle(fill, edge, rect, 4, 4);

        double labelLeft = cap.X;
        double labelWidth = cap.Width;

        if (cap.HasLed)
        {
            bool lit = cap.Key switch
            {
                SolKey.UpperCase => _leds.UpperCase,
                SolKey.ShiftLock => _leds.ShiftLock,
                SolKey.Local => _leds.Local,
                _ => false,
            };

            // On the physical Sol keyboard (Fig. 5-1), the LED sits near the left edge of the cap.
            Point ledCenter = new(cap.X + 11, cap.Y + (cap.Height / 2));
            if (lit)
            {
                using (context.PushOpacity(0.35))
                {
                    context.DrawEllipse(s_ledOn, pen: null, ledCenter, 6.5, 6.5);
                }
            }

            context.DrawEllipse(lit ? s_ledOn : s_ledOff, pen: null, ledCenter, 3.8, 3.8);
            labelLeft += 18;
            labelWidth = Math.Max(8, labelWidth - 20);
        }

        if (cap.Key == SolKey.Space)
        {
            return;
        }

        if (cap.Bottom.Length == 0)
        {
            int longestLine = cap.Top.Split('\n').Max(line => line.Length);
            double fontSize = longestLine <= 2 ? 14 : longestLine <= 6 ? 9.5 : 8.5;
            FormattedText text = new(
                cap.Top,
                CultureInfo.InvariantCulture,
                FlowDirection.LeftToRight,
                s_boldFace,
                fontSize,
                primaryBrush)
            {
                TextAlignment = TextAlignment.Center
            };

            double textX = labelLeft + ((labelWidth - text.Width) / 2);
            double textY = cap.Y + ((cap.Height - text.Height) / 2);
            context.DrawText(text, new Point(textX, textY));
        }
        else
        {
            FormattedText upper = new(
                cap.Top,
                CultureInfo.InvariantCulture,
                FlowDirection.LeftToRight,
                s_face,
                11,
                secondaryBrush);

            FormattedText lower = new(
                cap.Bottom,
                CultureInfo.InvariantCulture,
                FlowDirection.LeftToRight,
                s_boldFace,
                cap.Bottom.Length > 1 ? 10 : 13,
                primaryBrush);

            context.DrawText(upper, new Point(labelLeft + ((labelWidth - upper.Width) / 2), cap.Y + 6));
            context.DrawText(lower, new Point(labelLeft + ((labelWidth - lower.Width) / 2), cap.Y + 24));
        }
    }
}
