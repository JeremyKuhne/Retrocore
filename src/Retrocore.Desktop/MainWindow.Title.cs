// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

// The library's title that the machine was started from, beside its picture.
internal sealed partial class MainWindow
{
    private readonly TitlePane _titlePane = new();
    private readonly LayoutTransformControl _titleZoom = new() { IsVisible = false };
    // Why there is no cheat sheet to show, on its button.
    private const string NoTitle = "Cheat Sheet: start a title from the media library to see its own";

    private readonly FlatButton _titleStatus;

    // The machine file whose title is shown or being looked for.
    private string? _titleFor;

    // The machine file whose title was asked for with the status bar's button, which shows it without a cheat sheet too.
    private string? _titleAsked;
    private PlayedTitle? _title;
    private bool _takingScreenshot;

    /// <summary>
    ///  Gets the title that the machine was started from, once it is found.
    /// </summary>
    internal PlayedTitle? PlayedTitle => _title;

    /// <summary>
    ///  Gets whether the title's cheat sheet shows beside the machine.
    /// </summary>
    internal bool ShowsTitle => _titleZoom.IsVisible;

    private double TitleWidth => _titleZoom.IsVisible ? TitlePane.PaneWidth * _settings.Scale : 0;

    private void BuildTitlePane()
    {
        _titlePane.Width = TitlePane.PaneWidth;
        _titleZoom.Child = _titlePane;
        _titlePane.CloseAsked += (_, _) => ToggleTitle();
        _titlePane.ExtrasAsked += (_, extras) => _ = OpenExtras(extras);

        // The keyboard goes back to the machine after each.
        _titlePane.ScreenshotAsked += (_, _) =>
        {
            _screen.Focus();
            _ = UseAsScreenshot();
        };

        _titlePane.SaveAsked += (_, drive) =>
        {
            _screen.Focus();
            _ = _machinePane.Save(drive);
        };

        // The cheat sheet can have been written in, or another picture added, in another window.
        Activated += (_, _) =>
        {
            if (_title is not null) { _ = FindTitle(); }
        };
    }

    private async Task OpenExtras(IReadOnlyList<TitleExtra> extras)
    {
        _screen.Focus();
        await ExtraView.Open(this, _overlay, extras, message => Notify(message), closed: () => _screen.Focus());
    }

    // Looks for the title when another machine shows.
    private void FollowTitle(MachineHostSnapshot snapshot, bool running)
    {
        if (_session.MachineFile != _titleFor) { _ = FindTitle(); }
        if (!_titleZoom.IsVisible) { return; }
        _titlePane.Follow(snapshot.Devices.FirstOrDefault(device => device.Media?.Changed == true && device.Can(MediaOperations.Save)), running);
    }

    private async Task FindTitle()
    {
        string? machine = _session.MachineFile;
        if (machine != _titleFor)
        {
            _titleFor = machine;
            _title = null;
            ShowTitle();
        }

        if (machine is null) { return; }
        PlayedTitle? title = await Task.Run(() => PlayedTitle.Find(machine));
        if (_titleFor != machine) { return; }
        bool same = _title is { } shown
            && title is not null
            && title.Library.Root == shown.Library.Root
            && title.Name == shown.Name
            && title.Sheets.SequenceEqual(shown.Sheets)
            && title.Extras.Select(extra => extra.Extra.ToJsonString()).SequenceEqual(shown.Extras.Select(extra => extra.Extra.ToJsonString()));

        // Showing it again would lose the place it was scrolled to.
        if (same) { return; }
        _title = title;
        if (title is not null) { _titlePane.Show(title); }
        ShowTitle();
    }

    private void ShowTitle()
    {
        _titleStatus.Blocked = _title is null ? NoTitle : null;
        bool shows = _title is { } title
            && !IsFullScreen
            && (_titleAsked == _titleFor || (_settings.CheatSheets && title.Sheets.Count > 0));

        if (_titleZoom.IsVisible == shows) { return; }
        _titleZoom.IsVisible = shows;
        UpdateSharpMinimum();
        UpdateScreenArea();
        if (!shows) { _screen.Focus(); }
    }

    /// <summary>
    ///  Shows the title's cheat sheet beside the machine, or closes it. Another title's opens by itself unless the last
    ///  one was closed.
    /// </summary>
    internal void ToggleTitle()
    {
        if (_title is not { } title) { return; }
        bool show = !_titleZoom.IsVisible;
        _titleAsked = show ? _titleFor : null;
        if (title.Sheets.Count > 0)
        {
            _settings.CheatSheets = show;
            _settings.Save();
        }

        ShowTitle();
    }

    /// <summary>
    ///  Keeps the machine's picture with the title it was started from, in its library.
    /// </summary>
    /// <returns>A task that completes once it is kept, or is not.</returns>
    internal async Task UseAsScreenshot()
    {
        if (_takingScreenshot || _title is not { } title || !_session.Host.Running || _screen.Screenshot() is not { } png)
        {
            return;
        }

        _takingScreenshot = true;
        try
        {
            await Task.Run(() => title.AddScreenshot(png));
            Notify($"Added the screen to {title.Name} in {title.Library.Name}.", "info");
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException or ArgumentException)
        {
            Notify($"Could not add the screen to {title.Name}: {exception.Message}");
        }
        finally
        {
            _takingScreenshot = false;
        }

        TitlesStarted();
        await FindTitle();
    }
}
