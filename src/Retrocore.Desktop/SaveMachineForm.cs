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
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  What a machine is saved as: its name, and the location it goes in.
/// </summary>
internal sealed class SaveMachineForm
{
    private const string Another = "Add Location...";

    private readonly TaskCompletionSource<(string Name, string? Folder)?> _done = new();
    private readonly Panel _layer;
    private readonly IInputElement? _before;
    private readonly Grid _host = new();
    private readonly Func<Task<string?>> _add;
    private readonly List<MachineLocation> _locations;
    private readonly TextBox _name;
    private readonly ComboBox _location;
    private readonly TextBlock _where;
    private readonly FlatButton _save = FlatButton.Text("Save", primary: true);
    private int _chosen;
    private bool _changing;

    private SaveMachineForm(Panel layer, string name, IReadOnlyList<MachineLocation> locations, Func<Task<string?>> add)
    {
        _layer = layer;
        _add = add;
        _before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        _locations = [.. locations.Where(location => !location.IsMissing)];

        // With the default one unavailable, none is chosen for the person.
        _chosen = _locations.FindIndex(location => location.IsDefault);
        _name = new TextBox
        {
            Text = name,
            Width = 330,
            FontSize = 13,
            MinHeight = 26,
            Height = 26,
            Padding = new Thickness(6, 3),
            CornerRadius = new CornerRadius(2),
            VerticalContentAlignment = VerticalAlignment.Center
        };

        _location = Options.Choice([], -1);
        _location.Width = 330;
        _where = new TextBlock
        {
            FontSize = 12, TextWrapping = TextWrapping.Wrap, MinHeight = 34, Margin = new Thickness(20, 8, 20, 8)
        }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        FlatButton cancel = FlatButton.Text("Cancel", primary: false);
        _save.Click += (_, _) => Save();
        cancel.Click += (_, _) => Close(answer: null);
        _name.TextChanged += (_, _) => Check();
        _location.SelectionChanged += (_, _) => Choose();
        StackPanel rows = new()
        {
            Children =
            {
                new TextBlock
                {
                    Text = "Save as Machine", FontSize = 14, FontWeight = FontWeight.SemiBold, Margin = new Thickness(20, 16, 20, 10)
                }.Themed(TextBlock.ForegroundProperty, Palette.Text),
                Options.Row("Name", _name),
                Options.Row("Location", _location),
                _where,
                new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    Spacing = 8,
                    Margin = new Thickness(20, 0, 20, 16),
                    Children = { _save, cancel }
                }
            }
        };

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

        AutomationProperties.SetName(frame, "Save as Machine");
        _host.Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        _host.Children.Add(frame);
        _host.AddHandler(InputElement.KeyDownEvent, OnKey, RoutingStrategies.Tunnel);
        List();
        layer.Children.Add(_host);
        Dispatcher.UIThread.Post(
            () =>
            {
                _name.Focus();
                _name.SelectAll();
            },
            DispatcherPriority.Input);
    }

    /// <summary>
    ///  Shows the form.
    /// </summary>
    /// <param name="layer">Where it shows.</param>
    /// <param name="name">The machine's name.</param>
    /// <param name="locations">The folders it can go in.</param>
    /// <param name="add">Asks for another folder and lists it.</param>
    /// <returns>Its name and folder, null for the default one, or null when it is cancelled.</returns>
    internal static Task<(string Name, string? Folder)?> Show(
        Panel layer,
        string name,
        IReadOnlyList<MachineLocation> locations,
        Func<Task<string?>> add) => new SaveMachineForm(layer, name, locations, add)._done.Task;

    private void List()
    {
        _changing = true;
        _location.ItemsSource = _locations.Select(location => location.Name).Append(Another).ToArray();
        _location.SelectedIndex = _chosen;
        _changing = false;
        Check();
    }

    private void Choose()
    {
        if (_changing || _location.SelectedIndex < 0) { return; }
        if (_location.SelectedIndex < _locations.Count)
        {
            _chosen = _location.SelectedIndex;
            Check();
            return;
        }

        _ = Add();
    }

    private async Task Add()
    {
        if (await _add() is { } folder)
        {
            _chosen = _locations.FindIndex(location => DesktopMachines.PathComparer.Equals(location.Path, folder));
            if (_chosen < 0)
            {
                _chosen = _locations.Count;
                _locations.Add(new MachineLocation(folder, IsDefault: false, IsMissing: false));
            }
        }

        List();
    }

    private MachineLocation? Location => _chosen >= 0 && _chosen < _locations.Count ? _locations[_chosen] : null;

    private void Check()
    {
        bool isNamed = !string.IsNullOrWhiteSpace(_name.Text);
        _save.Blocked = !isNamed ? "Enter a machine name." : Location is null ? "Choose a location. The default one is unavailable." : null;
        _where.Text = _save.Blocked
            ?? (Location is { } location ? $"Goes in {Path.Join(location.Path, "Machines")}, in a folder of its own." : "");
    }

    private void Save()
    {
        // The default one is left to the library, which refuses while it can't read which that is.
        if (_save.Blocked is not null) { return; }
        string? folder = Location is { IsDefault: false } location ? location.Path : null;
        Close((_name.Text?.Trim() ?? "", folder));
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape && !_location.IsDropDownOpen)
        {
            Close(answer: null);
            e.Handled = true;
        }
        else if (e.Key == Key.Enter && _name.IsKeyboardFocusWithin)
        {
            Save();
            e.Handled = true;
        }
    }

    private void Close((string Name, string? Folder)? answer)
    {
        if (_done.Task.IsCompleted) { return; }
        _layer.Children.Remove(_host);
        _before?.Focus();
        _done.SetResult(answer);
    }
}
