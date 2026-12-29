// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Input.Platform;
using Avalonia.Interactivity;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;

namespace Retrocore.Desktop;

/// <summary>
///  The machine's screen: draws its latest frame on each of the display's frames, scaled as <see cref="Scaling"/>
///  says, with its scan lines where <see cref="ScanLineMachines"/> has it and a tube's mask where <see cref="Masks"/>
///  has it, or as on its liquid crystal where <see cref="CrystalMachines"/> does, and types
///  the keys pressed while it has the focus, with the display panel's special keys: Ctrl+F12 or Ctrl+Break for reset,
///  the Alt keys for the Apple keys, Shift+Insert to paste, a click to give the mouse to a mouse card, and the pointer
///  over the picture as the Lisa's, the Alto's, the Macintosh's or the Apple IIgs's mouse (the Alto's middle and
///  right buttons too, a right click over the picture of a running Alto being its blue button).
/// </summary>
/// <remarks>
///  <para>
///   The frame goes into a bitmap the control owns, which Avalonia's compositor draws with Skia on the GPU. Each
///   display frame asks for the next with <see cref="TopLevel.RequestAnimationFrame"/>, so drawing keeps to the
///   display's rate rather than a timer's. A machine built again keeps the last picture until it draws,
///   another one starts without it, and an off machine's is dimmed, as the panel dims a session that ended.
///  </para>
/// </remarks>
internal sealed class ScreenView : Control
{
    private readonly MachineSession _session;
    private readonly Action<TimeSpan> _onFrame;
    private readonly Action<ReadOnlySpan<byte>, int, int> _copyFrame;
    private MachineHost _host;
    private WriteableBitmap? _bitmap;

    // Whether the frame in the bitmap was on a color monitor. A stopped machine has a new host, but keeps its picture.
    private bool _color;
    // The scan lines of that frame, or 0 when its machine's display does not say.
    private int _lines;
    // Whether that frame is one of 50 a second.
    private bool _fiftyHertz;

    // The frame as the shaders' drawing has it, null once the machine's has changed.
    private PictureFrame? _frame;
    private readonly Action _drawingFailed;

    // The picture scaled for Authentic where it can't be drawn so, and for Copy Picture, and whether the frame has changed
    // since.
    private readonly PictureScaler _scaler = new();
    private WriteableBitmap? _scaled;
    private bool _scaledStale;
    private TopLevel? _topLevel;
    private IBrush _surroundBrush = Brushes.Black;
    private long _frameSeen;

    // The machine's liquid crystal, whether the picture is on it, and when it last moved on.
    private readonly LiquidCrystal _crystal = new();
    private bool _onCrystal;
    private TimeSpan _stepped;
    private bool _animating;

    // The Apple keys or game-port buttons: held by an Alt key.
    private readonly bool[] _held = new bool[2];

    // The Apple IIgs's, the Macintosh's, the Atari ST's or the Alto's keyset's keys, held while they are down rather than typed.
    private readonly HeldKeys _heldKeys;

    // The mouse card's mouse: whether its button is down, and whether the pointer is hidden over the picture while
    // the program has the mouse on and draws its own. The Alto's mouse has three buttons, so which are down is kept
    // too, bit 0 the left (red), 1 the middle (yellow) and 2 the right (blue).
    private bool _mouseDown;
    private int _buttonsDown;
    private bool _pointerHidden;
    private static readonly Cursor s_hidden = new(StandardCursorType.None);

    // The Lisa's, the Alto's, the Macintosh's or the Apple IIgs's mouse: where the pointer last was over the
    // picture, or anywhere while a button is down, and the steps not yet sent, as fractions of one.
    private Point? _lastPointer;
    private double _stepsRight;
    private double _stepsDown;

    /// <summary>
    ///  Creates the screen for a machine.
    /// </summary>
    /// <param name="session">The machine.</param>
    internal ScreenView(MachineSession session)
    {
        _session = session;
        _host = session.Host;
        _heldKeys = new(key => _host.HoldKey(key.Code, key.Down));
        _onFrame = OnFrame;
        _copyFrame = Copy;
        _drawingFailed = () => Dispatcher.UIThread.Post(InvalidateVisual);
        Focusable = true;
        ClipToBounds = true;
        RenderOptions.SetBitmapInterpolationMode(this, BitmapInterpolationMode.None);
        ActualThemeVariantChanged += (_, _) =>
        {
            UpdateSurroundBrush();
            InvalidateVisual();
        };

        // A right click over a running Alto's or Atari ST's picture, or another's with a mouse of two buttons, is its mouse's, not the screen's menu.
        AddHandler(ContextRequestedEvent, KeepRightButton, RoutingStrategies.Tunnel);
        session.Changed += (_, _) =>
        {
            if (_session.Host == _host) { return; }

            // Another machine, or the same one built again; only the same one's last picture stays until its first frame.
            _host = _session.Host;

            // A machine with fewer ports, as the VIC-20 with one, or with a KoalaPad in the port, can't have the stick
            // where the last one had it.
            if (!_host.KeyJoystickPorts.Contains(_joystickPort)) { _joystickPort = 0; }
            _frameSeen = 0;
            Array.Clear(_held);
            _heldKeys.Clear();

            // Joystick keys held as another machine came in are not sent again: their keyup may not be a 64's.
            _stickKeys.Clear();
            _mouseDown = false;
            _buttonsDown = 0;
            ForgetSteps();
            HidePointer(hide: false);
            InvalidateVisual();
        };
    }

    /// <summary>
    ///  Raised when the screen asks for the clipboard's text to be typed, as Shift+Insert does, or typed fast, as
    ///  Ctrl+Shift+Insert does.
    /// </summary>
    internal event Action<bool>? PasteRequested;

    /// <summary>
    ///  Gets or sets how the picture is sized and scaled.
    /// </summary>
    internal PictureScaling Scaling { get; set; }

    /// <summary>
    ///  Gets the machines, by key map name, whose pictures show their scan lines.
    /// </summary>
    internal IReadOnlySet<string> ScanLineMachines { get; init; } = new HashSet<string>();

    /// <summary>
    ///  Gets how wide Authentic shows the pictures of machines, by key map name, as a percentage of their own shape.
    /// </summary>
    internal IReadOnlyDictionary<string, int> Widths { get; init; } = new Dictionary<string, int>();

    /// <summary>
    ///  Gets the masks of the machines, by key map name, whose pictures show one.
    /// </summary>
    internal IReadOnlyDictionary<string, PictureMask> Masks { get; init; } = new Dictionary<string, PictureMask>();

    /// <summary>
    ///  Gets how the pictures of machines, by key map name, linger, which the machine's host draws them with.
    /// </summary>
    internal Dictionary<string, PicturePersistence> Persistence { get; init; } = [];

    /// <summary>
    ///  Gets whether the machine's picture is drawn by a beam, and so has scan lines to show.
    /// </summary>
    internal bool HasBeam => PictureShape.HasBeam(_host.KeyMapName, _host.Model, _bitmap?.PixelSize.Height ?? 0);

    /// <summary>
    ///  Gets the machines, by key map name, whose pictures look as their liquid crystals did.
    /// </summary>
    internal IReadOnlySet<string> CrystalMachines { get; init; } = new HashSet<string>();

    /// <summary>
    ///  Gets or sets the liquid crystal's contrast, from 0 to 100.
    /// </summary>
    internal int CrystalContrast
    {
        get => _crystal.Contrast;
        set => _crystal.Contrast = value;
    }

    /// <summary>
    ///  Gets the liquid crystal panel the machine's picture is on, or null for a picture a beam draws.
    /// </summary>
    internal CrystalPanel? Panel => CrystalPanel.Of(_host.KeyMapName, _host.Model, _bitmap?.PixelSize.Height ?? 0);

    // Whether to show the gaps between a liquid crystal's dots with a picture of a size.
    private bool Gaps(PixelSize frame, PixelSize size) => _onCrystal && PictureDrawing.Available && PictureDrawing.ShowsGaps(frame, size);

    // The scan lines of the frame's picture, which some machines change without changing its size.
    private int FrameLines(PixelSize frame) => _lines != 0 ? _lines : PictureShape.Lines(_host.KeyMapName, frame.Height);

    // The scan lines to show with a picture of a size, or 0 to show none.
    private int ScanLines(PixelSize frame, PixelSize size)
    {
        if (!PictureDrawing.Available || !HasBeam || !ScanLineMachines.Contains(_host.KeyMapName)) { return 0; }
        int lines = FrameLines(frame);
        return PictureDrawing.ShowsLines(lines, size) ? lines : 0;
    }

    // The mask to show with a picture of a size: only a color monitor's tube has one.
    private PictureMask Mask(PixelSize frame, PixelSize size)
    {
        if (!PictureDrawing.Available || !HasBeam || !_color) { return PictureMask.None; }
        PictureMask mask = Masks.GetValueOrDefault(_host.KeyMapName);
        return PictureMaskShape.On(mask, frame.Width, size).Pitch != 0 ? mask : PictureMask.None;
    }

    // Whether a shader draws the picture at a size.
    private bool Shaded(PixelSize frame, PixelSize size, int lines, PictureMask mask) =>
        (lines != 0 || mask != PictureMask.None || Gaps(frame, size) || (Scaling == PictureScaling.Authentic && PictureDrawing.Available)) && PictureDrawing.Takes(frame, size, hard: Scaling != PictureScaling.Authentic);

    /// <summary>
    ///  Gets the minimum viewport for the current picture in Sharp mode, in logical pixels.
    /// </summary>
    internal Size SharpMinimum => Scaling == PictureScaling.Sharp && _bitmap is { } bitmap ? SharpUnit(bitmap.PixelSize) : default;

    /// <summary>
    ///  Gets or sets the space the sharp picture is sized for, which the window sets from its own size so the picture
    ///  changes with the window and not with the chrome's zoom; null to size it for the control.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A sharp picture is centred in the control, and clipped if zoomed chrome leaves less room.
    ///   Fit and Authentic use the control's actual bounds so that the complete picture remains visible.
    ///  </para>
    /// </remarks>
    internal Size? SizingArea { get; set; }

    /// <summary>
    ///  Gets the times between display frames, and the frames that drew a new picture.
    /// </summary>
    internal FrameStats Stats { get; } = new();

    /// <summary>
    ///  Gets or sets the startup report's callback, told whether the frame has a new picture.
    /// </summary>
    internal Action<bool>? StartupFrame { get; set; }

    /// <summary>
    ///  Lets go of the last machine's picture, as another machine's screen starts dark.
    /// </summary>
    internal void ForgetPicture()
    {
        _bitmap?.Dispose();
        _bitmap = null;
        _scaled?.Dispose();
        _scaled = null;
        _crystal.Forget();
        ForgetFrame();
        InvalidateVisual();
    }

    /// <summary>
    ///  Gets whether there is a picture, as there is once a machine has drawn one.
    /// </summary>
    internal bool HasPicture => _bitmap is not null;

    /// <summary>
    ///  Presses keys together, long enough for the keyboard to be read, such as the Apple IIgs's Open Apple-Control-Esc,
    ///  which the host's own shortcuts can take first.
    /// </summary>
    /// <param name="chord">The keys' codes, in the order they go down.</param>
    internal void TapHeldKeys(params byte[] chord)
    {
        MachineHost host = _host;
        byte[] pressed = [.. chord.Where(code => !_heldKeys.IsDown(code))];
        foreach (byte code in pressed) { host.HoldKey(code, down: true); }
        DispatcherTimer.RunOnce(
            () =>
            {
                foreach (byte code in pressed.Reverse())
                {
                    if (_host != host || !_heldKeys.IsDown(code)) { host.HoldKey(code, down: false); }
                }
            },
            TimeSpan.FromMilliseconds(100));
    }

    /// <inheritdoc/>
    protected override void OnAttachedToVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        _topLevel = TopLevel.GetTopLevel(this);
        UpdateSurroundBrush();
        _animating = true;
        _topLevel?.RequestAnimationFrame(_onFrame);
    }

    /// <inheritdoc/>
    protected override void OnDetachedFromVisualTree(VisualTreeAttachmentEventArgs e)
    {
        _animating = false;
        _topLevel = null;
        base.OnDetachedFromVisualTree(e);
    }

    /// <summary>
    ///  Gets or sets whether the space around the picture is black, whatever the theme.
    /// </summary>
    internal bool BlackSurround
    {
        get;
        set
        {
            field = value;
            UpdateSurroundBrush();
            InvalidateVisual();
        }
    }

    private void UpdateSurroundBrush()
    {
        if (BlackSurround)
        {
            _surroundBrush = Brushes.Black;
            return;
        }

        // The space around the picture is the editor's background in the window's theme, as in VS Code's panel.
        _surroundBrush = this.TryFindResource(Palette.Editor, ActualThemeVariant, out object? brush) && brush is IBrush themed
            ? themed
            : Brushes.Black;
    }

    private void OnFrame(TimeSpan time)
    {
        if (!_animating) { return; }
        _host.Persistence = HasBeam ? Persistence.GetValueOrDefault(_host.KeyMapName) : PicturePersistence.None;
        CrystalPanel? panel = CrystalMachines.Contains(_host.KeyMapName) ? Panel : null;
        bool onCrystal = panel is not null;
        if (panel is not null) { _crystal.Panel = panel; }
        if (onCrystal != _onCrystal)
        {
            // The last frame is taken again, for the look just chosen.
            _onCrystal = onCrystal;
            _crystal.Forget();
            _frameSeen = 0;
        }

        long seen = _frameSeen;
        _frameSeen = _host.TakeFrame(_frameSeen, _copyFrame);
        Stats.Frame(time, drew: _frameSeen != seen);
        StartupFrame?.Invoke(_frameSeen != seen);

        // The dots go on darkening and clearing between the machine's frames, and after its last one.
        if (_onCrystal && _bitmap is { } bitmap && _crystal.Step(time - _stepped))
        {
            Put(bitmap, _crystal.Pixels);
            InvalidateVisual();
        }

        _stepped = time;

        // A new frame with the same pixels as the last is drawn too: the low-latency swap chain keeps the display's pace
        // only while it is drawn to.
        if (_frameSeen != seen) { InvalidateVisual(); }
        _topLevel?.RequestAnimationFrame(_onFrame);
    }

    private void Copy(ReadOnlySpan<byte> pixels, int width, int height)
    {
        _color = _host.ShowsColor;
        _lines = _host.FrameLines;
        _fiftyHertz = _host.IsFiftyHertz;
        if (_bitmap is null || _bitmap.PixelSize.Width != width || _bitmap.PixelSize.Height != height)
        {
            _bitmap?.Dispose();
            _bitmap = new WriteableBitmap(new PixelSize(width, height), new Vector(96, 96), PixelFormat.Rgba8888, AlphaFormat.Opaque);
            FrameChanged();
        }

        if (_onCrystal) { _crystal.Drive(pixels[..(width * height * 4)]); }
        else { Put(_bitmap, pixels); }
    }

    private void Put(WriteableBitmap bitmap, ReadOnlySpan<byte> pixels)
    {
        (int width, int height) = (bitmap.PixelSize.Width, bitmap.PixelSize.Height);
        using ILockedFramebuffer buffer = bitmap.Lock();
        int rowBytes = width * 4;
        if (buffer.RowBytes == rowBytes)
        {
            Span<byte> target;
            unsafe { target = new Span<byte>((byte*)buffer.Address, rowBytes * height); }
            pixels = pixels[..target.Length];

            // Most frames repeat the last one, which needs no scaling or uploading again.
            if (pixels.SequenceEqual(target)) { return; }
            FrameChanged();
            pixels.CopyTo(target);
            return;
        }

        FrameChanged();
        for (int row = 0; row < height; row++)
        {
            Span<byte> target;
            unsafe { target = new Span<byte>((byte*)buffer.Address + (row * buffer.RowBytes), rowBytes); }
            pixels.Slice(row * rowBytes, rowBytes).CopyTo(target);
        }
    }

    private void FrameChanged()
    {
        _scaledStale = true;
        ForgetFrame();
    }

    private void ForgetFrame()
    {
        _frame?.Release();
        _frame = null;
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(_surroundBrush, new Rect(Bounds.Size));
        if (_bitmap is not { } bitmap) { return; }

        // An off machine's last picture is dimmed over black, as a monitor's fading glass is, in either theme.
        Rect destination = PictureBounds;
        if (_host.Running)
        {
            DrawPicture(context, bitmap, destination);
            return;
        }

        context.FillRectangle(Brushes.Black, destination);
        using (context.PushOpacity(0.35))
        {
            DrawPicture(context, bitmap, destination);
        }
    }

    private void DrawPicture(DrawingContext context, WriteableBitmap bitmap, Rect destination)
    {
        PixelSize size = InPixels(destination);
        int lines = ScanLines(bitmap.PixelSize, size);
        PictureMask mask = Mask(bitmap.PixelSize, size);
        if (Shaded(bitmap.PixelSize, size, lines, mask))
        {
            // On whole screen pixels, as Sharp's and Fit's pictures need not be, so the lines and the mask are too.
            double device = Device;
            Point corner = new(WholePixel(destination.X, device), WholePixel(destination.Y, device));
            context.Custom(Shade(bitmap, new Rect(corner, new Size(size.Width / device, size.Height / device)), size, lines, mask));
            return;
        }

        WriteableBitmap picture = Scaling == PictureScaling.Authentic ? Scaled(bitmap) : bitmap;
        context.DrawImage(picture, new Rect(0, 0, picture.PixelSize.Width, picture.PixelSize.Height), destination);
    }

    // A place on a whole pixel, which can come out a hair under it from logical pixels where the display is scaled.
    private static double WholePixel(double at, double device) => Math.Floor((at * device) + 0.001) / device;

    private PictureDrawing Shade(WriteableBitmap bitmap, Rect destination, PixelSize size, int lines, PictureMask mask)
    {
        if (_frame is null)
        {
            using ILockedFramebuffer buffer = bitmap.Lock();
            _frame = new PictureFrame(buffer);
        }

        return new PictureDrawing(_frame, destination, size, lines, mask, hard: Scaling != PictureScaling.Authentic, _drawingFailed, Gaps(bitmap.PixelSize, size) ? _crystal : null);
    }

    private PixelSize InPixels(Rect picture) => new(
        Math.Max(1, (int)Math.Round(picture.Width * Device)),
        Math.Max(1, (int)Math.Round(picture.Height * Device)));

    /// <summary>
    ///  Gets the picture's rectangle in control coordinates, preserving the machine's monitor aspect ratio.
    /// </summary>
    internal Rect PictureBounds => _bitmap is { } bitmap ? PictureRect(bitmap) : default;

    // The Apple II's 560 by 192 dots fill a 280 by 192 shape, and the TRS-80's fill 4 by 3.
    private Rect PictureRect(WriteableBitmap bitmap)
    {
        if (Scaling == PictureScaling.Authentic) { return AuthenticRect(bitmap.PixelSize); }
        Size size = Scaling == PictureScaling.Sharp ? SharpSize(bitmap.PixelSize, SizingArea ?? Bounds.Size) : FitSize(bitmap.PixelSize);
        return new Rect(new Point((Bounds.Width - size.Width) / 2, (Bounds.Height - size.Height) / 2), size);
    }

    // The width to height that a machine's monitor gave its picture.
    private double Shape(PixelSize pixels, int lines, bool fiftyHertz)
    {
        bool other = _host.ShownDisplay != 0;
        return PictureShape.Of(_host.KeyMapName, other, pixels, lines, fiftyHertz) ?? Aspect(_host.KeyMapName, other, pixels.Height);
    }

    // The largest picture of the shape a monitor gave it, as wide as its owner has set it, on whole screen pixels.
    private Rect AuthenticRect(PixelSize pixels)
    {
        double device = Device;
        int lines = FrameLines(pixels);
        Size space = Bounds.Size * device;
        double aspect = Shape(pixels, lines, _fiftyHertz);
        PixelSize size = PictureShape.Fit(space, aspect, pixels.Width, lines);
        Size whole = SharpSize(pixels, Bounds.Size) * device;
        size = PictureShape.Unblended(size, lines, new((int)Math.Round(whole.Width), (int)Math.Round(whole.Height)), space);
        if (HasBeam && Widths.TryGetValue(_host.KeyMapName, out int percent))
        {
            size = PictureShape.Widened(size, percent / 100.0, space);
        }

        double left = Math.Floor(((Bounds.Width * device) - size.Width) / 2);
        double top = Math.Floor(((Bounds.Height * device) - size.Height) / 2);
        return new Rect(left / device, top / device, size.Width / device, size.Height / device);
    }

    // The screen's pixels to a logical one.
    private double Device => (_topLevel ?? TopLevel.GetTopLevel(this))?.RenderScaling ?? 1;

    // The picture at the size Authentic shows it, scaled again only when the frame or the size has changed.
    private WriteableBitmap Scaled(WriteableBitmap bitmap)
    {
        PixelSize size = InPixels(PictureRect(bitmap));
        if (_scaled is null || _scaled.PixelSize != size)
        {
            _scaled?.Dispose();
            _scaled = new WriteableBitmap(size, new Vector(96, 96), PixelFormat.Rgba8888, AlphaFormat.Opaque);
            _scaledStale = true;
        }

        if (!_scaledStale) { return _scaled; }
        _scaledStale = false;
        using ILockedFramebuffer from = bitmap.Lock();
        using ILockedFramebuffer to = _scaled.Lock();
        unsafe
        {
            _scaler.Scale(
                new ReadOnlySpan<uint>((void*)from.Address, from.RowBytes / 4 * from.Size.Height),
                from.Size.Width,
                from.Size.Height,
                from.RowBytes / 4,
                new Span<uint>((void*)to.Address, to.RowBytes / 4 * size.Height),
                size.Width,
                size.Height,
                to.RowBytes / 4);
        }

        return _scaled;
    }

    /// <summary>
    ///  Gets the machine's picture in its own dots, as a PNG file. Where its dots are about a whole number of times as
    ///  high as wide, or as wide as high, rows or columns repeat, so that it has about the right shape in any viewer.
    /// </summary>
    /// <returns>The file, or null before there is a picture.</returns>
    internal byte[]? Screenshot()
    {
        byte[]? file = null;
        _host.TakeFrame(-1, (pixels, width, height) =>
        {
            if (width <= 0 || height <= 0) { return; }
            int lines = _host.FrameLines;
            if (lines == 0) { lines = PictureShape.Lines(_host.KeyMapName, height); }
            file = Screenshot(_host.KeyMapName, _host.ShownDisplay != 0, pixels, new(width, height), lines, _host.IsFiftyHertz);
        });

        return file;
    }

    /// <summary>
    ///  Makes a PNG file of what a machine run without a window ended with, as the window would show it.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="frame">The picture.</param>
    /// <returns>The file.</returns>
    internal static byte[] Screenshot(string machine, HeadlessFrame frame)
    {
        (int top, int rows) = PictureShape.Shown(machine, new(frame.Width, frame.Height), frame.ScanLines);
        int lines = rows != frame.Height ? rows : frame.ScanLines;
        if (lines == 0) { lines = PictureShape.Lines(machine, rows); }
        ReadOnlySpan<byte> pixels = frame.Pixels.AsSpan(top * frame.Width * 4, frame.Width * rows * 4);
        return Screenshot(machine, frame.IsOther, pixels, new(frame.Width, rows), lines, frame.IsFiftyHertz);
    }

    /// <summary>
    ///  Makes a PNG file of a machine's picture, in about its right shape.
    /// </summary>
    /// <param name="machine">The machine's key map name.</param>
    /// <param name="other">Whether the picture is the machine's second display.</param>
    /// <param name="pixels">The dots, four bytes each.</param>
    /// <param name="size">How many dots across, and how many rows.</param>
    /// <param name="lines">How many of the display's lines the rows are.</param>
    /// <param name="fiftyHertz">Whether the display has 50 pictures a second.</param>
    /// <returns>The file.</returns>
    internal static byte[] Screenshot(string machine, bool other, ReadOnlySpan<byte> pixels, PixelSize size, int lines, bool fiftyHertz)
    {
        (int width, int height) = (size.Width, size.Height);
        double aspect = PictureShape.Of(machine, other, size, lines, fiftyHertz) ?? Aspect(machine, other, height);
        double dot = aspect * height / width;
        int down = Math.Max(1, (int)Math.Round(1 / dot));
        int across = Math.Max(1, (int)Math.Round(dot));
        byte[] shaped = new byte[width * across * height * down * 4];
        Span<uint> to = MemoryMarshal.Cast<byte, uint>(shaped.AsSpan());
        ReadOnlySpan<uint> from = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int at = 0, row = 0; row < height * down; row++)
        {
            for (int column = 0; column < width * across; column++)
            {
                to[at++] = from[(row / down * width) + (column / across)];
            }
        }

        return LibraryExtras.ToPng(shaped, width * across, height * down);
    }

    /// <summary>
    ///  Gets the machine's picture as it shows, at the size it shows.
    /// </summary>
    /// <returns>A picture of its own, or null before there is one.</returns>
    internal Bitmap? Picture()
    {
        if (_bitmap is not { } bitmap) { return null; }
        PixelSize size = InPixels(PictureRect(bitmap));
        RenderTargetBitmap picture = new(size);
        using DrawingContext context = picture.CreateDrawingContext();
        int lines = ScanLines(bitmap.PixelSize, size);
        PictureMask mask = Mask(bitmap.PixelSize, size);
        if ((lines != 0 || mask != PictureMask.None || Gaps(bitmap.PixelSize, size)) && Shaded(bitmap.PixelSize, size, lines, mask))
        {
            // A bitmap's context draws at once and, unlike the window's, leaves the drawing to its maker to dispose.
            using PictureDrawing drawing = Shade(bitmap, new Rect(0, 0, size.Width, size.Height), size, lines, mask);
            context.Custom(drawing);
            return picture;
        }

        using (context.PushRenderOptions(new RenderOptions { BitmapInterpolationMode = BitmapInterpolationMode.None }))
        {
            context.DrawImage(
                Scaling == PictureScaling.Authentic ? Scaled(bitmap) : bitmap,
                new Rect(0, 0, size.Width, size.Height));
        }

        return picture;
    }

    private Size FitSize(PixelSize pixels)
    {
        double width = pixels.Width;
        double height = width / Aspect(_host.KeyMapName, _host.ShownDisplay != 0, pixels.Height);
        double scale = Math.Min(Bounds.Width / width, Bounds.Height / height);
        return new Size(width * scale, height * scale);
    }

    private Size SharpSize(PixelSize pixels, Size area)
    {
        if (HasWholeDots(pixels))
        {
            PixelSize size = PictureShape.WholeDots(area * Device, pixels);
            return new Size(size.Width / Device, size.Height / Device);
        }

        Size unit = SharpUnit(pixels);
        double times = Math.Max(1, Math.Floor(Math.Min(area.Width / unit.Width, area.Height / unit.Height)));
        return new Size(unit.Width * times, unit.Height * times);
    }

    // Whether Sharp fits whole dots to the frame's own size. A VGA, in an IBM PC or a Tandy 1000 SX, has a frame of its
    // mode's size, a dot to a pixel and a line to a row, and so is the EGA's of 350 lines as shown, 704 by 382. The other
    // adapters' are 704 by 480 with two rows to a line, or 752 by 382 with a monochrome display.
    private bool HasWholeDots(PixelSize pixels) =>
        _host.KeyMapName is "ibmpc" or "tandy1000"
            && pixels is not ({ Width: 704, Height: 480 } or { Width: 752, Height: 382 });

    private Size SharpUnit(PixelSize pixels)
    {
        double device = Device;
        if (HasWholeDots(pixels)) { return new Size(pixels.Width / device, pixels.Height / device); }
        (double across, double down) = SharpBase(_host.KeyMapName, _host.ShownDisplay != 0, pixels.Width, pixels.Height);
        return new Size(across / device, down / device);
    }

    // Each machine's picture at 1x in Sharp, in device pixels, as the display panel's sharpBase has them: each dot a
    // whole number of pixels across and down in the screen's shape. The IIe's rows are twice as tall as its dots are
    // wide; the Model I's dots are 2 wide by 3 tall; the 560x240 of the Kaypro II and the IMSAI's VIO-C shows each line twice; the CoCo 3's
    // 704 dots by 249 lines show each line twice; the VIC-20's dots are 3 wide by 2 tall, its PAL frame 224 dots wide;
    // the 64's dots double, square, 384 by 235 lines on NTSC and 272 on PAL, as the 128's 40 columns do, and its VDC's
    // 640x200 shows each line twice; the Lisa's dots are 2 wide by 3 tall, as
    // its screen's dots are two-thirds as wide as tall; the ColecoVision's, Adam's and TI-99/4A's 280x216 frame
    // doubles; the Macintosh's 512x342 and the Alto's 606x808 dots are square; the Apple IIgs's 704x240 shows each
    // line twice; the Spectrum's 352 dots by 296 lines double, square, as the ZX81's 320 by 288 or 240 and the Jupiter Ace's 320 by 288 do; the CPC's 768 dots by 272 lines show each line twice; the MSX2's 284 dots by 294 lines are a PAL TV's, 3 wide by 2 tall as the VIC-20's are, and its frame has
    // each twice, for the screens with 512 dots and interlace, and an NTSC one's 243 lines are square, as the MSX's are; the dots of the IBM PC's monochrome display, 752 by 382, are 2 wide by 3 tall, near its screen's; the Atari
    // ST's frame, which has every dot and line in full already, is as it is.
    private static (double Across, double Down) SharpBase(string machine, bool other, double width, double height) => machine switch
    {
        "trs80-model1" => (768, 576),
        "imsai" when width == 560 => (560, 480),
        "trs80-model3" or "altair" or "imsai" or "osi400" => (640, 480),
        "trs80-model2" => (640, 576),
        "kaypro2" => (560, 480),
        "trs80-model100" => (720, 192),
        "coco" => width == 704 ? (704, 498) : (640, 480),
        "dragon" => (640, 480),
        "bbc" => (704, 576),
        "pet" => (640, 400),
        "vic20" => width == 224 ? (672, 592) : (600, 496),
        "c64" => (width * 2, height * 2),
        "c128" => other ? (640, 400) : (width * 2, height * 2),
        "atari800" => (752, 480),
        "atarist" => (width, height),
        "lisa" => (1440, 1092),
        "apple2gs" => (704, 480),
        "mac128k" or "mac512k" or "macplus" or "macse" => (512, 342),
        "msx" when width == 568 => height == 588 ? (852, 588) : (width, height),
        "spectrum" => (704, 592),
        "zx81" or "jupiterace" => (640, height * 2),
        "cpc" => (768, 544),
        "colecovision" or "adam" or "ti99-4a" or "msx" => (560, 432),
        "ibmpc" when width == 752 => (1504, 1146),
        "ibmpc" or "pcjr" or "tandy1000" => (704, 480),
        "alto" => (606, 808),
        _ => (560, 384),
    };

    // The width to height of each machine's picture, as the display panel's aspect map has them; the 64's dots are
    // square, so its picture is as wide and tall as its frame, as the 128's 40-column one is, while the VDC's 640 by
    // 200 fills a 4:3 monitor. The Atari ST's is its frame's, a monochrome one 640 by 400 and a color one 832 by 552.
    private static double Aspect(string machine, bool other, double height) => machine switch
    {
        "c64" => 384.0 / height,
        "c128" => other ? 4.0 / 3.0 : 384.0 / height,
        "bbc" => 704.0 / 576.0,
        "spectrum" => 352.0 / 296.0,
        "zx81" or "jupiterace" => 320.0 / height,
        "cpc" => 768.0 / 544.0,
        "trs80-model100" => 240.0 / 64.0,
        "trs80-model1"
            or "trs80-model3"
            or "trs80-model2"
            or "coco"
            or "dragon"
            or "altair"
            or "imsai"
            or "osi400"
            or "kaypro2"
            or "atari800"
            or "vic20"
            or "colecovision"
            or "adam"
            or "apple2gs"
            or "ti99-4a"
            or "msx"
            or "ibmpc"
            or "pcjr"
            or "tandy1000" => 4.0 / 3.0,
        "pet" => 320.0 / 200.0,
        "atarist" => height == 400 ? 640.0 / 400.0 : 832.0 / 552.0,
        "lisa" => 1440.0 / 1092.0,
        "mac128k" or "mac512k" or "macplus" or "macse" => 512.0 / 342.0,
        "alto" => 606.0 / 808.0,
        _ => 280.0 / 192.0,
    };

    // Keeps the screen's menu from opening on a right click the Alto's mouse took as its blue button, or the Atari ST's
    // as its right.
    private void KeepRightButton(object? sender, ContextRequestedEventArgs e)
    {
        // The button still down, where the request comes in the release before this view lets the button go, or
        // a right click over the picture of a running machine whose mouse has it.
        if ((_buttonsDown & RightButton) != 0) { e.Handled = true; }
        if (!_host.HasMouseButton(2) || !_host.Running || _bitmap is null) { return; }
        if (e.TryGetPosition(this, out Point at) && PictureBounds.Contains(at)) { e.Handled = true; }
    }

    // The right button in _buttonsDown, the Alto's blue.
    private const int RightButton = 1 << 2;

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        Focus();
        int button = e.GetCurrentPoint(this).Properties.PointerUpdateKind switch
        {
            PointerUpdateKind.LeftButtonPressed => 0,
            PointerUpdateKind.MiddleButtonPressed => 1,
            PointerUpdateKind.RightButtonPressed => 2,
            _ => -1,
        };

        // The left button over the picture is the mouse card's, or the Lisa's, Macintosh's or Alto's mouse's; the
        // middle and right are the Alto's too, and the right the Atari ST's and the KoalaPad's. Avalonia captures the pointer while one is
        // down, so its release comes here wherever the pointer is.
        if (button < 0 || (button > 0 && !_host.HasMouseButton(button)) || !OverPicture(e)) { return; }

        if (PlaceMouse(e, pressed: true, button))
        {
            _mouseDown = true;
            _buttonsDown |= 1 << button;
            e.Handled = true;
        }
    }

    /// <inheritdoc/>
    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        int button = e.GetCurrentPoint(this).Properties.PointerUpdateKind switch
        {
            PointerUpdateKind.LeftButtonReleased => 0,
            PointerUpdateKind.MiddleButtonReleased => 1,
            PointerUpdateKind.RightButtonReleased => 2,
            _ => -1,
        };

        if (button < 0 || (_buttonsDown & (1 << button)) == 0) { return; }
        _buttonsDown &= ~(1 << button);
        _mouseDown = _buttonsDown != 0;
        PlaceMouse(e, pressed: false, button);
    }

    /// <inheritdoc/>
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        PlaceMouse(e);
    }

    /// <inheritdoc/>
    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);

        // A quick move's last place over the picture can be well short of the edge it left by.
        if (!_mouseDown && _lastPointer is not null && _host.HasSteppingMouse) { PlaceMouse(e); }
        if (!_mouseDown) { ForgetSteps(); }
        if (_host.HasKoalaPad) { _host.TouchPad(place: null); }
        else if (_host.HasLightPen) { _host.PointPen(place: null); }
        HidePointer(hide: false);
    }

    // The mouse card: the pointer stands for the card's mouse, its place in the picture the mouse's place within the
    // bounds the program set, so the mouse is wherever the pointer is and never drifts from it. Off the picture, as
    // over the space around it or in a drag that leaves the window, the mouse stays at the picture's nearest edge.
    private bool PlaceMouse(PointerEventArgs e, bool? pressed = null, int button = 0)
    {
        // The pad was asked for, so it has the pointer rather than an Apple IIgs's mouse or a mouse card's.
        if (_host.HasKoalaPad)
        {
            HidePointer(hide: false);
            return _host.Running && _bitmap is not null && TouchPad(e, pressed, button);
        }

        if (_host.Running && _bitmap is not null && _host.HasSteppingMouse)
        {
            return StepMouse(e, _bitmap, pressed, button);
        }

        if (_host.HasLightPen && _host.Running && _bitmap is not null) { return PointPen(e, pressed); }

        if (_host.MouseSlot == 0 || !_host.Running || _bitmap is null)
        {
            HidePointer(hide: false);
            return false;
        }

        Rect picture = PictureBounds;
        Point at = e.GetPosition(this);
        bool on = _host.PlaceMouse(
            (at.X - picture.X) / Math.Max(1, picture.Width),
            (at.Y - picture.Y) / Math.Max(1, picture.Height),
            pressed);

        // The program draws its own pointer once it turns the mouse on, so the window's is hidden over the picture.
        HidePointer(on && picture.Contains(at));
        return true;
    }

    // The Atari's light pen: the pointer is where it touches the picture, and its left button the pen's. Off the picture
    // the pen is lifted.
    private bool PointPen(PointerEventArgs e, bool? pressed)
    {
        _host.PointPen(PlaceIn(e), pressed);
        return true;
    }

    // The KoalaPad: the picture stands for the pad and the pointer for its stylus, which touches it wherever the pointer
    // is over the picture and is lifted off it. Its buttons are apart from the stylus, as on the pad: the pointer's left
    // and right.
    private bool TouchPad(PointerEventArgs e, bool? pressed, int button)
    {
        _host.TouchPad(PlaceIn(e), button == 0 ? pressed : null, button == 2 ? pressed : null);
        return true;
    }

    // How far across and down the picture the pointer is, each 0 to 1, or null off it.
    private (double Across, double Down)? PlaceIn(PointerEventArgs e)
    {
        Rect picture = PictureBounds;
        Point at = e.GetPosition(this);
        return picture.Contains(at)
            ? ((at.X - picture.X) / Math.Max(1, picture.Width), (at.Y - picture.Y) / Math.Max(1, picture.Height))
            : null;
    }

    // The mice of the Lisa, the Macintosh, the Alto, the Apple IIgs and the Atari ST move by steps, not to a place: the
    // pointer's movement over the picture, or anywhere while the button is down, becomes steps, each about one and a
    // half of the Lisa's dots across and one down, as the Office System moves its pointer (see LisaMouse), and a dot of
    // the picture each way on the others. The ST's target counts its mouse's steps from those dots itself. The machine
    // draws its own pointer, so the window's is hidden over the picture; the two can drift apart where the machine's
    // stops at the screen's edge, but for the ST's, whose target steers TOS's to the place it is given.
    private bool StepMouse(PointerEventArgs e, WriteableBitmap bitmap, bool? pressed, int button)
    {
        double dotsPerStepAcross = _host.KeyMapName == "lisa" ? LisaDotsPerStepAcross : 1;
        Rect picture = PictureBounds;
        Point at = e.GetPosition(this);
        bool over = picture.Contains(at);
        if (_lastPointer is { } last)
        {
            _stepsRight += (at.X - last.X) / Math.Max(1, picture.Width) * bitmap.PixelSize.Width / dotsPerStepAcross;
            _stepsDown += (at.Y - last.Y) / Math.Max(1, picture.Height) * bitmap.PixelSize.Height;
        }

        bool entered = _lastPointer is null && over;
        _lastPointer = over || _mouseDown || pressed == true ? at : null;
        int right = (int)Math.Truncate(_stepsRight);
        int down = (int)Math.Truncate(_stepsDown);
        _stepsRight -= right;
        _stepsDown -= down;
        if (right != 0 || down != 0 || pressed is not null || entered)
        {
            double x = (at.X - picture.X) / Math.Max(1, picture.Width) * bitmap.PixelSize.Width;
            double y = (at.Y - picture.Y) / Math.Max(1, picture.Height) * bitmap.PixelSize.Height;
            (int X, int Y) place = ((int)Math.Floor(x), (int)Math.Floor(y));
            _host.StepMouse(right, down, pressed, button, place);
        }

        HidePointer(over);
        return true;
    }

    // The Lisa's dots one of its mouse's steps moves the Office System's pointer across.
    private const double LisaDotsPerStepAcross = 1.5;

    private void ForgetSteps()
    {
        _lastPointer = null;
        _stepsRight = 0;
        _stepsDown = 0;
    }

    private bool OverPicture(PointerEventArgs e) => _bitmap is not null && PictureBounds.Contains(e.GetPosition(this));

    private void HidePointer(bool hide)
    {
        if (hide == _pointerHidden) { return; }
        _pointerHidden = hide;
        Cursor = hide ? s_hidden : Cursor.Default;
    }

    /// <inheritdoc/>
    protected override void OnLostFocus(FocusChangedEventArgs e)
    {
        base.OnLostFocus(e);

        // A button let go while another window has the pointer never says so, so the card's button lets go here.
        if (_mouseDown)
        {
            _mouseDown = false;
            ForgetSteps();
            if (_host.HasKoalaPad)
            {
                _host.TouchPad(place: null, left: false, right: false);
            }
            else if (_host.HasSteppingMouse)
            {
                for (int button = 0; button < 3; button++)
                {
                    if ((_buttonsDown & (1 << button)) != 0) { _host.StepMouse(0, 0, pressed: false, button); }
                }
            }
            else if (_host.HasLightPen)
            {
                _host.PointPen(place: null, pressed: false);
            }
            else
            {
                _host.PlaceMouse(across: null, down: null, pressed: false);
            }

            _buttonsDown = 0;
        }

        _heldKeys.ReleaseAll();

        // A key let go while the screen lacks the keyboard never says so, so a held Apple key or the joystick
        // lets go here.
        for (int button = 0; button < 2; button++)
        {
            if (!_held[button]) { continue; }
            _held[button] = false;
            SendButton(button);
        }

        if (_stickKeys.Count != 0)
        {
            _stickKeys.Clear();
            SendStick();
        }
    }

    private void SendButton(int button)
    {
        _host.Button(button, _held[button]);
    }

    /// <summary>
    ///  Gets or sets the port the arrow keys and numeric keypad drive as a joystick, 1 or 2,
    ///  or 0 for none, which leaves the arrows to the cursor. Changing it lets go of the old port's switches.
    /// </summary>
    internal int JoystickPort
    {
        get => _joystickPort;
        set
        {
            if (_joystickPort != 0) { _host.Joystick(_joystickPort, CommodoreJoystick.None); }
            _stickKeys.Clear();
            _joystickPort = value;
        }
    }

    // The joystick's keys and what each pushes, by physical key so Num Lock does not matter: the arrows a direction and
    // Ctrl fire, and on the keypad 8, 2, 4 and 6 a direction, 7, 9, 1 and 3 two, and 0, 5 or its Enter fire.
    private static readonly Dictionary<PhysicalKey, CommodoreJoystick> s_stick = new()
    {
        [PhysicalKey.NumPad8] = CommodoreJoystick.Up,
        [PhysicalKey.NumPad2] = CommodoreJoystick.Down,
        [PhysicalKey.NumPad4] = CommodoreJoystick.Left,
        [PhysicalKey.NumPad6] = CommodoreJoystick.Right,
        [PhysicalKey.NumPad7] = CommodoreJoystick.Up | CommodoreJoystick.Left,
        [PhysicalKey.NumPad9] = CommodoreJoystick.Up | CommodoreJoystick.Right,
        [PhysicalKey.NumPad1] = CommodoreJoystick.Down | CommodoreJoystick.Left,
        [PhysicalKey.NumPad3] = CommodoreJoystick.Down | CommodoreJoystick.Right,
        [PhysicalKey.NumPad0] = CommodoreJoystick.Fire,
        [PhysicalKey.NumPad5] = CommodoreJoystick.Fire,
        [PhysicalKey.NumPadEnter] = CommodoreJoystick.Fire,
        [PhysicalKey.ArrowUp] = CommodoreJoystick.Up,
        [PhysicalKey.ArrowDown] = CommodoreJoystick.Down,
        [PhysicalKey.ArrowLeft] = CommodoreJoystick.Left,
        [PhysicalKey.ArrowRight] = CommodoreJoystick.Right,
        [PhysicalKey.ControlLeft] = CommodoreJoystick.Fire,
        [PhysicalKey.ControlRight] = CommodoreJoystick.Fire
    };

    /// <summary>
    ///  Gets whether a key is the joystick's now, rather than typed.
    /// </summary>
    /// <param name="key">The physical key.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsStickKey(PhysicalKey key) => _joystickPort != 0 && _host.HasKeyJoystick && s_stick.ContainsKey(key);

    // The ColecoVision's first controller: the arrows its joystick, Space or Z the left fire button and X the right,
    // by retro/joystick's names; its keypad's digits, * and # are typed.
    private static readonly Dictionary<PhysicalKey, string> s_coleco = new()
    {
        [PhysicalKey.ArrowUp] = "up",
        [PhysicalKey.ArrowDown] = "down",
        [PhysicalKey.ArrowLeft] = "left",
        [PhysicalKey.ArrowRight] = "right",
        [PhysicalKey.Space] = "fire",
        [PhysicalKey.Z] = "fire",
        [PhysicalKey.X] = "fire2"
    };

    private int _joystickPort;
    private readonly HashSet<PhysicalKey> _stickKeys = [];

    // Whether a key is the joystick's, or the ColecoVision's controller, now, and the keys held then push the
    // port's stick.
    private bool StickKey(KeyEventArgs e, bool down)
    {
        bool coleco = _host.KeyMapName == "colecovision" && s_coleco.ContainsKey(e.PhysicalKey);
        if (!coleco && !IsStickKey(e.PhysicalKey))
        {
            return false;
        }

        bool changed = down ? _stickKeys.Add(e.PhysicalKey) : _stickKeys.Remove(e.PhysicalKey);
        if (changed) { SendStick(); }
        e.Handled = true;
        return true;
    }

    // Sends the port's stick as the keys held push it.
    private void SendStick()
    {
        if (_host.KeyMapName == "colecovision")
        {
            _host.Controller(1, _stickKeys.Select(held => s_coleco[held]).Distinct());
            return;
        }

        CommodoreJoystick stick = CommodoreJoystick.None;
        foreach (PhysicalKey held in _stickKeys) { stick |= s_stick[held]; }
        _host.Joystick(_joystickPort, stick);
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        if (StickKey(e, down: true)) { return; }

        // The Alt keys hold the Apple keys, or the II's game-port buttons, while they are down.
        if (e.Key is Key.LeftAlt or Key.RightAlt && _host.HasButtons)
        {
            int button = e.Key == Key.LeftAlt ? 0 : 1;
            if (!_held[button])
            {
                _held[button] = true;
                SendButton(button);
            }

            e.Handled = true;
            return;
        }

        // Ctrl+F12 for keyboards without Break, which some laptops lack or hide behind Fn; with Shift, the BBC Micro's
        // SHIFT-BREAK. The IBM PC's, the PCjr's and the Tandy 1000's own keyboards
        // have Ctrl+Break, which stops a program.
        bool isBreak = _host.KeyMapName is not ("ibmpc" or "pcjr" or "tandy1000")
            && (e.Key == Key.Cancel || (e.KeyModifiers.HasFlag(KeyModifiers.Control) && e.Key == Key.Pause));

        if (isBreak || (e.KeyModifiers.HasFlag(KeyModifiers.Control) && e.Key == Key.F12))
        {
            _host.Reset(shift: e.KeyModifiers.HasFlag(KeyModifiers.Shift));
            e.Handled = true;
            return;
        }

        // Shift+Insert pastes, as the screen's Paste does, and with Ctrl it pastes fast. Ctrl+V is CONTROL-V, like any
        // other Ctrl letter.
        if (e.Key == Key.Insert && e.KeyModifiers is KeyModifiers.Shift or (KeyModifiers.Shift | KeyModifiers.Control))
        {
            // The Shift and Ctrl held for it are not part of the text.
            _heldKeys.ReleaseAll();
            PasteRequested?.Invoke(e.KeyModifiers.HasFlag(KeyModifiers.Control));
            e.Handled = true;
            return;
        }

        // The CX5M's music keyboard is played by the host's keys between one F12 and the next.
        if (_host.HoldsKeys && (_host.KeyMapName == "msx"
            ? _heldKeys.PressMusic(e.PhysicalKey, e.KeyModifiers)
            : _heldKeys.Press(e.PhysicalKey, _host.KeyMapName)))
        {
            e.Handled = true;
            return;
        }

        if (KeyMap.Code(_host.KeyMapName, e.Key, e.KeyModifiers, _host.Model) is { } code)
        {
            _host.Key(code);
            e.Handled = true;
            return;
        }

        base.OnKeyDown(e);
    }

    /// <inheritdoc/>
    protected override void OnKeyUp(KeyEventArgs e)
    {
        if (StickKey(e, down: false)) { return; }

        if (_heldKeys.Release(e.PhysicalKey))
        {
            e.Handled = true;
            return;
        }

        if (e.Key is Key.LeftAlt or Key.RightAlt && _host.HasButtons)
        {
            int button = e.Key == Key.LeftAlt ? 0 : 1;
            _held[button] = false;
            SendButton(button);
            e.Handled = true;
            return;
        }

        base.OnKeyUp(e);
    }

    /// <inheritdoc/>
    protected override void OnTextInput(TextInputEventArgs e)
    {
        foreach (char character in e.Text ?? "")
        {
            if (character is > (char)0 and < (char)127 and not '\r' and not '\n' and not '\b' and not '\t')
            {
                _host.Key(character);
            }
            else if (character == '£' && _host.KeyMapName == "bbc")
            {
                // The BBC Micro's £ is its own key, SHIFT with _, whose code its character set shows as £.
                _host.Key(Retrocore.Hosting.BbcDebugTarget.Pound);
            }
            else if (character == '£' && _host.KeyMapName == "spectrum")
            {
                _host.Key(Retrocore.Hosting.SpectrumDebugTarget.Pound);
            }
            else if (character == '£' && _host.KeyMapName == "zx81")
            {
                _host.Key(Retrocore.Hosting.Zx81DebugTarget.Pound);
            }
            else if (character == '£' && _host.KeyMapName == "jupiterace")
            {
                _host.Key(Retrocore.Hosting.JupiterAceDebugTarget.Pound);
            }
            else if (character == '£' && _host.KeyMapName == "cpc")
            {
                _host.Key(Retrocore.Hosting.CpcDebugTarget.Pound);
            }
            else if (character is >= '¡' and <= 'ÿ' && _host.KeyMapName == "dragon")
            {
                // The Dragon 200-E's Spanish letters, by their Latin-1 codes. The other Dragons have no key for them.
                _host.Key(character);
            }
        }

        e.Handled = true;
    }

    /// <summary>
    ///  Types the clipboard's text, as the panel's Paste does.
    /// </summary>
    /// <param name="fast">Whether to unthrottle the machine while it is typed, whatever the setting.</param>
    /// <returns>A task that completes once it is queued.</returns>
    internal async Task PasteAsync(bool fast = false)
    {
        if (TopLevel.GetTopLevel(this)?.Clipboard is not { } clipboard) { return; }
        string? text = await clipboard.TryGetTextAsync();
        if (!string.IsNullOrEmpty(text)) { _host.Type(text, fast); }
    }
}