// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Reads titles' pictures at a small size, a few at a time, and keeps the last ones for lists of them. It is used on the
///  UI thread.
/// </summary>
internal static class PictureCache
{
    // Twice as large as the largest that shows, for a screen of twice the pixels.
    private const int Size = 256;

    // About 50 MB of them.
    private const int Most = 200;

    private static readonly Dictionary<string, Bitmap> s_pictures = [];
    private static readonly Queue<string> s_order = new();
    private static readonly SemaphoreSlim s_reading = new(3);

    /// <summary>
    ///  Gets a picture.
    /// </summary>
    /// <param name="extra">The picture.</param>
    /// <param name="isWanted">Whether it is still to be shown, which is asked as its turn comes.</param>
    /// <returns>The picture, or null when it is not wanted any more or cannot be read.</returns>
    internal static async Task<Bitmap?> Get(TitleExtra extra, Func<bool> isWanted)
    {
        Dispatcher.UIThread.VerifyAccess();
        string key = $"{extra.Library.Root}|{extra.Path}|{LibraryTitles.Text(extra.Extra, "sha256")}";
        if (s_pictures.TryGetValue(key, out Bitmap? kept)) { return kept; }
        await s_reading.WaitAsync();
        try
        {
            if (s_pictures.TryGetValue(key, out kept)) { return kept; }
            if (!isWanted()) { return null; }
            if (await Read(extra, Size) is not { } picture) { return null; }

            // Another that asked for it can have read it meanwhile.
            if (!s_pictures.TryAdd(key, picture)) { return s_pictures[key]; }
            s_order.Enqueue(key);

            // One that is dropped can still show, so it is left to the garbage collector.
            if (s_order.Count > Most) { s_pictures.Remove(s_order.Dequeue()); }
            return picture;
        }
        finally
        {
            s_reading.Release();
        }
    }

    /// <summary>
    ///  Reads a picture without keeping it.
    /// </summary>
    /// <param name="extra">The picture.</param>
    /// <param name="largest">The width or height it is read at when it is wider or higher.</param>
    /// <returns>The picture, or null when it cannot be read, which opening it says why.</returns>
    internal static async Task<Bitmap?> Read(TitleExtra extra, int largest)
    {
        try
        {
            return await Task.Run(() => ExtraView.ReadPicture(extra, largest));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
