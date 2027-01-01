// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using System.Globalization;

namespace Retrocore.Desktop;

/// <summary>
///  What there is to say and do about a newer version, in the settings and in the status bar's panel.
/// </summary>
internal sealed class UpdateView : StackPanel
{
    private readonly AppUpdates _updates;
    private readonly bool _isPanel;
    private readonly Func<string?> _blocked;
    private readonly Action _restart;
    private readonly ProgressBar _progress = new()
    {
        Height = 4,
        MinHeight = 4,
        MinWidth = 0,
        Margin = new Thickness(0, 4),
    };

    private readonly DispatcherTimer _look = new() { Interval = TimeSpan.FromSeconds(1) };
    private TextBlock? _detail;
    private FlatButton? _install;
    private FlatButton? _first;

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="updates">The updates.</param>
    /// <param name="isPanel">
    ///  Whether it is the status bar's, which puts a version off where the settings skip it.
    /// </param>
    /// <param name="blocked">Says what keeps the app from restarting now, or null for nothing.</param>
    /// <param name="restart">Restarts the app to install the newer version.</param>
    internal UpdateView(AppUpdates updates, bool isPanel, Func<string?> blocked, Action restart)
    {
        _updates = updates;
        _isPanel = isPanel;
        _blocked = blocked;
        _restart = restart;
        AutomationProperties.SetName(_progress, "Download");
        updates.Changed += (_, _) => Show();
        updates.Progressed += (_, _) => _progress.Value = updates.Percent;

        // A machine and another copy of the app start and stop as they like.
        _look.Tick += (_, _) => ShowBlocked();
        AttachedToVisualTree += (_, _) =>
        {
            Show();
            _look.Start();
        };

        DetachedFromVisualTree += (_, _) => _look.Stop();
        Show();
    }

    /// <summary>
    ///  Raised when what was pressed ends the panel's use.
    /// </summary>
    internal event EventHandler? Done;

    /// <summary>
    ///  Makes a link.
    /// </summary>
    /// <param name="text">Its text.</param>
    /// <param name="address">The page it opens, or null for one that does something else.</param>
    /// <returns>The link.</returns>
    internal static HyperlinkButton Link(string text, string? address) => new()
    {
        // Its edge would put its text a pixel off the text above and below it.
        Content = new TextBlock
        {
            Text = text,
            TextDecorations = [],
        }.Themed(TextBlock.ForegroundProperty, Palette.Link),
        NavigateUri = address is null ? null : new(address),
        FontSize = 12,
        Padding = default,
        BorderThickness = default,
        MinHeight = 0,
        HorizontalAlignment = HorizontalAlignment.Left,
        VerticalAlignment = VerticalAlignment.Center,
    };

    private void Show()
    {
        bool hadFocus = IsKeyboardFocusWithin;
        _progress.Value = _updates.Percent;
        _detail = null;
        _install = null;
        Children.Clear();
        string? version = _updates.NewVersion;
        switch (_updates.State)
        {
            case UpdateState.NotInstalled:
                Add("This copy does not update itself", Small("It was not installed. New versions are on GitHub."));
                break;
            case UpdateState.Unchecked:
                Add(_updates.IsFoundNewer ? "A newer version was found" : "Not checked for updates yet", When(), CheckButton());
                break;
            case UpdateState.Checking:
                // With its button, dimmed, so the keyboard's focus has somewhere to stay.
                FlatButton checking = CheckButton();
                checking.Blocked = "Checking now";
                Add("Checking for updates…", detail: null, checking);
                break;
            case UpdateState.CheckFailed:
                Add("Could not check for updates", Small("The update page could not be reached."), CheckButton());
                break;
            case UpdateState.Latest:
                Add("Up to date", When(), CheckButton());
                break;
            case UpdateState.Available when _isPanel:
                Add(
                    $"Retrocore {version} is available. You have {AppUpdates.Version.Number}.",
                    Link("What's New", AppUpdates.NewsPage),
                    UpdateButton(),
                    Button("Later", primary: false, () =>
                    {
                        Done?.Invoke(this, EventArgs.Empty);
                        _updates.PutOff();
                    }));

                break;
            case UpdateState.Available:
                StackPanel detail = new()
                {
                    Orientation = Orientation.Horizontal,
                    Children =
                    {
                        Small(SizeText(_updates.Size)),
                        Dot(),
                        Link("What's New", AppUpdates.NewsPage),
                        Dot(),
                    },
                };

                if (_updates.IsSkipped)
                {
                    detail.Children.Add(Small("Skipped"));
                }
                else
                {
                    HyperlinkButton skip = Link("Skip", address: null);
                    ToolTip.SetTip(skip, "Say no more of this version");
                    skip.Click += (_, _) => _updates.Skip();
                    detail.Children.Add(skip);
                }

                Add($"{version} is available", detail, UpdateButton());
                break;
            case UpdateState.Downloading:
                Add($"Downloading {version}…", _progress, Button("Cancel", primary: false, _updates.CancelDownload));
                break;
            case UpdateState.DownloadFailed:
                Add($"Could not download {version}", detail: null, Button("Try Again", primary: true, () => _ = _updates.TryAgain()));
                break;
            case UpdateState.Ready:
                _detail = Small("");
                _install = Button("Restart to Update", primary: true, () =>
                {
                    ShowBlocked();
                    if (_install?.Blocked is not null) { return; }
                    Done?.Invoke(this, EventArgs.Empty);
                    _restart();
                });

                Add($"{version} is ready to install", _detail, _install);
                ShowBlocked();
                break;
        }

        if (hadFocus && _first is not null) { _first.Focus(); }
    }

    private void ShowBlocked()
    {
        if (_install is null || _detail is null) { return; }
        string? reason = _blocked();
        _install.Blocked = reason;
        _detail.Text = reason ?? "Closes and opens again.";
    }

    private FlatButton CheckButton() => Button("Check Now", primary: false, () => _ = _updates.Check(asked: true));

    private FlatButton UpdateButton() => Button("Update", primary: true, () => _ = _updates.Download());

    // Lays out what there is to say: the panel has its buttons below it, and the settings have theirs at the right.
    private void Add(string text, Control? detail, params ReadOnlySpan<FlatButton> buttons)
    {
        _first = buttons is [{ } first, ..] ? first : null;
        StackPanel said = new()
        {
            Spacing = 3,
            VerticalAlignment = VerticalAlignment.Center,
            Children =
            {
                new TextBlock
                {
                    Text = text,
                    FontSize = 13,
                    TextWrapping = TextWrapping.Wrap,
                }.Themed(TextBlock.ForegroundProperty, Palette.Text)
            },
        };

        // It may still be in the layout it was in before.
        if (detail?.Parent is Panel before) { before.Children.Remove(detail); }
        if (detail is not null) { said.Children.Add(detail); }
        StackPanel pressed = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            VerticalAlignment = VerticalAlignment.Center,
        };

        foreach (FlatButton button in buttons) { pressed.Children.Add(button); }
        if (_isPanel)
        {
            pressed.Margin = new Thickness(0, 10, 0, 0);
            pressed.IsVisible = buttons.Length != 0;
            Children.AddRange([said, pressed]);
            return;
        }

        said.Margin = new Thickness(0, 0, 12, 0);
        Grid.SetColumn(pressed, 1);
        Children.Add(new Grid
        {
            ColumnDefinitions = [new ColumnDefinition(GridLength.Star), new ColumnDefinition(GridLength.Auto)],
            Children = { said, pressed },
        });
    }

    private static TextBlock Small(string text) => new TextBlock
    {
        Text = text,
        FontSize = 12,
        Opacity = 0.7,
        TextWrapping = TextWrapping.Wrap,
        VerticalAlignment = VerticalAlignment.Center,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private static TextBlock Dot()
    {
        TextBlock dot = Small("·");
        dot.Margin = new Thickness(5, 0);
        return dot;
    }

    private static FlatButton Button(string text, bool primary, Action press)
    {
        FlatButton button = FlatButton.Text(text, primary);
        button.Click += (_, _) => press();
        return button;
    }

    private static string SizeText(long bytes) => bytes < 1_000_000 ? "Less than 1 MB" : $"{bytes / 1e6:0} MB";

    // When it last looked, as the person would say it.
    private TextBlock? When()
    {
        if (_updates.Checked is not { } then) { return null; }
        string time = then.ToString("t", CultureInfo.CurrentCulture);
        return Small((DateTime.Today - then.Date).Days switch
        {
            0 => $"Checked today at {time}",
            1 => $"Checked yesterday at {time}",
            _ => $"Checked on {then.ToString("d", CultureInfo.CurrentCulture)}"
        });
    }
}
