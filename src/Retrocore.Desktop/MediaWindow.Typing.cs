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
using Avalonia.VisualTree;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Typing in the preview and in the sector's bytes, and the forms that the preview takes. The first key typed in the
// preview puts an editor in its place that looks as it does, and leaving that puts the changes in the image.
internal sealed partial class MediaWindow
{
    private static readonly (FilePreviewKind? Kind, string Name, string Tip)[] s_forms =
    [
        (null, "Auto", "The form that the file's type says"),
        (FilePreviewKind.Listing, "Source", "A BASIC program's listing"),
        (FilePreviewKind.Text, "Text", "The file as text"),
        (FilePreviewKind.Bytes, "Hex", "The file's bytes"),
        (FilePreviewKind.Code, "Disassembly", "The file as the machine's instructions")
    ];

    private readonly ComboBoxItem[] _forms =
    [
        .. s_forms.Select(form =>
        {
            ComboBoxItem item = new() { Content = form.Name };
            ToolTip.SetTip(item, form.Tip);
            return item;
        })
    ];

    private readonly ComboBox _formChoice = new()
    {
        Width = 150,
        MinHeight = 24,
        Height = 24,
        Padding = new Thickness(6, 0, 0, 0),
        FontSize = 12,
        CornerRadius = new CornerRadius(2),
        VerticalAlignment = VerticalAlignment.Center,
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private readonly TextBlock _unlock = Link("Unlock");
    private bool _isPaintingForms;

    // What was typed in the preview until its editor is open.
    private readonly List<RoutedEventArgs> _typed = [];
    private Task<bool> _leaving = Task.FromResult(result: true);
    private Task _storing = Task.CompletedTask;

    // Whether what is typed in while another goes in the image goes there too, though it has the keyboard.
    private bool _leavesAll;

    // How many times something typed was discarded.
    private int _discarded;

    // The archives' images that it was said of what saving them does.
    private readonly HashSet<string> _toldOf = [with(StringComparer.OrdinalIgnoreCase)];

    private void SetUpTyping()
    {
        _formChoice.ItemsSource = _forms;
        AutomationProperties.SetName(_formChoice, "Show As");
        ToolTip.SetTip(_formChoice, "Show As");
        _formChoice.SelectionChanged += (_, _) =>
        {
            if (!_isPaintingForms && _formChoice.SelectedIndex is >= 0 and int at) { ShowAs(s_forms[at].Kind); }
        };

        // Between its letters too.
        _unlock.Background = Brushes.Transparent;
        _unlock.IsVisible = false;
        _unlock.Cursor = new Cursor(StandardCursorType.Hand);
        _unlock.PointerPressed += (_, e) =>
        {
            e.Handled = true;
            _ = UnlockPreviewed();
        };

        _preview.IsUndoEnabled = false;
        TypeFrom(_preview);

        // From its menu.
        KeyModifiers command = Application.Current?.PlatformSettings?.HotkeyConfiguration.CommandModifiers ?? KeyModifiers.Control;
        _preview.PastingFromClipboard += (_, e) => TypeInstead(e, Key.V);
        _preview.CuttingToClipboard += (_, e) => TypeInstead(e, Key.X);

        // What is typed goes in the image as the keyboard goes elsewhere in the window, though not to a dialog, nor as
        // the preview gives its place to the editor.
        _zoom.AddHandler(
            GotFocusEvent,
            (_, e) =>
            {
                if (_typed.Count == 0 && _editor is { } editor && e.Source is Visual to && to != editor && !editor.IsVisualAncestorOf(to))
                {
                    _ = LeaveEditor(all: false);
                }
            },
            RoutingStrategies.Bubble,
            handledEventsToo: true);

        // Its buttons do not take the keyboard.
        _previewTools.AddHandler(
            PointerPressedEvent,
            (_, _) =>
            {
                if (_editor is not null) { _ = LeaveEditor(all: false); }
            },
            RoutingStrategies.Tunnel);

        _map.Edited += (_, editor) =>
        {
            if (_editor is null) { Attach(editor); }
        };

        void TypeInstead(RoutedEventArgs e, Key key)
        {
            e.Handled = true;
            Type(new KeyEventArgs { RoutedEvent = KeyDownEvent, Key = key, KeyModifiers = command });
        }
    }

    // Has what is typed in what shows a file go to its editor.
    private void TypeFrom(Control shown)
    {
        shown.AddHandler(TextInputEvent, (_, e) => Type(e), RoutingStrategies.Tunnel);
        shown.AddHandler(
            KeyDownEvent,
            (_, e) =>
            {
                if (IsTyping(e)) { Type(e); }
            },
            RoutingStrategies.Tunnel);
    }

    // Whether a key changes text. Characters come as text, and not as keys.
    private static bool IsTyping(KeyEventArgs e) => (e.Key, e.KeyModifiers) switch
    {
        (Key.Back or Key.Delete or Key.Enter, _) => true,
        (Key.V or Key.X, KeyModifiers.Control or KeyModifiers.Meta) => true,
        (Key.Insert, KeyModifiers.Shift) => true,
        _ => false
    };

    // Types in the editor of what the preview shows, opening it first.
    private void Type(RoutedEventArgs e)
    {
        if (_preview.IsReadOnly || e is TextInputEventArgs { Text: null or "" }) { return; }
        e.Handled = true;
        _typed.Add(Again(e));
        if (_typed.Count == 1) { _ = OpenTyped(); }
    }

    // The same, to be raised in the editor.
    private static RoutedEventArgs Again(RoutedEventArgs e)
    {
        if (e is TextInputEventArgs typed)
        {
            return new TextInputEventArgs { RoutedEvent = TextInputEvent, Text = typed.Text };
        }

        if (e is not KeyEventArgs key) { return e; }
        return new KeyEventArgs
        {
            RoutedEvent = KeyDownEvent, Key = key.Key, KeyModifiers = key.KeyModifiers, KeySymbol = key.KeySymbol
        };
    }

    private async Task OpenTyped()
    {
        try
        {
            HexView? hex = _hex?.View;
            string shown = _preview.Text ?? "";
            int start = Math.Min(_preview.SelectionStart, _preview.SelectionEnd);
            int end = Math.Max(_preview.SelectionStart, _preview.SelectionEnd);
            if (start == end) { start = end = _preview.CaretIndex; }
            int top = 0;
            ScrollViewer? scroll = _preview.GetVisualDescendants().OfType<ScrollViewer>().FirstOrDefault();
            if (scroll is not null && scroll.Extent.Height > 0)
            {
                top = (int)Math.Round(scroll.Offset.Y / scroll.Extent.Height * (shown.AsSpan().Count('\n') + 1));
            }

            await Edit();
            if (_editor is not { Target: FileTarget } editor) { return; }
            editor.UpdateLayout();
            editor.FocusContents();
            if (hex is not null && editor is HexFileEditor { View: { } bytes }) { bytes.Follow(hex); }
            else { editor.Follow(shown, start, end, top); }

            foreach (RoutedEventArgs typed in _typed) { editor.Keyboard.RaiseEvent(typed); }
        }
        finally
        {
            _typed.Clear();
        }
    }

    // Finds why the file shown is not typed in, which the preview's header says, or null when it is.
    private static string? WhyFixed(MediaItem item, ImageLocation? on, FilePreview? shown, FilePreviewKind? form)
    {
        if (item.File is not { IsDirectory: false } file || on is null || shown is null) { return ""; }
        if (!on.CanChange || !ImageEdits.CanChange(on.Image)) { return "Read-only"; }
        if (file.Locked) { return "Locked"; }
        if (file.Problem is not null) { return "Damaged"; }
        if (shown.Kind == FilePreviewKind.Bytes) { return null; }
        if (shown.Kind == FilePreviewKind.Code || item.Volume is not { } volume) { return "View only"; }
        try
        {
            // A program is not typed in as the text that its bytes make.
            FileText text = FileText.Open(volume.FileSystem, file, volume.Read(file.Path));
            return form == FilePreviewKind.Text && text.Dialect is not null ? "View only" : null;
        }
        catch (NotSupportedException)
        {
            return "View only";
        }
    }

    // Shows which forms the file has, with what Auto comes to.
    private void PaintForms(FilePreviewKind? auto, bool hasCode)
    {
        _isPaintingForms = true;
        int selected = 0;
        for (int index = 0; index < s_forms.Length; index++)
        {
            (FilePreviewKind? kind, string name, _) = s_forms[index];
            bool fits = kind switch
            {
                FilePreviewKind.Listing => auto == FilePreviewKind.Listing,
                FilePreviewKind.Code => hasCode,
                _ => true
            };

            _forms[index].IsEnabled = fits;
            if (kind is null && auto is { } made)
            {
                name = $"Auto ({s_forms.First(form => form.Kind == made).Name})";
            }

            _forms[index].Content = name;
            if (fits && kind == _form) { selected = index; }
        }

        // Chosen again, as what is in its box is otherwise the name from before.
        _formChoice.SelectedIndex = -1;
        _formChoice.SelectedIndex = selected;
        _isPaintingForms = false;
    }

    private async Task UnlockPreviewed()
    {
        if (SelectedFile() is not { } selected || OnImage("Files are unlocked only") is null) { return; }
        await Change(
            selected.On,
            $"Unlock {selected.File.Name}",
            editor => editor.Change(volume => volume.SetLocked(selected.File.Path, locked: false)));
    }

    // Asks before the first save of an image that is in an archive.
    private async Task<bool> MayChangeArchive(ImageEdit edit)
    {
        if (edit.Drive is not null || _toldOf.Contains(edit.Path)) { return true; }
        if (await Task.Run(() => MediaLibraries.ArchiveOf(edit.Path)) is not { } archive) { return true; }
        string question = $"{edit.Name} is in {archive.Name}, an archive library. Saving changes the archived disk itself.";

        // The question is in this window, though the main window may have asked for the save.
        Activate();
        if (await Dialog.Ask(_overlay, question, ["Save"]).WaitAsync(_closed.Token) is null) { return false; }
        _toldOf.Add(edit.Path);
        return true;
    }
}
