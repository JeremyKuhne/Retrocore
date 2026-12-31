// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Input.Platform;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Bytes in hex and as characters, 16 to a row, edited in either column.
/// </summary>
/// <remarks>
///  <para>
///   Typing goes over what is there, and past the end makes the bytes longer; Insert makes typing go between instead.
///   Bytes that have one length, such as a sector's, are only typed over.
///  </para>
/// </remarks>
internal sealed class HexView : Control
{
    /// <summary>
    ///  How many bytes a row has.
    /// </summary>
    internal const int RowLength = 16;

    /// <summary>
    ///  The text's colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> ForegroundProperty = AvaloniaProperty.Register<HexView, IBrush?>(nameof(Foreground));

    /// <summary>
    ///  The addresses' colour, and that of the characters of bytes that are none.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> DimProperty = AvaloniaProperty.Register<HexView, IBrush?>(nameof(Dim));

    /// <summary>
    ///  The background's colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> BackgroundProperty = AvaloniaProperty.Register<HexView, IBrush?>(nameof(Background));

    /// <summary>
    ///  The selection's colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SelectionProperty = AvaloniaProperty.Register<HexView, IBrush?>(nameof(Selection));

    /// <summary>
    ///  The caret's colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> CaretProperty = AvaloniaProperty.Register<HexView, IBrush?>(nameof(CaretBrush));

    /// <summary>
    ///  The text's size.
    /// </summary>
    internal const double TextSize = 13;

    private const double Edge = 12;

    private readonly ByteDocument _document;
    private readonly bool _isApple;
    private readonly Typeface _typeface;
    private readonly Size _cell;

    // The machine's characters as they are drawn, and the clock of those that flash.
    private GlyphSheet? _sheet;
    private DispatcherTimer? _flash;
    private bool _isFlashed;

    // What was copied last as characters, which the clipboard's text does not have all of.
    private static (string Text, byte[] Bytes) s_copied = ("", []);

    // The selection is between the anchor and the caret. Typing goes over its first byte on, or the caret's with none.
    private int _anchor;
    private bool _isSecondDigit;
    private bool _isDragging;
    private bool _isExtending;
    private int _pressed;

    static HexView()
    {
        AffectsRender<HexView>(ForegroundProperty, DimProperty, BackgroundProperty, SelectionProperty, CaretProperty);
        FocusableProperty.OverrideDefaultValue<HexView>(defaultValue: true);
        ClipToBoundsProperty.OverrideDefaultValue<HexView>(defaultValue: true);
    }

    /// <summary>
    ///  Shows bytes.
    /// </summary>
    /// <param name="document">The bytes.</param>
    /// <param name="first">The first byte's address.</param>
    /// <param name="isApple">
    ///  Whether characters can have their top bits set, as an Apple II's have: one typed is as the byte it replaces, or as
    ///  the one before it.
    /// </param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal HexView(ByteDocument document, long first, bool isApple, FontFamily font)
    {
        _document = document;
        First = first;
        _isApple = isApple;
        _typeface = new Typeface(font);
        FormattedText text = Line("0", brush: null);
        _cell = new Size(text.Width, Math.Ceiling(text.Height) + 1);
        Cursor = new Cursor(StandardCursorType.Ibeam);
    }

    /// <summary>
    ///  Raised as the caret, the selection, the rows shown or the bytes change.
    /// </summary>
    internal event EventHandler? Moved;

    /// <summary>
    ///  Gets the text's colour.
    /// </summary>
    internal IBrush? Foreground => GetValue(ForegroundProperty);

    /// <summary>
    ///  Gets the addresses' colour.
    /// </summary>
    internal IBrush? Dim => GetValue(DimProperty);

    /// <summary>
    ///  Gets the background's colour.
    /// </summary>
    internal IBrush? Background => GetValue(BackgroundProperty);

    /// <summary>
    ///  Gets the selection's colour.
    /// </summary>
    internal IBrush? Selection => GetValue(SelectionProperty);

    /// <summary>
    ///  Gets the caret's colour.
    /// </summary>
    internal IBrush? CaretBrush => GetValue(CaretProperty);

    /// <summary>
    ///  Gets the offset that the caret is at.
    /// </summary>
    internal int Caret { get; private set; }

    /// <summary>
    ///  Gets the first selected byte's offset, or the caret's.
    /// </summary>
    internal int SelectionStart => Math.Min(_anchor, Caret);

    /// <summary>
    ///  Gets how many bytes are selected.
    /// </summary>
    internal int SelectionLength => Math.Abs(_anchor - Caret);

    /// <summary>
    ///  Gets whether typing is in the characters rather than the hex digits.
    /// </summary>
    internal bool IsInCharacters { get; private set; }

    /// <summary>
    ///  Gets whether typing goes between the bytes rather than over them.
    /// </summary>
    internal bool IsInserting { get; private set; }

    /// <summary>
    ///  Gets or sets whether nothing can be typed.
    /// </summary>
    internal bool IsReadOnly { get; set; }

    /// <summary>
    ///  Gets the first row shown.
    /// </summary>
    internal int Top { get; private set; }

    /// <summary>
    ///  Gets how many rows there are, that of the place past the last byte included when bytes can be added there.
    /// </summary>
    internal int Rows => _document.IsFixed ? Math.Max(1, (_document.Length + RowLength - 1) / RowLength) : _document.Length / RowLength + 1;

    /// <summary>
    ///  Gets how many whole rows fit.
    /// </summary>
    internal int RowsShown => Math.Max(1, (int)(Bounds.Height / _cell.Height));

    /// <summary>
    ///  Gets or sets the first byte's address.
    /// </summary>
    internal long First
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            InvalidateVisual();
        }
    }

    /// <summary>
    ///  Gets the width that a row takes.
    /// </summary>
    internal double RowWidth => CharacterAt(RowLength) + Edge;

    /// <summary>
    ///  Gets where the addresses are.
    /// </summary>
    internal static double AddressAt => Edge;

    /// <summary>
    ///  Gets or sets the machine's characters to show the bytes with, or null for ASCII.
    /// </summary>
    internal MachineCharacters? Glyphs
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            RenderOptions.SetBitmapInterpolationMode(this, BitmapInterpolationMode.None);
            DropSheet();
            Flash();
            InvalidateVisual();
        }
    }

    // An address has eight digits once the bytes go past the first 64K.
    private int Digits => First >= 0 && First + _document.Length > 0x10000 ? 8 : 4;

    /// <summary>
    ///  Keeps the caret and the selection within the bytes, as they were stored and can be fewer.
    /// </summary>
    internal void Follow()
    {
        Caret = Math.Min(Caret, _document.Length);
        _anchor = Math.Min(_anchor, _document.Length);
        _isSecondDigit &= Caret < _document.Length;
        Refresh();
    }

    /// <summary>
    ///  Goes on where another view of the same bytes was.
    /// </summary>
    /// <param name="other">The other.</param>
    internal void Follow(HexView other)
    {
        (Top, Caret, _anchor, IsInCharacters) = (other.Top, other.Caret, other._anchor, other.IsInCharacters);

        // Until it is laid out, it can't say how many rows it shows.
        if (Bounds.Height == 0)
        {
            Refresh();
        }
        else
        {
            ShowCaret();
        }
    }

    /// <summary>
    ///  Shows the rows from one on.
    /// </summary>
    /// <param name="row">The row.</param>
    internal void ScrollTo(int row)
    {
        row = Math.Clamp(row, 0, Math.Max(0, Rows - RowsShown));
        if (row == Top) { return; }
        Top = row;
        Refresh();
    }

    /// <summary>
    ///  Selects bytes, with the caret at the first, and shows them.
    /// </summary>
    /// <param name="offset">The first byte's offset.</param>
    /// <param name="length">How many.</param>
    internal void Select(int offset, int length)
    {
        Caret = Math.Clamp(offset, 0, _document.Length);
        _anchor = Math.Clamp(offset + length, Caret, _document.Length);
        _isSecondDigit = false;
        ShowCaret();
    }

    /// <summary>
    ///  Gives the offset of the byte that is shown with an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Its offset, or null when there is none.</returns>
    internal int? OffsetOf(long address)
    {
        if (Digits == 4 && address > 0xFFFF) { return null; }
        long offset = (address - First) & (Digits == 4 ? 0xFFFF : 0xFFFFFFFF);
        return offset < _document.Length ? (int)offset : null;
    }

    /// <summary>
    ///  Puts bytes over all the selected ones, over and over.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <param name="isText">
    ///  Whether they are characters, whose top bits can be as those of the bytes they replace.
    /// </param>
    internal void Fill(byte[] bytes, bool isText)
    {
        if (IsReadOnly || bytes.Length == 0 || SelectionLength == 0) { return; }
        (int start, int length) = (SelectionStart, SelectionLength);
        byte[] filled = _document.Bytes.Slice(start, length).ToArray();
        for (int index = 0; index < length; index++)
        {
            int kept = isText && _isApple ? filled[index] & 0x80 : 0;
            filled[index] = (byte)(bytes[index % bytes.Length] | kept);
        }

        if (_document.Replace(start, length, filled)) { Select(start, length); }
    }

    /// <summary>
    ///  Types characters, as the keyboard does.
    /// </summary>
    /// <param name="text">The characters.</param>
    internal void Type(string text)
    {
        if (IsReadOnly) { return; }
        if (IsInCharacters)
        {
            Put(Characters(text));
            return;
        }

        foreach (char character in text)
        {
            if (char.IsAsciiHexDigit(character)) { TypeDigit(Convert.ToByte(character.ToString(), 16)); }
        }
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(Background ?? Brushes.Transparent, new Rect(Bounds.Size));
        int last = Math.Min(Rows, Top + RowsShown + 1);
        for (int row = Top; row < last; row++)
        {
            double y = (row - Top) * _cell.Height;
            int start = row * RowLength;
            ReadOnlySpan<byte> bytes = _document.Bytes[start..Math.Min(start + RowLength, _document.Length)];
            for (int index = 0; index <= bytes.Length && index < RowLength; index++)
            {
                DrawPlace(context, start + index, index, y);
            }

            long address = (First + start) & (Digits == 4 ? 0xFFFF : 0xFFFFFFFF);
            context.DrawText(Line(address.ToString($"X{Digits}", CultureInfo.InvariantCulture), Dim), new Point(Edge, y));
            for (int index = 0; index < bytes.Length; index++)
            {
                context.DrawText(Line($"{bytes[index]:X2}", Foreground), new Point(HexAt(index), y));
                if (Glyphs is { } glyphs)
                {
                    DrawGlyph(context, glyphs, bytes[index], new Point(CharacterAt(index), y));
                    continue;
                }

                int character = bytes[index] & 0x7F;
                bool isShown = character is >= 0x20 and < 0x7F;
                context.DrawText(Line(isShown ? $"{(char)character}" : ".", isShown ? Foreground : Dim), new Point(CharacterAt(index), y));
            }
        }
    }

    /// <inheritdoc/>
    protected override void OnAttachedToVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        Flash();
    }

    /// <inheritdoc/>
    protected override void OnDetachedFromVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnDetachedFromVisualTree(e);
        _flash?.Stop();
        _flash = null;
        DropSheet();
    }

    private void DrawGlyph(DrawingContext context, MachineCharacters glyphs, byte code, Point at)
    {
        Color color = Foreground is ISolidColorBrush brush ? brush.Color : Colors.Gray;
        if (_sheet?.Color != color)
        {
            DropSheet();
            _sheet = new(glyphs, color);
        }

        _sheet.Draw(context, code, new Rect(at, new Size(CharacterWidth, GlyphSheet.DrawnHeight)), _isFlashed);
    }

    private void DropSheet()
    {
        _sheet?.Dispose();
        _sheet = null;
    }

    // The Apple II flashes about twice a second, and the memory window does as it.
    private void Flash()
    {
        _flash?.Stop();
        _flash = null;
        _isFlashed = false;
        if (Glyphs?.Flashed is null || TopLevel.GetTopLevel(this) is null) { return; }
        _flash = new(TimeSpan.FromMilliseconds(270), DispatcherPriority.Background, (_, _) =>
        {
            _isFlashed = !_isFlashed;
            InvalidateVisual();
        });

        _flash.Start();
    }

    /// <inheritdoc/>
    protected override void OnSizeChanged(SizeChangedEventArgs e)
    {
        base.OnSizeChanged(e);
        Top = Math.Clamp(Top, 0, Math.Max(0, Rows - RowsShown));

        // The scroll bar beside it is not changed while it is being laid out.
        Dispatcher.UIThread.Post(Refresh);
    }

    /// <inheritdoc/>
    protected override void OnGotFocus(FocusChangedEventArgs e)
    {
        base.OnGotFocus(e);
        InvalidateVisual();
    }

    /// <inheritdoc/>
    protected override void OnLostFocus(FocusChangedEventArgs e)
    {
        base.OnLostFocus(e);
        InvalidateVisual();
    }

    /// <inheritdoc/>
    protected override void OnTextInput(TextInputEventArgs e)
    {
        base.OnTextInput(e);
        if (e.Text is not { Length: > 0 } text) { return; }
        Type(text);
        e.Handled = true;
    }

    /// <inheritdoc/>
    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        int top = Top;
        ScrollTo(Top - (int)Math.Round(e.Delta.Y * 3));

        // With nowhere to go, the pane that it is in scrolls.
        e.Handled = Top != top;
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        Focus();
        (int offset, bool isInCharacters) = PlaceAt(e.GetPosition(this), isDragging: false);
        IsInCharacters = isInCharacters;
        _isExtending = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        _pressed = offset;
        _isDragging = true;
        MoveTo(_isExtending && offset >= _anchor ? offset + 1 : offset, _isExtending);
        e.Pointer.Capture(this);
        e.Handled = true;
    }

    /// <inheritdoc/>
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (!_isDragging) { return; }
        (int offset, _) = PlaceAt(e.GetPosition(this), isDragging: true);
        if (_isExtending)
        {
            MoveTo(offset >= _anchor ? offset + 1 : offset, extends: true);
            return;
        }

        if (offset == _pressed && SelectionLength == 0) { return; }

        // Both the byte pressed on and the one the pointer is on are selected.
        bool isForward = offset >= _pressed;
        _anchor = Math.Min(isForward ? _pressed : _pressed + 1, _document.Length);
        MoveTo(isForward ? offset + 1 : offset, extends: true);
    }

    /// <inheritdoc/>
    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        _isDragging = false;
        e.Pointer.Capture(control: null);
    }

    /// <inheritdoc/>
    protected override void OnPointerCaptureLost(PointerCaptureLostEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        _isDragging = false;
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        bool shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        bool control = e.KeyModifiers.HasFlag(KeyModifiers.Control);
        if (e.KeyModifiers is not (KeyModifiers.None or KeyModifiers.Shift or KeyModifiers.Control or (KeyModifiers.Control | KeyModifiers.Shift)))
        {
            return;
        }

        int row = Caret / RowLength * RowLength;
        int? to = e.Key switch
        {
            Key.Left => _isSecondDigit ? Caret : Caret - 1,
            Key.Right => Caret + 1,
            Key.Up => Caret >= RowLength ? Caret - RowLength : Caret,
            Key.Down => Caret + RowLength <= _document.Length ? Caret + RowLength : Caret,
            Key.PageUp => Caret - Math.Min(Caret / RowLength, RowsShown) * RowLength,
            Key.PageDown => Caret + Math.Min((_document.Length - Caret) / RowLength, RowsShown) * RowLength,
            Key.Home => control ? 0 : row,
            Key.End when control => _document.Length,

            // A selection ends after the row's last byte, which is where the next row starts.
            Key.End when shift => row + RowLength,
            Key.End => row + RowLength - 1,
            _ => null
        };

        if (to is { } offset)
        {
            MoveTo(offset, shift);
            e.Handled = true;
            return;
        }

        e.Handled = true;
        switch ((e.Key, control))
        {
            case (Key.Tab, false):
                IsInCharacters = !IsInCharacters;
                _isSecondDigit = false;
                Refresh();
                break;
            case (Key.Insert, false) when !_document.IsFixed && !shift:
                IsInserting = !IsInserting;
                Refresh();
                break;
            case (Key.Delete, false):
                Delete(SelectionLength == 0 ? Caret : SelectionStart, Math.Max(1, SelectionLength));
                break;
            case (Key.Back, false):
                if (SelectionLength != 0)
                {
                    Delete(SelectionStart, SelectionLength);
                }
                else if (Caret != 0)
                {
                    Delete(Caret - 1, 1);
                }

                break;
            case (Key.A, true):
                _anchor = 0;
                MoveTo(_document.Length, extends: true);
                break;
            case (Key.Z, true) when !shift && !IsReadOnly:
                Show(_document.Undo());
                break;
            case (Key.Y or Key.Z, true) when !IsReadOnly:
                Show(_document.Redo());
                break;
            case (Key.C, true):
                _ = Copy();
                break;
            case (Key.X, true) when !_document.IsFixed:
                _ = Cut();
                break;
            case (Key.V, true):
                _ = Paste();
                break;
            default:
                e.Handled = false;
                break;
        }
    }

    private void TypeDigit(byte digit)
    {
        if (_isSecondDigit && Caret < _document.Length)
        {
            _document.Replace(Caret, 1, [(byte)((_document.Bytes[Caret] & 0xF0) | digit)], joins: true);
            MoveTo(Caret + 1, extends: false);
            return;
        }

        // The first digit leaves the second as it was, or 0 in a new byte.
        int caret = SelectionStart;
        int replaced = IsInserting ? SelectionLength : caret < _document.Length ? 1 : 0;
        int low = IsInserting || replaced == 0 ? 0 : _document.Bytes[caret] & 0x0F;
        if (!_document.Replace(caret, replaced, [(byte)((digit << 4) | low)])) { return; }
        _anchor = Caret = caret;
        _isSecondDigit = true;
        ShowCaret();
    }

    // Puts bytes at the selection or the caret: over what is there, or between when inserting.
    private void Put(ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int start = SelectionStart;
        if (_document.IsFixed) { bytes = bytes[..Math.Min(bytes.Length, _document.Length - start)]; }
        int replaced = IsInserting ? SelectionLength : Math.Min(bytes.Length, _document.Length - start);
        if (_document.Replace(start, replaced, bytes)) { MoveTo(start + bytes.Length, extends: false); }
    }

    private void Delete(int offset, int count)
    {
        if (IsReadOnly || offset >= _document.Length) { return; }
        if (_document.Replace(offset, count, [])) { MoveTo(offset, extends: false); }
    }

    // Shows what an undo put back.
    private void Show((int Offset, int Length)? changed)
    {
        if (changed is { } place) { Select(place.Offset, place.Length); }
    }

    private async Task Copy()
    {
        if (SelectionLength == 0 || TopLevel.GetTopLevel(this)?.Clipboard is not { } clipboard) { return; }
        byte[] bytes = _document.Bytes.Slice(SelectionStart, SelectionLength).ToArray();
        string text = IsInCharacters
            ? string.Create(bytes.Length, bytes, (characters, from) =>
            {
                for (int index = 0; index < from.Length; index++)
                {
                    int character = from[index] & 0x7F;
                    characters[index] = character is >= 0x20 and < 0x7F ? (char)character : '.';
                }
            })
            : string.Join(' ', bytes.Select(value => value.ToString("X2", CultureInfo.InvariantCulture)));

        await clipboard.SetTextAsync(text);
        s_copied = (text, bytes);
    }

    private async Task Cut()
    {
        if (IsReadOnly || SelectionLength == 0) { return; }
        (int start, int length) = (SelectionStart, SelectionLength);
        await Copy();
        if ((start, length) == (SelectionStart, SelectionLength)) { Delete(start, length); }
    }

    private async Task Paste()
    {
        if (TopLevel.GetTopLevel(this)?.Clipboard is not { } clipboard) { return; }
        string? text = await clipboard.TryGetTextAsync();
        if (IsReadOnly || string.IsNullOrEmpty(text)) { return; }
        if (text == s_copied.Text)
        {
            Put(s_copied.Bytes);
            return;
        }

        if (!IsInCharacters)
        {
            if (ByteDocument.Parse(text) is { } typed) { Put(typed.Bytes); }
            return;
        }

        Put(Characters(text));
    }

    // The bytes of the characters that there are bytes for.
    private byte[] Characters(string text)
    {
        List<byte> bytes = [];
        foreach (char character in text)
        {
            if (Glyphs is null && character is < ' ' or > '~') { continue; }
            int at = SelectionStart + bytes.Count;
            int like = 0;
            if (!IsInserting && at < _document.Length)
            {
                like = _document.Bytes[at];
            }
            else if (bytes.Count != 0)
            {
                like = bytes[^1];
            }
            else if (at != 0)
            {
                like = _document.Bytes[at - 1];
            }

            if (Glyphs is { } glyphs)
            {
                // A small letter is a capital where the machine shows only those.
                byte? typed = glyphs.Typed(character, (byte)like) ?? glyphs.Typed(char.ToUpperInvariant(character), (byte)like);
                if (typed is { } code) { bytes.Add(code); }
                continue;
            }

            bytes.Add((byte)(_isApple ? character | (like & 0x80) : character));
        }

        return [.. bytes];
    }

    private void MoveTo(int offset, bool extends)
    {
        Caret = Math.Clamp(offset, 0, _document.Length);
        if (!extends) { _anchor = Caret; }
        _isSecondDigit = false;
        ShowCaret();
    }

    /// <summary>
    ///  Scrolls to the caret, here and in the pane that this is in.
    /// </summary>
    internal void ShowCaret()
    {
        int row = Caret / RowLength;
        if (row < Top)
        {
            Top = row;
        }
        else if (row >= Top + RowsShown)
        {
            Top = row - RowsShown + 1;
        }

        this.BringIntoView(new Rect(0, (row - Top) * _cell.Height, 1, _cell.Height));

        Refresh();
    }

    private void Refresh()
    {
        Top = Math.Clamp(Top, 0, Math.Max(0, Rows - RowsShown));
        InvalidateVisual();
        Moved?.Invoke(this, EventArgs.Empty);
    }

    // The selection behind a byte in both columns, and the caret around it: the whole of it in the column that is typed
    // in, and a line under it in the other.
    private void DrawPlace(DrawingContext context, int offset, int index, double y)
    {
        Rect hex = new(HexAt(index), y, _cell.Width * 2, _cell.Height);
        Rect character = new(CharacterAt(index), y, CharacterWidth, _cell.Height);
        if (offset >= SelectionStart && offset < SelectionStart + SelectionLength && Selection is { } selection)
        {
            // Up to the next byte, but at the selection's and the row's ends.
            bool isLast = offset == SelectionStart + SelectionLength - 1 || index == RowLength - 1;
            context.FillRectangle(selection, isLast ? hex : hex.WithWidth(HexAt(index + 1) - hex.X));
            context.FillRectangle(selection, character);
        }

        if (offset != Caret || CaretBrush is not { } brush) { return; }
        Rect typed = IsInCharacters ? character : _isSecondDigit ? hex.WithX(hex.X + _cell.Width).WithWidth(_cell.Width) : hex;
        Rect other = IsInCharacters ? hex : character;
        context.FillRectangle(brush, new Rect(other.X, other.Bottom - 2, other.Width, 2));
        if (!IsFocused)
        {
            context.DrawRectangle(new Pen(brush), typed.Deflate(0.5));
        }
        else if (IsInserting)
        {
            context.FillRectangle(brush, new Rect(typed.X - 1, typed.Y, 2, typed.Height));
        }
        else
        {
            context.DrawRectangle(new Pen(brush, 2), typed.Inflate(new Thickness(1, 0)));
        }
    }

    /// <summary>
    ///  Gives where a column's hex digits are.
    /// </summary>
    /// <param name="index">The column.</param>
    /// <returns>Its left edge.</returns>
    internal double HexAt(int index) => Edge + _cell.Width * (Digits + 2 + index * 3 + (index >= RowLength / 2 ? 1 : 0));

    /// <summary>
    ///  Gives where a column's character is.
    /// </summary>
    /// <param name="index">The column.</param>
    /// <returns>Its left edge.</returns>
    internal double CharacterAt(int index) => HexAt(RowLength) + _cell.Width + CharacterWidth * index;

    private double CharacterWidth => Glyphs is { } glyphs ? GlyphSheet.DrawnWidth(glyphs) : _cell.Width;

    // The byte at a point, and the column it is in: that of the drag, once there is one.
    private (int Offset, bool IsInCharacters) PlaceAt(Point point, bool isDragging)
    {
        bool isInCharacters = isDragging ? IsInCharacters : point.X >= CharacterAt(0) - _cell.Width;
        int row = Math.Clamp((int)Math.Floor(point.Y / _cell.Height) + Top, 0, Rows - 1);
        int index = 0;
        while (index < RowLength - 1 && point.X >= StartOf(index + 1)) { index++; }
        return (Math.Min(row * RowLength + index, _document.Length), isInCharacters);

        double StartOf(int index) => isInCharacters ? CharacterAt(index) : HexAt(index) - _cell.Width / 2;
    }

    /// <summary>
    ///  Lays out text in the font of the bytes.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="brush">Its colour.</param>
    /// <returns>The text.</returns>
    internal FormattedText Line(string text, IBrush? brush) =>
        new(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, TextSize, brush);
}
