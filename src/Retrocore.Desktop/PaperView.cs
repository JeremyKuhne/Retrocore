// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Desktop;

/// <summary>
///  A printer's paper, one sheet below the other, as wide as there is room for, with what is printed as it is printed.
/// </summary>
internal sealed class PaperView : Control
{
    private static readonly IBrush s_paper = Brush.Parse("#fcfbf5");
    private static readonly IBrush s_mark = Brush.Parse("#3b7dd8");
    private static readonly IBrush s_hole = Brush.Parse("#55565a");
    private static readonly Pen s_rim = new(Brush.Parse("#b9b6a8"), 1);
    private static readonly Pen s_perforation = new(Brush.Parse("#b9b6a8"), 1, new DashStyle([2, 3], 0));

    // The edges that a tractor feeds the paper by, in points: strips half an inch wide outside the page's own width, that
    // tear off, with a hole 5/32 of an inch wide in the middle of each half inch.
    private const double EdgePoints = 36;
    private const double HolePoints = 72 * 5 / 32.0;

    // Black ink's color, as the bitmaps have it.
    private const byte Red = 0x1E;
    private const byte Green = 0x1E;
    private const byte Blue = 0x26;

    private readonly MachineHost _host;
    private readonly PaperWatch _watch;
    private readonly PaperFormat _format;

    // The sheets in sight, by their numbers: the others are drawn again when they come back.
    private readonly Dictionary<int, (SheetPicture Picture, WriteableBitmap Bitmap)> _shown = [];
    private Rect _sight;
    private double _holesTo;
    private int _count = 1;
    private long _head;

    /// <summary>
    ///  Creates the view.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="watch">Its printer's paper.</param>
    /// <param name="name">What the printer is called.</param>
    internal PaperView(MachineHost host, PaperWatch watch, string name)
    {
        _host = host;
        _watch = watch;
        _format = watch.Paper;
        AutomationProperties.SetName(this, $"{name} paper");
        EffectiveViewportChanged += (_, e) =>
        {
            _sight = e.EffectiveViewport;
            Refresh();

            // Only the holes in sight are drawn, so they are drawn again as the paper is scrolled.
            if (HasTractorEdges) { InvalidateVisual(); }
        };
    }

    /// <summary>
    ///  Gets how far down the view the printer's head is.
    /// </summary>
    internal double HeadAt => (double)_head / _format.SheetSteps * SheetHeight(Bounds.Width);

    /// <summary>
    ///  Gets or sets whether the paper has the edges with holes that a tractor feeds it by.
    /// </summary>
    internal bool HasTractorEdges
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            InvalidateMeasure();
            InvalidateVisual();
        }
    }

    /// <summary>
    ///  Gets whether the edges last drawn have holes in all of the paper that is in sight, for the tour.
    /// </summary>
    internal bool HasHolesInSight => _holesTo >= Math.Min(Bounds.Height, _sight.Bottom);

    /// <summary>
    ///  Gets the number of the sheet that the head is on, from 1.
    /// </summary>
    internal int HeadSheet => (int)(_head / _format.SheetSteps) + 1;

    /// <summary>
    ///  Gets how far down its sheet the head is, in inches.
    /// </summary>
    internal double HeadInches => (double)(_head % _format.SheetSteps) / _format.StepsPerInch;

    /// <summary>
    ///  Gets how many sheets there are.
    /// </summary>
    internal int SheetCount => _count;

    /// <summary>
    ///  Gets whether anything is printed on the sheets in sight.
    /// </summary>
    internal bool HasInk => _shown.Values.Any(sheet => sheet.Picture.Ink.ContainsAnyExcept((byte)0));

    /// <summary>
    ///  Draws what was printed since the last time.
    /// </summary>
    internal void Refresh()
    {
        List<(int Number, int Row, int Rows)> changed = [];
        int count = _count;
        long head = _head;
        _host.WhilePaused(() =>
        {
            IReadOnlyList<PrintedSheet?> sheets = _watch.Sheets;
            count = sheets.Count;
            head = _watch.HeadPosition;
            double height = SheetHeight(Bounds.Width);
            int first = height == 0 ? 0 : Math.Clamp((int)(_sight.Top / height), 0, count - 1);
            int last = height == 0 ? 0 : Math.Clamp((int)(_sight.Bottom / height), first, count - 1);
            foreach (int number in _shown.Keys.Where(number => number < first || number > last).ToArray())
            {
                _shown.Remove(number, out (SheetPicture Picture, WriteableBitmap Bitmap) sheet);
                sheet.Bitmap.Dispose();
            }

            for (int number = first; number <= last; number++)
            {
                bool isNew = !_shown.TryGetValue(number, out (SheetPicture Picture, WriteableBitmap Bitmap) sheet);
                if (isNew)
                {
                    SheetPicture picture = new(_format);
                    PixelSize size = new(picture.Width, picture.Height);
                    sheet = (picture, new(size, new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Premul));
                    _shown.Add(number, sheet);
                }

                (int row, int rows) = sheet.Picture.Draw(sheets[number]);
                if (isNew) { (row, rows) = (0, sheet.Picture.Height); }
                if (rows != 0) { changed.Add((number, row, rows)); }
            }
        });

        foreach ((int number, int row, int rows) in changed) { Copy(_shown[number], row, rows); }
        if (count != _count)
        {
            _count = count;
            InvalidateMeasure();
        }

        if (changed.Count != 0 || head != _head)
        {
            _head = head;
            InvalidateVisual();
        }
    }

    /// <summary>
    ///  Lets go of the paper.
    /// </summary>
    internal void Close()
    {
        _host.WhilePaused(_watch.Stop);
        foreach ((_, WriteableBitmap bitmap) in _shown.Values) { bitmap.Dispose(); }
        _shown.Clear();
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        double height = SheetHeight(Bounds.Width);
        double edge = HasTractorEdges ? Bounds.Width * EdgePoints / PaperPoints : 0;
        double page = Bounds.Width - (2 * edge);
        context.FillRectangle(s_paper, new Rect(Bounds.Size));
        RenderOptions smooth = new() { BitmapInterpolationMode = BitmapInterpolationMode.HighQuality };
        using (context.PushRenderOptions(smooth))
        {
            foreach (int number in _shown.Keys)
            {
                // Twice, as a ribbon's ink that covers half of a screen's pixel looks darker than half.
                Rect sheet = new(edge, number * height, page, height);
                context.DrawImage(_shown[number].Bitmap, sheet);
                context.DrawImage(_shown[number].Bitmap, sheet);
            }
        }

        for (int number = 1; number < _count; number++)
        {
            context.DrawLine(s_perforation, new Point(0, number * height), new Point(Bounds.Width, number * height));
        }

        if (HasTractorEdges) { DrawEdges(context, edge); }

        // Where the head's top pin is.
        double head = HeadAt;
        StreamGeometry mark = new();
        using (StreamGeometryContext points = mark.Open())
        {
            points.BeginFigure(new Point(0, head - 5), isFilled: true);
            points.LineTo(new Point(8, head));
            points.LineTo(new Point(0, head + 5));
            points.EndFigure(isClosed: true);
        }

        context.DrawGeometry(s_mark, pen: null, mark);
    }

    /// <inheritdoc/>
    protected override Size MeasureOverride(Size availableSize)
    {
        double width = double.IsInfinity(availableSize.Width) ? PaperPoints : availableSize.Width;
        return new(width, SheetHeight(width) * _count);
    }

    // How wide the paper is, with its edges.
    private double PaperPoints => _format.WidthPoints + (HasTractorEdges ? 2 * EdgePoints : 0);

    private double SheetHeight(double width) => width * _format.HeightPoints / PaperPoints;

    // The holes in the part of the edges that is in sight, and the perforations between the edges and the page.
    private void DrawEdges(DrawingContext context, double edge)
    {
        double right = Bounds.Width - edge;
        context.DrawLine(s_perforation, new Point(edge, 0), new Point(edge, Bounds.Height));
        context.DrawLine(s_perforation, new Point(right, 0), new Point(right, Bounds.Height));
        double radius = edge * HolePoints / EdgePoints / 2;
        int first = Math.Max(0, (int)(_sight.Top / edge) - 1);
        double end = Math.Min(Bounds.Height, _sight.Bottom + edge);
        _holesTo = end;
        for (double y = (first + 0.5) * edge; y < end; y += edge)
        {
            context.DrawEllipse(s_hole, s_rim, new Point(edge / 2, y), radius, radius);
            context.DrawEllipse(s_hole, s_rim, new Point(right + (edge / 2), y), radius, radius);
        }
    }

    // Puts rows of a sheet's ink into its bitmap.
    private static void Copy((SheetPicture Picture, WriteableBitmap Bitmap) sheet, int row, int rows)
    {
        int width = sheet.Picture.Width;
        using ILockedFramebuffer buffer = sheet.Bitmap.Lock();
        for (int y = row; y < row + rows; y++)
        {
            Span<byte> target;
            unsafe { target = new Span<byte>((byte*)buffer.Address + (y * buffer.RowBytes), width * 4); }
            ReadOnlySpan<byte> ink = sheet.Picture.Ink.Slice(y * width, width);
            ReadOnlySpan<uint> colors = sheet.Picture.Colors.IsEmpty ? [] : sheet.Picture.Colors.Slice(y * width, width);
            for (int x = 0; x < width; x++)
            {
                // No ink is darker here than the black one.
                int level = ink[x];
                uint color = colors.IsEmpty ? 0 : colors[x];
                target[x * 4] = (byte)(Math.Max(Blue, (byte)color) * level / byte.MaxValue);
                target[(x * 4) + 1] = (byte)(Math.Max(Green, (byte)(color >> 8)) * level / byte.MaxValue);
                target[(x * 4) + 2] = (byte)(Math.Max(Red, (byte)(color >> 16)) * level / byte.MaxValue);
                target[(x * 4) + 3] = (byte)level;
            }
        }
    }
}
