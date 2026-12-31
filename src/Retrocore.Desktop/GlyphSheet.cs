// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Retrocore.Hosting;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  A machine's characters in one colour, ready to draw.
/// </summary>
internal sealed class GlyphSheet : DisposableBase
{
    /// <summary>
    ///  How high a character is drawn, whatever its lines; its width keeps the machine's proportions.
    /// </summary>
    internal const int DrawnHeight = 16;

    private readonly MachineCharacters _characters;
    private readonly WriteableBitmap _glyphs;
    private readonly WriteableBitmap? _flashed;

    /// <summary>
    ///  Draws the characters.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <param name="color">Their colour.</param>
    internal GlyphSheet(MachineCharacters characters, Color color)
    {
        _characters = characters;
        Color = color;
        _glyphs = Draw(characters.Glyphs);
        _flashed = characters.Flashed is { } flashed ? Draw(flashed) : null;
    }

    /// <summary>
    ///  Gets the characters' colour.
    /// </summary>
    internal Color Color { get; }

    /// <summary>
    ///  Gives how wide a character is drawn.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <returns>The width.</returns>
    internal static double DrawnWidth(MachineCharacters characters) =>
        Math.Round(characters.Width * (double)DrawnHeight / characters.Height);

    /// <summary>
    ///  Draws a character.
    /// </summary>
    /// <param name="context">What it is drawn on.</param>
    /// <param name="code">The character's code.</param>
    /// <param name="place">Where.</param>
    /// <param name="isFlashed">Whether flashing characters are in their other phase.</param>
    internal void Draw(DrawingContext context, byte code, Rect place, bool isFlashed) =>
        context.DrawImage(
            isFlashed && _flashed is not null ? _flashed : _glyphs,
            new Rect(0, code * _characters.Height, _characters.Width, _characters.Height),
            place);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _glyphs.Dispose();
        _flashed?.Dispose();
    }

    // One character under another.
    private WriteableBitmap Draw(byte[] glyphs)
    {
        WriteableBitmap bitmap = new(
            new PixelSize(_characters.Width, glyphs.Length),
            new Vector(96, 96),
            PixelFormat.Bgra8888,
            AlphaFormat.Premul);

        using ILockedFramebuffer buffer = bitmap.Lock();
        for (int line = 0; line < glyphs.Length; line++)
        {
            Span<byte> target;
            unsafe { target = new Span<byte>((byte*)buffer.Address + (line * buffer.RowBytes), _characters.Width * 4); }
            target.Clear();
            for (int dot = 0; dot < _characters.Width; dot++)
            {
                if ((glyphs[line] & (0x80 >> dot)) == 0) { continue; }
                target[dot * 4] = Color.B;
                target[(dot * 4) + 1] = Color.G;
                target[(dot * 4) + 2] = Color.R;
                target[(dot * 4) + 3] = byte.MaxValue;
            }
        }

        return bitmap;
    }
}
