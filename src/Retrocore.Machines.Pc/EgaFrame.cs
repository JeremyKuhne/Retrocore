// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A frame of the Enhanced Graphics Adapter's, a byte to a pixel: the six color outputs, and whether a color monitor
///  was told to use all six.
/// </summary>
internal sealed class EgaFrame
{
    /// <summary>
    ///  The bit that says that the vertical retrace was negative, by which the 5154 knows its 350-line mode.
    /// </summary>
    public const byte SixBits = 0x40;

    /// <summary>
    ///  The width of the widest monitor, the 5151.
    /// </summary>
    public const int MaximumWidth = 752;

    private readonly bool _isMonochrome;
    private readonly int _left;
    private bool _isTall;
    private int _firstDot;
    private int _firstLine;

    /// <summary>
    ///  Creates the frame, black.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="left">The dots that the adapter's picture starts later than the EGA's, after the retrace.</param>
    public EgaFrame(EgaMonitor monitor, int left = 0)
    {
        _left = left;
        _isMonochrome = monitor == EgaMonitor.Monochrome;
        Width = _isMonochrome ? MaximumWidth : 704;
        Height = _isMonochrome ? 382 : 480;
        Pixels = new byte[Width * Height];
        Place();
    }

    /// <summary>
    ///  Gets the width in pixels.
    /// </summary>
    public int Width { get; }

    /// <summary>
    ///  Gets the height in pixels.
    /// </summary>
    public int Height { get; }

    /// <summary>
    ///  Gets the pixels.
    /// </summary>
    public byte[] Pixels { get; }

    /// <summary>
    ///  Gets whether a line is two rows.
    /// </summary>
    public bool IsDoubled => !_isMonochrome && !_isTall;

    /// <summary>
    ///  Starts a frame. The part of the glass that the one before it didn't come to goes dark.
    /// </summary>
    /// <param name="lastLine">The last frame's last line.</param>
    /// <param name="isTall">Whether it has the 350 lines that the negative vertical retrace stands for.</param>
    public void Start(int lastLine, bool isTall)
    {
        if (_isTall != isTall)
        {
            // The two kinds cover different parts of the glass.
            Array.Clear(Pixels);
            _isTall = isTall;
            Place();
            return;
        }

        int row = Row(lastLine + 1);
        if (row < Height) { Pixels.AsSpan(Math.Max(row, 0) * Width).Clear(); }
    }

    /// <summary>
    ///  Ends a line, whose rest stays dark.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="dot">Where it ended.</param>
    public void EndLine(int line, int dot)
    {
        int row = Row(line);
        int x = Math.Max(dot - _firstDot, 0);
        if (row < 0 || row >= Height || x >= Width) { return; }
        Span<byte> rows = Pixels.AsSpan(row * Width);
        rows[x..Width].Clear();
        if (IsDoubled) { rows[(Width + x)..(Width * 2)].Clear(); }
    }

    /// <summary>
    ///  Draws a character's dots.
    /// </summary>
    /// <param name="beam">The beam.</param>
    /// <param name="dots">The dots, each a cycle of the adapter's clock.</param>
    public void Draw(in EgaBeam beam, ReadOnlySpan<byte> dots)
    {
        int row = Row(beam.Line);
        int x = beam.Dot - _firstDot;
        if (row < 0 || row >= Height || x <= -dots.Length || x >= Width) { return; }
        if (x >= 0 && x <= Width - dots.Length && dots.Length is 8 or 9)
        {
            Span<byte> target = Pixels.AsSpan((row * Width) + x);
            ulong firstEight = MemoryMarshal.Read<ulong>(dots);
            MemoryMarshal.Write(target, firstEight);
            if (dots.Length == 9) { target[8] = dots[8]; }
            if (IsDoubled)
            {
                Span<byte> second = target[Width..];
                MemoryMarshal.Write(second, firstEight);
                if (dots.Length == 9) { second[8] = dots[8]; }
            }

            return;
        }

        if (x < 0)
        {
            dots = dots[-x..];
            x = 0;
        }

        dots = dots[..Math.Min(dots.Length, Width - x)];
        Span<byte> to = Pixels.AsSpan((row * Width) + x);
        dots.CopyTo(to);
        if (IsDoubled) { dots.CopyTo(to[Width..]); }
    }

    /// <summary>
    ///  Gets the visible part of a run of dots in the first row of the line.
    /// </summary>
    /// <param name="beam">The beam at the run's first dot.</param>
    /// <param name="count">The number of dots.</param>
    /// <returns>The visible dots, if any.</returns>
    public Span<byte> At(in EgaBeam beam, int count)
    {
        int row = Row(beam.Line);
        int first = beam.Dot - _firstDot;
        int x = Math.Max(first, 0);
        int end = Math.Min(first + count, Width);
        return row < 0 || row >= Height || x >= end ? [] : Pixels.AsSpan((row * Width) + x, end - x);
    }

    /// <summary>
    ///  Copies visible dots from <see cref="At"/> to the line's second row, if it has one.
    /// </summary>
    /// <param name="beam">The beam at the run's first dot.</param>
    /// <param name="dots">The visible dots.</param>
    public void Repeat(in EgaBeam beam, ReadOnlySpan<byte> dots)
    {
        if (!IsDoubled || dots.IsEmpty) { return; }
        int x = Math.Max(beam.Dot - _firstDot, 0);
        dots.CopyTo(Pixels.AsSpan(((Row(beam.Line) + 1) * Width) + x));
    }

    private int Row(int line) => IsDoubled ? (line - _firstLine) * 2 : line - _firstLine;

    // Where the glass starts, counted from the retraces: the BIOS's pictures come up to 40 pixels from its left edge.
    private void Place() => (_firstDot, _firstLine) = _isMonochrome ? (119 + _left, 4) : _isTall ? (56, -49) : (128, 17);
}
