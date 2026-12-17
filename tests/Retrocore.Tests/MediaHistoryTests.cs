// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The media history, as the media persistence plan's fifth phase has it: versions kept in chunks named by their
///  SHA-256 under a short store lock, a grace window before an unnamed chunk goes, a reader that reports what is gone,
///  thinning to a target, and a disk restored to any version, running or off.
/// </summary>
[TestClass]
public sealed class MediaHistoryTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-history-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Versions share the chunks they have in common, the same snapshot twice is one version, and each reads back as
    ///  it was, with what changed since the one before it.
    /// </summary>
    [TestMethod]
    public void VersionsShareChunksAndReadBack()
    {
        MediaHistory store = Store(out _);
        Guid medium = Guid.NewGuid();
        byte[] first = Bytes(64 * 1024, seed: 1);
        byte[] second = (byte[])first.Clone();
        second[5000] ^= 0xFF;

        HistoryVersion one = store.Add(medium, "Test", Snapshot(first), "inserted") ?? throw new InvalidOperationException("No version.");
        store.Add(medium, "Test", Snapshot(first), "checkpoint").Should().BeNull("the same snapshot again needs no version");
        HistoryVersion two = store.Add(medium, "Test", Snapshot(second), "checkpoint") ?? throw new InvalidOperationException("No version.");

        Chunks(store).Should().HaveCount(17, "16 chunks are shared and one differs");
        store.Read(one).Image.ToArray().Should().Equal(first);
        store.Read(two).Image.ToArray().Should().Equal(second);
        two.Differences?.String("summary").Should().Be("bytes 5000");
        store.Versions(medium).Select(version => version.Id).Should().Equal(two.Id, one.Id);
    }

    /// <summary>
    ///  A Disk II disk's versions differ by whole track: the quarter tracks a track is mapped to are one track, and a
    ///  lock change is told apart.
    /// </summary>
    [TestMethod]
    public void AWozDiskDiffersByWholeTrack()
    {
        byte[] sectors = Bytes(143360, seed: 40);
        byte[] changed = (byte[])sectors.Clone();
        changed[(17 * 16 + 3) * 256] ^= 0xFF;
        WozDisk first = DiskIIImage.Load(sectors, "dsk").Disk;
        first.IsWriteProtected = false;
        byte[] older = first.Snapshot().Image.ToArray();
        WozDisk newer = DiskIIImage.Load(changed, "dsk").Disk;
        newer.IsWriteProtected = true;

        HistoryComparison comparison = HistoryDifferences.Compare(WozDisk.SnapshotKind, older, newer.Snapshot().Image.Span);
        comparison.Unit.Should().Be("track");
        comparison.Changed.Should().Equal("17");
        comparison.Count.Should().Be(1);
        comparison.Lock.Should().BeTrue();
        HistoryDifferences.Summary(comparison).String("summary").Should().Be("track 17");
    }

    /// <summary>
    ///  A manifest whose length is not its chunks' is unreadable, never a version read past what it names.
    /// </summary>
    [TestMethod]
    public void AManifestWhoseLengthIsNotItsChunksIsUnreadable()
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        HistoryVersion version = store.Add(medium, "Test", Snapshot(Bytes(5000, seed: 41)), "inserted") ?? throw new InvalidOperationException("No version.");
        string file = Path.Join(root, "Media", $"{medium:N}", version.Id + ".json");
        JsonObject manifest = JsonNode.Parse(File.ReadAllText(file))?.AsObject() ?? [];
        manifest["length"] = -1;
        File.WriteAllText(file, manifest.ToJsonString());

        List<string> unreadable = [];
        store.Versions(medium, unreadable).Should().BeEmpty();
        unreadable.Should().ContainSingle();
        Action read = () => store.Version(medium, version.Id);
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A version whose chunk is gone is listed, says how much is gone, and is refused when read, rather than failing
    ///  the history.
    /// </summary>
    [TestMethod]
    public void AVersionWithAChunkGoneIsReportedNotFailed()
    {
        MediaHistory store = Store(out _);
        Guid medium = Guid.NewGuid();
        HistoryVersion version = store.Add(medium, "Test", Snapshot(Bytes(10_000, seed: 2)), "inserted") ?? throw new InvalidOperationException("No version.");
        File.Delete(Chunks(store).First(chunk => Path.GetFileName(chunk) == version.Chunks[1]));

        store.Versions(medium).Should().ContainSingle();
        store.Missing(version).Should().Be(1);
        Action read = () => store.Read(version);
        read.Should().Throw<InvalidDataException>().WithMessage("1 of the 3 parts of this version are gone*");
    }

    /// <summary>
    ///  Interrupted writes leave nothing a reader takes for a version: a manifest left half written is told as
    ///  unreadable, a temporary file is not a version, and chunks no manifest names stay through the grace window and go
    ///  after it. Chunks left unnamed past the grace window that a new version uses again are kept for it.
    /// </summary>
    [TestMethod]
    public void InterruptedChunkAndManifestWritesAreCleanedAfterTheGraceWindow()
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        HistoryVersion kept = store.Add(medium, "Test", Snapshot(Bytes(8192, seed: 3)), "inserted") ?? throw new InvalidOperationException("No version.");
        string folder = Path.Join(root, "Media", $"{medium:N}");

        // A manifest torn as it was written, and a temporary one left by a crash before its move.
        File.WriteAllText(Path.Join(folder, "20260101T000000000-00000000.json"), "{ \"id\": ");
        File.WriteAllText(Path.Join(folder, $"20260101T000000001-00000000.json.{Guid.NewGuid():N}.tmp"), "{}");

        // A version's chunks written, its manifest never published.
        string orphan = Path.Join(root, "Chunks", "ab", "ab" + new string('0', 62));
        Directory.CreateDirectory(Path.Join(root, "Chunks", "ab"));
        File.WriteAllBytes(orphan, [1, 2, 3]);

        List<string> unreadable = [];
        store.Versions(medium, unreadable).Should().ContainSingle().Which.Id.Should().Be(kept.Id);
        unreadable.Should().ContainSingle();

        store.Thin(long.MaxValue);
        File.Exists(orphan).Should().BeTrue("a chunk no manifest names is kept for an hour, for a version still being written");

        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        File.Exists(orphan).Should().BeFalse("after the grace window it goes");
        Directory.EnumerateFiles(folder, "*.tmp").Should().BeEmpty();
        store.Read(kept).Image.Length.Should().Be(8192, "the chunks a manifest names stay");

        // A deleted version's chunks, unnamed and past the grace window, are kept by a new version that uses them.
        store.Delete(medium, kept.Id);
        foreach (string chunk in Chunks(store)) { File.SetLastWriteTimeUtc(chunk, now - TimeSpan.FromHours(3)); }
        HistoryVersion again = store.Add(medium, "Test", Snapshot(Bytes(8192, seed: 3)), "inserted") ?? throw new InvalidOperationException("No version.");
        store.Thin(long.MaxValue);
        store.Read(again).Image.Length.Should().Be(8192);
    }

    /// <summary>
    ///  A manifest that is JSON but not an object names no chunks: it is told as unreadable, thinning leaves it rather
    ///  than fail, and clearing removes it with the version.
    /// </summary>
    [TestMethod]
    public void AManifestThatIsNotAnObjectNamesNothing()
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        HistoryVersion kept = store.Add(medium, "Test", Snapshot(Bytes(8192, seed: 5)), "inserted") ?? throw new InvalidOperationException("No version.");
        File.WriteAllText(Path.Join(root, "Media", $"{medium:N}", "20260101T000000000-00000000.json"), "[1]");

        List<string> unreadable = [];
        store.Versions(medium, unreadable).Should().ContainSingle().Which.Id.Should().Be(kept.Id);
        unreadable.Should().ContainSingle();

        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.Read(kept).Image.Length.Should().Be(8192, "the chunks a manifest names stay");
        store.Clear(medium).Should().Be(2, "clearing removes the unreadable manifest with the version");
        Chunks(store).Should().BeEmpty("with no manifest left, each chunk past the grace window goes");
    }

    /// <summary>
    ///  Thinning keeps every version from the last hour, the newest of each hour for the last day, of each day for the
    ///  last month and of each week before that.
    /// </summary>
    [TestMethod]
    public void ThinningKeepsTheNewestOfEachPeriod()
    {
        DateTime start = new(2026, 12, 4, 12, 0, 0, DateTimeKind.Utc);
        DateTime now = start;
        MediaHistory store = Store(out _, () => now);
        Guid medium = Guid.NewGuid();
        TimeSpan[] ages =
        [
            TimeSpan.FromDays(40) + TimeSpan.FromHours(1),
            TimeSpan.FromDays(40),                          // the same day and week: the newer of the two stays
            TimeSpan.FromDays(10) + TimeSpan.FromHours(4),
            TimeSpan.FromDays(10),                          // the same day: the newer stays
            TimeSpan.FromHours(5) + TimeSpan.FromMinutes(20),
            TimeSpan.FromHours(5) + TimeSpan.FromMinutes(10), // the same hour: the newer stays
            TimeSpan.FromMinutes(30),
            TimeSpan.FromMinutes(10),
            TimeSpan.Zero,
        ];

        List<HistoryVersion> versions = [];
        for (int index = 0; index < ages.Length; index++)
        {
            now = start - ages[index];
            versions.Add(store.Add(medium, "Test", Snapshot(Bytes(100, seed: 10 + index)), "checkpoint") ?? throw new InvalidOperationException("No version."));
        }

        now = start;
        HistorySize size = store.Thin(long.MaxValue);
        size.Dropped.Should().Be(3);
        store.Versions(medium).Select(version => version.Id).Should().BeEquivalentTo(
            new[]
            {
                versions[1], versions[3], versions[5], versions[6], versions[7], versions[8]
            }.Select(version => version.Id));
    }

    /// <summary>
    ///  Over its target, thinning drops the oldest versions it may, never a pinned one or a medium's newest, and says by
    ///  how much what it keeps is over.
    /// </summary>
    [TestMethod]
    public void PinnedVersionsOverTheTargetAreKeptAndReported()
    {
        MediaHistory store = Store(out _);
        Guid medium = Guid.NewGuid();
        List<HistoryVersion> versions = [];
        for (int index = 0; index < 5; index++)
        {
            versions.Add(store.Add(medium, "Test", Snapshot(Bytes(16 * 1024, seed: 20 + index)), "checkpoint") ?? throw new InvalidOperationException("No version."));
        }

        store.Pin(medium, versions[1].Id, pinned: true, label: "before FORMAT").Label.Should().Be("before FORMAT");
        HistorySize size = store.Thin(target: 1);
        store.Versions(medium).Select(version => version.Id).Should().BeEquivalentTo(
        [
            versions[4].Id, versions[1].Id
        ]);

        size.Dropped.Should().Be(3);
        store.Size(1).Bytes.Should().Be(32 * 1024);
        size.Over.Should().Be((32 * 1024) - 1, "the pinned version and the newest are over the target, and must be kept");
    }

    /// <summary>
    ///  Two hosts, each with a store of its own on one folder, adding, pinning, thinning and clearing at once, with every
    ///  chunk past the grace window as each thins, leave every version they listed readable whole: a chunk a version
    ///  still being written was about to name, and thinning took, is written again as it publishes.
    /// </summary>
    [TestMethod]
    public void TwoHostsAddThinAndClearAtOnce()
    {
        _ = Store(out string root);

        // Thinning sees every chunk as more than an hour old, so only the manifests' names keep them.
        DateTime Later() => DateTime.UtcNow + TimeSpan.FromHours(2);
        Guid kept = Guid.NewGuid();
        Guid cleared = Guid.NewGuid();
        byte[] shared = Bytes(32 * 1024, seed: 30);

        // Both media share most chunks, so a clear of one must not take a chunk the other names.
        void Host(Guid medium, bool clears, int seed)
        {
            MediaHistory store = new(root, Later);
            Random random = new(seed);
            for (int round = 0; round < 25; round++)
            {
                byte[] bytes = (byte[])shared.Clone();
                bytes[random.Next(bytes.Length)] = (byte)random.Next(256);
                HistoryVersion? version = store.Add(medium, "Test", Snapshot(bytes), "checkpoint");
                if (version is not null && round % 5 == 0) { store.Pin(medium, version.Id, pinned: true, label: null); }
                if (round % 7 == 0) { store.Thin(long.MaxValue); }
                if (clears && round % 9 == 0) { store.Clear(medium); }
            }
        }

        Parallel.Invoke(() => Host(kept, clears: false, seed: 1), () => Host(cleared, clears: true, seed: 2));
        MediaHistory reader = new(root);
        List<HistoryVersion> versions = reader.Versions(kept);
        versions.Should().HaveCount(25);
        foreach (HistoryVersion version in versions.Concat(reader.Versions(cleared)))
        {
            reader.Missing(version).Should().Be(0);
            reader.Read(version).Image.Length.Should().Be(shared.Length);
        }
    }

    /// <summary>
    ///  Another host thinning or clearing, with every chunk past the grace window, between a chunk's temporary file and
    ///  its move to its name takes the temporary file and the chunks placed before it; the version is still added, and
    ///  reads back whole, as the pass under the store lock writes them again.
    /// </summary>
    [TestMethod]
    public void AChunkTakenAsItIsWrittenIsWrittenAgain()
    {
        _ = Store(out string root);
        DateTime Later() => DateTime.UtcNow + TimeSpan.FromHours(2);
        MediaHistory other = new(root, Later);
        Guid elsewhere = Guid.NewGuid();
        byte[] bytes = Bytes(5 * MediaHistory.ChunkSize, seed: 40);
        other.Add(elsewhere, "Test", Snapshot(bytes), "inserted").Should().NotBeNull();

        // The second and fourth of the five writes outside the lock: each takes its own temporary file and the chunk
        // placed before it. The writes again under the lock (calls 6 to 9) are left alone, as the other host's thinning
        // would wait the 10 seconds for the lock there, then fail.
        int staged = 0;
        List<string> taken = [];
        MediaHistory store = new(root, Later)
        {
            ChunkStaged = temporary =>
            {
                staged++;
                if (staged is not (2 or 4)) { return; }
                int placed = Chunks(other).Count(chunk => !chunk.EndsWith(".tmp", StringComparison.Ordinal));
                if (staged == 2) { other.Thin(long.MaxValue); } else { other.Clear(elsewhere); }
                if (!File.Exists(temporary)) { taken.Add(temporary); }
                Chunks(other).Count(chunk => !chunk.EndsWith(".tmp", StringComparison.Ordinal)).Should().BeLessThan(placed);
            }
        };

        Guid medium = Guid.NewGuid();
        byte[] changed = (byte[])bytes.Clone();
        for (int index = 0; index < changed.Length; index += MediaHistory.ChunkSize) { changed[index] ^= 0xFF; }
        HistoryVersion version = store.Add(medium, "Test", Snapshot(changed), "checkpoint") ?? throw new InvalidOperationException("No version.");

        taken.Should().HaveCount(2, "the other host took the temporary file it found");
        staged.Should().Be(9, "the four chunks taken, placed or not, are written again under the lock");
        store.Missing(version).Should().Be(0);
        store.Read(version).Image.ToArray().Should().Equal(changed);
        new MediaHistory(root, Later).Thin(long.MaxValue);
        store.Read(version).Image.ToArray().Should().Equal(changed, "once published, its chunks are named and kept");
    }

    /// <summary>
    ///  A failed asynchronous snapshot is not marked kept, stays visible through another disk's success, and is retried
    ///  with the same bytes and reason; requests can retry it without taking another snapshot.
    /// </summary>
    [TestMethod]
    public void AFailedSnapshotIsRetriedWithoutAdvancingKept()
    {
        (Apple2Disk35Drive drive, _) = Drive("retry.po");
        (Apple2Disk35Drive other, _) = Drive("another-disk.po");
        string? failing = null;
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        MediaHistory store = new(Path.Join(s_root, $"keeper-{Guid.NewGuid():N}"))
        {
            ChunkStaged = temporary =>
            {
                if (failing is null || !Path.GetFileName(temporary).StartsWith(failing + ".", StringComparison.Ordinal))
                {
                    return;
                }

                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("history barrier timed out"); }
                throw new IOException("history unavailable");
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        store.Versions(history).Should().ContainSingle();

        Write(drive, block: 0, 0x42);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        byte[] snapshot = medium.Snapshot().Image.ToArray();
        failing = Convert.ToHexStringLower(SHA256.HashData(snapshot.AsSpan(0, MediaHistory.ChunkSize)));
        keeper.Look([drive], why: "checkpoint");
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue("the history writer reached the injected failure");
            keeper.Look([drive], why: "checkpoint");
            store.Versions(history).Should().ContainSingle("the pending snapshot was not published");
        }
        finally
        {
            release.Set();
        }

        keeper.Flush();
        keeper.Failure.Should().Be("history unavailable");
        MediaActions.HistoryState(drive)?.String("failure").Should().Be("history unavailable");
        MediaActions.History(drive, []).String("failure").Should().Be("history unavailable");
        MediaActions.HistoryRequest([drive], []).String("failure").Should().Be("history unavailable");
        string inserted = store.Versions(history)[0].Id;
        MediaActions.History(drive, new JsonObject
        {
            ["compare"] = new JsonObject { ["version"] = inserted, ["with"] = "disk" }
        }).String("failure").Should().Be("history unavailable");

        store.Versions(history).Should().ContainSingle();

        keeper.Look([other]);
        keeper.Flush();
        keeper.Failure.Should().Be("history unavailable", "another disk's success does not clear a failed snapshot");
        MediaActions.HistoryState(other)?["failure"].Should().BeNull();

        failing = null;
        JsonObject retry = MediaActions.HistoryRequest([drive], new JsonObject { ["id"] = drive.Id, ["retry"] = true });
        retry.Int("retrying").Should().Be(1);
        keeper.Flush();
        keeper.Failure.Should().BeNull();
        MediaActions.HistoryState(drive)?["failure"].Should().BeNull();
        List<HistoryVersion> versions = store.Versions(history);
        versions.Select(version => version.Why).Should().Equal("checkpoint", "inserted");
        store.Read(versions[0]).Image.ToArray().Should().Equal(snapshot);

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        store.Versions(history).Should().HaveCount(2, "a successfully kept version is not taken twice");
        keeper.Finish(TimeSpan.FromSeconds(10)).Should().BeTrue();
    }

    /// <summary>
    ///  A failed snapshot of a disk that leaves its drive is retained and retried by the next look even when the drive
    ///  is empty; clearing that history instead cancels a failed snapshot rather than repopulating it.
    /// </summary>
    [TestMethod]
    public void AFailedDroppedSnapshotSurvivesUntilRetryOrClear()
    {
        (Apple2Disk35Drive drive, _) = Drive("dropped.po");
        bool failing = false;
        MediaHistory store = new(Path.Join(s_root, $"dropped-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (failing) { throw new IOException("history unavailable"); }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 1, 0x43);
        byte[] snapshot = medium.Snapshot().Image.ToArray();
        failing = true;
        keeper.Dropping(drive, medium, "dropped.po", "discarded");
        keeper.Flush();
        keeper.Failure.Should().Be("history unavailable");
        drive.Unmount();

        failing = false;
        keeper.Look([drive]);
        keeper.Flush();
        List<HistoryVersion> versions = store.Versions(history);
        versions.Select(version => version.Why).Should().Equal("discarded", "inserted");
        store.Read(versions[0]).Image.ToArray().Should().Equal(snapshot);

        // A failed snapshot that is explicitly cleared must not come back on the next look.
        drive.Mount(medium, "dropped.po", "PO");
        Write(drive, block: 2, 0x44);
        failing = true;
        keeper.Dropping(drive, medium, "dropped.po", "discarded");
        keeper.Flush();
        keeper.Failure.Should().Be("history unavailable");
        MediaActions.Device(drive, "clearHistory", Speaking())?.String("outcome").Should().Be("cleared");
        failing = false;
        keeper.Look([drive]);
        keeper.Flush();
        store.Versions(history).Should().BeEmpty("the cleared failed snapshot was cancelled");
    }

    /// <summary>
    ///  A newer snapshot queued while an older one fails waits for that older retry, so it cannot displace the newer
    ///  version in the history's order.
    /// </summary>
    [TestMethod]
    public void ANewerSnapshotWaitsForAnEarlierFailedSnapshot()
    {
        (Apple2Disk35Drive drive, _) = Drive("ordered.po");
        string? failing = null;
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        using ManualResetEventSlim retryEntered = new();
        using ManualResetEventSlim retryRelease = new();
        int publishes = 0;
        MediaHistory store = new(Path.Join(s_root, $"ordered-{Guid.NewGuid():N}"))
        {
            ChunkStaged = temporary =>
            {
                if (failing is null || !Path.GetFileName(temporary).StartsWith(failing + ".", StringComparison.Ordinal))
                {
                    return;
                }

                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("history barrier timed out"); }
                throw new IOException("history unavailable");
            },
            BeforePublish = (_, why) =>
            {
                if (why != "checkpoint" || Interlocked.Increment(ref publishes) != 2)
                {
                    return;
                }

                retryEntered.Set();
                if (!retryRelease.Wait(TimeSpan.FromSeconds(15)))
                {
                    throw new IOException("history retry barrier timed out");
                }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");

        Write(drive, block: 0, 0x42);
        byte[] older = medium.Snapshot().Image.ToArray();
        failing = Convert.ToHexStringLower(SHA256.HashData(older.AsSpan(0, MediaHistory.ChunkSize)));
        keeper.Look([drive], why: "checkpoint");
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            Write(drive, block: 1, 0x43);
            byte[] newer = medium.Snapshot().Image.ToArray();
            keeper.Look([drive], why: "checkpoint");
            release.Set();
            keeper.Flush();
            store.Versions(history).Should().ContainSingle("the newer snapshot waits for the failed one");

            failing = null;
            keeper.Retry().Should().Be(1);
            retryEntered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            Write(drive, block: 2, 0x44);
            byte[] newest = medium.Snapshot().Image.ToArray();
            keeper.Look([drive], why: "checkpoint");
            retryRelease.Set();
            keeper.Flush();
            List<HistoryVersion> versions = store.Versions(history);
            versions.Select(version => version.Why).Should().Equal("checkpoint", "checkpoint", "checkpoint", "inserted");
            store.Read(versions[0]).Image.ToArray().Should().Equal(newest);
            store.Read(versions[1]).Image.ToArray().Should().Equal(newer);
            store.Read(versions[2]).Image.ToArray().Should().Equal(older);
        }
        finally
        {
            release.Set();
            retryRelease.Set();
        }
    }

    /// <summary>
    ///  A clear coordinates with a writer publishing before or after it: neither a missing cleanup nor a late manifest
    ///  can fail the keeper or repopulate the cleared history.
    /// </summary>
    /// <param name="afterPublish">Whether to pause after publishing rather than before it.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ClearRacesAPublishingHistoryWriter(bool afterPublish)
    {
        (Apple2Disk35Drive drive, _) = Drive("clear-race.po");
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        MediaHistory store = new(Path.Join(s_root, $"clear-race-{Guid.NewGuid():N}"))
        {
            BeforePublish = (_, why) =>
            {
                if (afterPublish || why != "checkpoint") { return; }
                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("clear barrier timed out"); }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            Added = version =>
            {
                if (!afterPublish || version?.Why != "checkpoint") { return; }
                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("clear barrier timed out"); }
            },
        };

        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        Write(drive, block: 0, 0x42);
        keeper.Look([drive], why: "checkpoint");
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            MediaActions.Device(drive, "clearHistory", Speaking())?.String("outcome").Should().Be("cleared");
        }
        finally
        {
            release.Set();
        }

        keeper.Flush();
        keeper.Failure.Should().BeNull("cleanup of a manifest the clear already removed is idempotent");
        store.Versions(history).Should().BeEmpty("a late publication cannot repopulate a cleared history");
    }

    /// <summary>
    ///  Clear during publication cancels cleanup even when metadata fails after the manifest was written but before
    ///  Add could return its id.
    /// </summary>
    [TestMethod]
    public void ClearDuringPublicationRemovesAManifestWhoseMetadataFails()
    {
        (Apple2Disk35Drive drive, _) = Drive("clear-metadata.po");
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        bool failing = false;
        bool metadataFailed = false;
        MediaHistory store = new(Path.Join(s_root, $"clear-metadata-{Guid.NewGuid():N}"))
        {
            BeforePublish = (_, why) =>
            {
                if (!failing || why != "checkpoint") { return; }
                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15))) { throw new IOException("clear barrier timed out"); }
            },
            MetadataWriting = _ =>
            {
                if (failing)
                {
                    metadataFailed = true;
                    throw new IOException("metadata unavailable");
                }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        File.Delete(Path.Join(store.Root, "Media", $"{history:N}", "medium.json"));
        Write(drive, block: 0, 0x42);
        failing = true;
        keeper.Look([drive], why: "checkpoint");
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            MediaActions.Device(drive, "clearHistory", Speaking())?.String("outcome").Should().Be("cleared");
        }
        finally
        {
            release.Set();
        }

        keeper.Flush();
        metadataFailed.Should().BeTrue("the manifest was published before metadata failed");
        keeper.Failure.Should().BeNull("the clear cancels the failed snapshot");
        store.Versions(history).Should().BeEmpty("the manifest published before metadata failed is also removed");
    }

    /// <summary>
    ///  A cancelled keeper that deduplicates a manifest another host published after clear must not delete that host's
    ///  version as its own.
    /// </summary>
    [TestMethod]
    public void CancelledDedupKeepsAnotherHostsPostClearVersion()
    {
        (Apple2Disk35Drive drive, _) = Drive("clear-dedup.po");
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        bool pause = false;
        MediaHistory store = new(Path.Join(s_root, $"clear-dedup-{Guid.NewGuid():N}"))
        {
            BeforeLookup = (_, why) =>
            {
                if (!pause || why != "checkpoint") { return; }
                entered.Set();
                if (!release.Wait(TimeSpan.FromSeconds(15)))
                {
                    throw new IOException("clear lookup barrier timed out");
                }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 0, 0x42);
        MediumSnapshot snapshot = medium.Snapshot();
        pause = true;
        keeper.Look([drive], why: "checkpoint");
        HistoryVersion? other = null;
        try
        {
            entered.Wait(TimeSpan.FromSeconds(15)).Should().BeTrue();
            MediaActions.Device(drive, "clearHistory", Speaking())?.String("outcome").Should().Be("cleared");
            other = new MediaHistory(store.Root).Add(history, medium.GetType().Name, snapshot, "checkpoint");
            other.Should().NotBeNull("the other host published after clear");
        }
        finally
        {
            release.Set();
        }

        keeper.Flush();
        keeper.Failure.Should().BeNull();
        store.Versions(history).Select(version => version.Id).Should().Equal(other?.Id);
        store.Read(other ?? throw new InvalidOperationException("No other host version.")).Image.ToArray().Should().Equal(snapshot.Image.ToArray());
    }

    /// <summary>
    ///  Save As starts a new history even while the old history has a failed snapshot; the new history publishes and
    ///  its drive-scoped retry has nothing old to retry.
    /// </summary>
    [TestMethod]
    public void SaveAsPublishesANewHistoryWhileTheOldOneFails()
    {
        (Apple2Disk35Drive drive, _) = Drive("save-as-retry.po");
        Guid old = Guid.Empty;
        bool failing = false;
        MediaHistory store = new(Path.Join(s_root, $"save-as-retry-{Guid.NewGuid():N}"))
        {
            BeforePublish = (history, why) =>
            {
                if (failing && history == old && why == "checkpoint")
                {
                    throw new IOException("old history unavailable");
                }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        old = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        Write(drive, block: 0, 0x42);
        failing = true;
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Be("old history unavailable");

        string copy = Path.Join(s_root, $"save-as-retry-{Guid.NewGuid():N}.po");
        JsonObject save = Speaking();
        save["path"] = copy;
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        keeper.Flush();

        Guid newer = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        newer.Should().NotBe(old);
        store.Versions(newer).Select(version => version.Why).Should().Equal("saved");
        MediaActions.History(drive, []).Array("versions").Should().ContainSingle();
        MediaActions.HistoryRequest([drive], new JsonObject { ["id"] = drive.Id, ["retry"] = true })
            .Int("retrying").Should().Be(0, "retry is scoped to the drive's new history");

        keeper.Failure.Should().Be("old history unavailable");
    }

    /// <summary>
    ///  A retry that finds the manifest already published still completes its missing medium.json metadata.
    /// </summary>
    [TestMethod]
    public void AMatchingManifestRetryRepairsMissingMetadata()
    {
        (Apple2Disk35Drive drive, string image) = Drive("metadata.po");
        bool failing = true;
        MediaHistory store = new(Path.Join(s_root, $"metadata-{Guid.NewGuid():N}"))
        {
            MetadataWriting = _ =>
            {
                if (failing) { throw new IOException("metadata unavailable"); }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Guid history = Guid.ParseExact(MediaActions.HistoryState(drive)?.String("id") ?? "", "N");
        keeper.Failure.Should().Be("metadata unavailable");
        store.Versions(history).Should().ContainSingle("the manifest was published before metadata failed");
        store.Find(image).Should().BeNull();

        failing = false;
        keeper.Retry().Should().Be(1);
        keeper.Flush();
        keeper.Failure.Should().BeNull();
        store.Find(image).Should().Be(history);
        store.Versions(history).Should().ContainSingle("the matching manifest is not duplicated");
    }

    /// <summary>
    ///  A running disk's history: kept as it went in and at each checkpoint that changed it, compared by block,
    ///  restored to any version with the disk it replaces kept for Undo, pinned, labelled and deleted.
    /// </summary>
    [TestMethod]
    public void ARunningDiskRestoresToAnyVersion()
    {
        (Apple2Disk35Drive drive, string image) = Drive("running.po");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([drive]);
        Write(drive, block: 7, 0x42);
        keeper.Look([drive], why: "checkpoint");
        Write(drive, block: 8, 0x43);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        JsonArray versions = MediaActions.History(drive, []).Array("versions") ?? [];
        versions.Select(version => version.String("why")).Should().Equal("checkpoint", "checkpoint", "inserted");
        versions[0]?["differences"]?.String("summary").Should().Be("block 8");
        versions[1]?["differences"]?.String("summary").Should().Be("block 7");
        string inserted = versions[2].String("id") ?? "";
        string first = versions[1].String("id") ?? "";
        string second = versions[0].String("id") ?? "";

        JsonObject compare = MediaActions.History(drive, new JsonObject
        {
            ["compare"] = new JsonObject
            {
                ["version"] = second, ["with"] = "previous"
            }
        });

        compare.String("text").Should().Contain("Block 8").And.NotContain("Block 7");
        JsonObject withDisk = MediaActions.History(drive, new JsonObject
        {
            ["compare"] = new JsonObject
            {
                ["version"] = inserted, ["with"] = "disk"
            }
        });

        withDisk.Object("differences")?.String("summary").Should().Be("blocks 7-8");

        // Restored to the first checkpoint, the disk is changed against its image, and Undo puts back the one it replaced.
        IMedium before = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        JsonObject restored = MediaActions.Device(drive, "restoreVersion", Args(first)) ?? throw new InvalidOperationException("No answer.");
        restored.String("outcome").Should().Be("restored");
        Block(drive, 7).Should().AllBeEquivalentTo((byte)0x42);
        Block(drive, 8).Should().NotBeEquivalentTo(Enumerable.Repeat((byte)0x43, 512));
        drive.Media?.Changed.Should().BeTrue();
        JsonObject undo = Speaking();
        undo["medium"] = restored.String("undo");
        MediaActions.Device(drive, "undo", undo)?.String("outcome").Should().Be("undone");
        drive.Medium.Should().BeSameAs(before);

        // The version as it went in is the image, so restoring it leaves the disk the same as its image.
        JsonObject discard = Speaking();
        discard["version"] = inserted;
        MediaActions.Device(drive, "restoreVersion", discard);
        drive.Media?.Changed.Should().BeFalse();
        Block(drive, 7).Should().Equal(File.ReadAllBytes(image).AsSpan(7 * 512, 512).ToArray());

        JsonObject pin = Args(first);
        pin["pinned"] = true;
        pin["label"] = "before FORMAT";
        MediaActions.Device(drive, "pinVersion", pin)?["version"]?.String("label").Should().Be("before FORMAT");
        MediaActions.Device(drive, "deleteVersion", Args(second))?.String("outcome").Should().Be("deleted");
        MediaActions.History(drive, []).Array("versions")?.Select(version => version.String("id")).Should().NotContain(second);
        MediaActions.History(drive, []).Array("versions")?.Single(version => version.String("id") == first).Bool("pinned").Should().BeTrue();
    }

    /// <summary>
    ///  A restore that meets a damaged chunk fails with a message that says so, before the drive's disk is touched; and
    ///  the delete request takes that version, and one whose manifest cannot be read at all, each on its own.
    /// </summary>
    [TestMethod]
    public void ADamagedVersionFailsToRestoreAndIsDeletedOnItsOwn()
    {
        // The image's bytes follow its name's length, which no other test's drive has, so the chunk damaged below is
        // named by no other test's version in this run's local data.
        (Apple2Disk35Drive drive, _) = Drive("a-damaged-version.po");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([drive]);
        Write(drive, block: 7, 0x42);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        JsonObject listed = MediaActions.History(drive, []);
        Guid history = Guid.ParseExact(listed.String("history") ?? "", "N");
        JsonArray versions = listed.Array("versions") ?? [];
        string checkpoint = versions[0].String("id") ?? "";
        string inserted = versions[1].String("id") ?? "";

        // The chunk that holds block 7 as it went in, which only the inserted version names, with one byte changed.
        MediaHistory store = new();
        string hash = store.Version(history, inserted).Chunks[7 * 512 / MediaHistory.ChunkSize];
        string chunk = Path.Join(store.Root, "Chunks", hash[..2], hash);
        byte[] damaged = File.ReadAllBytes(chunk);
        damaged[0] ^= 0x01;
        File.WriteAllBytes(chunk, damaged);

        IMedium before = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Action restore = () => MediaActions.Device(drive, "restoreVersion", Args(inserted));
        restore.Should().Throw<InvalidDataException>().WithMessage("1 of the * parts of this version are gone from the history or damaged*");
        drive.Medium.Should().BeSameAs(before);
        Block(drive, 7).Should().AllBeEquivalentTo((byte)0x42);

        // The checkpoint's manifest torn, it is listed as unreadable, and deleted through the request as any version is.
        File.WriteAllText(Path.Join(store.Root, "Media", $"{history:N}", checkpoint + ".json"), "{\"id\": ");
        listed = MediaActions.History(drive, []);
        listed.Array("unreadable")?.Select(entry => entry?.GetValue<string>()).Should().ContainSingle().Which.Should().StartWith(checkpoint);
        JsonObject damagedVersion = (listed.Array("damaged") ?? []).OfType<JsonObject>().Should().ContainSingle().Which;
        damagedVersion.String("id").Should().Be(checkpoint);
        damagedVersion.String("reason").Should().NotBeNullOrEmpty();
        When(damagedVersion).Should().BeCloseTo(When(versions[0]), TimeSpan.FromMilliseconds(1), "its time is the one its id was made for, to the millisecond");
        MediaActions.Device(drive, "deleteVersion", Args(checkpoint))?.String("outcome").Should().Be("deleted");
        MediaActions.Device(drive, "deleteVersion", Args(inserted))?.String("outcome").Should().Be("deleted");
        listed = MediaActions.History(drive, []);
        listed.Array("unreadable").Should().BeEmpty();
        listed.Array("versions").Should().BeEmpty();
    }

    /// <summary>
    ///  Slot 7's running disk has a history as any drive's: a version restores to it while the machine runs, which the
    ///  machine then reads, and Undo puts back the disk it replaced.
    /// </summary>
    [TestMethod]
    public void ABlockControllerDiskRestoresToAVersionAndUndoes()
    {
        byte[] bytes = new byte[280 * 512];
        new Random(17).NextBytes(bytes);
        string image = Path.Join(s_root, $"controller-{Guid.NewGuid():N}.po");
        File.WriteAllBytes(image, bytes);
        Apple2Machine machine = Apple2Loader.Load(Apple2Model.IIeEnhanced, s_roms.Value, image);
        RetrocoreBlockController storage = machine.BlockController ?? throw new InvalidOperationException("Slot 7 is empty.");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([storage]);
        machine.Run(1000);
        WriteThroughPort(machine, block: 4, 0x44);
        keeper.Look([storage], why: "checkpoint");
        WriteThroughPort(machine, block: 4, 0x45);
        keeper.Look([storage], why: "checkpoint");
        keeper.Flush();

        JsonArray versions = MediaActions.History(storage, []).Array("versions") ?? [];
        versions.Select(version => version.String("why")).Should().Equal("checkpoint", "checkpoint", "inserted");
        string first = versions[1].String("id") ?? "";

        IMedium before = storage.Medium ?? throw new InvalidOperationException("Slot 7 is empty.");
        int generation = storage.MountGeneration;
        JsonObject restored = MediaActions.Device(storage, "restoreVersion", Args(first)) ?? throw new InvalidOperationException("No answer.");
        restored.String("outcome").Should().Be("restored");
        storage.MountGeneration.Should().NotBe(generation, "the version goes in as a new mount");
        storage.Media?.Changed.Should().BeTrue();
        ReadThroughPort(machine, block: 4).Should().AllBeEquivalentTo((byte)0x44, "the machine reads the version restored");

        JsonObject undo = Speaking();
        undo["medium"] = restored.String("undo");
        MediaActions.Device(storage, "undo", undo)?.String("outcome").Should().Be("undone");
        storage.Medium.Should().BeSameAs(before);
        ReadThroughPort(machine, block: 4).Should().AllBeEquivalentTo((byte)0x45);
    }

    // Writes a block of one byte through slot 7's port, as its driver does for drive 1.
    private static void WriteThroughPort(Apple2Machine machine, ushort block, byte value)
    {
        for (int i = 0; i < 512; i++) { machine.Bus.SetRam(auxiliary: false, (ushort)(0x2000 + i), value); }
        Port(machine, command: 2, block).Should().Be(0);
    }

    // Reads a block through slot 7's port to $2000.
    private static byte[] ReadThroughPort(Apple2Machine machine, ushort block)
    {
        Port(machine, command: 1, block).Should().Be(0);
        return [.. Enumerable.Range(0, 512).Select(i => machine.Bus.Peek((ushort)(0x2000 + i)))];
    }

    private static byte Port(Apple2Machine machine, byte command, ushort block)
    {
        machine.Bus.SetRam(auxiliary: false, address: 0x42, command);
        machine.Bus.SetRam(auxiliary: false, address: 0x43, value: 0x70);
        machine.Bus.SetRam(auxiliary: false, address: 0x44, value: 0x00);
        machine.Bus.SetRam(auxiliary: false, address: 0x45, value: 0x20);
        machine.Bus.SetRam(auxiliary: false, address: 0x46, value: (byte)block);
        machine.Bus.SetRam(auxiliary: false, address: 0x47, value: (byte)(block >> 8));
        return machine.Bus.Read(0xC0F0);
    }

    /// <summary>
    ///  A version saves as another image, and Restore to Image writes it over the disk's own, as a save does, leaving
    ///  the disk changed against it; Save As starts a fresh history.
    /// </summary>
    [TestMethod]
    public void AVersionSavesAsAnImageAndRestoresToTheImage()
    {
        (Apple2Disk35Drive drive, string image) = Drive("toimage.po");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([drive]);
        Write(drive, block: 3, 0x55);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        string checkpoint = (MediaActions.History(drive, []).Array("versions") ?? [])[0].String("id") ?? "";
        string history = MediaActions.HistoryState(drive)?.String("id") ?? "";

        string copy = Path.Join(s_root, $"copy-{Guid.NewGuid():N}.po");
        JsonObject saveAs = Args(checkpoint);
        saveAs["path"] = copy;
        MediaActions.Device(drive, "saveVersion", saveAs)?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(copy).AsSpan(3 * 512, 512).ToArray().Should().AllBeEquivalentTo((byte)0x55);
        MediaActions.HistoryState(drive)?.String("id").Should().Be(history, "writing a version elsewhere leaves the disk's history");

        // Back to the image as it went in, then the checkpoint over the image: the disk is changed against the file.
        MediaActions.Device(drive, "revert", Speaking(), Machine(drive));
        MediaActions.Device(drive, "saveVersion", Args(checkpoint))?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(image).AsSpan(3 * 512, 512).ToArray().Should().AllBeEquivalentTo((byte)0x55);
        drive.Media?.Changed.Should().BeTrue("the disk is the image as it was, not the version written over it");
        keeper.Flush();
        JsonObject written = (MediaActions.History(drive, []).Array("versions") ?? [])[0]?.AsObject() ?? [];
        written.String("why").Should().Be("saved", "the version written over the image is the one the image now matches");
        written.Object("image")?.String("sha256").Should().Be(Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(image))));

        // Save As makes the disk another image's, with its own history.
        string other = Path.Join(s_root, $"other-{Guid.NewGuid():N}.po");
        JsonObject save = Speaking();
        save["path"] = other;
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        keeper.Flush();
        MediaActions.HistoryState(drive)?.String("id").Should().NotBe(history);
        (MediaActions.History(drive, []).Array("versions") ?? []).Select(version => version.String("why")).Should().Equal("saved");
    }

    /// <summary>
    ///  A disk changed while its history was off, then turned on, is kept in the history before a restore drops it.
    /// </summary>
    [TestMethod]
    public void ADiskChangedWhileItsHistoryWasOffIsKeptBeforeARestore()
    {
        (Apple2Disk35Drive drive, _) = Drive("offon.po");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([drive]);
        keeper.Flush();
        string inserted = (MediaActions.History(drive, []).Array("versions") ?? [])[0].String("id") ?? "";

        JsonObject off = Speaking();
        off["enabled"] = false;
        MediaActions.Device(drive, "history", off);
        Write(drive, block: 9, 0x77);
        keeper.Look([drive], why: "checkpoint");
        JsonObject on = Speaking();
        on["enabled"] = true;
        MediaActions.Device(drive, "history", on);

        MediaActions.Device(drive, "restoreVersion", Args(inserted))?.String("outcome").Should().Be("restored");
        keeper.Flush();
        (MediaActions.History(drive, []).Array("versions") ?? []).Select(version => version.String("why"))
            .Should().Equal(["restored", "inserted"], "the changed disk the restore dropped is in the history");
    }

    /// <summary>
    ///  After a disk's history is cleared, it is kept again at the next checkpoint, as a checkpoint: it went in only once.
    /// </summary>
    [TestMethod]
    public void AClearedDiskIsKeptAgainAsACheckpoint()
    {
        (Apple2Disk35Drive drive, _) = Drive("cleared.po");
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe");
        keeper.Look([drive]);
        keeper.Flush();
        MediaActions.Device(drive, "clearHistory", Speaking())?.Int("cleared").Should().Be(1);

        keeper.Look([drive]);
        keeper.Flush();
        MediaActions.History(drive, []).Array("versions").Should().BeEmpty("a look keeps only a disk seen for the first time");

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        (MediaActions.History(drive, []).Array("versions") ?? []).Select(version => version.String("why")).Should().Equal("checkpoint");
    }

    /// <summary>
    ///  With its history off, a disk keeps no versions, while the journal still keeps it and a save still keeps one
    ///  backup.
    /// </summary>
    [TestMethod]
    public void HistoryOffStillJournalsAndBacksUp()
    {
        (Apple2Disk35Drive drive, _) = Drive("off.po");
        string id = $"test-{Guid.NewGuid():N}";
        using HistoryKeeper keeper = new(id, "Apple IIe");
        keeper.Look([drive]);
        keeper.Flush();
        JsonObject off = Speaking();
        off["enabled"] = false;
        off["clear"] = true;
        MediaActions.Device(drive, "history", off)?.Bool("enabled").Should().BeFalse();
        MediaActions.HistoryState(drive)?.Bool("own").Should().BeFalse();

        Write(drive, block: 2, 0x66);
        RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");
        List<JournalDisk> disks = MediaActions.Journal([drive], journal);
        keeper.Look([drive], disks, "checkpoint");
        journal.Commit(disks, close: true);
        keeper.Flush();

        MediaActions.History(drive, []).Array("versions").Should().BeEmpty("the disk's history is off and was cleared");
        disks.Where(disk => disk.Snapshot is not null).Should().ContainSingle("the journal still keeps the changed disk");
        MediaActions.Device(drive, "save", Speaking())?.String("backup").Should().NotBeNull("a save still keeps one backup");
    }

    /// <summary>
    ///  A disk restores to any version while its machine is off: the off machine lists the history the running machine
    ///  kept, restores a version into the kept disk, which the journal then keeps, and restores the image's own version
    ///  as the image, adding no version of its own.
    /// </summary>
    [TestMethod]
    public void AnOffMachineRestoresToAnyVersion()
    {
        string id = $"test-{Guid.NewGuid():N}";
        FloppyDisk blank = new();
        foreach (int number in Enumerable.Range(1, 10))
        {
            blank.Add(0, 0, new FloppySector(0, 0, (byte)number, new byte[256], doubleDensity: false));
        }

        string image = Path.Join(s_root, $"off-{Guid.NewGuid():N}.dmk");
        File.WriteAllBytes(image, DmkFormat.Write(blank));
        JsonObject configuration = new()
        {
            ["machine"] = "trs80-model1", ["disks"] = new JsonArray(image), ["recoveryId"] = id
        };

        using (Trs80DebugTarget running = Trs80DebugTarget.Launch((JsonObject)configuration.DeepClone()))
        using (HistoryKeeper keeper = new(id, "TRS-80 Model I"))
        {
            keeper.Look(running.Devices);
            FloppyDisk disk = running.Machine.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
            disk.Write(disk.Track(0, 0)[4], [.. Enumerable.Repeat((byte)0x42, 256)], 0xFB);
            keeper.Look(running.Devices, why: "checkpoint");
            keeper.Flush();
        }

        JsonObject listed = OffMachine.History(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(), ["arguments"] = new JsonObject
            {
                ["id"] = "disk0"
            }
        });

        JsonArray versions = listed.Array("versions") ?? [];
        versions.Select(version => version.String("why")).Should().Equal("checkpoint", "inserted");
        versions[0]?["differences"]?.String("summary").Should().Be("track 0");
        string checkpoint = versions[0].String("id") ?? "";
        string inserted = versions[1].String("id") ?? "";

        JsonObject restored = OffMachine.Change(Change(configuration, "restoreVersion", checkpoint));
        restored.String("outcome").Should().Be("restored");
        JsonObject media = Device(OffMachine.Describe(new JsonObject
        {
            ["configuration"] = configuration.DeepClone()
        }), "disk0").Object("media") ?? [];

        media.Bool("changed").Should().BeTrue("the journal keeps the restored disk");
        media.Bool("kept").Should().BeTrue();

        // Over the changed kept disk, which the off machine keeps no version of, a restore asks first, as an eject does.
        JsonObject asked = OffMachine.Change(Change(configuration, "restoreVersion", inserted));
        asked.String("outcome").Should().Be("changed");
        JsonObject over = Change(configuration, "restoreVersion", inserted);
        JsonObject discard = new()
        {
            ["device"] = "disk0",
            ["generation"] = asked.Int("generation"),
        };

        over.Object("arguments")?.Add("discards", new JsonArray(discard));
        OffMachine.Change(over).String("outcome").Should().Be("restored");
        media = Device(OffMachine.Describe(new JsonObject
        {
            ["configuration"] = configuration.DeepClone()
        }), "disk0").Object("media") ?? [];

        media.Bool("changed").Should().BeFalse("the version as it went in is the image");

        OffMachine.History(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(), ["arguments"] = new JsonObject
            {
                ["id"] = "disk0"
            }
        })
            .Array("versions").Should().HaveCount(2, "the off machine never adds to the history");
    }

    /// <summary>
    ///  Built disks: a <c>dos</c> launch whose program writes its disk, stops, and launches again runs the new build,
    ///  and the last run's disk is in the history as <c>rebuilt</c>, which the console and <c>retro/rebuilt</c> say.
    /// </summary>
    [TestMethod]
    public void ALaunchRebuildsADiskTheLastRunChangedAndKeepsTheOld()
    {
        // Through DOS 3.3's RWTS, the program writes its own first page to track 32, sector 0, then marks $0300.
        byte[] writes =
        [
            0x20, 0xE3, 0x03,       // jsr $03E3, RWTS's IOB in A (high) and Y (low)
            0x84, 0x06,             // sty $06
            0x85, 0x07,             // sta $07
            0xA0, 0x03,             // ldy #3
            0xA9, 0x00,             // lda #0
            0x91, 0x06,             // sta ($06),y, any volume
            0xC8,                   // iny
            0xA9, 0x20,             // lda #32
            0x91, 0x06,             // sta ($06),y, track 32
            0xC8,                   // iny
            0xA9, 0x00,             // lda #0
            0x91, 0x06,             // sta ($06),y, sector 0
            0xA0, 0x08,             // ldy #8
            0x91, 0x06,             // sta ($06),y, the buffer at $6000
            0xC8,                   // iny
            0xA9, 0x60,             // lda #$60
            0x91, 0x06,             // sta ($06),y
            0xA0, 0x0C,             // ldy #12
            0xA9, 0x02,             // lda #2
            0x91, 0x06,             // sta ($06),y, write
            0x20, 0xE3, 0x03,       // jsr $03E3
            0x20, 0xD9, 0x03,       // jsr $03D9, RWTS
            0xA9, 0xA5,             // lda #$A5
            0x8D, 0x00, 0x03,       // sta $0300, written
            0x4C, 0x31, 0x60        // jmp $6031, waiting
        ];

        string folder = Path.Join(s_root, $"built-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string program = Path.Join(folder, "game.bin");
        File.WriteAllBytes(program, writes);
        string id = $"test-{Guid.NewGuid():N}";
        JsonObject configuration = new()
        {
            ["machine"] = "apple2",
            ["model"] = "iie-enhanced",
            ["sdkRoms"] = s_inputs,
            ["controllers"] = false,
            ["sound"] = "off",
            ["speed"] = "max",
            ["dos"] = "3.3",
            ["program"] = program,
            ["loadAddress"] = 0x6000,
            ["stopOnEntry"] = false,
            ["recoveryId"] = id,
        };

        Guid history;
        using (DapTestClient client = new())
        {
            client.Request("initialize", Speaking());
            client.Request("launch", (JsonObject)configuration.DeepClone());

            // A built disk goes in locked, so the program writes it once the person unlocks it.
            JsonObject unlock = Speaking();
            unlock["id"] = "disk1";
            unlock["action"] = "writeProtect";
            unlock["writeProtected"] = false;
            client.Request("retro/device", unlock);
            client.Request("configurationDone", []);
            Wait(client, 0x0300, [0xA5], "the program wrote its disk");
            JsonObject media = Device(client.Request("retro/devices", []), "disk1").Object("media") ?? [];
            media.Object("source")?.String("kind").Should().Be("built");
            media.Bool("changed").Should().BeTrue("the program wrote its disk: " + media.ToJsonString());
            history = Guid.Parse(media.Object("history")?.String("id") ?? "");
            client.Request("disconnect", []);
        }

        MediaHistory store = new();
        store.Versions(history).Select(version => version.Why).Should().Equal("stopped", "built");
        HistoryVersion changed = store.Versions(history)[0];

        // The next build waits at its own first address, so it writes nothing.
        File.WriteAllBytes(program, [0x4C, 0x00, 0x60]);
        using (DapTestClient client = new())
        {
            client.Request("initialize", Speaking());
            client.Request("launch", (JsonObject)configuration.DeepClone());
            client.Request("configurationDone", []);

            // The console says it, and then the client is told, for its notice.
            string said = "";
            while (!said.Contains("has a fresh build", StringComparison.Ordinal))
            {
                said = client.Event("output").String("output") ?? "";
            }

            said.Should().Be("Drive 1 has a fresh build of game.bin. The last run's disk had changes; it is in History.\n");
            JsonObject rebuilt = client.Event("retro/rebuilt");
            rebuilt.String("id").Should().Be("disk1");
            rebuilt.String("built").Should().Be("game.bin");
            rebuilt.String("source").Should().Be(program);
            rebuilt.String("history").Should().Be($"{history:N}");

            Wait(client, 0x6000, [0x4C, 0x00, 0x60], "the machine runs the new build");
            JsonObject media = Device(client.Request("retro/devices", []), "disk1").Object("media") ?? [];
            media.Bool("changed").Should().BeFalse("the drive has the fresh build");

            // Save Disk As... writes the last run's disk as an image, with what its program wrote on track 32.
            string saved = Path.Join(folder, "game.dsk");
            JsonObject saveAs = Args(rebuilt.String("version") ?? "");
            saveAs["id"] = "disk1";
            saveAs["action"] = "saveVersion";
            saveAs["path"] = saved;
            JsonObject answer = client.Request("retro/device", saveAs);
            answer.String("outcome").Should().Be("saved", answer.ToJsonString());
            File.ReadAllBytes(saved).AsSpan(32 * 16 * 256, writes.Length).ToArray().Should().Equal(writes);
            Device(answer, "disk1").Object("media")?.Bool("changed").Should().BeFalse("saving a version elsewhere leaves the drive's disk");
            client.Request("disconnect", []);

            List<HistoryVersion> versions = store.Versions(history);
            versions.Select(version => version.Why).Should().Equal("built", "rebuilt", "stopped", "built");
            versions[1].Id.Should().Be(rebuilt.String("version"));
            versions[1].Chunks.Should().Equal(changed.Chunks, "the rebuilt version is the last run's disk");
            versions[0].Chunks.Should().NotEqual(versions[3].Chunks, "each build has its own program");
            store.Read(versions[1]).Image.ToArray().Should().Equal(store.Read(changed).Image.ToArray());
        }
    }

    /// <summary>
    ///  Only a disk the launch built keeps its drive's last run as <c>rebuilt</c>: a disk with no image put in later, in
    ///  a drive whose last run changed its disk, is kept as <c>built</c> alone.
    /// </summary>
    [TestMethod]
    public void OnlyALaunchsOwnBuildKeepsTheLastRunAsRebuilt()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];

        // The last run: a built disk, changed, as the session stopped.
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 1)), "built", "PO");
        using (HistoryKeeper last = new(id, "Apple IIe"))
        {
            last.LaunchBuilt((drive.Medium ?? throw new InvalidOperationException("The drive is empty.")));
            last.Look([drive]);
            Write(drive, block: 2, 0x77);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        MediaHistory store = new();
        store.Versions(history).Select(version => version.Why).Should().Equal("stopped", "built");

        // A disk with no image the person puts in is not the launch's build.
        using HistoryKeeper next = new(id, "Apple IIe");
        List<HistoryVersion> told = [];
        next.Rebuilt = (_, _, version) => told.Add(version);
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 2)), "put in later", "PO");
        next.Look([drive]);
        next.Flush();
        store.Versions(history).Select(version => version.Why).Should().Equal("built", "stopped", "built");
        told.Should().BeEmpty();

        // Another disk, changed and kept at a checkpoint, is now the drive's newest; a launch's own build after it keeps
        // that disk as rebuilt and says so.
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 3)), "built", "PO");
        Write(drive, block: 3, 0x78);
        next.Look([drive], why: "checkpoint");
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 4)), "built", "PO");
        next.LaunchBuilt((drive.Medium ?? throw new InvalidOperationException("The drive is empty.")));
        next.Look([drive]);
        next.Flush();
        store.Versions(history).Select(version => version.Why).Should().StartWith(["built", "rebuilt", "checkpoint"]);
        told.Should().ContainSingle().Which.Why.Should().Be("rebuilt");
    }

    /// <summary>
    ///  Versions list in the order they were taken: one taken in the newest's millisecond, or after the clock went back,
    ///  still sorts after it, as the last run's disk kept again as <c>rebuilt</c> and the fresh build after it do.
    /// </summary>
    [TestMethod]
    public void VersionsSortInTheOrderTakenWhenTheClockGoesBack()
    {
        DateTime now = new(2026, 12, 4, 12, 0, 0, DateTimeKind.Utc);
        MediaHistory store = Store(out _, () => now);
        Guid medium = Guid.NewGuid();
        HistoryVersion stopped = store.Add(medium, "test", Snapshot(Bytes(8192, 1)), "stopped") ?? throw new InvalidOperationException("Not added.");

        now -= TimeSpan.FromHours(1);
        HistoryVersion rebuilt = store.AddAgain(stopped, "rebuilt") ?? throw new InvalidOperationException("Not added.");
        HistoryVersion built = store.Add(medium, "test", Snapshot(Bytes(8192, 2)), "built") ?? throw new InvalidOperationException("Not added.");
        HistoryVersion again = store.Add(medium, "test", Snapshot(Bytes(8192, 3)), "checkpoint") ?? throw new InvalidOperationException("Not added.");

        store.Versions(medium).Select(version => version.Id).Should().Equal(again.Id, built.Id, rebuilt.Id, stopped.Id);
        rebuilt.Chunks.Should().Equal(stopped.Chunks);
        store.Read(rebuilt).Image.ToArray().Should().Equal(Bytes(8192, 1));
    }

    // Reads the machine's memory until it holds the bytes, as the program running there writes them.
    private static void Wait(DapTestClient client, int address, byte[] expected, string because)
    {
        JsonObject read = new()
        {
            ["memoryReference"] = $"0x{address:X4}",
            ["count"] = expected.Length,
        };

        System.Diagnostics.Stopwatch waiting = System.Diagnostics.Stopwatch.StartNew();
        byte[] bytes = [];
        while (waiting.Elapsed < TimeSpan.FromSeconds(60))
        {
            bytes = Convert.FromBase64String(client.Request("readMemory", (JsonObject)read.DeepClone()).String("data") ?? "");
            if (bytes.AsSpan().SequenceEqual(expected)) { return; }
            Thread.Sleep(50);
        }

        bytes.Should().Equal(expected, because);
    }

    private static JsonObject Change(JsonObject configuration, string action, string version) => new()
    {
        ["configuration"] = configuration.DeepClone(),
        ["request"] = "device",
        ["arguments"] = new JsonObject
        {
            ["id"] = "disk0",
            ["action"] = action,
            ["version"] = version,
            ["supportsRetrocoreMedia"] = 1,
        },
    };

    private static JsonObject Device(JsonObject machine, string id) =>
        (machine.Array("devices") ?? []).OfType<JsonObject>().First(device => device.String("id") == id);

    private static MediaHistory Store(out string root, Func<DateTime>? clock = null)
    {
        root = Path.Join(s_root, $"store-{Guid.NewGuid():N}");
        return new MediaHistory(root, clock);
    }

    private static List<string> Chunks(MediaHistory store) =>
        [.. Directory.EnumerateFiles(Path.Join(store.Root, "Chunks"), "*", SearchOption.AllDirectories)];

    private static MediumSnapshot Snapshot(byte[] bytes) => new("test", 0, WriteProtected: false, bytes);

    private static byte[] Bytes(int length, int seed)
    {
        byte[] bytes = new byte[length];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static JsonObject Args(string version)
    {
        JsonObject args = Speaking();
        args["version"] = version;
        return args;
    }

    // A 3.5 drive on a IIe with a block image in it, inserted as the debug host inserts one.
    private static (Apple2Disk35Drive Drive, string Image) Drive(string name)
    {
        byte[] bytes = Bytes(1600 * 512, name.Length);
        string image = Path.Join(s_root, $"{Path.GetFileNameWithoutExtension(name)}-{Guid.NewGuid():N}{Path.GetExtension(name)}");
        File.WriteAllBytes(image, bytes);
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        Apple2Loader.Insert(drive, image);
        return (drive, image);
    }

    // The machine's own action on the drive, as the debug host passes it: an insert reads the image.
    private static Action<string, JsonObject> Machine(Apple2Disk35Drive drive) => (action, args) =>
        Apple2Loader.Insert(drive, args.String("path") ?? throw new ArgumentException($"{action} needs a path."));

    private static void Write(Apple2Disk35Drive drive, uint block, byte value)
    {
        Disk35Disk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        disk.IsWriteProtected = false;
        byte[] bytes = new byte[512];
        bytes.AsSpan().Fill(value);
        disk.WriteBlock(block, bytes);
    }

    private static byte[] Block(Apple2Disk35Drive drive, uint block)
    {
        Disk35Disk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
        byte[] bytes = new byte[512];
        disk.ReadBlock(block, bytes);
        return bytes;
    }

    private static DateTime When(JsonNode? version) => DateTime.Parse(
        version.String("when") ?? "",
        System.Globalization.CultureInfo.InvariantCulture,
        System.Globalization.DateTimeStyles.RoundtripKind);

    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = 1 };
}
