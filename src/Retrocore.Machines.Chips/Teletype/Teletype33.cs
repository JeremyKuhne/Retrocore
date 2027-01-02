// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Chips.Teletype;

/// <summary>
///  The printer of a Teletype Model 33: a typewheel that strikes one character at a time on a roll of paper.
/// </summary>
/// <remarks>
///  <para>
///   From Teletype's Bulletin 310B, volume 1 (September 1974): 10 characters to the inch, 72 to a line, and 6 lines to the
///   inch on paper 8 1/2 inches wide. The typewheel has capitals alone, so small letters print as capitals. Return and line
///   feed are separate, so a line can be struck over. The option that returns the carriage and feeds the paper at the end
///   of a line is fitted.
///  </para>
///  <para>
///   The picture is the paper's whole width above the machine's column scale, where a pointer shows the next character's
///   place. The line being printed is the lowest, and the paper moves up as it is fed.
///  </para>
/// </remarks>
public sealed class Teletype33
{
    /// <summary>
    ///  Characters per line.
    /// </summary>
    public const int Columns = 72;

    // A tenth of an inch by a sixth.
    private const int CellWidth = 15;
    private const int CellHeight = 25;
    private const int Baseline = 19;

    private const int VisibleLines = 36;
    private const int PaperBelow = 10;
    private const int ScaleHeight = 50;
    private const int PictureWidth = CellWidth * 85;
    private const int PaperHeight = (VisibleLines * CellHeight) + PaperBelow;
    private const int PictureHeight = PaperHeight + ScaleHeight;
    private const int Left = (PictureWidth - (Columns * CellWidth)) / 2;

    // The paper that is kept to look back at: 20,000 lines are 280 feet, most of a roll.
    private const int KeptLines = 20_000;

    private static readonly uint s_paper = Color(252, 251, 245);
    private static readonly uint s_body = Color(44, 44, 42);
    private static readonly uint s_marks = Color(150, 148, 140);
    private static readonly uint s_pointer = Color(226, 75, 74);

    private static readonly Lazy<byte[][]> s_type = new(
        static () => [.. Enumerable.Range(0x20, 64).Select(code => TypewheelFont.Instance.Draw((char)code, CellWidth, CellHeight, Baseline))]);

    private static readonly Lazy<byte[][]> s_digits = new(
        static () => [.. Enumerable.Range('0', 10).Select(code => TypewheelFont.Instance.Draw((char)code, 10, 14, 11))]);

    // Each line's strikes, a column and a character, in the order they were made.
    private readonly List<List<(byte Column, byte Code)>> _lines = [[]];
    private readonly uint[] _picture = new uint[PictureWidth * PictureHeight];
    private bool _stale = true;
    private int _back;

    /// <summary>
    ///  Gets the picture's width in pixels.
    /// </summary>
    public static int Width => PictureWidth;

    /// <summary>
    ///  Gets the picture's height in pixels.
    /// </summary>
    public static int Height => PictureHeight;

    /// <summary>
    ///  Gets the column the next character prints in.
    /// </summary>
    public int Carriage { get; private set; }

    /// <summary>
    ///  Gets the lines on the paper, the one being printed included.
    /// </summary>
    public int Lines => _lines.Count;

    /// <summary>
    ///  Gets how many lines the picture looks back from the one being printed.
    /// </summary>
    public int Back => _back;

    /// <summary>
    ///  Prints a character the line sent, or obeys it.
    /// </summary>
    /// <param name="value">The character; bit 7 is ignored.</param>
    public void Print(byte value)
    {
        int code = value & 0x7F;
        switch (code)
        {
            case 0x0A:
                Feed();
                return;
            case 0x0D:
                Carriage = 0;
                _stale = true;
                return;
        }

        if (code is < 0x20 or 0x7F) { return; }
        if (code >= 0x60) { code -= 0x20; }
        if (Carriage == Columns)
        {
            Carriage = 0;
            Feed();
        }

        if (code != 0x20) { _lines[^1].Add(((byte)Carriage, (byte)code)); }
        Carriage++;
        _stale = true;
    }

    /// <summary>
    ///  Tears off the paper, and returns the carriage.
    /// </summary>
    public void TearOff()
    {
        _lines.Clear();
        _lines.Add([]);
        _back = 0;
        Carriage = 0;
        _stale = true;
    }

    /// <summary>
    ///  Looks back along the paper, or forward to the line being printed.
    /// </summary>
    /// <param name="lines">The lines to go back, or less than zero to go forward.</param>
    public void Look(int lines)
    {
        int back = Math.Clamp(_back + lines, 0, Math.Max(0, _lines.Count - VisibleLines));
        _stale |= back != _back;
        _back = back;
    }

    /// <summary>
    ///  Draws the paper.
    /// </summary>
    /// <param name="pixels">The RGBA picture.</param>
    internal void Render(Span<byte> pixels)
    {
        if (_stale)
        {
            _stale = false;
            Draw();
        }

        MemoryMarshal.AsBytes(_picture.AsSpan()).CopyTo(pixels);
    }

    private static uint Color(byte red, byte green, byte blue) => MemoryMarshal.Read<uint>([red, green, blue, 255]);

    private void Feed()
    {
        _lines.Add([]);
        if (_lines.Count > KeptLines) { _lines.RemoveAt(0); }

        // A reader who has looked back keeps the place.
        if (_back != 0) { _back = Math.Min(_back + 1, _lines.Count - VisibleLines); }
        _stale = true;
    }

    private void Draw()
    {
        Array.Fill(_picture, s_paper, 0, PictureWidth * PaperHeight);
        Array.Fill(_picture, s_body, PictureWidth * PaperHeight, PictureWidth * ScaleHeight);
        int last = _lines.Count - 1 - _back;
        for (int row = 0; row < VisibleLines; row++)
        {
            int line = last - (VisibleLines - 1) + row;
            if (line < 0) { continue; }
            foreach ((byte column, byte code) in _lines[line])
            {
                Strike(s_type.Value[code - 0x20], CellWidth, CellHeight, Left + (column * CellWidth), row * CellHeight, ink: true);
            }
        }

        DrawScale();
    }

    private void DrawScale()
    {
        for (int column = 1; column <= Columns; column++)
        {
            bool ten = column % 10 == 0;
            int center = Left + ((column - 1) * CellWidth) + (CellWidth / 2);
            Fill(center, PaperHeight + 14, 1, ten ? 12 : 6, s_marks);
            if (!ten) { continue; }
            Strike(s_digits.Value[column / 10], 10, 14, center - 10, PaperHeight + 29, ink: false);
            Strike(s_digits.Value[0], 10, 14, center, PaperHeight + 29, ink: false);
        }

        if (_back != 0) { return; }
        int pointer = Left + (Math.Min(Carriage, Columns - 1) * CellWidth) + (CellWidth / 2);
        for (int row = 0; row < 10; row++)
        {
            Fill(pointer - (row / 2) - 1, PaperHeight + 2 + row, (row / 2 * 2) + 3, 1, s_pointer);
        }
    }

    private void Fill(int left, int top, int width, int height, uint color)
    {
        for (int row = top; row < top + height; row++)
        {
            _picture.AsSpan((row * PictureWidth) + left, width).Fill(color);
        }
    }

    // Lays a character's ink over what is there, so that a second strike darkens the first.
    private void Strike(byte[] type, int width, int height, int left, int top, bool ink)
    {
        for (int row = 0; row < height; row++)
        {
            Span<uint> under = _picture.AsSpan(((top + row) * PictureWidth) + left, width);
            ReadOnlySpan<byte> from = type.AsSpan(row * width, width);
            for (int column = 0; column < width; column++)
            {
                int amount = from[column];
                if (amount == 0) { continue; }
                Span<byte> pixel = MemoryMarshal.AsBytes(under.Slice(column, 1));
                (int red, int green, int blue) = ink ? (30, 30, 38) : (200, 198, 188);
                pixel[0] = Mix(pixel[0], red, amount);
                pixel[1] = Mix(pixel[1], green, amount);
                pixel[2] = Mix(pixel[2], blue, amount);
            }
        }
    }

    private static byte Mix(int under, int over, int amount) => (byte)(under + ((over - under) * amount / 255));
}
