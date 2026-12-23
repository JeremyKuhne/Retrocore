// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Avalonia.Media.Imaging;

namespace Retrocore.Desktop;

/// <summary>
///  Title bar icons drawn from the views' icons, so a window's matches the button that opens it.
/// </summary>
internal static class TitleIcon
{
    // Windows' sizes for title bars and the taskbar at 100% to 400%, and 28 for a title bar at 175%.
    private static readonly int[] s_sizes = [16, 20, 24, 28, 30, 32, 36, 40, 48, 60, 64, 72, 96];

    /// <summary>
    ///  Gives a window an icon in the theme's text colour, redrawn when the theme changes.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="name">The icon's name in <see cref="Codicon"/>, one of its font's.</param>
    internal static void Follow(Window window, string name)
    {
        window.ActualThemeVariantChanged += (_, _) => Apply();
        Apply();

        void Apply()
        {
            if (window.TryFindResource(Palette.StatusText, window.ActualThemeVariant, out object? found) && found is IBrush brush)
            {
                using MemoryStream icon = new(Draw(name, brush));
                window.Icon = new WindowIcon(icon);
            }
        }
    }

    /// <summary>
    ///  Draws an icon at each size, as an .ico file of PNG images.
    /// </summary>
    /// <param name="name">The icon's name.</param>
    /// <param name="brush">Its colour.</param>
    /// <returns>The file.</returns>
    internal static byte[] Draw(string name, IBrush brush)
    {
        byte[][] images = [.. s_sizes.Select(size => Image(name, brush, size))];

        // The header is a reserved word, the type (1, an icon) and the count; then an entry of 16 bytes for each.
        int offset = 6 + (16 * images.Length);
        byte[] file = new byte[offset + images.Sum(image => image.Length)];
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(2), 1);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(4), (ushort)images.Length);
        for (int index = 0; index < images.Length; index++)
        {
            Span<byte> entry = file.AsSpan(6 + (16 * index), 16);
            entry[0] = entry[1] = (byte)s_sizes[index];
            BinaryPrimitives.WriteUInt16LittleEndian(entry[4..], 1);
            BinaryPrimitives.WriteUInt16LittleEndian(entry[6..], 32);
            BinaryPrimitives.WriteInt32LittleEndian(entry[8..], images[index].Length);
            BinaryPrimitives.WriteInt32LittleEndian(entry[12..], offset);
            images[index].CopyTo(file, offset);
            offset += images[index].Length;
        }

        return file;
    }

    private static byte[] Image(string name, IBrush brush, int size)
    {
        using RenderTargetBitmap bitmap = new(new PixelSize(size, size));
        using (DrawingContext context = bitmap.CreateDrawingContext())
        {
            // As a shape: text would be smoothed for a screen's subpixels, which leaves black where the icon is clear.
            FormattedText glyph = Codicon.Text(name, brush, size);
            if (glyph.BuildGeometry(new Point((size - glyph.Width) / 2, (size - glyph.Height) / 2)) is { } shape)
            {
                context.DrawGeometry(brush, pen: null, shape);
            }
        }

        using MemoryStream png = new();
        bitmap.Save(png, PngBitmapEncoderOptions.Default);
        return png.ToArray();
    }
}
