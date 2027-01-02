// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;

namespace Retrocore.Desktop;

/// <summary>
///  The menu bar at the top of a Mac's screen, with what the window's own buttons and menus do. Other systems have no
///  such bar, and don't get one.
/// </summary>
internal static class MacMenu
{
    /// <summary>
    ///  Gives the app and its window their menus.
    /// </summary>
    /// <param name="app">The app.</param>
    /// <param name="window">The machine's window.</param>
    internal static void Install(Application app, MainWindow window)
    {
        // macOS adds Hide and Quit beneath these.
        NativeMenu.SetMenu(app,
        [
            Ask("About Retrocore", window.ShowSettings),
            new NativeMenuItemSeparator(),
            Ask("Settings…", window.ShowSettings, new(Key.OemComma, KeyModifiers.Meta)),
        ]);

        NativeMenuItem start = Ask("Start", window.StartOrStop);
        NativeMenuItem restart = Ask("Restart", () => _ = window.Pane.Restart());
        NativeMenuItem pause = Ask("Pause", window.Pane.TogglePause);
        NativeMenuItem reset = Ask("Reset", window.ResetMachine);
        NativeMenuItem paper = Ask("Show the Paper", () => window.ShowPaper());
        NativeMenuItem basic = Ask("BASIC Program", () => window.ShowBasic());
        NativeMenuItem saveState = Ask("Save State", window.Pane.SaveState);
        NativeMenuItem loadState = Ask("Load State…", () => _ = window.Pane.LoadState());
        NativeMenu machine =
        [
            start, restart, pause, reset, new NativeMenuItemSeparator(),
            saveState, loadState, new NativeMenuItemSeparator(),
            paper, basic
        ];


        void Update()
        {
            (bool running, bool paused, bool prints, bool hasBasic) = window.MenuState;
            start.Header = running ? "Stop" : "Start";
            pause.Header = paused ? "Resume" : "Pause";
            bool takes = window.TakesCommands;
            start.IsEnabled = takes;
            restart.IsEnabled = pause.IsEnabled = reset.IsEnabled = running && takes;
            paper.IsEnabled = prints && takes;
            basic.IsEnabled = hasBasic && takes;
        }

        machine.NeedsUpdate += (_, _) => Update();
        machine.Opening += (_, _) => Update();
        Update();

        // What the window's own buttons do waits, as they do, while a dialog is open or the window is closing.
        NativeMenuItem Ask(string title, Action run, KeyGesture? keys = null) => Item(
            title,
            () =>
            {
                if (window.TakesCommands) { run(); }
            },
            keys);

        NativeMenu.SetMenu(window,
        [
            Menu("File",
                Ask("Machine Library", () => window.Reveal(PaneView.Library)),
                Ask("Media Library", () => window.ShowMediaLibrary()),
                Ask("Image Explorer", () => window.ShowExplorer()),
                new NativeMenuItemSeparator(),
                Item("Go To…", () => _ = window.GoToAsync(), new(Key.P, KeyModifiers.Meta | KeyModifiers.Shift)),
                new NativeMenuItemSeparator(),
                Item("Close Window", window.Close, new(Key.W, KeyModifiers.Meta))),
            Menu("Edit",
                Item("Copy", window.CopyFocused, new(Key.C, KeyModifiers.Meta)),
                Item("Copy Picture", () => _ = window.CopyPicture()),
                Item("Paste", () => window.PasteFocused(fast: false), new(Key.V, KeyModifiers.Meta)),
                Item("Paste (fast)", () => window.PasteFocused(fast: true), new(Key.V, KeyModifiers.Meta | KeyModifiers.Shift))),
            new NativeMenuItem("Machine") { Menu = machine },
            Menu("View",
                Item("Zoom In", () => window.ZoomBy(Key.OemPlus), new(Key.OemPlus, KeyModifiers.Meta)),
                Item("Zoom Out", () => window.ZoomBy(Key.OemMinus), new(Key.OemMinus, KeyModifiers.Meta)),
                Item("Actual Size", () => window.ZoomBy(Key.D0), new(Key.D0, KeyModifiers.Meta)),
                new NativeMenuItemSeparator(),
                Item("Full Screen", window.ToggleFullScreen, new(Key.F, KeyModifiers.Meta | KeyModifiers.Control))),
            Menu("Window",
                Item("Minimize", () => window.WindowState = WindowState.Minimized, new(Key.M, KeyModifiers.Meta))),
        ]);
    }

    private static NativeMenuItem Item(string title, Action run, KeyGesture? keys = null)
    {
        NativeMenuItem item = new(title) { Gesture = keys };
        item.Click += (_, _) => run();
        return item;
    }

    private static NativeMenuItem Menu(string title, params ReadOnlySpan<NativeMenuItemBase> items)
    {
        NativeMenu menu = [];
        foreach (NativeMenuItemBase item in items) { menu.Add(item); }
        return new(title) { Menu = menu };
    }
}
