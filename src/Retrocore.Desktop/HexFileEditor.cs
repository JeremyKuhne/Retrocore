// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file's bytes, in hex and as characters, with what the byte at the caret, or the first one selected,
///  is under them, and the instructions of a file whose processor is known beside them.
/// </summary>
internal sealed class HexFileEditor : FileEditor
{
    private readonly ByteDocument _document;
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Vertical, SmallChange = 1 };
    private readonly TextBlock _said = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4), TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly TextBlock _warning = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4, 12, 0), TextTrimming = TextTrimming.CharacterEllipsis
    };

    // As long as a file can be whose instructions are listed as it is typed in.
    private const int MostListed = 0x80000;

    private static string s_found = "";
    private static string s_filled = "";
    private static bool s_showsCode = true;

    private readonly bool _isBigEndian;
    private readonly CodeView _code;
    private readonly ScrollBar _codeScroll = new() { Orientation = Orientation.Vertical, SmallChange = 1 };
    private readonly DockPanel _listing = new();
    private readonly DockPanel _bytes = new();
    private readonly FlatButton _codeButton;

    // Where the caret was before each place gone to.
    private readonly Stack<int> _before = new();

    // Lists the contents as they are, with where instructions are marked to start; null when the file system says
    // nothing of the processor.
    private readonly Func<byte[], IReadOnlySet<int>, (IEnumerable<CodeLine> Lines, Func<int, int?> OffsetOf)>? _lister;

    // The first byte's address with the contents as they are, or null when it is not a file that is edited.
    private readonly Func<byte[], long>? _first;

    private double _rowWidth;

    // The document's version that the addresses are of.
    private int _addressed;

    // The document's version that is listed, or being listed.
    private int _listed = -1;
    private bool _isListing;
    private bool _isStopped;

    /// <summary>
    ///  Opens a file.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="warning">What storing a change does besides, or null.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal HexFileEditor(ImageLocation on, MediaFile file, string fileSystem, byte[] contents, string? warning, FontFamily font)
        : this(new FileTarget(on, file), fileSystem, FilePreview.FirstAddress(fileSystem, file), isFixed: false, contents, warning, font, file)
    {
    }

    /// <summary>
    ///  Opens a sector, or a whole image, whose length stays.
    /// </summary>
    /// <param name="target">What is edited.</param>
    /// <param name="fileSystem">The file system's name, or an empty string for none.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="warning">What to know before changing it, or null.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal HexFileEditor(EditTarget target, string fileSystem, byte[] contents, string? warning, FontFamily font)
        : this(target, fileSystem, first: 0, isFixed: true, contents, warning, font)
    {
    }

    private HexFileEditor(
        EditTarget target,
        string fileSystem,
        long first,
        bool isFixed,
        byte[] contents,
        string? warning,
        FontFamily font,
        MediaFile? file = null)
        : base(target, contents)
    {
        _document = new ByteDocument(contents, isFixed);
        _isBigEndian = fileSystem is "RS-DOS" or "DragonDOS" or "OS-9" or "Color Computer tape" or "Alto"
            || (file is not null && CodeListing.IsBigEndian(fileSystem, file));

        if (file is not null)
        {
            _first = bytes => FilePreview.FirstAddress(fileSystem, FilePreview.AsEdited(fileSystem, file, bytes));
        }

        if (file is not null && CodeListing.Knows(fileSystem, file))
        {
            _lister = (bytes, starts) => CodeListing.Lines(fileSystem, file, bytes, starts);
        }

        View = new HexView(_document, first, FilePreview.IsApple(fileSystem), font);
        View.Themed(HexView.ForegroundProperty, Palette.Text);
        View.Themed(HexView.BackgroundProperty, Palette.Editor);
        View.Themed(HexView.DimProperty, Palette.Dim);
        View.Themed(HexView.SelectionProperty, Palette.ListInactiveSelection);
        View.Themed(HexView.CaretProperty, Palette.Focus);
        AutomationProperties.SetName(View, $"{target.Title}, being edited in hex");
        View.Moved += (_, _) => Show();
        View.Loaded += (_, _) => Dispatcher.UIThread.Post(FocusContents, DispatcherPriority.Input);
        _scroll.Scroll += (_, e) => View.ScrollTo((int)Math.Round(e.NewValue));
        _said.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        _warning.Themed(TextBlock.ForegroundProperty, Palette.Seeking);
        _warning.Text = warning;
        _warning.IsVisible = warning is not null;

        _code = new CodeView(font);
        _code.Themed(CodeView.ForegroundProperty, Palette.Text);
        _code.Themed(CodeView.BackgroundProperty, Palette.Editor);
        _code.Themed(CodeView.DimProperty, Palette.Dim);
        _code.Themed(CodeView.SelectionProperty, Palette.ListInactiveSelection);
        _code.Themed(CodeView.LinkProperty, Palette.Focus);
        AutomationProperties.SetName(_code, "Instructions");
        _code.Picked += (_, line) => { View.Select(line.Offset, line.Size); View.Focus(); };
        _code.Followed += (_, offset) => { GoTo(offset); View.Focus(); };
        _code.Moved += (_, _) => ShowCodeScroll();
        _codeScroll.Scroll += (_, e) => _code.ScrollTo((int)Math.Round(e.NewValue));

        _codeButton = Command("Code", "Show the instructions beside the bytes (Ctrl+I)", ToggleCode);
        _codeButton.IsVisible = _lister is not null;
        StackPanel commands = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 4,
            Margin = new Thickness(12, 4),
            Children =
            {
                Command("Find", "Find bytes, text or an instruction (Ctrl+F)", () => _ = Find()),
                Command("Go To", "Go to an address or an offset (Ctrl+G)", () => _ = GoTo()),
                Command("Fill", "Fill the selected bytes (Ctrl+L)", () => _ = Fill()),
                _codeButton
            }
        };

        SetDock(commands, Dock.Top);
        SetDock(_said, Dock.Bottom);
        SetDock(_warning, Dock.Bottom);
        SetDock(_scroll, Dock.Right);
        SetDock(_codeScroll, Dock.Right);
        _bytes.Children.AddRange([_scroll, View]);
        _listing.Children.AddRange([_codeScroll, _code]);
        Children.AddRange([commands, _said, _warning, _listing, _bytes]);
        ShowCode();
        Show();
    }

    /// <summary>
    ///  Gets or sets what asks the person for a text: its title, what to type, what it starts with, and why a text will not
    ///  do. It gives null when they dismiss it.
    /// </summary>
    internal Func<string, string, string, Func<string, string?>, Task<string?>>? Ask { get; set; }

    /// <summary>
    ///  Gets or sets what tells the person something.
    /// </summary>
    internal Action<string>? Tell { get; set; }

    /// <summary>
    ///  Gets the instructions, for the tour to look at.
    /// </summary>
    internal CodeView Code => _code;

    /// <summary>
    ///  Gets whether the instructions are not yet those of the bytes shown.
    /// </summary>
    internal bool IsListing => _isListing;

    /// <summary>
    ///  Gets the bytes, for the tour to type in.
    /// </summary>
    internal HexView View { get; }

    /// <summary>
    ///  Gets what is said under the bytes.
    /// </summary>
    internal string Said => _said.Text ?? "";

    /// <inheritdoc/>
    internal override string Kind => "Hex";

    /// <inheritdoc/>
    internal override bool IsChanged => _document.IsChanged;

    /// <inheritdoc/>
    internal override bool IsStoring
    {
        get => View.IsReadOnly;
        set => View.IsReadOnly = value;
    }

    /// <inheritdoc/>
    internal override byte[] Read() => _document.Bytes.ToArray();

    /// <inheritdoc/>
    internal override void Stored(byte[] contents)
    {
        _document.Stored(contents);
        _warning.IsVisible = false;
        base.Stored(contents);
        View.Follow();
    }

    /// <inheritdoc/>
    internal override void Stop() => _isStopped = true;

    /// <inheritdoc/>
    internal override void FocusContents() => View.Focus();

    /// <summary>
    ///  Goes to the next place that has some bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <param name="mask">The bits that are compared.</param>
    /// <returns>Whether there is one.</returns>
    internal bool Find(byte[] bytes, byte mask)
    {
        int from = FindFrom;
        int at = _document.Find(bytes, mask, from);
        if (at < 0) { return false; }
        View.Select(at, bytes.Length);
        return true;
    }

    /// <summary>
    ///  Goes to the next instruction of a kind.
    /// </summary>
    /// <param name="pattern">The instruction.</param>
    /// <returns>Whether there is one.</returns>
    internal async Task<bool> Find(InstructionPattern pattern)
    {
        if (_lister is not { } lister) { return false; }
        CodeLine? found;
        int version;
        do
        {
            // Again when a change was typed meanwhile, which can have moved it.
            version = _document.Version;
            (byte[] bytes, HashSet<int> marks, int from) = (Read(), [.. _document.Marks], FindFrom);
            found = await Task.Run(() => CodeListing.Find(lister(bytes, marks).Lines, bytes.Length, pattern, from));
        }
        while (version != _document.Version && !_isStopped);

        if (found is not { } line) { return false; }
        View.Select(line.Offset, line.Size);
        return true;
    }

    /// <summary>
    ///  Goes to an offset, from which Alt+Left comes back.
    /// </summary>
    /// <param name="offset">The offset.</param>
    internal void GoTo(int offset)
    {
        _before.Push(View.SelectionStart);
        View.Select(offset, length: 0);
    }

    /// <summary>
    ///  Reads an address or an offset as it is typed, and finds its place in the file.
    /// </summary>
    /// <param name="typed">An address in hex, or <c>+</c> and an offset in hex.</param>
    /// <returns>The place, or null and why there is none.</returns>
    internal (int? Offset, string? Why) Place(string typed)
    {
        ReadOnlySpan<char> text = typed.AsSpan().Trim();
        bool isOffset = text.StartsWith("+");
        if (isOffset) { text = text[1..]; }
        if (text.StartsWith("$")) { text = text[1..]; }
        if (!uint.TryParse(text, System.Globalization.NumberStyles.AllowHexSpecifier, provider: null, out uint number))
        {
            return (null, "Type an address in hex, such as 2000, or an offset, such as +100.");
        }

        if (isOffset)
        {
            return number <= _document.Length ? ((int)number, null) : (null, $"There are ${_document.Length:X} bytes.");
        }

        // Where the file's form says that it loads, and else the address that is shown beside the bytes.
        int? offset = number <= int.MaxValue ? _lister?.Invoke(Read(), _document.Marks).OffsetOf((int)number) : null;
        offset ??= View.OffsetOf(number);
        return offset is null ? (null, $"${number:X4} is not in {Target.Title}.") : (offset, null);
    }

    /// <inheritdoc/>
    protected override Size MeasureOverride(Size availableSize)
    {
        // Under the bytes where there is no room beside them.
        bool isBeside = availableSize.Width >= View.RowWidth + _code.WantedWidth + 2 * _scroll.MinWidth;
        SetDock(_listing, isBeside ? Dock.Right : Dock.Bottom);
        _listing.Margin = new Thickness(0, isBeside ? 0 : 8, 0, 0);
        _listing.Width = isBeside ? Math.Max(_code.WantedWidth, availableSize.Width - View.RowWidth - 24) : double.NaN;
        _listing.Height = isBeside || double.IsInfinity(availableSize.Height) ? double.NaN : Math.Floor(availableSize.Height * 0.4);
        return base.MeasureOverride(availableSize);
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        if (e.Handled) { return; }
        e.Handled = true;
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.F, KeyModifiers.Control):
                _ = Find();
                break;
            case (Key.G, KeyModifiers.Control):
                _ = GoTo();
                break;
            case (Key.L, KeyModifiers.Control):
                _ = Fill();
                break;
            case (Key.I, KeyModifiers.Control) when _lister is not null:
                ToggleCode();
                break;
            case (Key.D, KeyModifiers.Control) when _listing.IsVisible:
                _document.ToggleMark(View.SelectionStart);
                _listed = -1;
                _ = List();
                break;
            case (Key.Enter, KeyModifiers.None) when _listing.IsVisible:
                Follow();
                break;
            case (Key.Left, KeyModifiers.Alt):
                if (_before.TryPop(out int offset)) { View.Select(offset, length: 0); }
                break;
            default:
                e.Handled = false;
                break;
        }
    }

    private int FindFrom => View.SelectionLength == 0 ? View.Caret : View.SelectionStart + 1;

    private FlatButton Command(string title, string tip, Action act)
    {
        FlatButton button = FlatButton.Text(title, primary: false, tip);
        button.MinWidth = 0;
        button.Height = 22;
        button.Padding = new Thickness(8, 0);
        button.Focusable = false;
        button.Click += (_, _) =>
        {
            View.Focus();
            act();
        };

        return button;
    }

    // Asks for bytes, text or an instruction, and goes to the next place that has it.
    private async Task Find()
    {
        if (Ask is null) { return; }
        string prompt = _lister is null
            ? "Bytes in hex, such as A9 00, or text in quotes."
            : "Bytes in hex, such as A9 00, text in quotes, or an instruction, such as JSR $FD?? or LDA*.";

        string? typed = await Ask("Find", prompt, s_found, Check);

        if (typed is null) { return; }
        s_found = typed;
        bool isFound = ByteDocument.Parse(typed) is { } wanted
            ? Find(wanted.Bytes, wanted.Mask)
            : await Find(new InstructionPattern(typed));

        if (!isFound) { Tell?.Invoke($"{Target.Title} does not have {typed}."); }

        string? Check(string text)
        {
            if (string.IsNullOrWhiteSpace(text)) { return prompt; }

            // No instruction starts as these do.
            bool isBytes = _lister is null || text.TrimStart()[0] is '"' or '\'' or '$' or (>= '0' and <= '9');
            return isBytes && ByteDocument.Parse(text) is null ? "Type hex digits in twos, or text in quotes." : null;
        }
    }

    private async Task GoTo()
    {
        if (Ask is null) { return; }
        string prompt = "An address in hex, such as 2000, or an offset, such as +100.";
        string? typed = await Ask("Go To", prompt, "", text => string.IsNullOrWhiteSpace(text) ? prompt : Place(text).Why);
        if (typed is not null && Place(typed).Offset is { } offset) { GoTo(offset); }
    }

    private async Task Fill()
    {
        if (Ask is null || IsStoring) { return; }
        if (View.SelectionLength == 0)
        {
            Tell?.Invoke("Select the bytes to fill first.");
            return;
        }

        string? typed = await Ask(
            "Fill",
            $"What to fill the {View.SelectionLength:N0} selected with: bytes in hex, such as EA, or text in quotes.",
            s_filled,
            text => ByteDocument.Parse(text) is null ? "Type hex digits in twos, or text in quotes." : null);

        if (typed is null || ByteDocument.Parse(typed) is not { } with) { return; }
        s_filled = typed;
        View.Fill(with.Bytes, isText: with.Mask != 0xFF);
    }

    // Goes where the operand of the instruction at the caret says.
    private void Follow()
    {
        if (IsListing || View.SelectionStart == _document.Length) { return; }
        int line = CodeListing.LineAt(_code.Lines, View.SelectionStart);
        if (line < 0) { return; }
        if (_code.TargetOf(_code.Lines[line]) is { } offset) { GoTo(offset); }
    }

    private void ToggleCode()
    {
        s_showsCode = !s_showsCode;
        ShowCode();
    }

    private void ShowCode()
    {
        _listing.IsVisible = _lister is not null && s_showsCode;
        _codeButton.Down = _listing.IsVisible;
        _ = List();
    }

    // Lists the instructions again after a change, away from the window's thread, once those before are listed.
    private async Task List()
    {
        if (_isListing || !_listing.IsVisible || _lister is not { } lister) { return; }
        _isListing = true;
        try
        {
            while (!_isStopped && _listed != _document.Version)
            {
                _listed = _document.Version;
                if (_document.Length > MostListed)
                {
                    _code.Show([], _ => null);
                    continue;
                }

                (byte[] bytes, HashSet<int> marks) = (Read(), [.. _document.Marks]);
                (List<CodeLine> lines, Func<int, int?> offsetOf) = await Task.Run(() =>
                {
                    (IEnumerable<CodeLine> all, Func<int, int?> offsetOf) = lister(bytes, marks);
                    return (all.ToList(), offsetOf);
                });

                if (_listed == _document.Version) { _code.Show(lines, offsetOf); }
            }
        }
        finally
        {
            _isListing = false;
        }
    }

    private void ShowCodeScroll()
    {
        _codeScroll.Maximum = Math.Max(0, _code.Lines.Count - _code.LinesShown);
        _codeScroll.ViewportSize = _code.LinesShown;
        _codeScroll.LargeChange = _code.LinesShown;
        _codeScroll.Value = _code.Top;
    }

    private void Show()
    {
        if (_addressed != _document.Version && _first is { } first)
        {
            _addressed = _document.Version;
            View.First = first(Read());
        }

        // Longer addresses can leave no room for the instructions beside them.
        if (_rowWidth != View.RowWidth)
        {
            _rowWidth = View.RowWidth;
            InvalidateMeasure();
        }

        _code.Select(View.SelectionStart, View.SelectionLength);
        _ = List();
        _scroll.Maximum = Math.Max(0, View.Rows - View.RowsShown);
        _scroll.ViewportSize = View.RowsShown;
        _scroll.LargeChange = View.RowsShown;
        _scroll.Value = View.Top;
        string selected = View.SelectionLength == 0 ? "" : $"{View.SelectionLength:N0} selected  ·  ";
        string mode = View.IsInserting ? "Insert" : "Overwrite";
        _said.Text = $"{selected}{_document.Describe(View.SelectionStart, _isBigEndian)}  ·  {mode}";
        RaiseChanged();
    }
}
