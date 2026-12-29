// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Shows what goes with a title over a window: a cheat sheet, or one or more pictures. A PDF opens in the system's own
///  viewer.
/// </summary>
internal sealed class ExtraView : Panel
{
    // The widest or highest that a picture is read for showing. Larger ones are read smaller, as they are not shown larger.
    private const int LargestShown = 2400;

    // Small screens are shown as many whole times larger as fit in this.
    private const int EnlargedTo = 800;

    private readonly IReadOnlyList<TitleExtra> _extras;
    private readonly TextBlock _title = new TextBlock
    {
        FontSize = 16, FontWeight = FontWeight.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly ContentControl _content = new() { MinHeight = 60 };
    private readonly Border _box;
    private readonly FlatButton _close = FlatButton.Icon("close", "Close (Escape)");
    private int _at;

    private ExtraView(Panel layer, IReadOnlyList<TitleExtra> extras, Action closed)
    {
        _extras = extras;
        bool isText = extras[0].Type == ExtraType.Text;
        FlatButton previous = FlatButton.Icon("chevron-left", "Previous (Left)");
        FlatButton next = FlatButton.Icon("chevron-right", "Next (Right)");
        previous.IsVisible = next.IsVisible = extras.Count > 1;
        previous.Click += (_, _) => _ = Go(-1);
        next.Click += (_, _) => _ = Go(1);
        _close.Click += (_, _) => Close();
        _close.Focusable = true;
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 4, Children = { previous, next, _close }
        };

        DockPanel.SetDock(buttons, Dock.Right);
        DockPanel top = new() { Margin = new Thickness(0, 0, 0, 12), Children = { buttons, _title } };
        DockPanel.SetDock(top, Dock.Top);
        _box = new Border
        {
            MaxWidth = isText ? 640 : double.PositiveInfinity,
            HorizontalAlignment = isText ? HorizontalAlignment.Stretch : HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(16, 32),
            Padding = new Thickness(16),
            MinWidth = 240,
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = new DockPanel { Children = { top, _content } },
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Border behind = new() { Background = new SolidColorBrush(Color.Parse("#4D000000")) };
        behind.PointerPressed += (_, _) => Close();
        Children.AddRange([behind, _box]);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Close(); }
            else if (e.Key == Key.Left && !isText) { _ = Go(-1); }
            else if (e.Key == Key.Right && !isText) { _ = Go(1); }
            else { return; }
            e.Handled = true;
        };

        void Close()
        {
            layer.Children.Remove(this);
            closed();
        }
    }

    /// <summary>
    ///  Opens what goes with a title: over the window, or a PDF in the system's viewer.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="layer">The layer its dialogs show in.</param>
    /// <param name="extras">One, or several pictures to go through.</param>
    /// <param name="notify">Says why it did not open.</param>
    /// <param name="closed">What to do once it is closed, which can be before it shows.</param>
    /// <returns>The view once it shows it, or null for none.</returns>
    internal static async Task<ExtraView?> Open(TopLevel window, Panel layer, IReadOnlyList<TitleExtra> extras, Action<string> notify, Action closed)
    {
        if (extras is not [{ } first, ..] || layer.Children.Count != 0) { return null; }
        if (first.Type != ExtraType.Pdf)
        {
            ExtraView view = new(layer, extras, closed);
            layer.Children.Add(view);
            Dispatcher.UIThread.Post(() => view._close.Focus(), DispatcherPriority.Input);
            await view.Go(0);
            return view;
        }

        try
        {
            FileInfo file = new(await Task.Run(first.Find));
            if (!await window.Launcher.LaunchFileInfoAsync(file))
            {
                notify($"Nothing here opens PDF files. {first.Name} is {file.FullName}.");
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            notify($"Could not open {first.Name}: {exception.Message}");
        }

        return null;
    }

    /// <summary>
    ///  Reads a Markdown file that goes with a title. Not on the UI thread.
    /// </summary>
    /// <param name="extra">The file.</param>
    /// <returns>Its text.</returns>
    /// <exception cref="IOException">It is missing, not what it says, or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal static string ReadText(TitleExtra extra) => File.ReadAllText(extra.Find());

    /// <summary>
    ///  Reads a picture that goes with a title. Not on the UI thread.
    /// </summary>
    /// <param name="extra">The picture.</param>
    /// <param name="largest">The width or height it is read at when it is wider or higher.</param>
    /// <returns>The picture, or null when it is damaged.</returns>
    /// <exception cref="IOException">It is missing, not what it says, or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal static Bitmap? ReadPicture(TitleExtra extra, int largest)
    {
        using FileStream stream = new(extra.Find(), FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete);
        (int width, int height) = PictureSize.Read(stream) ?? default;
        stream.Position = 0;
        try
        {
            if (Math.Max(width, height) <= largest) { return new Bitmap(stream); }
            return width >= height ? Bitmap.DecodeToWidth(stream, largest) : Bitmap.DecodeToHeight(stream, largest);
        }
        catch (Exception exception) when (exception is not (IOException or UnauthorizedAccessException))
        {
            // The decoder says in several ways that it is no picture after all, or that there is no memory for it.
            return null;
        }
    }

    private async Task Go(int by)
    {
        int at = _at = (_at + by + _extras.Count) % _extras.Count;
        TitleExtra extra = _extras[at];
        _title.Text = _extras.Count > 1 ? $"{extra.Name} ({at + 1} of {_extras.Count})" : extra.Name;
        Control shown;
        try
        {
            if (extra.Type == ExtraType.Text)
            {
                string text = await Task.Run(() => ReadText(extra));
                shown = new ScrollViewer { Content = MarkdownView.Render(text) };
            }
            else
            {
                Bitmap? picture = await Task.Run(() => ReadPicture(extra, LargestShown));
                shown = picture is null ? Said($"{extra.Path} is damaged.") : Picture(picture, extra.Name);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            shown = Said(exception.Message);
        }

        // Another was asked for meanwhile.
        if (_at == at) { _content.Content = shown; }
    }

    /// <summary>
    ///  Makes the control that shows a picture, a small screen a whole number of times larger.
    /// </summary>
    /// <param name="picture">The picture.</param>
    /// <param name="name">Its name, for a screen reader.</param>
    /// <returns>The control.</returns>
    internal static Image Picture(Bitmap picture, string name)
    {
        int times = Math.Max(1, EnlargedTo / Math.Max(1, Math.Max(picture.PixelSize.Width, picture.PixelSize.Height)));
        Image image = new()
        {
            Source = picture,
            Stretch = Stretch.Uniform,
            MaxWidth = picture.PixelSize.Width * times,
            MaxHeight = picture.PixelSize.Height * times,
        };

        RenderOptions.SetBitmapInterpolationMode(image, times > 1 ? BitmapInterpolationMode.None : BitmapInterpolationMode.HighQuality);
        AutomationProperties.SetName(image, name);
        return image;
    }

    private static TextBlock Said(string text) => new TextBlock
    {
        Text = text, FontSize = 13, TextWrapping = TextWrapping.Wrap, MaxWidth = 500
    }.Themed(TextBlock.ForegroundProperty, Palette.Dim);
}
