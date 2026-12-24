// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A machine's row in the <see cref="MachinePicker"/>: its name, its summary under it, and a button for each version
///  when it has several.
/// </summary>
internal sealed class MachinePickerRow
{
    /// <summary>
    ///  A row's height; one with its versions under it is as high as they need.
    /// </summary>
    internal const double Height = 44;

    private const string NeedsRoms = "needs ROMs";

    private readonly HashSet<CatalogMachine> _needRoms;
    private readonly CatalogMachine? _current;
    private readonly Action<CatalogMachine?> _pick;
    private readonly Action<CatalogMachine?> _describe;
    private readonly PickerMachine _machine;
    private readonly List<TextBlock> _text = [];
    private readonly List<Border> _versions = [];
    private int _variant;
    private bool _selected;

    /// <summary>
    ///  Makes a machine's row.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="variant">The version chosen to start with.</param>
    /// <param name="current">The machine shown now, whose row has a check, or null.</param>
    /// <param name="showMaker">Whether to say the maker, where several makers' machines are listed together.</param>
    /// <param name="narrow">Whether the versions go under the machine, as there is no room beside it.</param>
    /// <param name="needRoms">The machines that need ROM files that aren't there.</param>
    /// <param name="pick">Picks a machine.</param>
    /// <param name="describe">Describes the machine under the pointer, or, given null, the selected one.</param>
    internal MachinePickerRow(
        PickerMachine machine,
        int variant,
        CatalogMachine? current,
        bool showMaker,
        bool narrow,
        HashSet<CatalogMachine> needRoms,
        Action<CatalogMachine?> pick,
        Action<CatalogMachine?> describe)
    {
        _machine = machine;
        _current = current;
        _pick = pick;
        _describe = describe;
        _variant = variant;
        _needRoms = needRoms;

        StackPanel line = new() { Orientation = Orientation.Horizontal };
        line.Children.Add(Block(machine.Label, 13, 1));
        if (machine.Variants.Any(version => version.Machine == _current))
        {
            Control mark = Codicon.Create("check", Palette.Text, 14);
            mark.Margin = new Thickness(6, 0, 0, 0);
            mark.Opacity = 0.7;
            line.Children.Add(mark);
        }

        // "Apple" beside "Apple IIe" says nothing, and neither does "Other makers". A narrow row has room for its name.
        string named = machine.Maker.Split(' ')[0];
        if (showMaker && !narrow && named != "Other" && !machine.Label.StartsWith(named, StringComparison.Ordinal))
        {
            TextBlock maker = Block(machine.Maker, 12, 0.7);
            maker.Margin = new Thickness(8, 0, 0, 0);
            line.Children.Add(maker);
        }

        if (machine.Variants.All(version => needRoms.Contains(version.Machine)))
        {
            line.Children.Add(new Border
            {
                Padding = new Thickness(6, 0),
                Margin = new Thickness(8, 0, 0, 0),
                CornerRadius = new CornerRadius(8),
                BorderThickness = new Thickness(1),
                Child = new TextBlock
                {
                    Text = NeedsRoms,
                    FontSize = 11
                }.Themed(TextBlock.ForegroundProperty, Palette.Seeking),
            }.Themed(Border.BorderBrushProperty, Palette.Seeking));
        }

        bool several = machine.Variants.Count > 1;
        WrapPanel versions = new()
        {
            ItemSpacing = 4,
            LineSpacing = 4,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = narrow ? new Thickness(0, 4, 0, 0) : new Thickness(8, 0, 0, 0),
            IsVisible = several,
        };

        if (several)
        {
            for (int index = 0; index < machine.Variants.Count; index++) { versions.Children.Add(Version(index)); }
        }

        DockPanel.SetDock(versions, narrow ? Dock.Bottom : Dock.Right);
        View = new()
        {
            Height = narrow && several ? double.NaN : Height,
            Padding = new Thickness(8, narrow && several ? 5 : 0),
            Margin = new Thickness(6, 0, 10, 0),
            CornerRadius = new CornerRadius(3),
            Background = Brushes.Transparent,
            Child = new DockPanel
            {
                Children =
                {
                    versions,
                    new StackPanel
                    {
                        VerticalAlignment = VerticalAlignment.Center,
                        Children = { line, Block(machine.Summary, 12, 0.7) },
                    },
                },
            },
        };

        AutomationProperties.SetName(View, machine.Label);
        View.PointerEntered += (_, _) => Paint();

        // Only a pointer that moves describes what is under it: a list that changes under a still one leaves the
        // description to the selected row, which Enter picks.
        View.PointerMoved += (_, _) => _describe(Chosen);

        View.PointerExited += (_, _) =>
        {
            Paint();
            _describe(obj: null);
        };

        View.PointerPressed += (_, e) =>
        {
            if (!e.GetCurrentPoint(View).Properties.IsLeftButtonPressed) { return; }
            e.Handled = true;
            _pick(Chosen);
        };
    }

    /// <summary>
    ///  Gets the row's control.
    /// </summary>
    internal Border View { get; }

    /// <summary>
    ///  Gets or sets whether the row is the selected one.
    /// </summary>
    internal bool Selected
    {
        get => _selected;
        set
        {
            _selected = value;
            Paint();
        }
    }

    /// <summary>
    ///  Gets the catalog's machine the row picks: its chosen version.
    /// </summary>
    internal CatalogMachine Chosen => _machine.Variants[_variant].Machine;

    /// <summary>
    ///  Chooses the version before or after the chosen one.
    /// </summary>
    /// <param name="step">-1 or 1.</param>
    /// <returns>False when there is none that way.</returns>
    internal bool Step(int step)
    {
        int next = _variant + step;
        if (next < 0 || next >= _machine.Variants.Count) { return false; }
        _variant = next;
        Paint();
        return true;
    }

    private void Paint()
    {
        if (_selected)
        {
            View.Themed(Border.BackgroundProperty, Palette.ListSelection);
        }
        else if (View.IsPointerOver)
        {
            View.Themed(Border.BackgroundProperty, Palette.ListHover);
        }
        else
        {
            View.Background = Brushes.Transparent;
        }

        string color = _selected ? Palette.ListSelectionText : Palette.Text;
        foreach (TextBlock text in _text) { text.Themed(TextBlock.ForegroundProperty, color); }
        for (int index = 0; index < _versions.Count; index++)
        {
            // The chosen version is outlined in the text's color, and one under the pointer filled.
            Border version = _versions[index];
            bool chosen = index == _variant;
            version.Opacity = chosen || version.IsPointerOver ? 1 : 0.7;
            version.Themed(Border.BorderBrushProperty, chosen ? color : Palette.Dim);
            if (version.IsPointerOver)
            {
                version.Themed(Border.BackgroundProperty, Palette.ToolbarHover);
            }
            else
            {
                version.Background = Brushes.Transparent;
            }
        }
    }

    // A version's button, which picks it.
    private Border Version(int index)
    {
        PickerVariant variant = _machine.Variants[index];
        Border button = new()
        {
            Height = 22,
            Padding = new Thickness(8, 0),
            CornerRadius = new CornerRadius(11),
            BorderThickness = new Thickness(1),
            Background = Brushes.Transparent,
            Child = Block(_needRoms.Contains(variant.Machine) ? $"{variant.Label} ({NeedsRoms})" : variant.Label, 11, 1),
        };

        AutomationProperties.SetName(button, $"{_machine.Label}, {variant.Label}");
        button.PointerEntered += (_, _) => Paint();
        button.PointerMoved += (_, e) =>
        {
            // Not the row's too, which would describe its chosen version.
            e.Handled = true;
            _describe(variant.Machine);
        };

        button.PointerExited += (_, _) =>
        {
            Paint();
            _describe(obj: null);
        };

        button.PointerPressed += (_, e) =>
        {
            if (!e.GetCurrentPoint(button).Properties.IsLeftButtonPressed) { return; }
            e.Handled = true;
            _pick(variant.Machine);
        };

        _versions.Add(button);
        return button;
    }

    private TextBlock Block(string text, double size, double opacity)
    {
        TextBlock block = new()
        {
            Text = text,
            FontSize = size,
            Opacity = opacity,
            VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis,
        };

        _text.Add(block);
        return block;
    }
}