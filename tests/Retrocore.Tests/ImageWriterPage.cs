// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A page of the ImageWriter's, read by the places its dots go.
/// </summary>
/// <param name="sheet">The page from the file.</param>
internal sealed class ImageWriterPage((string Paper, int Width, int Height, byte[] Dots) sheet)
{
    private const int DotsPerInch = 432;
    private const int Left = DotsPerInch / 4;

    // The first line's top wire, half an inch down.
    private const int Top = DotsPerInch / 2;
    private const int LineInches = 8;

    /// <summary>
    ///  Gets whether it has no dots.
    /// </summary>
    public bool IsBlank => !sheet.Dots.AsSpan().ContainsAnyExcept((byte)0);

    /// <summary>
    ///  Reads one of the pages of what a printer has printed.
    /// </summary>
    /// <param name="printer">The printer.</param>
    /// <param name="number">The page's number, from 0.</param>
    /// <returns>The page.</returns>
    public static ImageWriterPage Read(ImageWriter printer, int number) => new(PdfPages.Read(printer.Device.Held)[number]);

    /// <summary>
    ///  Gets a wire's row of dots in a line, a number sign for each, up to the last.
    /// </summary>
    /// <param name="steps">How far the line is below the first one, in 1/144 inch.</param>
    /// <param name="wire">The wire, from 0 for the head's top one.</param>
    /// <param name="dots">The dots that the pitch has in the 8-inch line.</param>
    /// <returns>The dots.</returns>
    public string Row(int steps, int wire, int dots = 640)
    {
        List<int> starts = Starts(steps, wire, dots);
        char[] text = new char[starts.Count == 0 ? 0 : starts[^1] + 1];
        Array.Fill(text, '.');
        starts.ForEach(start => text[start] = '#');
        return new(text);
    }

    /// <summary>
    ///  Gets the places of a wire's dots in a line, from 0.
    /// </summary>
    /// <param name="steps">How far the line is below the first one, in 1/144 inch.</param>
    /// <param name="wire">The wire, from 0 for the head's top one.</param>
    /// <param name="dots">The dots that the pitch has in the 8-inch line.</param>
    /// <returns>The places.</returns>
    public List<int> Starts(int steps, int wire, int dots = 640)
    {
        const int DotSize = 6;
        int y = Top + (steps * 3) + (wire * DotSize) + (DotSize / 2);
        List<int> starts = [];
        for (int dot = 0; dot < dots; dot++)
        {
            int left = Left + (dot * LineInches * DotsPerInch / dots);
            if (Enumerable.Range(left, DotSize).All(x => IsBlack(x, y))) { starts.Add(dot); }
        }

        return starts;
    }

    /// <summary>
    ///  Gets a character's nine rows of eight dots at 10 to the inch.
    /// </summary>
    /// <param name="steps">How far its line is below the first one, in 1/144 inch.</param>
    /// <param name="column">Its place in the line, from 0.</param>
    /// <returns>The rows, a number sign for a dot.</returns>
    public string[] Character(int steps, int column) =>
        [.. Enumerable.Range(0, 9).Select(wire => Row(steps, wire).PadRight(640, '.').Substring(8 * column, 8))];

    private bool IsBlack(int x, int y) => (sheet.Dots[(y * ((sheet.Width + 7) / 8)) + (x >> 3)] & (0x80 >> (x & 7))) != 0;
}
