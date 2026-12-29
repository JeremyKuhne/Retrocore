// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Diagnostics;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  What is known of a disk or tape, a row for each: who published it, its file and what it holds.
/// </summary>
internal sealed class InfoRows : StackPanel
{
    private const double NameWidth = 74;

    private IReadOnlyList<InfoRow> _rows = [];

    /// <summary>
    ///  Creates it, with no rows.
    /// </summary>
    internal InfoRows() => Spacing = 3;

    /// <summary>
    ///  Gets the rows shown, for the tour.
    /// </summary>
    internal IReadOnlyList<InfoRow> Shown => _rows;

    /// <summary>
    ///  Raised with why a file's folder could not be shown.
    /// </summary>
    internal event Action<string>? Failed;

    /// <summary>
    ///  Shows rows in place of those before.
    /// </summary>
    /// <param name="rows">The rows.</param>
    internal void Show(IReadOnlyList<InfoRow> rows)
    {
        if (rows.SequenceEqual(_rows)) { return; }
        _rows = rows;
        Children.Clear();
        foreach (InfoRow row in rows)
        {
            TextBlock name = Text(row.Name, Palette.Dim);
            name.Width = NameWidth;
            TextBlock text = Text(row.Text, Palette.Text);
            DockPanel line = new() { Children = { name } };
            if (row.File is { } file)
            {
                text.TextDecorations = TextDecorations.Underline;
                FlatButton link = new(text, "Show the File in Its Folder", rest: null, Palette.ToolbarHover)
                {
                    Cursor = new Cursor(StandardCursorType.Hand),
                    Focusable = false,
                    HorizontalAlignment = Avalonia.Layout.HorizontalAlignment.Left,
                    Tip = $"Show in its folder\n{file}",
                };

                link.Click += (_, _) => Reveal(file);
                line.Children.Add(link);
            }
            else if (row.Page is { } page)
            {
                text.TextDecorations = TextDecorations.Underline;
                FlatButton link = new(text, "Open the Web Page", rest: null, Palette.ToolbarHover)
                {
                    Cursor = new Cursor(StandardCursorType.Hand),
                    Focusable = false,
                    HorizontalAlignment = Avalonia.Layout.HorizontalAlignment.Left,
                    Tip = $"Open in the browser\n{page.AbsoluteUri}",
                };

                link.Click += (_, _) => _ = Browse(page);
                line.Children.Add(link);
            }
            else if (row.Act is { } act)
            {
                text.TextDecorations = TextDecorations.Underline;
                FlatButton link = new(text, $"{row.Name}: {row.Text}", rest: null, Palette.ToolbarHover)
                {
                    Cursor = new Cursor(StandardCursorType.Hand),
                    Focusable = true,
                    HorizontalAlignment = Avalonia.Layout.HorizontalAlignment.Left,
                    Tip = act.Tip,
                };

                link.Click += (_, _) => act.Do();
                line.Children.Add(link);
            }
            else
            {
                text.Margin = new Thickness(1, 0, 0, 0);
                line.Children.Add(text);
            }

            Children.Add(line);
        }
    }

    private static TextBlock Text(string text, string colour) => new TextBlock
    {
        Text = text, FontSize = 12, TextWrapping = TextWrapping.Wrap,
    }.Themed(TextBlock.ForegroundProperty, colour);

    private async Task Browse(Uri page)
    {
        if (TopLevel.GetTopLevel(this) is { } window && !await window.Launcher.LaunchUriAsync(page))
        {
            Failed?.Invoke($"Could not open {page.AbsoluteUri}.");
        }
    }

    // Shows a file in the system's own file manager, selected where that can be asked for.
    private void Reveal(string file)
    {
        string folder = Path.GetDirectoryName(file) ?? file;
        try
        {
            ProcessStartInfo start;
            if (OperatingSystem.IsWindows())
            {
                // Explorer takes the quotes only around the path, which an argument list would put around it all.
                start = new("explorer.exe", File.Exists(file) ? $"/select,\"{file}\"" : $"\"{folder}\"");
            }
            else if (OperatingSystem.IsMacOS())
            {
                start = new("open", ["-R", file]);
            }
            else
            {
                start = new("xdg-open", [folder]);
            }

            using Process? shown = Process.Start(start);
        }
        catch (Exception exception) when (exception is Win32Exception or InvalidOperationException or IOException)
        {
            Failed?.Invoke($"Could not show {folder}: {exception.Message}");
        }
    }
}
