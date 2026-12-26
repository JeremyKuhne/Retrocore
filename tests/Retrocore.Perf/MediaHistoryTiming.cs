// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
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
            case ["stop-overlap"]:
                WithStore(234 * 1024, 5000, 8, overlap: true);
                WithStore(234 * 1024, 5000, 8, overlap: true, finalWrite: true);
                break;
            default:
                throw new ArgumentException("Use --media-history checkpoint [workers], stop, or stop-overlap.");
        }
    }

    private static void WithStore(int length, int versions, int workers, bool overlap = false, bool finalWrite = false)
    {
        string root = Path.GetFullPath($"media-history-timing-{Guid.NewGuid():N}");
        try
        {
            byte[] bytes = new byte[length];
            new Random(42).NextBytes(bytes);
            Guid medium = Guid.NewGuid();
            using ManualResetEventSlim scanning = new();
            using ManualResetEventSlim resume = new(initialState: !overlap);
            int pause = 0;
            MediaHistory store = new(root)
            {
                ChunkWriteParallelism = workers,
                VersionsRead = id =>
                {
                    if (id == medium && Interlocked.Exchange(ref pause, 0) == 1)
                    {
                        scanning.Set();
                        resume.Wait();
                    }
                },
            };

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
                Guid? writeHistory = null;
                ReadOnlyMemory<byte> finalImage = default;
                try
                {
                    if (overlap)
                    {
                        Apple2Bus bus = new(new Apple2Roms(new byte[16384], new byte[4096]));
                        bus.InstallDisk35(5);
                        Apple2Disk35Drive drive = bus.Disk35.Drives[0];
                        Disk35Disk disk = Disk35Disk.Load(new byte[1600 * 512]);
                        drive.Mount(disk, "timing", "PO");
                        Volatile.Write(ref pause, 1);
                        keeper.Look([drive]);
                        if (!scanning.Wait(TimeSpan.FromSeconds(10)))
                        {
                            throw new InvalidOperationException("The thinning pass did not reach the store scan.");
                        }

                        if (finalWrite)
                        {
                            byte[] block = new byte[512];
                            block[0] = 42;
                            disk.WriteBlock(7, block);
                            keeper.Look([drive], why: "stopped");
                            writeHistory = MediaActions.HistoryId(disk, drive, recoveryId: null);
                            finalImage = disk.Snapshot().Image;
                        }
                    }

                    allocated = GC.GetTotalAllocatedBytes(precise: true);
                    long start = Stopwatch.GetTimestamp();
                    resume.Set();
                    bool completed = keeper.Finish(TimeSpan.FromSeconds(10));
                    elapsed = Stopwatch.GetElapsedTime(start);
                    allocated = GC.GetTotalAllocatedBytes(precise: true) - allocated;
                    if (!completed || keeper.FinishOutcome?.Failure is not null)
                    {
                        throw new InvalidOperationException($"Finish failed: {keeper.FinishOutcome}.");
                    }
                }
                finally
                {
                    resume.Set();
                    keeper.Flush();
                }

                if (keeper.Failure is { } failure)
                {
                    throw new InvalidOperationException($"Background thinning failed: {failure}.");
                }

                if (writeHistory is { } history
                    && (store.Versions(history).FirstOrDefault() is not { Why: "stopped" } stopped
                        || !store.Read(stopped).Image.Span.SequenceEqual(finalImage.Span)))
                {
                    throw new InvalidOperationException("The final overlapping checkpoint did not round-trip.");
                }
            }

            string operation = versions == 0 ? "checkpoint" : overlap ? (finalWrite ? "stop-overlap-write" : "stop-overlap") : "stop";
            Console.WriteLine(string.Create(CultureInfo.InvariantCulture,
                $"{operation},{length},{versions},{elapsed.TotalMilliseconds:F3},{allocated}"));
        }
        finally
        {
            if (Directory.Exists(root)) { Directory.Delete(root, recursive: true); }
        }
    }
}
