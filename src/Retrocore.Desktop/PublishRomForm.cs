// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

/// <summary>
///  How a live ROM is published: its name and version, what others get, and the file it goes in.
/// </summary>
internal sealed class PublishRomForm
{
    private const double BoxWidth = 394;

    private readonly RomPublication _publication;
    private readonly TextBox _title;
    private readonly TextBox _version;
    private readonly TextBox _description;
    private readonly TextBox _file;
    private readonly RadioButton _patch;
    private readonly RadioButton _built;
    private readonly RadioButton _source;
    private readonly CheckBox _withSource;
    private readonly FlatButton _publish = FlatButton.Text("Publish", primary: true);
    private readonly TextBlock _said = Line("", 12, Palette.Dim);

    // Whether the file is still named after the version.
    private bool _isNamed = true;
    private bool _isNaming;

    private PublishRomForm(RomPublication publication)
    {
        _publication = publication;
        RomTarget target = publication.Target;
        _title = Box(target.Title);
        _version = Box(publication.NextVersion);
        _version.Width = 90;
        _version.HorizontalAlignment = HorizontalAlignment.Left;
        _description = Box(target.Description ?? "");
        _description.PlaceholderText = "What you changed, for the people who use it";
        _file = Box("");

        int files = publication.Files.Count();
        string bytes = publication.Changed == 1 ? "byte" : $"{publication.Changed:N0} bytes";
        string source = files switch
        {
            0 => "Include the retrocore.json, for debugging",
            1 => "Include the source file you changed, for debugging",
            _ => $"Include the {files} source files you changed, for debugging",
        };

        _withSource = new()
        {
            Content = Line(source, 13, Palette.Text),
            IsChecked = publication.SourceProblem is null,
            IsEnabled = publication.SourceProblem is null,
            MinHeight = 0,
        };

        _patch = Choice(
            "Patch",
            publication.Patch is { } patch
                ? $"Only the {bytes} you changed. It needs the original, {patch.BaseId}, which Retrocore takes from the person's own ROMs or the SDK."
                : "None of the places that are on has an original ROM for this socket.",
            _withSource);

        _built = Choice("Built ROM", $"All {target.Size:N0} bytes, including what you didn't change. It works by itself.");
        _source = Choice("Source", publication.SourceProblem ?? "The files you changed, and the retrocore.json. Retrocore builds it, and others can change it too.");
        _patch.IsEnabled = publication.Patch is not null;
        _source.IsEnabled = publication.SourceProblem is null;
        (_patch.IsEnabled ? _patch : _built).IsChecked = true;
    }

    /// <summary>
    ///  Shows the form, and publishes the ROM.
    /// </summary>
    /// <param name="layer">Where it shows.</param>
    /// <param name="publication">The ROM.</param>
    /// <param name="browse">Asks where to save, given the file shown.</param>
    /// <returns>The file that was written, or null when it is cancelled.</returns>
    internal static Task<string?> Show(Panel layer, RomPublication publication, Func<string, Task<string?>> browse) =>
        new PublishRomForm(publication).Show(layer, browse);

    private Task<string?> Show(Panel layer, Func<string, Task<string?>> browse)
    {
        TaskCompletionSource<string?> done = new();
        IInputElement? before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        Grid host = new();
        FlatButton cancel = FlatButton.Text("Cancel", primary: false);
        FlatButton other = FlatButton.Icon("folder-opened", "Choose Where to Save...");
        other.Focusable = true;
        _file.Width = BoxWidth - 30;
        StackPanel where = new() { Orientation = Orientation.Horizontal, Spacing = 6, Children = { _file, other } };
        TextBlock share = Line("Share it as", 13, Palette.Text);
        share.Margin = new Thickness(20, 12, 20, 2);
        StackPanel choices = new()
        {
            Spacing = 8,
            Margin = new Thickness(20, 2, 20, 10),
            Children = { _patch, _built, _source }
        };

        TextBlock note = Line(
            "The name, description, version and the ROM's SHA-256 are written to the folder's retrocore.json. To use the file, add it under Where ROMs Come From.",
            12,
            Palette.Dim);

        note.Margin = new Thickness(20, 8, 20, 0);
        _said.Margin = new Thickness(20, 6, 20, 8);
        TextBlock heading = Line($"Publish {_publication.Target.DisplayName}", 14, Palette.Text);
        heading.FontWeight = FontWeight.SemiBold;
        heading.Margin = new Thickness(20, 16, 20, 10);
        StackPanel rows = new()
        {
            Children =
            {
                heading,
                Options.Row("Name", _title),
                Options.Row("Version", _version),
                Options.Row("Description", _description),
                share,
                choices,
                Options.Row("Save to", where),
                note,
                _said,
                new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    Spacing = 8,
                    Margin = new Thickness(20, 0, 20, 16),
                    Children = { _publish, cancel }
                }
            }
        };

        AutomationProperties.SetName(_file, "Save to");
        Border frame = new Border
        {
            Width = 540,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            MaxHeight = Math.Max(200, layer.Bounds.Height - 40),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 24, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = new ScrollViewer { Content = rows }
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        AutomationProperties.SetName(frame, "Publish ROM");
        host.Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        host.Children.Add(frame);
        KeyboardNavigation.SetTabNavigation(host, KeyboardNavigationMode.Cycle);
        _publish.Click += (_, _) => Publish();
        cancel.Click += (_, _) => Close(answer: null);
        other.Click += (_, _) => _ = Browse();
        _title.TextChanged += (_, _) => Check();
        _version.TextChanged += (_, _) => Check();
        _file.TextChanged += (_, _) =>
        {
            if (_isNaming) { return; }
            _isNamed = false;
            Check();
        };

        foreach (RadioButton choice in new[] { _patch, _built, _source })
        {
            choice.IsCheckedChanged += (_, _) => Check();
        }

        host.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Close(answer: null); }
            else if (e.Key == Key.Enter && e.Source is TextBox) { Publish(); }
            else { return; }
            e.Handled = true;
        };

        layer.Children.Add(host);
        Check();
        Dispatcher.UIThread.Post(
            () =>
            {
                _title.Focus();
                _title.SelectAll();
            },
            DispatcherPriority.Input);

        return done.Task;

        async Task Browse()
        {
            if (await browse(Text(_file)) is { } chosen) { _file.Text = chosen; }
        }

        void Publish()
        {
            if (_publish.Blocked is not null) { return; }
            string path = Text(_file);
            string description = Text(_description);
            RomPublishKind kind = _patch.IsChecked == true ? RomPublishKind.Patch : _built.IsChecked == true ? RomPublishKind.Built : RomPublishKind.Source;
            try
            {
                _publication.Save(kind, Text(_title), Text(_version), description.Length == 0 ? null : description, _withSource.IsChecked == true, path);
                Close(path);
            }
            catch (Exception exception) when (MachineSession.IsRefusal(exception))
            {
                Say(exception.Message, Palette.Error);
            }
        }

        void Close(string? answer)
        {
            if (done.Task.IsCompleted) { return; }
            layer.Children.Remove(host);
            before?.Focus();
            done.SetResult(answer);
        }
    }

    private void Check()
    {
        string version = Text(_version);
        string? wrong = RomPublication.VersionProblem(version);
        if (_isNamed && wrong is null)
        {
            _isNaming = true;
            _file.Text = Path.Join(_publication.Target.Folder, "published", $"{_publication.IdOf(version)}.zip");
            _isNaming = false;
        }

        string file = Text(_file);
        bool isPlace = Path.IsPathFullyQualified(file) && Path.GetExtension(file).Equals(".zip", StringComparison.OrdinalIgnoreCase);
        _withSource.IsVisible = _patch.IsChecked == true;
        _publish.Blocked = Text(_title).Length == 0 ? "Enter a name." : wrong ?? (isPlace ? null : "Save it to the full path of a .zip file.");
        if (_publish.Blocked is { } blocked) { Say(blocked, Palette.Error); }
        else { Say(File.Exists(file) ? "Replaces the file that is there." : "", Palette.Dim); }
    }

    private void Say(string text, string colour)
    {
        _said.Text = text;
        _said.Themed(TextBlock.ForegroundProperty, colour);
    }

    private static string Text(TextBox box) => (box.Text ?? "").Trim();

    private static RadioButton Choice(string name, string what, Control? more = null)
    {
        StackPanel said = new() { Spacing = 1 };
        said.Children.AddRange([Line(name, 13, Palette.Text), Line(what, 12, Palette.Dim)]);
        if (more is not null) { said.Children.Add(more); }
        RadioButton button = new()
        {
            GroupName = "publish",
            MinHeight = 0,
            VerticalContentAlignment = VerticalAlignment.Top,
            Content = said,
        };

        AutomationProperties.SetName(button, $"{name}. {what}");
        return button;
    }

    private static TextBox Box(string text) => new()
    {
        Text = text,
        Width = BoxWidth,
        FontSize = 13,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 3),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private static TextBlock Line(string text, double size, string colour) => new TextBlock
    {
        Text = text,
        FontSize = size,
        TextWrapping = TextWrapping.Wrap
    }.Themed(TextBlock.ForegroundProperty, colour);
}
