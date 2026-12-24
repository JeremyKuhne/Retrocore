// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A picture of a sheet for a screen, which takes the sheet's new strikes as they are made: how much ink is on each
///  place of <see cref="CellSize"/> by <see cref="CellSize"/> of the sheet's own pixels.
/// </summary>
public sealed class SheetPicture
{
    /// <summary>
    ///  How many of the sheet's pixels a place has each way.
    /// </summary>
    public const int CellSize = 4;

    private readonly PaperFormat _format;
    private readonly int _stride;
    private readonly byte[] _dots;
    private readonly byte[] _ink;

    // For a sheet in other inks than black, each ink's own dots and the color of each place.
    private readonly byte[]?[] _inkDots = new byte[]?[PrinterInks.Kinds];
    private uint[] _colors = [];
    private PrintedSheet? _sheet;
    private int _drawn;

    /// <summary>
    ///  Creates the picture of a blank sheet.
    /// </summary>
    /// <param name="format">What the sheet is.</param>
    public SheetPicture(PaperFormat format)
    {
        ArgumentNullException.ThrowIfNull(format);
        _format = format;
        _stride = PrintedSheet.Stride(format.Width);
        Width = (format.Width + CellSize - 1) / CellSize;
        Height = (format.Height + CellSize - 1) / CellSize;

        // Whole places at the right and bottom edges, so that each has all of its pixels.
        _dots = new byte[_stride * Height * CellSize];
        _ink = new byte[Width * Height];
    }

    /// <summary>
    ///  Gets how many places it has across.
    /// </summary>
    public int Width { get; }

    /// <summary>
    ///  Gets how many places it has from the top to the bottom.
    /// </summary>
    public int Height { get; }

    /// <summary>
    ///  Gets the places from the top, each row from the left: 0 for bare paper to 255 for ink all over.
    /// </summary>
    public ReadOnlySpan<byte> Ink => _ink;

    /// <summary>
    ///  Gets the color of each place's ink, red, green and blue from bit 16 down, or nothing while all of it is black.
    /// </summary>
    public ReadOnlySpan<uint> Colors => _colors;

    /// <summary>
    ///  Draws what was printed since the last time, or all of it for another sheet.
    /// </summary>
    /// <param name="sheet">The sheet, or null for a blank one.</param>
    /// <returns>The first row of places that changed and how many did, or none.</returns>
    public (int Row, int Count) Draw(PrintedSheet? sheet)
    {
        bool isCleared = _drawn != 0 && sheet != _sheet;
        if (sheet != _sheet)
        {
            _sheet = sheet;
            _drawn = 0;
        }

        if (isCleared)
        {
            Array.Clear(_dots);
            Array.Clear(_ink);
            Array.Clear(_inkDots);
            _colors = [];
        }

        ReadOnlySpan<PrinterStrike> strikes = sheet is null ? [] : sheet.StrikesFrom(_drawn);
        (int first, int last) = (Height, -1);
        foreach (PrinterStrike strike in strikes)
        {
            if (strike.Pins == 0)
            {
                continue;
            }

            if (strike.Ink != PrinterInk.Black && _colors.Length == 0)
            {
                // Everything so far is black.
                _colors = new uint[Width * Height];
                _inkDots[^1] = [.. _dots];
            }

            PrintedSheet.Stamp(_dots, _stride, _format, strike, left: 0, top: 0);
            if (_colors.Length != 0) { StampInks(strike); }
            int top = strike.Row + (BitOperations.TrailingZeroCount(strike.Pins) * _format.PinRows);
            int bottom = strike.Row + (BitOperations.Log2(strike.Pins) * _format.PinRows) + _format.Dot.Count - 1;
            first = Math.Min(first, Math.Max(0, top / CellSize));
            last = Math.Max(last, Math.Min(Height - 1, bottom / CellSize));
        }

        _drawn += strikes.Length;
        for (int row = first; row <= last; row++) { Weigh(row); }
        return isCleared ? (0, Height) : first <= last ? (first, last - first + 1) : (0, 0);
    }

    private void StampInks(PrinterStrike strike)
    {
        for (int kind = 0; kind < PrinterInks.Kinds; kind++)
        {
            if (((int)strike.Ink >> kind & 1) != 0)
            {
                byte[] dots = _inkDots[kind] ??= new byte[_dots.Length];
                PrintedSheet.Stamp(dots, _stride, _format, strike, left: 0, top: 0);
            }
        }
    }

    // Gets the middle of the colors of a place's dots.
    private uint Blend(int row, int column)
    {
        (int red, int green, int blue, int count) = (0, 0, 0, 0);
        int at = (row * CellSize * _stride) + (column >> 1);
        for (int line = 0; line < CellSize; line++, at += _stride)
        {
            for (int bit = (column & 1) == 0 ? 7 : 3, end = bit - CellSize; bit > end; bit--)
            {
                int inks = 0;
                for (int kind = 0; kind < PrinterInks.Kinds; kind++)
                {
                    if (_inkDots[kind] is { } dots) { inks |= (dots[at] >> bit & 1) << kind; }
                }

                if (inks != 0)
                {
                    (byte r, byte g, byte b) = PrinterInks.Color((PrinterInk)inks);
                    red += r;
                    green += g;
                    blue += b;
                    count++;
                }
            }
        }

        return count == 0 ? 0 : (uint)(((red / count) << 16) | ((green / count) << 8) | (blue / count));
    }

    // Counts the ink on a row of places.
    private void Weigh(int row)
    {
        for (int column = 0; column < Width; column++)
        {
            int count = 0;
            int at = (row * CellSize * _stride) + (column >> 1);
            for (int line = 0; line < CellSize; line++, at += _stride)
            {
                count += BitOperations.PopCount((uint)((column & 1) == 0 ? _dots[at] >> 4 : _dots[at] & 0x0F));
            }

            _ink[(row * Width) + column] = (byte)(count * byte.MaxValue / (CellSize * CellSize));
            if (_colors.Length != 0) { _colors[(row * Width) + column] = count == 0 ? 0 : Blend(row, column); }
        }
    }
}
