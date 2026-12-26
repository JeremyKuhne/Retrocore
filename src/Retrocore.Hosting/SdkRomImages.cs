// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace Retrocore.Hosting;

/// <summary>
///  Keeps only the ROM images used by the off-machine builders, not debugger assemblies.
/// </summary>
internal static class SdkRomImages
{
    private const int MaximumEntries = 64;
    private const int MaximumBytes = 4 * 1024 * 1024;
    private static readonly Lock s_lock = new();
    private static readonly Dictionary<(SdkRomImageKey Key, bool Symbols), SdkRomImage> s_images = [];
    private static readonly Queue<(SdkRomImageKey Key, bool Symbols)> s_order = new();
    private static long s_bytes;

    /// <summary>
    ///  Gets a cached ROM only while all its native text still matches.
    /// </summary>
    /// <param name="key">The ROM source and options.</param>
    /// <param name="symbols">Whether the image needs BASIC symbols.</param>
    /// <param name="source">The root read by the machine's builder.</param>
    /// <returns>The unchanged image or null when it needs assembling.</returns>
    internal static AssemblyResult? Find(SdkRomImageKey key, bool symbols, AssemblySource source)
    {
        SdkRomImage? image;
        lock (s_lock) { image = s_images.GetValueOrDefault((key, symbols)); }
        return image is not null && image.Matches(source) ? image.Result : null;
    }

    /// <summary>
    ///  Saves a recently built image, evicting the oldest entries to stay within the cache limits.
    /// </summary>
    /// <param name="key">The ROM source and options.</param>
    /// <param name="symbols">Whether the image needs BASIC symbols.</param>
    /// <param name="image">The image and its dependency fingerprints.</param>
    internal static void Save(SdkRomImageKey key, bool symbols, SdkRomImage image)
    {
        if (image.Bytes > MaximumBytes) { return; }
        var entry = (key, symbols);
        lock (s_lock)
        {
            if (s_images.TryGetValue(entry, out SdkRomImage? old)) { s_bytes -= old.Bytes; }
            else { s_order.Enqueue(entry); }

            s_images[entry] = image;
            s_bytes += image.Bytes;
            while (s_images.Count > MaximumEntries || s_bytes > MaximumBytes)
            {
                var oldest = s_order.Dequeue();
                s_bytes -= s_images[oldest].Bytes;
                s_images.Remove(oldest);
            }
        }
    }

    /// <summary>
    ///  Hashes exactly the text the assembler sees, without allocating an encoded copy.
    /// </summary>
    /// <param name="text">The text of one input.</param>
    /// <returns>The text's SHA-256 digest.</returns>
    internal static byte[] Hash(string text) => SHA256.HashData(MemoryMarshal.AsBytes(text.AsSpan()));
}
