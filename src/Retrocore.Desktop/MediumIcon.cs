// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The icon of an image: a tape, or the size of disk it is, as the drives' icons are.
/// </summary>
internal static class MediumIcon
{
    /// <summary>
    ///  Gets an image's icon as far as it is known without reading the image.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The icon's name.</returns>
    internal static string Known(string path) => Of(ImageMedia.TryKnow(path, out ImageMedium medium) ? medium : ImageMedium.Unknown);

    /// <summary>
    ///  Gets the icon of what an image is of.
    /// </summary>
    /// <param name="medium">What it is of.</param>
    /// <returns>The icon's name, a plain file's when it isn't known.</returns>
    internal static string Of(ImageMedium medium) => medium switch
    {
        ImageMedium.Disk525 => "floppy-525",
        ImageMedium.Disk35 => "floppy-35",
        ImageMedium.Disk8 => "floppy-8",
        ImageMedium.Tape => "cassette",
        ImageMedium.Cartridge => "cartridge",
        ImageMedium.HardDisk => "database",
        _ => "file"
    };

    /// <summary>
    ///  Creates an image's icon. When only what the image holds says what it is of, it is read in the background, and
    ///  the icon changes once that is known.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The icon.</returns>
    internal static Control Create(string path)
    {
        if (ImageMedia.TryKnow(path, out ImageMedium known)) { return Codicon.Create(Of(known)); }
        Decorator icon = new() { Child = Codicon.Create(Of(known)) };
        _ = Read();
        return icon;

        async Task Read()
        {
            ImageMedium medium = await Task.Run(() => ImageMedia.Read(path));
            Dispatcher.UIThread.Post(() => icon.Child = Codicon.Create(Of(medium)));
        }
    }
}
