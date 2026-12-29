// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;
using System.Globalization;

namespace Retrocore.Desktop;

/// <summary>
///  Everything a new image needs, on one form with usual values: its size, its volume's name, the system it starts
///  with, its format and where it goes. A line under them says what won't do.
/// </summary>
internal sealed class NewImageForm
{
    private const double FieldWidth = 330;

    // The folder of the last one made.
    private static string? s_folder;

    private readonly TaskCompletionSource<NewImageChoice?> _done = new();
    private readonly Panel _layer;
    private readonly IStorageProvider _storage;
    private readonly NewImageKind _kind;
    private readonly IInputElement? _before;
    private readonly Grid _host = new();
    private readonly TextBox _size = Field();
    private readonly TextBox _name = Field();
    private readonly TextBox _partitions = Field();
    private readonly TextBox _file = Field();
    private readonly ComboBox _format = Options.Choice([], -1);
    private readonly TextBlock _system = Text("None. The disk only holds files.");
    private readonly TextBlock _where = Text("");
    private readonly TextBlock _problem = Text("");
    private readonly FlatButton _create = FlatButton.Text("Create", primary: true);
    private string _folder;
    private string? _systemPath;

    // The file name put in the box, which follows the other fields until another is typed.
    private string _suggested = "";

    // The format as it was last checked, to tell one chosen from one typed in the file's name.
    private string? _checked;
    private bool _changing;

    private NewImageForm(Panel layer, IStorageProvider storage, NewImageKind kind, string folder)
    {
        _layer = layer;
        _storage = storage;
        _kind = kind;
        _folder = folder;
        _before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        _format.Width = 100;
        _problem.TextWrapping = TextWrapping.Wrap;
        _problem.MinHeight = 34;
        _problem.Margin = new Thickness(20, 8, 20, 4);

        StackPanel rows = new();
        rows.Children.Add(new TextBlock
        {
            Text = $"New {kind.Title}",
            FontSize = 14,
            FontWeight = FontWeight.SemiBold,
            Margin = new Thickness(20, 16, 20, 10),
            TextWrapping = TextWrapping.Wrap
        }.Themed(TextBlock.ForegroundProperty, Palette.Text));

        if (kind.Kilobytes is { } sizes)
        {
            _size.Text = $"{sizes.Usual}";
            _size.Width = 100;
            string note = $"K, from {sizes.Least:N0} to {sizes.Most:N0}{(kind.Id == "prodos" ? ". 800 is a 3.5-inch disk's" : "")}";
            rows.Children.Add(Options.Row("Size", Beside(_size, Text(note))));
        }

        if (kind.LongestName != 0)
        {
            _name.Text = "BLANK";
            rows.Children.Add(Options.Row("Name", _name));
        }

        if (PartitionTables.HasPartitions(kind))
        {
            _partitions.PlaceholderText = "The usual ones, or sizes such as 10M,5M,rest";
            rows.Children.Add(Options.Row("Partitions", _partitions));
        }

        if (kind.Boots)
        {
            FlatButton choose = FlatButton.Text("Copy From…", primary: false, "Copy the system from a disk that starts its machine, so that this one does too");
            choose.Click += (_, _) => _ = ChooseSystem();
            rows.Children.Add(Options.Row("System", Beside(choose, _system)));
        }

        rows.Children.Add(Options.Row("Format", _format));
        rows.Children.Add(Options.Row("File", _file));
        FlatButton browse = FlatButton.Text("Browse…", primary: false, "Choose the folder the image goes in");
        browse.Click += (_, _) => _ = Browse();
        rows.Children.Add(Options.Row("Folder", Beside(browse, _where)));
        rows.Children.Add(_problem);

        FlatButton cancel = FlatButton.Text("Cancel", primary: false);
        _create.Click += (_, _) => Create();
        cancel.Click += (_, _) => Close(choice: null);
        rows.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Spacing = 8,
            Margin = new Thickness(20, 0, 20, 16),
            Children = { _create, cancel }
        });

        foreach (TextBox box in new[] { _size, _name, _partitions, _file }) { box.TextChanged += (_, _) => Check(); }
        _format.SelectionChanged += (_, _) => Check();

        Border frame = new Border
        {
            Width = 500,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 24, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = new ScrollViewer { Content = rows },
            MaxHeight = Math.Max(200, layer.Bounds.Height - 40)
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        AutomationProperties.SetName(frame, $"New {kind.Title}");
        _host.Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        _host.Children.Add(frame);
        _host.AddHandler(InputElement.KeyDownEvent, OnKey, RoutingStrategies.Tunnel);
        Check();
        layer.Children.Add(_host);
        TextBox first = kind.LongestName != 0 ? _name : _file;
        Dispatcher.UIThread.Post(
            () =>
            {
                first.Focus();
                first.SelectAll();
            },
            DispatcherPriority.Input);
    }

    /// <summary>
    ///  Shows the form.
    /// </summary>
    /// <param name="layer">Where it shows.</param>
    /// <param name="storage">Asks for files.</param>
    /// <param name="kind">The kind of disk or tape.</param>
    /// <returns>What to make, or null when it is cancelled.</returns>
    internal static Task<NewImageChoice?> Show(Panel layer, IStorageProvider storage, NewImageKind kind)
    {
        string folder = s_folder ?? MediaLibrary.Own(RetrocorePlaces.Current);
        return new NewImageForm(layer, storage, kind, folder)._done.Task;
    }

    // Why nothing new goes in a folder, or null when it does.
    private static string? FolderProblem(string folder)
    {
        // The person's own library is made with its first image.
        if (!Directory.Exists(folder) && folder != MediaLibrary.Own(RetrocorePlaces.Current))
        {
            return "That folder isn't there. Choose another with Browse.";
        }

        return LibraryFolders.IsReadOnly(folder)
            ? "That folder is in a read-only library or a pack. Choose another with Browse."
            : null;
    }

    private static TextBox Field() => new()
    {
        Width = FieldWidth,
        FontSize = 13,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 3),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private static TextBlock Text(string text) => new TextBlock
    {
        Text = text, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis
    }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

    private static DockPanel Beside(Control control, TextBlock text)
    {
        DockPanel row = new() { Width = FieldWidth };
        DockPanel.SetDock(control, Dock.Left);
        text.Margin = new Thickness(8, 0, 0, 0);
        row.Children.AddRange([control, text]);
        return row;
    }

    private int? Kilobytes
    {
        get
        {
            if (_kind.Kilobytes is not { } sizes) { return null; }
            bool isNumber = int.TryParse(_size.Text, NumberStyles.AllowThousands, CultureInfo.CurrentCulture, out int size);
            return isNumber && size >= sizes.Least && size <= sizes.Most ? size : null;
        }
    }

    private string Target => Path.Join(_folder, _file.Text?.Trim() ?? "");

    // A ProDOS image over 140K, which is what the first size is, has fewer formats.
    private string[] Formats() => [.. NewImage.ExtensionsOf(_kind, Kilobytes)];

    // Has the formats and the file's name follow the other fields, and each other, and says what won't do.
    private void Check()
    {
        if (_changing) { return; }
        _changing = true;
        string? format = _format.SelectedItem as string;
        string[] formats = Formats();
        if (_format.ItemsSource is not string[] now || !now.SequenceEqual(formats))
        {
            // The usual format of one size gives way to that of another.
            if (_format.ItemsSource is string[] and [string was, ..] && format == was) { format = formats[0]; }
            _format.ItemsSource = formats;
        }

        format = format is not null && formats.Contains(format) ? format : formats[0];
        string typed = _file.Text ?? "";
        string? named = Array.Find(formats, each => each.Equals(Path.GetExtension(typed), StringComparison.OrdinalIgnoreCase));
        if (named is not null && typed != _suggested && format == _checked) { format = named; }
        _checked = format;
        _format.SelectedItem = format;
        if (typed == _suggested) { _file.Text = _suggested = Suggest(format); }
        else if (_kind.Extensions.Contains(Path.GetExtension(typed), StringComparer.OrdinalIgnoreCase) && !typed.EndsWith(format, StringComparison.OrdinalIgnoreCase))
        {
            _file.Text = Path.ChangeExtension(typed, format);
        }

        _where.Text = Options.Shorten(_folder);
        ToolTip.SetTip(_where, _folder);
        string? problem = Problem();
        _problem.Text = problem ?? "";
        _problem.Themed(TextBlock.ForegroundProperty, Palette.Text);
        _create.Blocked = problem;
        _changing = false;
    }

    // A name that no file there has.
    private string Suggest(string format)
    {
        string name = _kind.LongestName != 0 && NewImage.NameProblem(_kind, _name.Text ?? "") is null ? _name.Text ?? "" : _kind.Id;
        name = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
        for (int number = 1; ; number++)
        {
            string file = $"{name}{(number == 1 ? "" : $" {number}")}{format}";
            if (!Path.Exists(Path.Join(_folder, file))) { return file; }
        }
    }

    private string? Problem()
    {
        if (_kind.Kilobytes is { } sizes && Kilobytes is null)
        {
            return $"The size is a whole number from {sizes.Least:N0} to {sizes.Most:N0}.";
        }

        if (_kind.LongestName != 0 && NewImage.NameProblem(_kind, _name.Text ?? "") is { } name)
        {
            return name;
        }

        if (PartitionTables.HasPartitions(_kind) && MediaWindow.PartitionsProblem(_partitions.Text ?? "") is { } partitions)
        {
            return partitions;
        }

        string file = _file.Text?.Trim() ?? "";
        if (file.Length == 0 || file.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
        {
            return "Give the file a name, without a folder.";
        }

        if (!file.EndsWith(_format.SelectedItem as string ?? "", StringComparison.OrdinalIgnoreCase))
        {
            return $"The file's name ends in {_format.SelectedItem}, its format.";
        }

        if (FolderProblem(_folder) is { } folder) { return folder; }
        return Path.Exists(Target) ? $"{file} is already in that folder. Give another name." : null;
    }

    private async Task ChooseSystem()
    {
        IReadOnlyList<IStorageFile> files = await _storage.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Copy the System From a Disk of {_kind.System}"
        });

        if (files.FirstOrDefault()?.TryGetLocalPath() is not { } path) { return; }
        _systemPath = path;
        _system.Text = Path.GetFileName(path);
        ToolTip.SetTip(_system, path);
    }

    private async Task Browse()
    {
        IReadOnlyList<IStorageFolder> folders = await _storage.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = "Folder for the New Image",
            SuggestedStartLocation = await _storage.TryGetFolderFromPathAsync(_folder)
        });

        if (folders.FirstOrDefault()?.TryGetLocalPath() is not { } folder) { return; }
        _folder = folder;
        Check();
    }

    private void Create()
    {
        Check();
        if (_create.Blocked is not null) { return; }
        try
        {
            Directory.CreateDirectory(_folder);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _problem.Text = exception.Message;
            return;
        }

        s_folder = _folder;
        Close(new(
            Target,
            _kind,
            _kind.LongestName != 0 ? _name.Text : null,
            Kilobytes,
            _systemPath,
            PartitionTables.HasPartitions(_kind) ? _partitions.Text ?? "" : null));
    }

    private void Close(NewImageChoice? choice)
    {
        if (_done.Task.IsCompleted) { return; }
        _layer.Children.Remove(_host);
        _before?.Focus();
        _done.SetResult(choice);
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape && !_format.IsDropDownOpen) { Close(choice: null); }
        else if (e.Key == Key.Enter && e.Source is TextBox) { Create(); }
        else { return; }
        e.Handled = true;
    }
}
