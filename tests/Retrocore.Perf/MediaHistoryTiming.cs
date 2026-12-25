// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Perf;

/// <summary>
///  Times durable history checkpoints and stopping with a populated store.
/// </summary>
internal static class MediaHistoryTiming
{
    /// <summary>
    ///  Runs one timing scenario against disposable local stores.
    /// </summary>
    /// <param name="args">The scenario to run.</param>
    internal static void Run(string[] args)
    {
        using Process process = Process.GetCurrentProcess();
        if (OperatingSystem.IsWindows() && (process.ProcessorAffinity & 0x50) == 0x50)
        {
            process.ProcessorAffinity = 0x50;
        }

        Console.WriteLine($"operation,bytes,versions,ms,allocated ({Environment.Version})");
        switch (args)
        {
            case ["checkpoint", .. string[] degree] when degree.Length <= 1:
                int workers = degree.Length == 0 ? 8 : int.Parse(degree[0], CultureInfo.InvariantCulture);
                if (workers is < 1 or > 16) { throw new ArgumentOutOfRangeException(nameof(args)); }
                foreach (int length in new[] { 234 * 1024, 800 * 1024, 32 * 1024 * 1024 })
                {
                    WithStore(length, 0, workers);
                }

                break;
            case ["stop"]:
                foreach (int versions in new[] { 100, 1000, 5000 }) { WithStore(234 * 1024, versions, 8); }
                WithStore(32 * 1024 * 1024, 100, 8);
                break;
            default:
                throw new ArgumentException("Use --media-history checkpoint [workers] or --media-history stop.");
        }
    }

    private static void WithStore(int length, int versions, int workers)
    {
        string root = Path.GetFullPath($"media-history-timing-{Guid.NewGuid():N}");
        try
        {
            byte[] bytes = new byte[length];
            new Random(42).NextBytes(bytes);
            Guid medium = Guid.NewGuid();
            MediaHistory store = new(root) { ChunkWriteParallelism = workers };
            MediumSnapshot snapshot = new("raw", 1, WriteProtected: false, bytes);
            long allocated;
            TimeSpan elapsed;
            if (versions == 0)
            {
                allocated = GC.GetTotalAllocatedBytes(precise: true);
                long start = Stopwatch.GetTimestamp();
                HistoryVersion? version = store.Add(medium, "disk", snapshot, "checkpoint");
                elapsed = Stopwatch.GetElapsedTime(start);
                allocated = GC.GetTotalAllocatedBytes(precise: true) - allocated;
                if (version is null || !store.Read(version).Image.Span.SequenceEqual(bytes))
                {
                    throw new InvalidOperationException("The first checkpoint did not round-trip.");
                }
            }
            else
            {
                HistoryVersion seed = store.Add(medium, "disk", snapshot, "checkpoint")
                    ?? throw new InvalidOperationException("No seed version was written.");

                string folder = Path.Join(root, "Media", medium.ToString("N"));
                for (int index = 1; index < versions; index++)
                {
                    DateTime when = seed.When.AddMilliseconds(-index);
                    HistoryVersion copy = seed with { When = when, Id = HistoryVersion.NewId(when) };
                    File.WriteAllBytes(Path.Join(folder, copy.Id + ".json"), JsonSerializer.SerializeToUtf8Bytes(copy.ToManifest()));
                }

                if (store.Versions(medium).Count != versions || store.Size(length).Bytes != length)
                {
                    throw new InvalidOperationException("The full store fixture did not contain the expected versions and bytes.");
                }

                using HistoryKeeper keeper = new(recoveryId: null, machine: null, store) { ThinTarget = length };
                allocated = GC.GetTotalAllocatedBytes(precise: true);
                long start = Stopwatch.GetTimestamp();
                bool completed = keeper.Finish(TimeSpan.FromSeconds(10));
                elapsed = Stopwatch.GetElapsedTime(start);
                allocated = GC.GetTotalAllocatedBytes(precise: true) - allocated;
                if (!completed || keeper.FinishOutcome?.Failure is not null)
                {
                    throw new InvalidOperationException($"Finish failed: {keeper.FinishOutcome}.");
                }
            }

            Console.WriteLine(string.Create(CultureInfo.InvariantCulture,
                $"{(versions == 0 ? "checkpoint" : "stop")},{length},{versions},{elapsed.TotalMilliseconds:F3},{allocated}"));
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }
}
