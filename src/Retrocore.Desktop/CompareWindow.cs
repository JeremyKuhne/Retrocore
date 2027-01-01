// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The window that compares images.
/// </summary>
internal sealed class CompareWindow : Window
{
    private readonly DesktopSettings _settings;
    private readonly CancellationTokenSource _closed = new();
    private readonly LayoutTransformControl _zoom = new();
    private readonly LayoutTransformControl _overlayZoom = new();
    private readonly Panel _overlay = new();
    private readonly StackPanel _notifications = new()
    {
        HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Bottom
    };

    private readonly ComparePicker _picker;

    /// <summary>
    ///  Makes the window, with nothing to compare yet.
    /// </summary>
    /// <param name="session">The machine shown.</param>
    /// <param name="settings">The settings.</param>
    /// <param name="open">Gives the images that are open elsewhere, to choose from.</param>
    internal CompareWindow(MachineSession session, DesktopSettings settings, Func<IEnumerable<ComparedImage>> open)
    {
        _settings = settings;
        Title = "Compare Images";

        // Wide enough for the bytes of both beside each other, where the screen is.
        Size screen = Screens.Primary is { } primary ? primary.WorkingArea.Size.ToSize(primary.Scaling) : new Size(1280, 860);
        Width = Math.Min(1400, screen.Width * 0.95);
        Height = Math.Min(860, screen.Height * 0.9);
        MinWidth = 560;
        MinHeight = 360;
        TitleIcon.Follow(this, "diff");
        this.Themed(BackgroundProperty, Palette.Editor);
        View = new(session, settings);
        View.Failed += (_, why) => Notification.Show(_notifications, why);
        View.PickAsked += (_, asked) => _ = Pick(asked.First, asked.At);
        _picker = new(this, _overlay, () => View.Images.Concat(open()), _closed.Token);
        _zoom.Child = View;
        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        ApplyZoom();
        Content = new Panel { Children = { _zoom, _overlayZoom } };
        AddHandler(KeyDownEvent, OnKey, RoutingStrategies.Tunnel);
        AddHandler(
            PointerWheelChangedEvent,
            (_, e) =>
            {
                if ((e.AppModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
                ZoomAsked?.Invoke(this, _settings.NextZoom(larger: e.Delta.Y > 0));
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        Closed += (_, _) =>
        {
            _closed.Cancel();
            View.Stop();
        };
    }

    /// <summary>
    ///  Raised to zoom every window, in percent.
    /// </summary>
    internal event EventHandler<int>? ZoomAsked;

    /// <summary>
    ///  Gets the comparison.
    /// </summary>
    internal CompareView View { get; }

    /// <summary>
    ///  Takes the zoom from the settings.
    /// </summary>
    internal void ApplyZoom()
    {
        ScaleTransform transform = new(_settings.Scale, _settings.Scale);
        _zoom.LayoutTransform = transform;
        _overlayZoom.LayoutTransform = transform;
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (_settings.ZoomFor(e.Key, e.AppModifiers) is { } zoom)
        {
            ZoomAsked?.Invoke(this, zoom);
            e.Handled = true;
            return;
        }

        // A dialog has its own keys.
        if (_overlay.Children.Count != 0) { return; }
        switch (e.Key, e.AppModifiers)
        {
            case (Key.F8, KeyModifiers.None):
                View.Step(1);
                break;
            case (Key.F8, KeyModifiers.Shift):
                View.Step(-1);
                break;
            case (Key.Escape, KeyModifiers.None) when !View.IsChoosing:
                Close();
                break;
            default:
                return;
        }

        e.Handled = true;
    }

    // Asks for another image in place of one that is compared.
    private async Task Pick(bool first, Control at)
    {
        if (_overlay.Children.Count != 0 || View.Beside is not { } beside) { return; }
        IReadOnlyList<ComparedImage> images = View.Images;
        ComparedImage against = images[0];
        ComparedImage? picked = await _picker.Choose(first ? beside : against, first ? against : beside, Task.Run(ComparePicker.Offers), at);

        // Others can be compared by now, as the other windows ask for that too.
        if (picked is not null && View.Images == images) { await View.Replace(first, picked); }
    }
}
