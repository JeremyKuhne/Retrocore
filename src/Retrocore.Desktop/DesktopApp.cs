// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Controls.Primitives;
using Avalonia.Platform.Storage;
using Avalonia.Styling;
using Avalonia.Themes.Fluent;
using Retrocore.Hosting.Catalog;
using System.Diagnostics;

namespace Retrocore.Desktop;

/// <summary>
///  The application: Avalonia's Fluent theme in the light or dark variant the settings ask for, and one window for
///  the machine.
/// </summary>
/// <param name="session">The machine.</param>
/// <param name="settings">The theme and zoom.</param>
/// <param name="smokeSeconds">
///  For a smoke run, how long to run before reporting and closing; null to run until closed.
/// </param>
/// <param name="tour">For a tour, the folder its pictures go in and a disk to boot; null for none.</param>
/// <param name="start">
///  Whether the machine starts as the app opens, as <c>--start</c>, a smoke run and a tour ask; otherwise it waits, off,
///  for Start.
/// </param>
/// <param name="first">The view the side pane opens with.</param>
/// <param name="media">An image to show in the image explorer as the app opens, or null.</param>
/// <param name="mediaTour">For a tour of the image explorer, the folder its pictures go in; null for none.</param>
/// <param name="libraryTour">For a tour of the libraries, the folder its pictures go in; null for none.</param>
/// <param name="game">A disk, tape, cartridge or program to start in the machine it is for, or null.</param>
/// <param name="models">The machines <paramref name="game"/> may start in, or null for the one it is for.</param>
/// <param name="fullScreen">Whether the window opens in full screen.</param>
/// <param name="launched">
///  For a launcher's game, told whether it started; null when <paramref name="game"/> is opened as any file is.
/// </param>
/// <param name="startup">The optional startup report.</param>
/// <param name="basicTour">For a tour of the BASIC editor, the folder its pictures go in; null for none.</param>
/// <param name="updates">The newer versions of the app, or null for none.</param>
internal sealed class DesktopApp(
    MachineSession session,
    DesktopSettings settings,
    double? smokeSeconds,
    (string Folder, string? Disk)? tour,
    bool start,
    PaneView first,
    string? media = null,
    string? mediaTour = null,
    string? libraryTour = null,
    string? game = null,
    IReadOnlyList<CatalogMachine>? models = null,
    bool fullScreen = false,
    Action<bool>? launched = null,
    StartupTimes? startup = null,
    string? basicTour = null,
    AppUpdates? updates = null) : Application
{
    /// <inheritdoc/>
    public override void Initialize()
    {
        Styles.Add(new FluentTheme());
        Styles.Add(new EditorStyles());

        // Menus and tooltips are windows of their own, outside the controls that zoom the chrome, so each takes the
        // zoom of what it opens from. The theme does the same for drop-down lists.
        Style popups = new(x => x.OfType<Popup>());
        popups.Setters.Add(new Setter(Popup.InheritsTransformProperty, value: true));
        Styles.Add(popups);
        PopupFrame.Install(this);
        Palette.Install(this);

        // Follow System is the default variant, which follows the system's light or dark mode as it changes.
        RequestedThemeVariant = Palette.Variant(settings.ThemeName);
    }

    /// <inheritdoc/>
    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            MainWindow window = new(session, settings, first, updates);
            if (startup is not null)
            {
                startup.Window = Stopwatch.GetTimestamp();
                startup.Attach(window, start && session.Crashed is null, () => desktop.Shutdown());
            }

            // A launcher's game is only for playing.
            if (launched is null) { updates?.Watch(settings); }
            if (fullScreen) { window.OpenFullScreen(); }
            desktop.MainWindow = window;
            AppKeys.Install();
            if (AppKeys.IsMac) { MacMenu.Install(this, window); }
            if (launched is null) { OpenActivatedFiles(window); }
            if (smokeSeconds is not null) { session.Host.Smoke = new(); }

            // A machine whose last session did not end cleanly waits, off, for the person to decide about what it kept.
            if (session.Crashed is not null)
            {
                window.OfferRecovery();
            }
            else if (start || session.HasPlace)
            {
                // A machine that carries on shows its picture, as when it was closed, not its pane over it.
                if (!start) { window.Opened += (_, _) => window.ShowScreen(); }
                try
                {
                    session.Start();
                }
                catch (Exception exception) when (MachineSession.IsRefusal(exception))
                {
                    // Its startup script cannot be understood, or a ROM is missing: it is shown, off.
                    window.Opened += (_, _) => window.Notify(exception.Message);
                }
            }

            // The machines set aside for another, with what their journals keep. A launcher's game is not kept waiting for
            // them.
            if (launched is null) { window.OfferSetAside(); }

            // Once the main window shows, so the image explorer opens over it.
            if (mediaTour is not null)
            {
                MediaTour.Start(window, session, mediaTour, media, desktop);
            }
            else if (basicTour is not null) { BasicTour.Start(window, session, basicTour, desktop); }
            else if (media is not null) { window.Opened += (_, _) => window.ShowExplorer().OpenPath(media); }

            if (game is not null && launched is not null) { window.OpenLaunched(game, models, launched); }
            else if (game is not null)
            {
                window.Opened += (_, _) => _ = window.Pane.OpenFile(game, ask: false, models);
            }

            if (smokeSeconds is { } seconds) { SmokeRun.Start(window, session, seconds, desktop); }
            if (libraryTour is not null) { LibraryTour.Start(window, session, libraryTour, desktop); }
            if (tour is { } walk) { Tour.Start(window, session, walk.Folder, walk.Disk, desktop); }
        }

        base.OnFrameworkInitializationCompleted();
    }

    // macOS hands a file opened from the Finder or dropped on the Dock's icon to the app that is running, or to the one
    // it starts, as an event and not on the command line.
    private void OpenActivatedFiles(MainWindow window)
    {
        if (!OperatingSystem.IsMacOS() || this.TryGetFeature<IActivatableLifetime>() is not { } lifetime) { return; }
        MacApp.KeepArguments();
        string? waiting = null;
        bool opened = false;
        lifetime.Activated += (_, e) =>
        {
            if (e is not FileActivatedEventArgs activated || activated.Files is not [{ } file, ..]) { return; }
            waiting = file.TryGetLocalPath();
            if (opened) { OpenWaiting(); }
        };

        window.Opened += (_, _) =>
        {
            opened = true;
            OpenWaiting();
        };

        void OpenWaiting()
        {
            if (waiting is not { } path) { return; }
            waiting = null;
            window.OpenActivated(path);
        }
    }
}