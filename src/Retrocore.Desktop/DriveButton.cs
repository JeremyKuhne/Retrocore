// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A drive's icon in the activity bar, over its short name: faint while empty, and coloured as it reads, writes and
///  seeks, as its row in the pane is.
/// </summary>
internal sealed class DriveButton : Button
{
    private readonly Control _icon;
    private readonly TextBlock? _label;
    private readonly Border _indicator = new()
    {
        Width = 2,
        HorizontalAlignment = HorizontalAlignment.Left,
        IsVisible = false,
    };

    private string? _colour;
    private string? _said;

    /// <summary>
    ///  Creates the icon.
    /// </summary>
    /// <param name="pane">The machine's pane, which acts on the drive.</param>
    /// <param name="host">The machine.</param>
    /// <param name="drive">The drive.</param>
    internal DriveButton(MachinePane pane, MachineHost host, DeviceState drive)
    {
        Drive = drive;
        _icon = Codicon.Create(DriveBar.IconOf(drive) ?? "save", Palette.ActivityEmpty, 24);
        StackPanel content = new() { VerticalAlignment = VerticalAlignment.Center, Children = { _icon } };
        if (drive.Info.ShortName is { } name)
        {
            _label = new TextBlock
            {
                Text = name,
                FontSize = 9,
                LineHeight = 11,
                Margin = new Thickness(0, 1, 0, 0),
                HorizontalAlignment = HorizontalAlignment.Center,
            };

            content.Children.Add(_label);
        }

        _indicator.Themed(Border.BackgroundProperty, Palette.ActivityBorder);
        Content = new Panel { Width = 48, Height = 48, Children = { _indicator, content } };
        Width = 48;
        Height = 48;
        Padding = new Thickness(0);
        Background = Brushes.Transparent;
        BorderThickness = new Thickness(0);
        CornerRadius = new CornerRadius(0);

        Click += (_, _) => pane.ShowDrive(host, Drive.Id);

        ContextRequested += (_, e) =>
        {
            // Made as it opens, as what a drive offers changes with its disk.
            if (pane.DriveMenu(host, Drive.Id) is { } menu) { OpenMenu(menu); }
            e.Handled = true;
        };

        // The keyboard goes back to where it was as a menu closes, so to a running machine, not to this.
        void OpenMenu(ContextMenu menu)
        {
            pane.BackToScreen();
            menu.Open(this);
        }

        // The window takes any drop, and asks what to do with it; one here is for this drive, so the window never sees it.
        DragDrop.SetAllowDrop(this, value: true);
        AddHandler(DragDrop.DragOverEvent, (_, e) =>
        {
            e.DragEffects = MainWindow.DroppedFile(e.DataTransfer) is { } path && MachinePane.Takes(Drive, path)
                ? DragDropEffects.Copy
                : DragDropEffects.None;

            e.Handled = true;
        });

        AddHandler(DragDrop.DropEvent, (_, e) =>
        {
            e.Handled = true;
            if (MainWindow.DroppedFile(e.DataTransfer) is { } path) { _ = pane.DropOnDrive(host, Drive.Id, path); }
        });
    }

    /// <summary>
    ///  Gets the drive as last shown.
    /// </summary>
    internal DeviceState Drive { get; private set; }

    /// <summary>
    ///  Gets or sets whether the side pane shows the drive, which puts a bar beside its icon as beside a view's.
    /// </summary>
    internal bool Active
    {
        get => _indicator.IsVisible;
        set => _indicator.IsVisible = value;
    }

    /// <summary>
    ///  Shows the drive as it is now.
    /// </summary>
    /// <param name="drive">The drive.</param>
    internal void Show(DeviceState drive)
    {
        Drive = drive;
        string colour = Palette.OfDrive(drive, Palette.ActivityInactive, Palette.ActivityEmpty);
        if (_colour != colour)
        {
            _colour = colour;
            Codicon.Recolour(_icon, colour);
            _label?.Themed(TextBlock.ForegroundProperty, colour);
        }

        string holds = drive.Media is { } media ? $"{Path.GetFileName(media.Label)}{(media.Changed ? ", with unsaved changes" : "")}" : "empty";
        string said = $"{drive.Info.Name}: {holds}";
        if (_said == said) { return; }
        _said = said;
        AutomationProperties.SetName(this, said);
        Tip.Set(this, $"**{Tip.Escape(drive.Info.Name)}**: {Tip.Escape(holds)}\n\nClick for what is in it and what else can go in, or drop an image here.");
    }
}
