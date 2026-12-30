// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Diagnostics;
using System.Globalization;
using System.Security.Cryptography;
using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Measures how long a launch spends on the SDK's ROMs, for Desktop's reports, once <see cref="Start"/> asks.
/// </summary>
/// <remarks>
///  <para>
///   Several ROMs build at once, so <see cref="Elapsed"/> is the time during which any was being built or found in the
///   caches, not the builds' sum: what the launch would save without them.
///  </para>
/// </remarks>
internal static class RomBuildTimes
{
    private static readonly Lock s_lock = new();
    private static readonly ConcurrentBag<AssemblyResult> s_images = [];
    private static volatile bool s_on;
    private static int s_active;
    private static long s_since;
    private static long s_elapsed;
    private static long s_reading;
    private static int s_built;
    private static int s_cached;

    /// <summary>
    ///  Gets the time during which at least one ROM was being built or found.
    /// </summary>
    internal static TimeSpan Elapsed => Stopwatch.GetElapsedTime(0, s_elapsed);

    /// <summary>
    ///  Starts measuring.
    /// </summary>
    internal static void Start() => s_on = true;

    /// <summary>
    ///  Describes what was measured.
    /// </summary>
    /// <returns>One line.</returns>
    internal static string Describe() => string.Create(
        CultureInfo.InvariantCulture,
        $"rom ms: {Elapsed.TotalMilliseconds:0.00}, {s_built} built, {s_cached} cached, reading sources on all threads ms: {Stopwatch.GetElapsedTime(0, s_reading).TotalMilliseconds:0.00}");

    /// <summary>
    ///  Gets the digest of all the ROMs' images, in whichever order they were built, to compare one launch's with
    ///  another's.
    /// </summary>
    /// <returns>The digest, in hexadecimal.</returns>
    internal static string Digest()
    {
        string[] digests =
        [
            .. s_images.Select(image =>
            {
                using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
                foreach (AssemblySection section in image.Sections)
                {
                    hash.AppendData(BitConverter.GetBytes((long)section.Origin));
                    hash.AppendData(section.Bytes.Span);
                }

                return Convert.ToHexStringLower(hash.GetHashAndReset());
            }).Order(StringComparer.Ordinal)
        ];

        return Convert.ToHexStringLower(SHA256.HashData([.. digests.SelectMany(Convert.FromHexString)]));
    }

    /// <summary>
    ///  Counts a ROM.
    /// </summary>
    /// <param name="image">The ROM.</param>
    /// <param name="cached">Whether it came from a cache.</param>
    /// <returns>The ROM.</returns>
    internal static AssemblyResult Count(AssemblyResult image, bool cached)
    {
        if (s_on)
        {
            Interlocked.Increment(ref cached ? ref s_cached : ref s_built);
            s_images.Add(image);
        }

        return image;
    }

    /// <summary>
    ///  Measures the building or finding of a ROM.
    /// </summary>
    /// <returns>What ends it.</returns>
    internal static RomBuildSpan Building() => Begin(reading: false);

    /// <summary>
    ///  Measures the reading of a source.
    /// </summary>
    /// <returns>What ends it.</returns>
    internal static RomBuildSpan Reading() => Begin(reading: true);

    private static RomBuildSpan Begin(bool reading)
    {
        if (!s_on) { return default; }
        long now = Stopwatch.GetTimestamp();
        lock (s_lock)
        {
            if (s_active++ == 0) { s_since = now; }
        }

        return new(now, reading);
    }

    /// <summary>
    ///  Ends a measured piece of work.
    /// </summary>
    /// <param name="started">When it started.</param>
    /// <param name="reading">Whether it was the reading of a source.</param>
    internal static void End(long started, bool reading)
    {
        long now = Stopwatch.GetTimestamp();
        lock (s_lock)
        {
            if (--s_active == 0) { s_elapsed += now - s_since; }
            if (reading) { s_reading += now - started; }
        }
    }
}
