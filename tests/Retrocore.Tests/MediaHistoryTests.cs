// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Floppy;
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
    ///  Independent chunks can flush together, but readers cannot see the version until both are in place.
    /// </summary>
    [TestMethod]
    public void AParallelCheckpointPublishesOnlyAfterItsChunks()
    {
        using CountdownEvent staged = new(2);
        using ManualResetEventSlim release = new();
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkWriteParallelism = 2,
            ChunkStaged = _ =>
            {
                staged.Signal();
                release.Wait();
            },
        };

        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(2 * MediaHistory.ChunkSize - 3, seed: 72);
        Task<HistoryVersion?> checkpoint = Task.Run(() => store.Add(medium, "Test", Snapshot(bytes), "checkpoint"));
        try
        {
            staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
            new MediaHistory(store.Root).Versions(medium).Should().BeEmpty();
        }
        finally
        {
            release.Set();
            checkpoint.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        }

        MediaHistory reopened = new(store.Root);
        HistoryVersion published = reopened.Versions(medium).Should().ContainSingle().Which;
        reopened.Read(published).Image.ToArray().Should().Equal(bytes);
    }

    /// <summary>
    ///  Every NTFS chunk stays private until the shared flush or its per-file fallback has completed.
    /// </summary>
    /// <param name="rejectDeviceFlush">Whether to force the normal device flush to fall back.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void NtfsChunksStayPrivateThroughTheFlushBoundary(bool rejectDeviceFlush)
    {
        string root = Path.Join(s_root, $"store-{Guid.NewGuid():N}");
        Directory.CreateDirectory(root);
        if (!NtfsChunkFlush.CanBatch([root])) { Assert.Inconclusive("The test store is not on a local NTFS drive."); }

        Guid medium = Guid.NewGuid();
        int deviceFlushes = 0;
        MediaHistory store = new(root)
        {
            NativeChunkFlush = syncDevice =>
            {
                if (!syncDevice) { return true; }
                Interlocked.Increment(ref deviceFlushes);
                Directory.EnumerateFiles(Path.Join(root, "Chunks"), "*", SearchOption.AllDirectories)
                    .Should().HaveCount(3).And.OnlyContain(path => path.EndsWith(".tmp", StringComparison.Ordinal));

                new MediaHistory(root).Versions(medium).Should().BeEmpty();
                return !rejectDeviceFlush;
            },
        };

        byte[] bytes = Bytes(3 * MediaHistory.ChunkSize - 3, seed: 72);
        store.Add(medium, "Test", Snapshot(bytes), "checkpoint");
        Volatile.Read(ref deviceFlushes).Should().Be(1);
        Chunks(store).Should().HaveCount(3).And.NotContain(path => path.EndsWith(".tmp", StringComparison.Ordinal));
        MediaHistory reopened = new(root);
        reopened.Read(reopened.Versions(medium).Should().ContainSingle().Which).Image.ToArray().Should().Equal(bytes);
    }

    /// <summary>
    ///  A returns after B as a genuinely new captured version; content dedup may compare only with B, not an older A.
    /// </summary>
    [TestMethod]
    public void AReturningSnapshotAfterBIsWrittenAsNewest()
    {
        Guid history = Guid.NewGuid();
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));
        MediumSnapshot a = Snapshot(Bytes(512, 1));
        MediumSnapshot b = Snapshot(Bytes(512, 2));
        DateTime at = new(2026, 5, 1, 0, 0, 0, DateTimeKind.Utc);
        store.Add(history, "test", a, "checkpoint", captured: at);
        store.Add(history, "test", b, "checkpoint", captured: at.AddMinutes(1));
        store.Add(history, "test", a, "checkpoint", captured: at.AddMinutes(2));

        HistoryVersion[] versions = store.Versions(history).ToArray();
        versions.Should().HaveCount(3);
        versions[0].Chunks.Should().Equal(versions[2].Chunks);
        versions[0].When.Should().Be(at.AddMinutes(2));
    }

    /// <summary>
    ///  A later snapshot equal to A is retained while an earlier B remains pending.
    /// </summary>
    [TestMethod]
    public void APendingEarlierWritePreventsContentDedup()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-pending-earlier-dedup.po");
        bool fail = false;
        int attempts = 0;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail))
            {
                Interlocked.Increment(ref attempts);
                throw new InvalidDataException("pending B");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        byte[] a = medium.Snapshot().Image.ToArray();
        byte[] originalBlock = Block(drive, 7);
        Write(drive, block: 7, 0x42);
        byte[] b = medium.Snapshot().Image.ToArray();
        Volatile.Write(ref fail, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("pending B");

        ((Disk35Disk)medium).WriteBlock(7, originalBlock);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        attempts.Should().BeGreaterThanOrEqualTo(2, "B fails both initially and when retried before C");
        keeper.Failure.Should().Contain("pending B");
        store.Versions(history).Should().HaveCount(2, "C is new while B is pending");
        store.Read(store.Versions(history)[0]).Image.ToArray().Should().Equal(a);

        Volatile.Write(ref fail, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        HistoryVersion[] chronological = store.Versions(history).AsEnumerable().Reverse().ToArray();
        chronological.Should().HaveCount(3);
        store.Read(chronological[0]).Image.ToArray().Should().Equal(a);
        store.Read(chronological[1]).Image.ToArray().Should().Equal(b);
        store.Read(chronological[2]).Image.ToArray().Should().Equal(a);
        store.Read(store.Versions(history)[0]).Image.ToArray().Should().Equal(a);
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
    ///  Two hosts, each with a store of its own on one folder, adding, pinning, thinning and clearing at once, leave
    ///  every version they listed readable whole. Every chunk is inside the grace window, so this races the manifests,
    ///  not the collection of chunks.
    /// </summary>
    [TestMethod]
    public void TwoHostsAddThinAndClearAtOnce()
    {
        _ = Store(out string root);
        Guid kept = Guid.NewGuid();
        Guid cleared = Guid.NewGuid();
        byte[] shared = Bytes(32 * 1024, seed: 30);

        // Both media share most chunks, so their versions are added and cleared over the same chunks.
        void Host(Guid medium, bool clears, int seed)
        {
            MediaHistory store = new(root);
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
    ///  A chunk a version shares with the store, deleted after the version touched it, as a thinning already under way
    ///  takes it, is written again as the version publishes, so the version reads back whole.
    /// </summary>
    [TestMethod]
    public void AChunkDeletedAfterItsTouchIsWrittenAgainAsTheVersionPublishes()
    {
        _ = Store(out string root);
        byte[] bytes = Bytes(2 * MediaHistory.ChunkSize, seed: 41);
        HistoryVersion first = new MediaHistory(root).Add(Guid.NewGuid(), "Test", Snapshot(bytes), "inserted") ?? throw new InvalidOperationException("No version.");
        string shared = Path.Join(root, "Chunks", first.Chunks[0][..2], first.Chunks[0]);

        // The second chunk is new, so it is written after the first, already there, is touched: delete the first then.
        byte[] changed = (byte[])bytes.Clone();
        changed[MediaHistory.ChunkSize] ^= 0xFF;
        int staged = 0;
        MediaHistory store = new(root)
        {
            ChunkStaged = _ =>
            {
                if (++staged == 1) { File.Delete(shared); }
            }
        };

        HistoryVersion version = store.Add(Guid.NewGuid(), "Test", Snapshot(changed), "inserted") ?? throw new InvalidOperationException("No version.");
        staged.Should().Be(2, "the new chunk, then the deleted one again under the lock");
        store.Missing(version).Should().Be(0);
        store.Read(version).Image.ToArray().Should().Equal(changed);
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
                ["version"] = second,
                ["with"] = "previous"
            }
        });

        compare.String("text").Should().Contain("Block 8").And.NotContain("Block 7");
        JsonObject withDisk = MediaActions.HistoryRequest(new JsonObject
        {
            ["id"] = drive.Id,
            ["compare"] = new JsonObject
            {
                ["version"] = inserted,
                ["with"] = "disk"
            }
        }, capture =>
        {
            capture([drive]);
            Write(drive, block: 9, 0x44);
        });

        withDisk.Object("differences")?.String("summary").Should().Be("blocks 7-8", "the comparison uses the disk as captured");

        // Restored to the first checkpoint, the disk is changed against its image, and Undo puts back the one it replaced.
        IMedium before = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        JsonObject restored = MediaActions.Device(drive, "restoreVersion", Args(first)) ?? throw new InvalidOperationException("No answer.");
        restored.String("outcome").Should().Be("restored");
        Block(drive, 7).Should().AllBeEquivalentTo((byte)0x42);
        Block(drive, 8).Should().NotBeEquivalentTo(Enumerable.Repeat((byte)0x43, 512));
        drive.Media?.Changed.Should().BeTrue();
        JsonObject undo = [];
        undo["medium"] = restored.String("undo");
        MediaActions.Device(drive, "undo", undo)?.String("outcome").Should().Be("undone");
        drive.Medium.Should().BeSameAs(before);

        // The version as it went in is the image, so restoring it leaves the disk the same as its image.
        JsonObject discard = [];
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
    ///  A failed checkpoint is tried at the next checkpoint with its unchanged snapshot, rather than marked kept early.
    /// </summary>
    [TestMethod]
    public void AFailedHistoryWriteIsTriedAtTheNextCheckpoint()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-retry.po");
        int failures = 0;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (Interlocked.Exchange(ref failures, 0) == 1)
                {
                    throw new InvalidDataException("transient history write");
                }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        List<string?> statusChanges = [];
        keeper.StatusChanged = statusChanges.Add;
        keeper.Look([drive]);
        keeper.Flush();

        Interlocked.Exchange(ref failures, 1);
        Write(drive, block: 7, 0x42);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        byte[] expected = medium.Snapshot().Image.ToArray();
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        failures.Should().Be(0, "the transient failure was injected");
        keeper.Failure.Should().Contain("transient history write");
        statusChanges.Should().Contain("transient history write");

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        statusChanges.Should().Equal("transient history write", null);
        byte[][] images = store.Versions(history).Select(version => store.Read(version).Image.ToArray()).ToArray();
        images.Count(image => image.SequenceEqual(expected)).Should().Be(1,
            "the exact captured snapshot is persisted once without another guest write");
    }

    /// <summary>
    ///  Checkpoint polling while a write is pending does not queue more full copies of the same medium version; when
    ///  that write fails its pending marker is cleared, so the next checkpoint can retry it.
    /// </summary>
    [TestMethod]
    public void APendingHistoryWriteIsTakenOnlyOnceAndRetriedAfterFailure()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-pending.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        int attempts = 0;
        int blocked = 0;
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (!Volatile.Read(ref armed)) { return; }
                if (Interlocked.Exchange(ref blocked, 1) != 0) { return; }
                staged.Set();
                release.Wait();
                throw new InvalidDataException("pending history write");
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            WriteStaged = () =>
            {
                if (Volatile.Read(ref armed)) { Interlocked.Increment(ref attempts); }
            },
            RetryStaged = () => Interlocked.Increment(ref attempts),
        };

        keeper.Look([drive]);
        keeper.Flush();
        Volatile.Write(ref armed, value: true);
        Write(drive, block: 7, 0x42);

        keeper.Look([drive], why: "checkpoint");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Look([drive], why: "checkpoint");
        keeper.Look([drive], why: "checkpoint");
        release.Set();
        keeper.Flush();

        attempts.Should().Be(1, "polls while this exact version is pending do not enqueue it again");
        keeper.Failure.Should().Contain("pending history write");
        List<string> reported = [];
        DebugSession.ReportStoppedHistoryFailure(new(Completed: true, keeper.Failure), reported.Add);
        reported.Should().ContainSingle().Which.Should().Be(
            "The media history could not be written as the machine stopped: pending history write");

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull("a failed in-flight version is eligible for the next checkpoint");
        attempts.Should().Be(2, "the next checkpoint retries the version once");
    }

    /// <summary>
    ///  Deleting a published version whose post-write work failed cancels its staged retry, without cancelling another
    ///  history's failed write or letting the same mounted snapshot be taken again.
    /// </summary>
    [TestMethod]
    public void DeleteCancelsOnlyTheMatchingFailedHistoryRetry()
    {
        (Apple2Disk35Drive first, _) = Drive("history-delete-retry-a.po");
        (Apple2Disk35Drive second, _) = Drive("history-delete-retry-b.po");
        using ManualResetEventSlim retryStaged = new();
        using ManualResetEventSlim releaseRetry = new();
        bool failPublished = false;
        int retries = 0;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            VersionPublished = version =>
            {
                if (Volatile.Read(ref failPublished) && version.Why == "checkpoint")
                {
                    throw new IOException("published checkpoint repair failed");
                }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            RetryStaged = () =>
            {
                if (Interlocked.Increment(ref retries) == 1)
                {
                    retryStaged.Set();
                    releaseRetry.Wait();
                }
            },
        };

        keeper.Look([first, second]);
        keeper.Flush();
        Write(first, block: 7, 0x42);
        Write(second, block: 8, 0x43);
        IMedium firstMedium = first.Medium ?? throw new InvalidOperationException("The drive is empty.");
        IMedium secondMedium = second.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid firstHistory = MediaActions.HistoryId(firstMedium, first, keeper.RecoveryId);
        Guid secondHistory = MediaActions.HistoryId(secondMedium, second, keeper.RecoveryId);

        Volatile.Write(ref failPublished, value: true);
        keeper.Look([first, second], why: "checkpoint");
        keeper.Flush();
        string firstVersion = store.Versions(firstHistory).Single(version => version.Why == "checkpoint").Id;
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "checkpoint");
        keeper.Failure.Should().Contain("published checkpoint repair failed");

        Volatile.Write(ref failPublished, value: false);
        Task retrying = Task.Run(() => keeper.Look([], why: "checkpoint"));
        retryStaged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        Task deleting = Task.Run(() => MediaActions.Device(first, "deleteVersion", Args(firstVersion)));
        deleting.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue("delete runs after accepted work but before the staged retry");
        releaseRetry.Set();
        retrying.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();

        keeper.Look([first, second], why: "checkpoint");
        keeper.Flush();
        store.Versions(firstHistory).Should().ContainSingle().Which.Why.Should().Be("inserted");
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "checkpoint");
        keeper.Failure.Should().BeNull();
    }

    /// <summary>
    ///  A Save As while a checkpoint write of the same disk version is pending is still recorded in the new history:
    ///  polling deduplication must not suppress the explicit saved baseline.
    /// </summary>
    [TestMethod]
    public void SaveAsIsKeptWhileTheSameCheckpointVersionIsInFlight()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-save-as.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (!Volatile.Read(ref armed)) { return; }
                staged.Set();
                release.Wait();
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid checkpointHistory = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref armed, value: true);

        keeper.Look([drive], why: "checkpoint");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        string saved = Path.Join(s_root, $"history-save-as-{Guid.NewGuid():N}.po");
        JsonObject saveAs = new() { ["path"] = saved };
        MediaActions.Device(drive, "save", saveAs)?.String("outcome").Should().Be("saved");
        Guid savedHistory = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        savedHistory.Should().NotBe(checkpointHistory);

        release.Set();
        keeper.Flush();

        store.Versions(checkpointHistory).Should().ContainSingle(version => version.Why == "checkpoint");
        store.Versions(savedHistory).Should().ContainSingle(version => version.Why == "saved");
    }

    /// <summary>
    ///  A transient failure of Save As's explicit history write remains retryable after a later successful Save As
    ///  changes the medium's history and the failed baseline's medium is unmounted.
    /// </summary>
    /// <param name="clear">Clear the failed history instead of retrying it.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AFailedSaveAsHistoryWriteKeepsItsSavedBaselineForRetry(bool clear)
    {
        (Apple2Disk35Drive drive, _) = Drive("history-save-as-retry.po");
        int attempts = 0;
        bool fail = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (Volatile.Read(ref fail) && Interlocked.Increment(ref attempts) == 1)
                {
                    throw new InvalidDataException("transient saved history write");
                }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        store.PendingAssociations.Should().Be((0, 0), "the successful insert releases its reservation");
        Write(drive, block: 7, 0x42);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        string saved = Path.Join(s_root, $"history-save-as-retry-{Guid.NewGuid():N}.po");
        Volatile.Write(ref fail, value: true);

        JsonObject failedArgs = new() { ["path"] = saved };
        JsonObject? failed = MediaActions.Device(drive, "save", failedArgs);
        failed?.String("outcome").Should().Be("saved");

        Guid failedHistory = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.Flush();
        keeper.Failure.Should().Contain("transient saved history write");
        store.Versions(failedHistory).Should().BeEmpty();
        store.PendingAssociations.Should().Be((1, 1), "only the retry still needs its reservation");

        string later = Path.Join(s_root, $"history-save-as-later-{Guid.NewGuid():N}.po");
        JsonObject savedAgainArgs = new() { ["path"] = later };
        JsonObject? savedAgain = MediaActions.Device(drive, "save", savedAgainArgs);
        savedAgain?.String("outcome").Should().Be("saved");
        Guid laterHistory = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.Flush();
        laterHistory.Should().NotBe(failedHistory);
        store.Versions(laterHistory).Should().ContainSingle(version => version.Why == "saved");
        keeper.Failure.Should().Contain("transient saved history write",
            "a successful write does not resolve another history's failed baseline");

        store.PendingAssociations.Should().Be((1, 1), "the later successful Save As releases its own reservation");
        drive.Unmount();
        if (clear)
        {
            keeper.Clear(failedHistory);
            store.PendingAssociations.Should().Be((0, 0), "explicit Clear abandons the failed reservation");
            keeper.Failure.Should().BeNull();
            return;
        }

        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        store.PendingAssociations.Should().Be((0, 0), "a successful retry releases both keys");
        keeper.Failure.Should().BeNull();
        HistoryVersion version = store.Versions(failedHistory).Should().ContainSingle().Subject;
        version.Why.Should().Be("saved");
        version.Image?.Path.Should().Be(saved);
        version.Image?.Sha256.Should().Be(FileRevision.Read(saved)?.Sha256);
        store.Read(version).Image.ToArray().Should().Equal(medium.Snapshot().Image.ToArray());
    }

    /// <summary>
    ///  Initial writes and retries use the same capture timestamp, so an insert captured first stays before a save that
    ///  was captured later even when the save reaches the worker first and fails.
    /// </summary>
    [TestMethod]
    public void InitialAndRetriedWritesKeepCaptureOrder()
    {
        (Apple2Disk35Drive drive, string image) = Drive("history-initial-capture-order.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool armed = false;
        int writes = 0;
        int failures = 0;
        void WriteStaged()
        {
            if (!Volatile.Read(ref armed) || Interlocked.Increment(ref writes) != 1) { return; }
            staged.Set();
            release.Wait();
        }

        void AtomicStaged(string temporary)
        {
            JsonObject? manifest = JsonNode.Parse(File.ReadAllText(temporary)) as JsonObject;
            if (manifest?.String("why") == "saved" && Interlocked.Increment(ref failures) == 1)
            {
                throw new InvalidDataException("captured save failure");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { AtomicStaged = AtomicStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { WriteStaged = WriteStaged };
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref armed, value: true);
        Task inserting = Task.Run(() => keeper.Look([drive]));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        JsonObject save = new() { ["path"] = image };
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);

        release.Set();
        inserting.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();
        keeper.Failure.Should().Contain("captured save failure");
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        store.Versions(history).Select(version => version.Why).Should().Equal("saved", "checkpoint");
    }

    /// <summary>
    ///  A delayed older saved baseline is inserted in capture order, so the newer image remains the history's baseline.
    /// </summary>
    [TestMethod]
    public void ADelayedFailedSaveDoesNotBecomeTheNewestBaseline()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-save-order.po");
        int attempts = 0;
        bool fail = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (Volatile.Read(ref fail) && Interlocked.Increment(ref attempts) == 1)
                {
                    throw new InvalidDataException("delayed saved baseline");
                }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        byte[] initial = medium.Snapshot().Image.ToArray();
        Write(drive, block: 7, 0x42);
        string saved = Path.Join(s_root, $"history-save-order-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };
        Volatile.Write(ref fail, value: true);
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        string? olderHash = FileRevision.Read(saved)?.Sha256;
        keeper.Flush();

        Write(drive, block: 8, 0x43);
        JsonObject? newerResult = MediaActions.Device(drive, "save", save);
        newerResult?.String("outcome").Should().Be("saved");
        string? newerHash = FileRevision.Read(saved)?.Sha256;
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.Flush();
        keeper.Failure.Should().Contain("delayed saved baseline");

        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        HistoryVersion[] versions = store.Versions(history).ToArray();
        versions.Should().HaveCount(2);
        versions[0].Image?.Sha256.Should().Be(newerHash);
        versions[1].Image?.Sha256.Should().Be(olderHash);
        versions[0].Differences?.String("summary").Should().Be("block 8");
        store.Find(saved).Should().Be(history);
        store.Read(versions[1]).Image.ToArray().Should().NotEqual(initial);
    }

    /// <summary>
    ///  Superseded periodic checkpoint retries coalesce to the latest snapshot, while an explicit saved retry is
    ///  preferred when the retention count is reached and an eviction remains visible as a failure.
    /// </summary>
    [TestMethod]
    public void RetryRetentionCoalescesCheckpointsAndPreservesSavedWork()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-retry-retention.po");
        bool fail = false;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail)) { throw new InvalidDataException("persistent store outage"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { RetryCountLimit = 1 };
        keeper.Look([drive]);
        keeper.Flush();

        Volatile.Write(ref fail, value: true);
        Write(drive, block: 7, 0x42);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        Write(drive, block: 7, 0x43);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        Volatile.Write(ref fail, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().BeNull("the newer periodic checkpoint superseded the older retry");

        Volatile.Write(ref fail, value: true);
        Write(drive, block: 7, 0x44);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        string saved = Path.Join(s_root, $"history-retry-retention-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        keeper.Flush();
        Guid savedHistory = MediaActions.HistoryId(
            drive.Medium ?? throw new InvalidOperationException("The drive is empty."),
            drive,
            keeper.RecoveryId);

        Volatile.Write(ref fail, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("retention limit", "a displaced retry remains visibly unresolved");
        store.Versions(savedHistory).Should().ContainSingle(version => version.Why == "saved");
    }

    /// <summary>
    ///  Replacing a failed checkpoint retry does not publish an intermediate recovery.
    /// </summary>
    [TestMethod]
    public void RepeatedCheckpointFailuresNeverReportRecovery()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-repeated-failure.po");
        bool fail = false;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail)) { throw new InvalidDataException("continuing outage"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        List<string?> statuses = [];
        keeper.Look([drive]);
        keeper.Flush();
        keeper.StatusChanged = statuses.Add;
        Volatile.Write(ref fail, value: true);

        Write(drive, block: 7, 0x42);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        Write(drive, block: 7, 0x43);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        statuses.Should().Equal("continuing outage");
        keeper.Failure.Should().Contain("continuing outage");
    }

    /// <summary>
    ///  A thinning failure after commit is retried in maintenance, not reported as a failed Stop write.
    /// </summary>
    [TestMethod]
    public void ACommittedWriteIsNotRetriedWhenThinningFails()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-thin-failure.po");
        bool failThin = false;
        int thinStarting = 0;
        int addStarting = 0;
        int addAttempts = 0;
        int thinAttempts = 0;
        void VersionsRead(Guid _)
        {
            if (Interlocked.Exchange(ref addStarting, 0) == 1)
            {
                Interlocked.Increment(ref addAttempts);
                return;
            }

            if (Interlocked.Exchange(ref thinStarting, 0) == 1)
            {
                Interlocked.Increment(ref thinAttempts);
                if (Volatile.Read(ref failThin)) { throw new IOException("thin failed after commit"); }
                return;
            }
        }

        void ThinStaged() => Volatile.Write(ref thinStarting, 1);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { VersionsRead = VersionsRead };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { ThinStaged = ThinStaged };
        Volatile.Write(ref addStarting, 1);
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref failThin, value: true);
        Volatile.Write(ref addStarting, 1);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        store.Versions(history).Should().HaveCount(2);
        keeper.Failure.Should().Contain("thin failed after commit");
        Volatile.Read(ref addAttempts).Should().Be(2);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        Volatile.Read(ref addAttempts).Should().Be(2, "the committed snapshot must not be retried");

        Volatile.Write(ref failThin, value: false);
        keeper.Finish(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();
        Volatile.Read(ref thinAttempts).Should().Be(4, "initial thinning, two failed attempts, and final thinning");
        store.Versions(history).Should().HaveCount(2);
        Volatile.Read(ref addAttempts).Should().Be(2);
        keeper.Failure.Should().BeNull();
        keeper.FinishOutcome.Should().NotBeNull();
        keeper.FinishOutcome.Value.Completed.Should().BeTrue();
        keeper.FinishOutcome.Value.Failure.Should().BeNull();
    }

    /// <summary>
    ///  A capture-ordering read failure stays on the history worker after a save has committed and Undo is registered.
    /// </summary>
    [TestMethod]
    public void CaptureReadFailureDoesNotFailCommittedSaveOrUndo()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-capture-read-failure.po");
        bool failCapture = false;
        void CaptureRead(Guid _)
        {
            if (Volatile.Read(ref failCapture)) { throw new IOException("capture ordering unavailable"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { CaptureRead = CaptureRead };
        HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        string saved = Path.Join(s_root, $"history-capture-read-{Guid.NewGuid():N}.po");
        Volatile.Write(ref failCapture, value: true);
        JsonObject save = new() { ["path"] = saved };

        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        Write(drive, block: 7, 0x42);
        string undo = MediaActions.Device(drive, "revert", [], Machine(drive))?.String("undo") ?? "";
        undo.Should().NotBeEmpty();
        MediaActions.Undoable(drive).Should().NotBeNull();
        keeper.Flush();
        keeper.Failure.Should().Contain("capture ordering unavailable");

        Volatile.Write(ref failCapture, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().BeNull();
        keeper.Finish(TimeSpan.FromSeconds(10)).Should().BeTrue();
    }

    /// <summary>
    ///  A CaptureRead failure does not let a later successful owner displace the earlier accepted Save As on retry.
    /// </summary>
    [TestMethod]
    public void ACaptureReadFailureKeepsAcceptedAssociationAheadOfLaterSave()
    {
        (Apple2Disk35Drive firstDrive, _) = Drive("history-capture-association-a.po");
        (Apple2Disk35Drive secondDrive, _) = Drive("history-capture-association-b.po");
        bool failCapture = false;
        Guid failedHistory = Guid.Empty;
        int captureFailures = 0;
        void CaptureRead(Guid history)
        {
            if (Volatile.Read(ref failCapture) && Interlocked.Exchange(ref captureFailures, 1) == 0)
            {
                failedHistory = history;
                throw new IOException("accepted A capture unavailable");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { CaptureRead = CaptureRead };
        HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([firstDrive, secondDrive]);
        keeper.Flush();
        _ = MediaActions.HistoryId(firstDrive.Medium ?? throw new InvalidOperationException(), firstDrive, keeper.RecoveryId);

        string path = Path.Join(s_root, $"capture-association-{Guid.NewGuid():N}.po");

        Volatile.Write(ref failCapture, value: true);
        MediaActions.Device(firstDrive, "save", new JsonObject
        {
            ["path"] = path,
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        Guid firstHistory = failedHistory;
        keeper.Failure.Should().Contain("accepted A capture unavailable");

        MediumSnapshot b = secondDrive.Medium?.Snapshot() ?? throw new InvalidOperationException();
        MediaActions.Device(secondDrive, "save", new JsonObject
        {
            ["path"] = path,
            ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        Guid secondHistory = store.Find(path) ?? throw new InvalidOperationException("B did not claim the path.");
        secondHistory.Should().NotBe(firstHistory);
        JsonObject bMetadata = JsonNode.Parse(File.ReadAllText(
            Path.Join(store.Root, "Media", secondHistory.ToString("N"), "medium.json")))?.AsObject() ?? [];

        bMetadata["association"].Should().NotBeNull();
        byte[] bFile = File.ReadAllBytes(path);
        Volatile.Write(ref failCapture, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        store.Find(path).Should().Be(secondHistory);
        store.Versions(firstHistory).Should().ContainSingle(version => version.Why == "saved");
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "saved");
        store.Read(store.Versions(secondHistory).Single()).Image.ToArray().Should().Equal(b.Image.ToArray());
        File.ReadAllBytes(path).Should().Equal(bFile);
        keeper.Finish(TimeSpan.FromSeconds(10)).Should().BeTrue();
    }

    /// <summary>
    ///  A failure immediately after local association reservation retains A's order while B succeeds, so delayed A
    ///  cannot take B's path.
    /// </summary>
    [TestMethod]
    public void AReservationFailureKeepsAcceptedAssociationAheadOfLaterSave()
    {
        (Apple2Disk35Drive firstDrive, _) = Drive("history-reservation-association-a.po");
        (Apple2Disk35Drive secondDrive, _) = Drive("history-reservation-association-b.po");
        bool failReservation = false;
        int reservationFailures = 0;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            AssociationReservedStaged = () =>
            {
                if (Volatile.Read(ref failReservation)
                    && Interlocked.Exchange(ref reservationFailures, 1) == 0)
                {
                    throw new IOException("association reservation failed");
                }
            },
        };

        HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([firstDrive, secondDrive]);
        keeper.Flush();
        string path = Path.Join(s_root, $"reservation-association-{Guid.NewGuid():N}.po");

        Volatile.Write(ref failReservation, value: true);
        MediaActions.Device(firstDrive, "save", new JsonObject
        {
            ["path"] = path,
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        Guid firstHistory = MediaActions.HistoryId(
            firstDrive.Medium ?? throw new InvalidOperationException(),
            firstDrive,
            keeper.RecoveryId);

        keeper.Failure.Should().Contain("association reservation failed");

        MediumSnapshot b = secondDrive.Medium?.Snapshot() ?? throw new InvalidOperationException();
        MediaActions.Device(secondDrive, "save", new JsonObject
        {
            ["path"] = path,
            ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        Guid secondHistory = store.Find(path) ?? throw new InvalidOperationException("B did not claim the path.");
        byte[] destination = File.ReadAllBytes(path);

        Volatile.Write(ref failReservation, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        store.Find(path).Should().Be(secondHistory);
        store.Versions(firstHistory).Should().ContainSingle(version => version.Why == "saved");
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "saved");
        store.Read(store.Versions(secondHistory).Single()).Image.ToArray().Should().Equal(b.Image.ToArray());
        File.ReadAllBytes(path).Should().Equal(destination);
        keeper.Failure.Should().BeNull();
    }

    /// <summary>
    ///  A repeated Save As receives a fresh accepted order, so A's third-save retry supersedes B after a failure.
    /// </summary>
    [TestMethod]
    public void ARepeatedSaveReceivesAFreshAssociationOrder()
    {
        (Apple2Disk35Drive firstDrive, _) = Drive("history-repeated-association-a.po");
        (Apple2Disk35Drive secondDrive, _) = Drive("history-repeated-association-b.po");
        bool failThird = false;
        int saves = 0;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            AssociationReservedStaged = () =>
            {
                if (Volatile.Read(ref failThird) && Interlocked.Increment(ref saves) == 1)
                {
                    throw new IOException("third save reservation failed");
                }
            },
        };

        HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([firstDrive, secondDrive]);
        keeper.Flush();
        string path = Path.Join(s_root, $"repeated-association-{Guid.NewGuid():N}.po");

        MediaActions.Device(firstDrive, "save", new JsonObject
        {
            ["path"] = path,
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        Guid firstHistory = store.Find(path) ?? throw new InvalidOperationException("A did not claim the path.");

        MediaActions.Device(secondDrive, "save", new JsonObject
        {
            ["path"] = path,
            ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        store.Find(path).Should().NotBe(firstHistory);

        Write(firstDrive, block: 7, 0x55);
        MediumSnapshot latestA = firstDrive.Medium?.Snapshot() ?? throw new InvalidOperationException();
        Volatile.Write(ref failThird, value: true);
        MediaActions.Device(firstDrive, "save", new JsonObject
        {
            ["path"] = path,
            ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
        }).String("outcome").Should().Be("saved");

        keeper.Flush();
        keeper.Failure.Should().Contain("third save reservation failed");
        byte[] destination = File.ReadAllBytes(path);

        Volatile.Write(ref failThird, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        store.Find(path).Should().Be(firstHistory);
        store.Read(store.Versions(firstHistory).First()).Image.ToArray().Should().Equal(latestA.Image.ToArray());
        File.ReadAllBytes(path).Should().Equal(destination);
        keeper.Failure.Should().BeNull();
    }

    /// <summary>
    ///  A delayed retry cannot lower a history's newer accepted association and let an older competing retry reclaim it.
    /// </summary>
    [TestMethod]
    public void AnOlderSameHistoryRetryCannotReopenThePreviousAssociation()
    {
        string root = Path.Join(s_root, $"association-retry-order-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"association-retry-order-{Guid.NewGuid():N}.po");
        MediaHistory store = new(root);
        Guid a = Guid.NewGuid();
        Guid b = Guid.NewGuid();
        DateTime at = new(2026, 8, 1, 0, 0, 0, DateTimeKind.Utc);
        long firstA = store.ReserveAssociation(a, path);
        store.ClaimImage(a, path, at, firstA).Should().BeTrue();
        long secondB = store.ReserveAssociation(b, path);
        store.ClaimImage(b, path, at.AddMinutes(1), secondB).Should().BeTrue();
        long thirdA = store.ReserveAssociation(a, path);
        store.ClaimImage(a, path, at.AddMinutes(2), thirdA).Should().BeTrue();
        store.ReleaseAssociation(a, path, thirdA);

        store.TryClaimImage(a, path, at, thirdA).Should().BeFalse("the completed reservation was released");
        store.TryClaimImage(a, path, at, firstA).Should().BeFalse("the older A retry is below A's accepted order");
        bool bReclaimed = store.TryClaimImage(b, path, at.AddMinutes(1), secondB);
        bReclaimed.Should().BeFalse("the older A retry cannot lower the owner order so B can reclaim the path");
        store.ReleaseAssociation(a, path, firstA);
        store.ReleaseAssociation(b, path, secondB);
        store.Find(path).Should().Be(a);
    }

    /// <summary>
    ///  Retrying an older Save As cannot replace the newer image association for the same history.
    /// </summary>
    [TestMethod]
    public void AnOlderSameHistorySaveAsRetryCannotReplaceANewerImage()
    {
        string root = Path.Join(s_root, $"association-retry-save-as-{Guid.NewGuid():N}");
        string firstPath = Path.Join(s_root, $"association-retry-save-as-a-{Guid.NewGuid():N}.po");
        string secondPath = Path.Join(s_root, $"association-retry-save-as-b-{Guid.NewGuid():N}.po");
        MediaHistory store = new(root);
        Guid history = Guid.NewGuid();
        DateTime firstAt = new(2026, 8, 1, 0, 0, 0, DateTimeKind.Utc);

        long firstOrder = store.ReserveAssociation(history, firstPath);
        store.ClaimImage(history, firstPath, firstAt, firstOrder).Should().BeTrue();
        long secondOrder = store.ReserveAssociation(history, secondPath);
        store.ClaimImage(history, secondPath, firstAt.AddMinutes(1), secondOrder).Should().BeTrue();
        store.ReleaseAssociation(history, secondPath, secondOrder);

        bool reclaimed = store.TryClaimImage(history, firstPath, firstAt, firstOrder);
        reclaimed.Should().BeFalse("the history accepted a newer Save As before this retry");
        store.ReleaseAssociation(history, firstPath, firstOrder);
        store.Find(firstPath).Should().BeNull();
        store.Find(secondPath).Should().Be(history);
    }

    /// <summary>
    ///  Reserving a later save does not wait for an older association's temporary file to finish.
    /// </summary>
    [TestMethod]
    public void AssociationReservationDoesNotWaitForStalledPublication()
    {
        string root = Path.Join(s_root, $"association-stalled-publication-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"association-stalled-publication-{Guid.NewGuid():N}.po");
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        DateTime at = new(2026, 8, 1, 0, 0, 0, DateTimeKind.Utc);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        int blocks = 1;
        MediaHistory firstStore = new(root)
        {
            AtomicStaged = _ =>
            {
                if (Interlocked.Exchange(ref blocks, 0) == 1)
                {
                    staged.Set();
                    release.Wait();
                }
            },
        };

        MediaHistory secondStore = new(root);
        long firstOrder = firstStore.ReserveAssociation(first, path);
        Task<bool> claiming = Task.Run(() => firstStore.ClaimImage(first, path, at, firstOrder));

        try
        {
            staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
            Task<long> laterReservation = Task.Run(() => secondStore.ReserveAssociation(second, path));
            bool reservationCompleted = laterReservation.Wait(TimeSpan.FromSeconds(10));
            reservationCompleted.Should().BeTrue("reservation must not wait behind association file I/O");
            long secondOrder = laterReservation.Result;
            secondOrder.Should().BeGreaterThan(firstOrder);

            release.Set();
            claiming.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
            claiming.Result.Should().BeFalse("the later accepted association makes the staged write stale");
            secondStore.ClaimImage(second, path, at.AddMinutes(1), secondOrder).Should().BeTrue();
            firstStore.Find(path).Should().Be(second);
        }
        finally
        {
            release.Set();
            claiming.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        }
    }

    /// <summary>
    ///  A delayed in-flight Save As cannot lower a path's accepted order while a newer Save As completes first.
    /// </summary>
    [TestMethod]
    public void ADelayedSaveCannotMoveANewerAcceptedAssociation()
    {
        string root = Path.Join(s_root, $"delayed-save-association-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"delayed-save-association-{Guid.NewGuid():N}.po");
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        int blocks = 1;
        MediaHistory store = new(root)
        {
            ChunkStaged = _ =>
            {
                if (Interlocked.Exchange(ref blocks, 0) == 1)
                {
                    staged.Set();
                    release.Wait();
                }
            },
        };

        DateTime at = new(2026, 9, 2, 12, 0, 0, DateTimeKind.Utc);
        HistoryVersion firstFacts = new("", first, at, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "first"),
        };

        HistoryVersion secondFacts = firstFacts with
        {
            Medium = second,
            When = at.AddMinutes(1),
            Image = (path, "second"),
        };

        MediumSnapshot firstSnapshot = Snapshot(Bytes(512, 81));
        Task firstSave = Task.Run(() => store.Add(first, "test", firstSnapshot, "saved", firstFacts, at));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        store.Add(second, "test", Snapshot(Bytes(512, 82)), "saved", secondFacts, at.AddMinutes(1));
        release.Set();
        firstSave.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        store.Find(path).Should().Be(second);
        store.Versions(first).Should().ContainSingle(version => version.Why == "saved");
        store.Versions(second).Should().ContainSingle(version => version.Why == "saved");
    }

    /// <summary>
    ///  A delayed writer from a finished host cannot reclaim an image path from a newer store instance in this process.
    /// </summary>
    [TestMethod]
    public void ADelayedSaveAcrossStoreInstancesCannotMoveANewerAssociation()
    {
        string root = Path.Join(s_root, $"delayed-save-store-association-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"delayed-save-store-association-{Guid.NewGuid():N}.po");
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        int blocks = 1;
        MediaHistory firstStore = new(root)
        {
            ChunkStaged = _ =>
            {
                if (Interlocked.Exchange(ref blocks, 0) == 1)
                {
                    staged.Set();
                    release.Wait();
                }
            },
        };

        MediaHistory secondStore = new(root);

        DateTime at = new(2026, 9, 2, 12, 0, 0, DateTimeKind.Utc);
        HistoryVersion firstFacts = new("", first, at, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "first"),
        };

        HistoryVersion secondFacts = firstFacts with
        {
            Medium = second,
            When = at.AddMinutes(1),
            Image = (path, "second"),
        };

        Task firstSave = Task.Run(() => firstStore.Add(first, "test", Snapshot(Bytes(512, 81)), "saved", firstFacts, at));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        secondStore.Add(second, "test", Snapshot(Bytes(512, 82)), "saved", secondFacts, at.AddMinutes(1));
        release.Set();
        firstSave.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        firstStore.Find(path).Should().Be(second);
        firstStore.Versions(first).Should().ContainSingle(version => version.Why == "saved");
        firstStore.Versions(second).Should().ContainSingle(version => version.Why == "saved");
    }

    /// <summary>
    ///  A save queued behind another write keeps its accepted order when another host publishes a later save first.
    /// </summary>
    [TestMethod]
    public void AnOlderQueuedSaveCannotTakeAPathFromALaterHostSave()
    {
        (Apple2Disk35Drive firstDrive, _) = Drive("history-queued-association-a.po");
        (Apple2Disk35Drive secondDrive, _) = Drive("history-queued-association-b.po");
        string root = Path.Join(s_root, $"queued-save-association-store-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"queued-save-association-{Guid.NewGuid():N}.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        int blocks = 1;
        MediaHistory firstStore = new(root)
        {
            ChunkStaged = _ =>
            {
                if (Interlocked.Exchange(ref blocks, 0) == 1)
                {
                    staged.Set();
                    release.Wait();
                }
            },
        };

        MediaHistory secondStore = new(root);
        HistoryKeeper firstKeeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", firstStore);
        HistoryKeeper secondKeeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", secondStore);

        try
        {
            firstKeeper.Look([firstDrive]);
            staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
            secondKeeper.Look([secondDrive]);
            secondKeeper.Flush();

            MediaActions.Device(firstDrive, "save", new JsonObject
            {
                ["path"] = path,
            }).String("outcome").Should().Be("saved");

            MediaActions.Device(secondDrive, "save", new JsonObject
            {
                ["path"] = path,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
            }).String("outcome").Should().Be("saved");

            secondKeeper.Flush();
            Guid secondHistory = secondStore.Find(path) ?? throw new InvalidOperationException("The later save did not claim the path.");
            Guid firstHistory = MediaActions.HistoryId(
                firstDrive.Medium ?? throw new InvalidOperationException("The first drive is empty."),
                firstDrive,
                firstKeeper.RecoveryId);

            release.Set();
            firstKeeper.Flush();
            firstStore.Find(path).Should().Be(secondHistory);
            firstStore.Versions(firstHistory).Should().ContainSingle(version => version.Why == "saved");
            firstStore.Versions(secondHistory).Should().ContainSingle(version => version.Why == "saved");
        }
        finally
        {
            release.Set();
            firstKeeper.Finish(TimeSpan.FromSeconds(10));
            secondKeeper.Finish(TimeSpan.FromSeconds(10));
        }
    }

    /// <summary>
    ///  Association state follows the host path-comparison rules, including case-distinct names off Windows/macOS.
    /// </summary>
    [TestMethod]
    public void AssociationOwnerPathComparisonMatchesTheFileSystem()
    {
        string root = Path.Join(s_root, $"association-path-case-{Guid.NewGuid():N}");
        string upper = Path.Join(s_root, $"Case-{Guid.NewGuid():N}.po");
        string lower = Path.Join(Path.GetDirectoryName(upper) ?? "", Path.GetFileName(upper).ToLowerInvariant());
        MediaHistory store = new(root);
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        long firstOrder = store.ReserveAssociation(first, upper);
        long secondOrder = store.ReserveAssociation(second, lower);
        secondOrder.Should().BeGreaterThan(firstOrder);
        store.ClaimImage(second, lower, DateTime.UtcNow, secondOrder).Should().BeTrue();
        bool claimed = store.TryClaimImage(first, upper, DateTime.UtcNow, firstOrder);
        if (OperatingSystem.IsWindows() || OperatingSystem.IsMacOS())
        {
            claimed.Should().BeFalse("the case variants name the same path");
            store.Find(upper).Should().Be(second);
        }
        else
        {
            claimed.Should().BeTrue("the case variants name distinct paths");
            store.Find(upper).Should().Be(first);
            store.Find(lower).Should().Be(second);
        }
    }

    /// <summary>
    ///  A manifest read failure on the keeper thread does not mutate image association before the save decision.
    /// </summary>
    [TestMethod]
    public void AKeeperManifestReadFailureDoesNotClaimSavedImage()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-keeper-manifest-failure.po");
        bool failManifest = false;
        bool prepare = false;
        Guid history = Guid.Empty;
        string mediumPath = "";
        string before = "";
        IMedium? retained = null;
        void ManifestRead(string path)
        {
            if (Volatile.Read(ref failManifest))
            {
                throw new IOException("keeper manifest read failure");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ManifestRead = ManifestRead };
        string recovery = $"test-{Guid.NewGuid():N}";
        using HistoryKeeper keeper = new(recovery, "Apple IIe", store)
        {
            WriteStaged = () =>
            {
                if (!Volatile.Read(ref prepare)) { return; }
                retained = drive.Medium;
                history = MediaActions.HistoryId(retained ?? throw new InvalidOperationException(), drive, recovery);
                store.Add(history, retained.GetType().Name, Snapshot(Bytes(8192, 91)), "checkpoint");
                mediumPath = Path.Join(store.Root, "Media", history.ToString("N"), "medium.json");
                before = File.ReadAllText(mediumPath);
                Volatile.Write(ref failManifest, value: true);
            },
        };

        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        string saved = Path.Join(s_root, $"keeper-manifest-failure-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };
        Volatile.Write(ref prepare, value: true);

        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        keeper.Flush();
        keeper.Failure.Should().Contain("keeper manifest read failure");
        File.ReadAllText(mediumPath).Should().Be(before);

        Volatile.Write(ref failManifest, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().BeNull();
        store.Find(saved).Should().Be(history);
    }

    /// <summary>
    ///  An unchanged checkpoint retries failed maintenance without re-adding its committed snapshot.
    /// </summary>
    [TestMethod]
    public void AnIdleCheckpointRetriesFailedMaintenanceOnce()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-idle-thin-retry.po");
        int addAttempts = 0;
        int startingAdd = 0;
        int maintenanceAttempts = 0;
        bool failThin = false;
        bool observeMaintenance = false;
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        void VersionsRead(Guid _)
        {
            if (Interlocked.Exchange(ref startingAdd, 0) == 1) { Interlocked.Increment(ref addAttempts); }
            if (Volatile.Read(ref observeMaintenance))
            {
                Interlocked.Increment(ref maintenanceAttempts);
                staged.Set();
                release.Wait();
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { VersionsRead = VersionsRead };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            ThinStaged = () =>
            {
                if (Volatile.Read(ref failThin)) { throw new IOException("idle maintenance failure"); }
            },
            WriteStaged = () => Interlocked.Increment(ref startingAdd),
        };

        keeper.Look([drive]);
        keeper.Flush();
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref failThin, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("idle maintenance failure");
        Volatile.Read(ref addAttempts).Should().Be(2);

        Volatile.Write(ref failThin, value: false);
        Volatile.Write(ref observeMaintenance, value: true);
        keeper.Look([drive], why: "checkpoint");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Look([drive], why: "checkpoint");
        keeper.Look([drive], why: "checkpoint");
        keeper.Look([drive], why: "checkpoint");
        Volatile.Write(ref observeMaintenance, value: false);
        release.Set();
        keeper.Flush();
        keeper.Failure.Should().BeNull();
        Volatile.Read(ref maintenanceAttempts).Should().Be(1);
        Volatile.Read(ref addAttempts).Should().Be(2);
    }

    /// <summary>
    ///  A launch stop while its initial built snapshot is pending does not add a duplicate stop entry.
    /// </summary>
    [TestMethod]
    public void AStopDoesNotDuplicateAnInFlightBuiltSnapshot()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-built-stop.po");
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 19)), "built", "PO");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        void ChunkStaged(string _)
        {
            staged.Set();
            release.Wait();
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.LaunchBuilt(medium);
        keeper.Look([drive]);
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Look([drive], why: "stopped");
        release.Set();
        keeper.Flush();

        store.Versions(history).Should().ContainSingle().Which.Why.Should().Be("built");
    }

    /// <summary>
    ///  Refreshing a same-path save association updates the latest medium's timestamp so reinsertion chooses it.
    /// </summary>
    [TestMethod]
    public void TheLatestSamePathSaveRefreshesItsHistoryAssociation()
    {
        string root = Path.Join(s_root, $"association-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"same-path-{Guid.NewGuid():N}.po");
        MediaHistory store = new(root);
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        MediumSnapshot snapshot = Snapshot(Bytes(512, 7));
        (string Path, string Sha256) image = (path, "hash");
        HistoryVersion facts = new("", first, DateTime.UtcNow, "saved", "test", "test", WriteProtected: false, 0, []);
        facts = facts with { Image = image };
        store.Add(first, "test", snapshot, "saved", facts);
        HistoryVersion secondFacts = facts with { Medium = second, Image = (path, "other") };
        store.Add(second, "test", snapshot, "saved", secondFacts);
        Thread.Sleep(20);
        store.Add(first, "test", snapshot, "saved", facts);

        store.Find(path).Should().Be(first);
    }

    /// <summary>
    ///  A new history publishes its first manifest before the old history loses an image association; a failed
    ///  manifest leaves the old history as the path's owner.
    /// </summary>
    [TestMethod]
    public void ANewAssociationFailureLeavesThePreviousHistoryDiscoverable()
    {
        string root = Path.Join(s_root, $"association-publish-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"association-publish-{Guid.NewGuid():N}.po");
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        string secondFolder = Path.Join(root, "Media", second.ToString("N"));
        bool failSecond = false;
        MediaHistory store = new(root)
        {
            AtomicStaged = temporary =>
            {
                if (Volatile.Read(ref failSecond)
                    && Path.GetDirectoryName(temporary) == secondFolder
                    && !Path.GetFileName(temporary).StartsWith("medium.json.", StringComparison.Ordinal))
                {
                    throw new IOException("new history manifest");
                }
            },
        };

        DateTime firstAt = new(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
        HistoryVersion firstFacts = new("", first, firstAt, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "first"),
        };

        store.Add(first, "test", Snapshot(Bytes(512, 11)), "saved", firstFacts, firstAt);
        store.Find(path).Should().Be(first);

        DateTime secondAt = firstAt.AddMinutes(1);
        HistoryVersion secondFacts = firstFacts with
        {
            Medium = second,
            When = secondAt,
            Image = (path, "second"),
        };

        MediumSnapshot secondSnapshot = Snapshot(Bytes(512, 12));
        Volatile.Write(ref failSecond, value: true);
        Action save = () => store.Add(second, "test", secondSnapshot, "saved", secondFacts, secondAt);
        save.Should().Throw<IOException>().WithMessage("new history manifest");
        store.Find(path).Should().Be(first, "the previous association remains until the new manifest is published");

        Volatile.Write(ref failSecond, value: false);
        store.Versions(second).Should().BeEmpty("the first manifest was not published");
        store.Add(second, "test", secondSnapshot, "saved", secondFacts, secondAt);
        store.Find(path).Should().Be(second);
    }

    /// <summary>
    ///  A delayed older association cannot reclaim a path from a newer history.
    /// </summary>
    [TestMethod]
    public void ADelayedSaveCannotReclaimAnotherHistorysPath()
    {
        MediaHistory store = new(Path.Join(s_root, $"association-delay-{Guid.NewGuid():N}"));
        string path = Path.Join(s_root, $"delayed-owner-{Guid.NewGuid():N}.po");
        Guid older = Guid.NewGuid();
        Guid newer = Guid.NewGuid();
        MediumSnapshot snapshot = Snapshot(Bytes(512, 11));
        DateTime olderAt = new(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
        DateTime newerAt = olderAt.AddMinutes(1);
#pragma warning disable TOUKI0027
        HistoryVersion oldFacts = new(
            "",
            older,
            olderAt,
            "saved",
            "test",
            "test",
            WriteProtected: false,
            0,
            [])
        {
            Image = (path, "older")
        };
#pragma warning restore TOUKI0027

        HistoryVersion newFacts = oldFacts with { Medium = newer, When = newerAt, Image = (path, "newer") };
        long oldOrder = store.ReserveAssociation(older, path);
        store.Add(older, "test", snapshot, "saved", oldFacts, olderAt, associationOrder: oldOrder);
        store.Add(newer, "test", snapshot, "saved", newFacts, newerAt);
        store.Clear(newer);

        store.Add(older, "test", snapshot, "saved", oldFacts, olderAt, associationOrder: oldOrder);
        store.ReleaseAssociation(older, path, oldOrder);

        store.Find(path).Should().Be(newer);
    }

    /// <summary>
    ///  A new Save As association wins after clock rollback, and an old delayed retry cannot reclaim it.
    /// </summary>
    [TestMethod]
    public void SaveAsAssociationWinsWhenTheClockGoesBack()
    {
        string root = Path.Join(s_root, $"association-rollback-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"rollback-owner-{Guid.NewGuid():N}.po");
        Guid oldHistory = Guid.NewGuid();
        Guid savedHistory = Guid.NewGuid();
        MediumSnapshot oldSnapshot = Snapshot(Bytes(512, 11));
        MediumSnapshot savedSnapshot = Snapshot(Bytes(512, 12));
        DateTime future = new(2026, 12, 17, 12, 0, 0, DateTimeKind.Utc);
        DateTime rolledBack = future.AddHours(-1);
        HistoryVersion oldFacts = new("", oldHistory, future, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "old"),
        };

        HistoryVersion savedFacts = oldFacts with
        {
            Medium = savedHistory,
            When = rolledBack,
            Image = (path, "saved"),
        };

        bool failNew = false;
        void AtomicStaged(string temporary)
        {
            JsonObject manifest = JsonNode.Parse(File.ReadAllText(temporary))?.AsObject() ?? [];
            if (Volatile.Read(ref failNew) && manifest.String("id") is not null)
            {
                throw new IOException("new Save As before manifest");
            }
        }

        MediaHistory store = new(root) { AtomicStaged = AtomicStaged };
        long oldOrder = store.ReserveAssociation(oldHistory, path);
        store.Add(oldHistory, "test", oldSnapshot, "saved", oldFacts, future, associationOrder: oldOrder);
        long savedOrder = store.ReserveAssociation(savedHistory, path);
        Volatile.Write(ref failNew, value: true);
        Action save = () => store.Add(savedHistory, "test", savedSnapshot, "saved", savedFacts, rolledBack, associationOrder: savedOrder);
        save.Should().Throw<IOException>();
        Volatile.Write(ref failNew, value: false);
        store.Add(savedHistory, "test", savedSnapshot, "saved", savedFacts, rolledBack, associationOrder: savedOrder);
        store.ReleaseAssociation(savedHistory, path, savedOrder);
        store.Add(oldHistory, "test", oldSnapshot, "saved", oldFacts, future, associationOrder: oldOrder);
        store.ReleaseAssociation(oldHistory, path, oldOrder);

        MediaHistory reopened = new(root);
        reopened.Find(path).Should().Be(savedHistory);
        HistoryVersion saved = reopened.Versions(savedHistory).Should().ContainSingle().Which;
        reopened.Read(saved).Image.ToArray().Should().Equal(savedSnapshot.Image.ToArray());
    }

    /// <summary>
    ///  Retrying an inserted manifest completes successor repair, and repairs the nearest successor rather than a later one.
    /// </summary>
    [TestMethod]
    public void RetryingManifestCompletesImmediateSuccessorRepair()
    {
        Guid history = Guid.NewGuid();
        bool failRepair = false;
        int repairs = 0;
        string? cId = null;
        DateTime at = new(2026, 2, 1, 0, 0, 0, DateTimeKind.Utc);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        void AtomicStaged(string temporary)
        {
            JsonObject? manifest = JsonNode.Parse(File.ReadAllText(temporary)) as JsonObject;
            if (Volatile.Read(ref failRepair)
                && manifest?.String("id") == cId
                && Interlocked.Increment(ref repairs) == 1)
            {
                throw new InvalidDataException("successor repair failure");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"successor-repair-{Guid.NewGuid():N}"))
        { AtomicStaged = AtomicStaged };

        byte[] bytesC = Bytes(512, 1);
        bytesC[0] = 2;
        byte[] bytesB = Bytes(512, 1);
        bytesB[0] = 5;
        bytesB[64] = 6;
        byte[] bytesD = Bytes(512, 1);
        bytesD[0] = 3;
        bytesD[128] = 4;
        MediumSnapshot a = Snapshot(Bytes(512, 1));
        MediumSnapshot c = Snapshot(bytesC);
        MediumSnapshot d = Snapshot(bytesD);
        store.Add(history, "test", a, "checkpoint", captured: at);
        HistoryVersion cVersion = store.Add(history, "test", c, "checkpoint", captured: at.AddMinutes(2))
            ?? throw new InvalidOperationException("C was not added.");

        cId = cVersion.Id;
        HistoryVersion dVersion = store.Add(history, "test", d, "checkpoint", captured: at.AddMinutes(3))
            ?? throw new InvalidOperationException("D was not added.");

        store.Pin(history, dVersion.Id, pinned: true, "kept");

        MediumSnapshot b = Snapshot(bytesB);
        Volatile.Write(ref failRepair, value: true);
        Action first = () =>
        {
            store.Add(history, "test", b, "checkpoint", captured: at.AddMinutes(1));
        };

        first.Should().Throw<InvalidDataException>();

        Volatile.Write(ref failRepair, value: false);
        store.Add(history, "test", b, "checkpoint", captured: at.AddMinutes(1));
        HistoryVersion[] versions = store.Versions(history).ToArray();
        versions.Single(version => version.When == at.AddMinutes(2)).Differences?.String("summary")
            .Should().Be("bytes 0, 64");

        versions.Single(version => version.When == at.AddMinutes(3)).Differences?.String("summary")
            .Should().Be("bytes 0, 128");

        versions.Single(version => version.When == at.AddMinutes(3)).Pinned.Should().BeTrue();
    }

    /// <summary>
    ///  If C is deleted while B is staged, repair selects D as the current successor and preserves D's metadata.
    /// </summary>
    [TestMethod]
    public void RepairReselectsTheSuccessorAfterDeletion()
    {
        Guid history = Guid.NewGuid();
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool block = false;
        void ChunkStaged(string temporary)
        {
            if (Volatile.Read(ref block))
            {
                staged.Set();
                release.Wait();
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"successor-delete-{Guid.NewGuid():N}"))
        { ChunkStaged = ChunkStaged };

        DateTime at = new(2026, 3, 1, 0, 0, 0, DateTimeKind.Utc);
        byte[] bytesB = Bytes(512, 1);
        bytesB[0] = 2;
        bytesB[64] = 3;
        byte[] bytesD = Bytes(512, 1);
        bytesD[128] = 4;
        store.Add(history, "test", Snapshot(Bytes(512, 1)), "checkpoint", captured: at);
        HistoryVersion c = store.Add(
            history,
            "test",
            Snapshot(Bytes(512, 2)),
            "checkpoint",
            captured: at.AddMinutes(2)) ?? throw new InvalidOperationException("C was not added.");

        HistoryVersion d = store.Add(history, "test", Snapshot(bytesD), "checkpoint", captured: at.AddMinutes(3))
            ?? throw new InvalidOperationException("D was not added.");

        store.Pin(history, d.Id, pinned: true, "kept");

        Volatile.Write(ref block, value: true);
        Task adding = Task.Run(() => store.Add(
            history,
            "test",
            Snapshot(bytesB),
            "checkpoint",
            captured: at.AddMinutes(1)));

        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        store.Delete(history, c.Id);
        release.Set();
        adding.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        HistoryVersion repaired = store.Versions(history).Single(version => version.Id == d.Id);
        repaired.Differences?.String("summary").Should().Be("bytes 0, 64, 128");
        repaired.Pinned.Should().BeTrue();
        repaired.Label.Should().Be("kept");
    }

    /// <summary>
    ///  An unrelated older manifest is not needed for an add, but a successor within the same millisecond is.
    /// </summary>
    [TestMethod]
    public void AddIgnoresOlderManifestsButRepairsWithinTheSameMillisecond()
    {
        Guid history = Guid.NewGuid();
        DateTime at = new(2026, 3, 1, 0, 0, 0, DateTimeKind.Utc);
        string? unrelated = null;
        MediaHistory store = new(Path.Join(s_root, $"successor-millisecond-{Guid.NewGuid():N}"))
        {
            ManifestRead = path =>
            {
                if (Path.GetFileNameWithoutExtension(path) == unrelated)
                {
                    throw new IOException("The unrelated manifest is temporarily unreadable.");
                }
            }
        };

        HistoryVersion old = store.Add(history, "test", Snapshot(Bytes(512, 0)), "checkpoint", captured: at.AddSeconds(-2))
            ?? throw new InvalidOperationException("The old version was not added.");

        store.Add(history, "test", Snapshot(Bytes(512, 1)), "checkpoint", captured: at.AddSeconds(-1));
        byte[] later = Bytes(512, 1);
        later[0] = 2;
        HistoryVersion successor = store.Add(history, "test", Snapshot(later), "checkpoint", captured: at.AddTicks(2))
            ?? throw new InvalidOperationException("The successor was not added.");

        unrelated = old.Id;

        store.NewestCaptured(history).Should().Be(at.AddTicks(2));
        byte[] earlier = Bytes(512, 1);
        earlier[64] = 3;
        store.Add(history, "test", Snapshot(earlier), "checkpoint", captured: at.AddTicks(1)).Should().NotBeNull();

        store.Version(history, successor.Id).Differences?.String("summary").Should().Be("bytes 0, 64");
    }

    /// <summary>
    ///  If B is deleted after publication but before repair, no successor is rewritten against the missing version.
    /// </summary>
    [TestMethod]
    public void RepairSkipsWhenInsertedVersionWasDeleted()
    {
        Guid history = Guid.NewGuid();
        using ManualResetEventSlim published = new();
        using ManualResetEventSlim release = new();
        bool arm = false;
        void VersionPublished(HistoryVersion version)
        {
            if (!Volatile.Read(ref arm)) { return; }
            published.Set();
            release.Wait();
        }

        MediaHistory store = new(Path.Join(s_root, $"repair-deleted-{Guid.NewGuid():N}"))
        { VersionPublished = VersionPublished };

        DateTime at = new(2026, 4, 1, 0, 0, 0, DateTimeKind.Utc);
        store.Add(history, "test", Snapshot(Bytes(512, 1)), "checkpoint", captured: at);
        store.Add(history, "test", Snapshot(Bytes(512, 2)), "checkpoint", captured: at.AddMinutes(2));
        string? cBefore = store.Versions(history)[0].Differences?.String("summary");
        Volatile.Write(ref arm, value: true);
        Task adding = Task.Run(() => store.Add(
            history,
            "test",
            Snapshot(Bytes(512, 3)),
            "checkpoint",
            captured: at.AddMinutes(1)));

        published.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        HistoryVersion b = store.Versions(history).Single(version => version.When == at.AddMinutes(1));
        store.Delete(history, b.Id);
        release.Set();
        adding.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        store.Versions(history)[0].Differences?.String("summary").Should().Be(cBefore);
    }

    /// <summary>
    ///  When the currently failing snapshot itself exceeds the retry budget, its explicit retention failure is not
    ///  overwritten by the worker's ordinary I/O message.
    /// </summary>
    [TestMethod]
    public void AnOverBudgetFailedSnapshotRemainsExplicitlyUnresolved()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-over-budget-retry.po");
        void ChunkStaged(string _) => throw new InvalidDataException("store outage");
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { RetryByteLimit = 1 };
        keeper.Look([drive]);
        keeper.Flush();

        Write(drive, block: 7, 0x42);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().Contain("exceeded the retry retention limit");
        keeper.Failure.Should().NotContain("store outage",
            "the catch must not replace the explicit unrecoverable-retry status");
    }

    /// <summary>
    ///  Once an unchanged snapshot is persisted, a prior retention-limit warning for that exact version is resolved.
    /// </summary>
    [TestMethod]
    public void PersistingAnEvictedSnapshotClearsItsUnretainedFailure()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-evicted-version-retry.po");
        bool fail = false;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail)) { throw new InvalidDataException("store outage"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { RetryByteLimit = 1 };
        keeper.Look([drive]);
        keeper.Flush();
        Write(drive, block: 7, 0x42);
        long version = drive.Medium?.Version ?? throw new InvalidOperationException("The drive is empty.");

        Volatile.Write(ref fail, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("exceeded the retry retention limit");

        Volatile.Write(ref fail, value: false);
        drive.Medium?.Version.Should().Be(version);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
#pragma warning disable TOUKI0027 // Keep the exact medium and keeper recovery identity together.
        Guid history = MediaActions.HistoryId(
            drive.Medium ?? throw new InvalidOperationException("The drive is empty."), drive, keeper.RecoveryId);
#pragma warning restore TOUKI0027
        store.Versions(history).Should().Contain(version => version.Why == "checkpoint");
    }

    /// <summary>
    ///  A checkpoint without an image association cannot clear an evicted saved-image history write.
    /// </summary>
    [TestMethod]
    public void CheckpointCannotClearAnUnretainedImageAssociation()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-evicted-save-as.po");
        bool fail = false;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail)) { throw new InvalidDataException("store outage"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { RetryByteLimit = 1 };
        keeper.Look([drive]);
        keeper.Flush();

        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 7, 0x42);
        DiskSource savedImage = new(
            Guid.NewGuid(),
            "saved-as.po",
            Codec: null,
            new FileRevision(1, DateTime.UtcNow, "saved-image-hash"));

        Volatile.Write(ref fail, value: true);
        keeper.Saved(drive, medium, "test", medium.Snapshot(), savedImage);
        keeper.Flush();
        keeper.Failure.Should().Contain("exceeded the retry retention limit");

        Volatile.Write(ref fail, value: false);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("exceeded the retry retention limit");

        keeper.Saved(drive, medium, "test", medium.Snapshot(), savedImage);
        keeper.Flush();
        keeper.Failure.Should().BeNull("only a successful history write with the accepted image facts resolves the loss");
    }

    /// <summary>
    ///  A different medium instance at the same history and local version cannot clear an evicted failure.
    /// </summary>
    [TestMethod]
    public void AnotherMediumInstanceCannotClearAnUnretainedFailure()
    {
        (Apple2Disk35Drive drive, string image) = Drive("history-evicted-instance.po");
        bool fail = false;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail)) { throw new InvalidDataException("store outage"); }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        string id = $"test-{Guid.NewGuid():N}";
        using HistoryKeeper keeper = new(id, "Apple IIe", store) { RetryByteLimit = 1 };
        keeper.Look([drive]);
        keeper.Flush();
        IMedium failed = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(failed, drive, id);
        Write(drive, block: 7, 0x42);
        long failedVersion = failed.Version;

        Volatile.Write(ref fail, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("retention limit");

        drive.Unmount();
        Apple2Loader.Insert(drive, image);
        Write(drive, block: 7, 0x42);
        IMedium replacement = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        replacement.Should().NotBeSameAs(failed);
        MediaActions.KeepHistoryId(replacement, history);
        MediaActions.HistoryId(replacement, drive, id).Should().Be(history);
        replacement.Version.Should().Be(failedVersion);

        Volatile.Write(ref fail, value: false);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().Contain("retention limit", "the new medium cannot resolve the old instance's warning");
    }

    /// <summary>
    ///  Retry suppression is scoped to the medium instance, not just matching history and local version numbers.
    /// </summary>
    [TestMethod]
    public void AFailedRetryDoesNotSuppressAnotherMountedMediumInstance()
    {
        (Apple2Disk35Drive first, string image) = Drive("history-retry-instance.po");
        (Apple2Disk35Drive second, _) = Drive("history-retry-instance-other.po");
        second.Unmount();
        Apple2Loader.Insert(second, image);
        bool fail = false;
        int attempts = 0;
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        void ChunkStaged(string _)
        {
            if (!Volatile.Read(ref fail)) { return; }
            int attempt = Interlocked.Increment(ref attempts);
            if (attempt == 1)
            {
                throw new InvalidDataException("first medium retry");
            }

            if (attempt == 2)
            {
                staged.Set();
                release.Wait();
                throw new InvalidDataException("first medium retry");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkWriteParallelism = 1,
            ChunkStaged = ChunkStaged,
        };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([first, second]);
        keeper.Flush();
        IMedium firstMedium = first.Medium ?? throw new InvalidOperationException("The drive is empty.");
        IMedium secondMedium = second.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(firstMedium, first, keeper.RecoveryId);
        MediaActions.KeepHistoryId(secondMedium, history);
        MediaActions.HistoryId(secondMedium, second, keeper.RecoveryId).Should().Be(history);

        Write(first, block: 7, 0x42);
        Write(second, block: 7, 0x43);
        Volatile.Write(ref fail, value: true);
        keeper.Look([first], why: "checkpoint");
        keeper.Flush();
        keeper.Look([], why: "checkpoint");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Look([second], why: "checkpoint");
        release.Set();
        keeper.Flush();
        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        store.Versions(history).Should().HaveCount(3, "a different mount with the same local version is not suppressed");
        IMedium secondNow = second.Medium ?? throw new InvalidOperationException("The drive is empty.");
        store.Read(store.Versions(history)[0]).Image.ToArray().Should().Equal(secondNow.Snapshot().Image.ToArray());
    }

    /// <summary>
    ///  A retry remains in flight from stored manifest through kept/retry removal, so a checkpoint cannot duplicate it.
    /// </summary>
    [TestMethod]
    public void ARetryCannotBeDuplicatedDuringCompletion()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-retry-completion.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool fail = false;
        int attempts = 0;
        void ChunkStaged(string _)
        {
            if (Volatile.Read(ref fail) && Interlocked.Increment(ref attempts) == 1)
            {
                throw new InvalidDataException("retry completion failure");
            }
        }

        void RetryCompleting()
        {
            staged.Set();
            release.Wait();
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ChunkStaged = ChunkStaged };
        using ManualResetEventSlim decision = new();
        using ManualResetEventSlim decisionRelease = new();
        using ManualResetEventSlim handoff = new();
        bool checkpointOnce = false;
        void DecisionStaged()
        {
            if (!Volatile.Read(ref checkpointOnce)) { return; }
            decision.Set();
            decisionRelease.Wait();
        }

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            RetryCompleting = RetryCompleting,
            RetryHandoffStaged = handoff.Set,
            DecisionStaged = DecisionStaged,
        };

        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref fail, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        Task retrying = Task.Run(() => keeper.Look([], why: "checkpoint"));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        Volatile.Write(ref checkpointOnce, value: true);
        Task checkpoint = Task.Run(() => keeper.Look([drive], why: "checkpoint"));
        decision.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        release.Set();
        handoff.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue("the retry stored its manifest and is waiting for handoff");
        retrying.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        decisionRelease.Set();
        checkpoint.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();

        store.Versions(history).Should().HaveCount(2);
    }

    /// <summary>
    ///  Clearing one history does not forget another history's unchanged-version bookkeeping.
    /// </summary>
    [TestMethod]
    public void ClearingOneHistoryKeepsOtherHistoriesDeduplicated()
    {
        (Apple2Disk35Drive first, _) = Drive("history-clear-dedup-a.po");
        (Apple2Disk35Drive second, _) = Drive("history-clear-dedup-b.po");
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([first, second]);
        keeper.Flush();
        IMedium firstMedium = first.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid firstHistory = MediaActions.HistoryId(firstMedium, first, keeper.RecoveryId);

        keeper.Clear(firstHistory);
        keeper.Look([second], why: "checkpoint");
        keeper.Flush();

        IMedium secondMedium = second.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid secondHistory = MediaActions.HistoryId(secondMedium, second, keeper.RecoveryId);
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "inserted");

        keeper.ForgetKept(firstHistory);
        keeper.Look([first, second], why: "checkpoint");
        keeper.Flush();
        store.Versions(secondHistory).Should().ContainSingle(version => version.Why == "inserted",
            "preference invalidation of first does not re-add unchanged second");
    }

    /// <summary>
    ///  Changing a history preference after accepting a save cannot cancel the queued write.
    /// </summary>
    [TestMethod]
    public void ChangingHistoryPreferenceDoesNotCancelAnAcceptedWrite()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-preference-race.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool stage = false;
        void WriteStaged()
        {
            if (!Volatile.Read(ref stage)) { return; }
            staged.Set();
            release.Wait();
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store) { WriteStaged = WriteStaged };
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref stage, value: true);
        string saved = Path.Join(s_root, $"history-preference-race-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };

        Task saving = Task.Run(() => MediaActions.Device(drive, "save", save));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.Chose(history, own: false);
        keeper.ForgetKept(history);
        release.Set();
        saving.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();

        store.Versions(history).Should().ContainSingle(version => version.Why == "saved",
            "accepted work is not cancelled by a later preference choice");
    }

    /// <summary>
    ///  A manifest committed before medium metadata repairs that metadata when the retry deduplicates the manifest.
    /// </summary>
    [TestMethod]
    public void AFailedMediumMetadataWriteIsRepairedByRetry()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-metadata-repair.po");
        int attempts = 0;
        bool fail = false;
        void AtomicStaged(string temporary)
        {
            if (Volatile.Read(ref fail)
                && Path.GetFileName(temporary).StartsWith("medium.json.", StringComparison.Ordinal)
                && Interlocked.Increment(ref attempts) == 1)
            {
                throw new InvalidDataException("medium metadata failure");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { AtomicStaged = AtomicStaged };
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Write(drive, block: 7, 0x42);
        string saved = Path.Join(s_root, $"history-metadata-repair-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };
        Volatile.Write(ref fail, value: true);
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);
        keeper.Flush();
        keeper.Failure.Should().Contain("medium metadata failure");
        store.Find(saved).Should().BeNull();
        store.Describe(history, path: null, own: true);

        Write(drive, block: 7, 0x43);
        MediumSnapshot later = medium.Snapshot();
        store.Add(history, medium.GetType().Name, later, "checkpoint");

        Volatile.Write(ref fail, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        store.Find(saved).Should().Be(history);
        store.OwnChoice(history).Should().BeTrue("metadata repair keeps preference fields");
        List<HistoryVersion> versions = store.Versions(history);
        HistoryVersion savedVersion = versions.Single(version => version.Image is not null && version.Image.Value.Path == saved);
        savedVersion.Why.Should().Be("saved");
        store.Versions(history)[0].Why.Should().Be("checkpoint");
    }

    /// <summary>
    ///  Clearing one history explicitly resolves only its failed work and leaves another history's exact retry and
    ///  unresolved failure intact.
    /// </summary>
    [TestMethod]
    public void ClearingOneHistoryPreservesAnotherHistorysFailedWrite()
    {
        (Apple2Disk35Drive clearedDrive, _) = Drive("history-clear-one.po");
        (Apple2Disk35Drive keptDrive, _) = Drive("history-keep-one.po");
        int attempts = 0;
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkWriteParallelism = 1,
            ChunkStaged = _ =>
            {
                if (Volatile.Read(ref armed) && Interlocked.Increment(ref attempts) <= 2)
                {
                    throw new InvalidDataException("transient selected history write");
                }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([clearedDrive, keptDrive]);
        keeper.Flush();
        Write(clearedDrive, block: 7, 0x42);
        Write(keptDrive, block: 8, 0x43);
        IMedium clearedMedium = clearedDrive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        IMedium keptMedium = keptDrive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid cleared = MediaActions.HistoryId(clearedMedium, clearedDrive, keeper.RecoveryId);
        Guid kept = MediaActions.HistoryId(keptMedium, keptDrive, keeper.RecoveryId);
        Volatile.Write(ref armed, value: true);

        keeper.Look([clearedDrive, keptDrive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("transient selected history write");

        keeper.Clear(cleared);
        keeper.Failure.Should().Contain("transient selected history write",
            "clearing one history does not resolve another history's failed write");

        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        store.Versions(cleared).Should().BeEmpty();
        store.Versions(kept).Should().ContainSingle(version => version.Why == "checkpoint");
    }

    /// <summary>
    ///  A failed clear is returned to its caller without leaving a warning after a successful per-history retry.
    /// </summary>
    [TestMethod]
    public void AFailedClearDoesNotLeaveAWorkerWarningAfterRecovery()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-clear-retry.po");
        bool failDelete = false;
        void ClearDeleteStaged(string _)
        {
            if (Volatile.Read(ref failDelete))
            {
                throw new IOException("clear delete failed");
            }
        }

        string root = Path.Join(s_root, $"store-{Guid.NewGuid():N}");
        MediaHistory store = new(root) { ClearDeleteStaged = ClearDeleteStaged };
        HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history = MediaActions.HistoryId(medium, drive, keeper.RecoveryId);

        Volatile.Write(ref failDelete, value: true);
        Action clear = () => keeper.Clear(history);
        clear.Should().Throw<IOException>().WithMessage("clear delete failed");
        Volatile.Write(ref failDelete, value: false);

        keeper.Failure.Should().BeNull();
        keeper.Clear(history).Should().Be(1);
        keeper.Finish(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.FinishOutcome.Should().NotBeNull();
        keeper.FinishOutcome.Value.Failure.Should().BeNull();
    }

    /// <summary>
    ///  A clear that deleted manifests invalidates kept state even if collection then fails, without dropping retries.
    /// </summary>
    [TestMethod]
    public void APartiallyFailedClearRecreatesAnUnchangedSnapshot()
    {
        (Apple2Disk35Drive clearedDrive, _) = Drive("history-partial-clear.po");
        (Apple2Disk35Drive retryDrive, _) = Drive("history-partial-clear-retry.po");
        string retryImagePath = Path.Join(s_root, $"history-partial-clear-retry-{Guid.NewGuid():N}.po");
        MediaActions.Device(retryDrive, "save", new JsonObject
        {
            ["path"] = retryImagePath,
        });

        bool failSnapshot = false;
        bool failCollection = false;
        int freshAdds = 0;
        byte[] retryImage = [];
        void CollectionStaged()
        {
            if (Volatile.Read(ref failCollection))
            {
                throw new IOException("clear collection failed");
            }
        }

        void ChunkStaged(string temporary)
        {
            if (!Volatile.Read(ref failSnapshot)) { return; }
            byte[] chunk = File.ReadAllBytes(temporary);
            for (int offset = 0; offset < retryImage.Length; offset += MediaHistory.ChunkSize)
            {
                int length = Math.Min(MediaHistory.ChunkSize, retryImage.Length - offset);
                if (chunk.AsSpan().SequenceEqual(retryImage.AsSpan(offset, length)))
                {
                    throw new IOException("unrelated retry");
                }
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = ChunkStaged,
            CollectionStaged = CollectionStaged,
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store)
        {
            WriteStaged = () => Interlocked.Increment(ref freshAdds),
        };

        keeper.Look([clearedDrive, retryDrive]);
        keeper.Flush();
        IMedium clearedMedium = clearedDrive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        IMedium retryMedium = retryDrive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid first = MediaActions.HistoryId(clearedMedium, clearedDrive, keeper.RecoveryId);
        Guid second = MediaActions.HistoryId(retryMedium, retryDrive, keeper.RecoveryId);

        Write(retryDrive, block: 7, 0x42);
        retryImage = retryDrive.Medium?.Snapshot().Image.ToArray() ?? throw new InvalidOperationException();
        Volatile.Write(ref failSnapshot, value: true);
        keeper.Look([retryDrive], why: "checkpoint");
        keeper.Flush();
        keeper.Failure.Should().Contain("unrelated retry");

        Volatile.Write(ref failCollection, value: true);
        Action clear = () => keeper.Clear(first);
        clear.Should().Throw<IOException>().WithMessage("clear collection failed");
        Volatile.Write(ref failCollection, value: false);

        Volatile.Write(ref freshAdds, 0);
        keeper.Look([clearedDrive, retryDrive], why: "checkpoint");
        keeper.Flush();
        store.Versions(first).Should().ContainSingle("the unchanged snapshot is recreated");
        Volatile.Read(ref freshAdds).Should().Be(1, "only the affected history queues a snapshot");
        keeper.Failure.Should().Contain("unrelated retry");
        store.Versions(second).Should().ContainSingle(version => version.Why == "inserted");
    }

    /// <summary>
    ///  Each active-keeper clear path waits for a write already queued, so that write cannot put its manifest back
    ///  after the clear or mark the deleted snapshot kept.
    /// </summary>
    /// <param name="clear">The clear action to coordinate.</param>
    [TestMethod]
    [DataRow("clearHistory")]
    [DataRow("history")]
    [DataRow("clearAll")]
    public void ClearHistoryWinsOverAQueuedWrite(string clear)
    {
        (Apple2Disk35Drive drive, _) = Drive($"history-clear-race-{clear}.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool armed = false;
        int blocks = 0;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (Volatile.Read(ref armed) && Interlocked.Exchange(ref blocks, 1) == 0)
                {
                    staged.Set();
                    release.Wait();
                }
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        keeper.Look([drive]);
        keeper.Flush();
        Write(drive, block: 7, 0x42);
        Guid history = MediaActions.HistoryId(drive.Medium ?? throw new InvalidOperationException("The drive is empty."), drive, keeper.RecoveryId);
        Volatile.Write(ref armed, value: true);
        keeper.Look([drive], why: "checkpoint");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        Task clearing = Task.Run(() =>
        {
            if (clear == "clearAll")
            {
                MediaActions.HistoryRequest([drive], new JsonObject { ["clearAll"] = true });
            }
            else if (clear == "history")
            {
                MediaActions.Device(drive, "history", new JsonObject
                {
                    ["clear"] = true,
                });
            }
            else
            {
                MediaActions.Device(drive, clear, []);
            }
        });

        clearing.Wait(50).Should().BeFalse("clear waits behind the write already using the keeper");
        release.Set();
        clearing.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        store.Versions(history).Should().BeEmpty("the queued write finishes before, not after, the clear");
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        store.Versions(history).Should().ContainSingle().Which.Why.Should().Be("checkpoint");
    }

    /// <summary>
    ///  A synchronous lookup failure uses the history status path, and recovering the lookup does not hide a history
    ///  write that failed on the worker at the same time.
    /// </summary>
    [TestMethod]
    public void AFailedHistoryLookupReportsAndDoesNotHideAWriteFailure()
    {
        ThrowingMedium medium = new();
        ThrowingSlot slot = new(medium);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        using ManualResetEventSlim retryStaged = new();
        using ManualResetEventSlim retryRelease = new();
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (!Volatile.Read(ref armed)) { return; }
                staged.Set();
                release.Wait();
                throw new InvalidDataException("worker history failure");
            }
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Test", store)
        {
            RetryStaged = () =>
            {
                retryStaged.Set();
                retryRelease.Wait();
            },
        };

        List<string?> statuses = [];
        keeper.StatusChanged = statuses.Add;
        Volatile.Write(ref armed, value: true);
        keeper.Look([slot]);
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        medium.Throw = true;
        keeper.Look([slot], why: "stopped");
        keeper.Failure.Should().Contain("lookup history failure");
        statuses.Should().Contain("lookup history failure");

        release.Set();
        keeper.Flush();
        keeper.Failure.Should().Contain("worker history failure");

        medium.Throw = false;
        Volatile.Write(ref armed, value: false);
        Task retrying = Task.Run(() => keeper.Look([slot], why: "stopped"));
        retryStaged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Failure.Should().Contain("worker history failure",
            "a successful lookup does not clear the outstanding worker failure");

        retryRelease.Set();
        retrying.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        keeper.Flush();
        keeper.Failure.Should().BeNull();
        statuses[^1].Should().BeNull();
    }

    /// <summary>
    ///  A first Look whose snapshot fails is still the medium's first accepted look when the next Look succeeds.
    /// </summary>
    [TestMethod]
    public void AFailedFirstSnapshotDoesNotConsumeFirstSeen()
    {
        ThrowingMedium medium = new() { Throw = true };
        ThrowingSlot slot = new(medium);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Test", store);

        keeper.Look([slot]);
        keeper.Failure.Should().Contain("lookup history failure");
        store.Versions(MediaActions.HistoryId(medium, slot, keeper.RecoveryId)).Should().BeEmpty();

        medium.Throw = false;
        keeper.Look([slot]);
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        store.Versions(MediaActions.HistoryId(medium, slot, keeper.RecoveryId))
            .Should().ContainSingle().Which.Why.Should().Be("built");
    }

    /// <summary>
    ///  Decision paths propagate a transient manifest I/O failure, while tolerant listing records it.
    /// </summary>
    [TestMethod]
    public void AManifestReadFailurePropagatesFromWriteDecisions()
    {
        Guid history = Guid.NewGuid();
        bool fail = false;
        string? manifest = null;
        void ManifestRead(string path)
        {
            if (Volatile.Read(ref fail) && path == manifest)
            {
                throw new IOException("transient manifest read failure");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { ManifestRead = ManifestRead };
        (string Path, string Sha256) image = (Path.Join(s_root, "strict-image.po"), "hash");
        store.Add(
            history,
            "test",
            Snapshot(Bytes(512, 1)),
            "checkpoint",
            new("", history, DateTime.UtcNow, "checkpoint", "test", "test", WriteProtected: false, 0, [])
            { Image = image });

        manifest = Directory.EnumerateFiles(store.Root, "*" + ".json", SearchOption.AllDirectories)
            .Single(path => Path.GetFileNameWithoutExtension(path) != "medium");

        string mediumPath = Directory.EnumerateFiles(store.Root, "medium.json", SearchOption.AllDirectories).Single();
        string metadata = File.ReadAllText(mediumPath);
        string manifestFolder = Path.GetDirectoryName(manifest) ?? throw new InvalidOperationException("No manifest folder.");
        int before = Directory.EnumerateFiles(manifestFolder, "*.json").Count();
        Volatile.Write(ref fail, value: true);

        Action decision = () => store.Add(
            history,
            "test",
            Snapshot(Bytes(512, 2)),
            "saved",
            new("", history, DateTime.UtcNow, "saved", "test", "test", WriteProtected: false, 0, [])
            { Image = (Path.Join(s_root, "changed-image.po"), "changed") });

        decision.Should().Throw<IOException>().WithMessage("transient manifest read failure");
        Directory.EnumerateFiles(manifestFolder, "*.json").Count().Should().Be(before);
        File.ReadAllText(mediumPath).Should().Be(metadata);

        List<string> unreadable = [];
        store.Versions(history, unreadable);
        unreadable.Should().ContainSingle();
        Volatile.Write(ref fail, value: false);
        store.Versions(history).Should().ContainSingle();
    }

    /// <summary>
    ///  A later failure-state transition cannot report through a status callback before an earlier transition's
    ///  callback has finished.
    /// </summary>
    [TestMethod]
    public void ConcurrentHistoryStatusTransitionsStayInStateOrder()
    {
        ThrowingMedium medium = new();
        ThrowingSlot slot = new(medium);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));
        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Test", store);
        using ManualResetEventSlim first = new();
        using ManualResetEventSlim release = new();
        List<string?> statuses = [];
        int callbacks = 0;
        keeper.StatusChanged = failure =>
        {
            if (Interlocked.Increment(ref callbacks) == 1)
            {
                first.Set();
                release.Wait();
            }

            lock (statuses) { statuses.Add(failure); }
        };

        medium.Throw = true;
        Task failed = Task.Run(() => keeper.Look([slot], why: "stopped"));
        first.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        medium.Throw = false;
        Task recovered = Task.Run(() => keeper.Look([slot], why: "stopped"));
        recovered.Wait(50).Should().BeFalse("the later callback cannot pass the earlier transition");
        release.Set();
        Task.WhenAll(failed, recovered).Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        keeper.Flush();

        statuses.Should().Equal("lookup history failure", null);
    }

    /// <summary>
    ///  A write still pending when shutdown times out is reported immediately, even though its worker callback can no
    ///  longer answer a stopped session.
    /// </summary>
    [TestMethod]
    public void AHistoryWriteThatOutlastsShutdownIsReportedIncomplete()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-shutdown.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (!Volatile.Read(ref armed)) { return; }
                staged.Set();
                release.Wait();
            }
        };

        string recovery = $"test-{Guid.NewGuid():N}";
        using (HistoryKeeper first = new(recovery, "Apple IIe", store))
        {
            first.Look([drive]);
            first.Flush();
        }

        Write(drive, block: 7, 0x42);
        HistoryKeeper keeper = new(recovery, "Apple IIe", store);
        Volatile.Write(ref armed, value: true);
        keeper.Look([drive], why: "stopped");
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        keeper.Finish(TimeSpan.FromMilliseconds(20)).Should().BeFalse();
        release.Set();
        SpinWait.SpinUntil(() => keeper.Failure is null, TimeSpan.FromSeconds(10)).Should().BeTrue();

        List<string> reported = [];
        DebugSession.ReportStoppedHistoryFailure(keeper.FinishOutcome, reported.Add);
        reported.Should().ContainSingle().Which.Should().Contain("history writes did not finish within 0.02 seconds");
    }

    /// <summary>
    ///  Stop does not wait for collection, and reopening the store respects its most recent completed pass.
    /// </summary>
    [TestMethod]
    public void ABlockedThinningDoesNotDelayStopOrRunAgainImmediately()
    {
        DateTime now = new(2026, 9, 1, 14, 0, 0, DateTimeKind.Utc);
        using ManualResetEventSlim collecting = new();
        using ManualResetEventSlim release = new();
        int passes = 0;
        int reads = 0;
        string root = Path.Join(s_root, $"store-{Guid.NewGuid():N}");
        MediaHistory store = new(root, () => now)
        {
            ManifestRead = _ => Interlocked.Increment(ref reads),
            CollectionStaged = () =>
            {
                Interlocked.Increment(ref passes);
                collecting.Set();
                release.Wait();
            },
        };

        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(512, seed: 72);
        store.Add(medium, "Test", Snapshot(bytes), "stopped");
        Volatile.Write(ref reads, 0);
        using HistoryKeeper first = new(recoveryId: null, machine: null, store);
        try
        {
            first.Finish(TimeSpan.FromMilliseconds(50)).Should().BeTrue();
            collecting.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
            first.FinishOutcome.Should().Be(new HistoryFinishOutcome(Completed: true, Failure: null));
        }
        finally
        {
            release.Set();
            first.Flush();
        }

        Volatile.Read(ref reads).Should().Be(1, "collection reuses the chunk list for the valid manifest");
        now = now.AddMinutes(9);
        StopAgain();
        Volatile.Read(ref passes).Should().Be(1);
        now = now.AddMinutes(1);
        StopAgain();
        Volatile.Read(ref passes).Should().Be(2);
        store.Read(store.Versions(medium).Should().ContainSingle().Which).Image.ToArray().Should().Equal(bytes);

        void StopAgain()
        {
            MediaHistory reopened = new(root, () => now) { CollectionStaged = () => Interlocked.Increment(ref passes) };
            using HistoryKeeper next = new(recoveryId: null, machine: null, reopened);
            next.Finish(TimeSpan.FromMilliseconds(50)).Should().BeTrue();
            next.Flush();
        }
    }

    /// <summary>
    ///  The first write of a short session services an overdue store without waiting for Stop.
    /// </summary>
    [TestMethod]
    public void AFirstWriteThinsWithoutFinish()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-first-write-thin.po");
        DateTime now = new(2026, 9, 1, 14, 0, 0, DateTimeKind.Utc);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now);
        Guid medium = Guid.NewGuid();
        HistoryVersion older = store.Add(medium, "Test", Snapshot(Bytes(512, seed: 72)), "checkpoint", captured: now.AddHours(-3))
            ?? throw new InvalidOperationException("No old version.");

        HistoryVersion newer = store.Add(medium, "Test", Snapshot(Bytes(512, seed: 73)), "checkpoint")
            ?? throw new InvalidOperationException("No new version.");

        using HistoryKeeper keeper = new(recoveryId: null, machine: null, store) { ThinTarget = 1 };
        keeper.Look([drive]);
        keeper.Flush();

        store.Versions(medium).Select(version => version.Id).Should().Equal(newer.Id);
        store.Read(newer).Image.ToArray().Should().Equal(Bytes(512, seed: 73));
        store.HasChunk(older.Chunks[0], length: 512).Should().BeTrue("the orphan is still in the collection grace window");
        keeper.FinishOutcome.Should().BeNull();
    }

    /// <summary>
    ///  A capture read blocked in the store does not hold the failure-state lock needed to report Finish timeout.
    /// </summary>
    [TestMethod]
    public void ABlockedCaptureReadDoesNotBlockFinishOutcome()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-capture-timeout.po");
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        bool armed = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            CaptureRead = _ =>
            {
                if (!Volatile.Read(ref armed)) { return; }
                staged.Set();
                release.Wait();
            },
        };

        string recovery = $"test-{Guid.NewGuid():N}";
        using (HistoryKeeper first = new(recovery, "Apple IIe", store))
        {
            first.Look([drive]);
            first.Flush();
        }

        Write(drive, block: 7, 0x42);
        HistoryKeeper keeper = new(recovery, "Apple IIe", store);
        Volatile.Write(ref armed, value: true);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        keeper.Saved(drive, medium, "test", medium.Snapshot(), MediaActions.Source(medium));
        staged.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();

        Task<bool> finishing = Task.Run(() => keeper.Finish(TimeSpan.FromMilliseconds(20)));
        finishing.Wait(TimeSpan.FromSeconds(5)).Should().BeTrue();
        finishing.Result.Should().BeFalse();
        keeper.FinishOutcome?.Failure.Should().Contain("did not finish");
        release.Set();
        keeper.Flush();
    }

    /// <summary>
    ///  A retry that never claimed a path cannot remove a newer history's accepted association.
    /// </summary>
    [TestMethod]
    public void AnUnclaimedSaveRetryCannotReclaimANewerPathOwner()
    {
        string root = Path.Join(s_root, $"retry-owner-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"retry-owner-{Guid.NewGuid():N}.po");
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        MediumSnapshot a = Snapshot(Bytes(512, 61));
        MediumSnapshot b = Snapshot(Bytes(512, 62));
        File.WriteAllBytes(path, b.Image.ToArray());
        bool failRead = false;
        MediaHistory store = new(root)
        {
            ManifestRead = _ =>
            {
                if (Volatile.Read(ref failRead)) { throw new IOException("before association"); }
            },
        };

        HistoryVersion factsA = new("", first, When: default, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "a"),
        };

        HistoryVersion factsB = factsA with { Medium = second, Image = (path, "b") };
        store.Add(first, "test", Snapshot(Bytes(512, 60)), "checkpoint");
        long order = store.ReserveAssociation(first, path);
        Volatile.Write(ref failRead, value: true);
        Action failed = () => store.Add(first, "test", a, "saved", factsA, new DateTime(2026, 1, 1), associationOrder: order);
        failed.Should().Throw<IOException>();
        Volatile.Write(ref failRead, value: false);
        store.Add(second, "test", b, "saved", factsB, new DateTime(2026, 1, 2));
        store.Add(
            first,
            "test",
            a,
            "saved",
            factsA,
            new DateTime(2026, 1, 1),
            associationOrder: order);

        store.ReleaseAssociation(first, path, order);
        store.Find(path).Should().Be(second);
        store.Read(store.Versions(first).Single(version => version.Why == "saved")).Image.ToArray().Should().Equal(a.Image.ToArray());
        store.Read(store.Versions(second)[0]).Image.ToArray().Should().Equal(b.Image.ToArray());
        File.ReadAllBytes(path).Should().Equal(b.Image.ToArray());
    }

    /// <summary>
    ///  A new accepted Save As whose strict read failed before claim still supersedes the old path owner on retry.
    /// </summary>
    [TestMethod]
    public void AnUnclaimedSaveRetrySupersedesThePreviousPathOwner()
    {
        string root = Path.Join(s_root, $"retry-previous-owner-{Guid.NewGuid():N}");
        string path = Path.Join(s_root, $"retry-previous-owner-{Guid.NewGuid():N}.po");
        Guid oldHistory = Guid.NewGuid();
        Guid savedHistory = Guid.NewGuid();
        MediumSnapshot old = Snapshot(Bytes(512, 71));
        MediumSnapshot saved = Snapshot(Bytes(512, 72));
        bool failRead = false;
        MediaHistory store = new(root)
        {
            VersionsRead = history =>
            {
                if (Volatile.Read(ref failRead) && history == savedHistory)
                {
                    throw new IOException("before accepted association");
                }
            },
        };

        HistoryVersion oldFacts = new("", oldHistory, When: default, "saved", "test", "test", WriteProtected: false, 0, [])
        {
            Image = (path, "old"),
        };

        HistoryVersion savedFacts = oldFacts with { Medium = savedHistory, Image = (path, "new") };
        store.Add(oldHistory, "test", old, "saved", oldFacts);

        long order = store.ReserveAssociation(savedHistory, path);
        Volatile.Write(ref failRead, value: true);
        Action failed = () => store.Add(savedHistory, "test", saved, "saved", savedFacts, new DateTime(2026, 1, 2), associationOrder: order);
        failed.Should().Throw<IOException>().WithMessage("before accepted association");
        Volatile.Write(ref failRead, value: false);
        store.Find(path).Should().Be(oldHistory);
        store.Versions(savedHistory).Should().BeEmpty("the failing save has not published a manifest");
        store.Add(
            savedHistory,
            "test",
            saved,
            "saved",
            savedFacts,
            new DateTime(2026, 1, 2),
            associationOrder: order);

        store.ReleaseAssociation(savedHistory, path, order);
        store.Find(path).Should().Be(savedHistory);
        store.Read(store.Versions(savedHistory).Single()).Image.ToArray().Should().Equal(saved.Image.ToArray());
    }

    /// <summary>
    ///  History status callbacks are drained in the order their failures and recoveries occurred even if the first
    ///  callback waits.
    /// </summary>
    [TestMethod]
    public void HistoryStatusTransitionsAreSerialized()
    {
        SerialActionQueue queue = new();
        using ManualResetEventSlim entered = new();
        using ManualResetEventSlim release = new();
        using ManualResetEventSlim done = new();
        List<string> seen = [];

        void Failure()
        {
            entered.Set();
            release.Wait();
            seen.Add("failure");
        }

        void Recovered()
        {
            seen.Add("recovered");
            done.Set();
        }

        queue.Enqueue(Failure);
        entered.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        queue.Enqueue(Recovered);

        Thread.Sleep(50);
        lock (seen) { seen.Should().BeEmpty("the recovery callback cannot pass the queued failure"); }
        release.Set();
        done.Wait(TimeSpan.FromSeconds(10)).Should().BeTrue();
        seen.Should().Equal("failure", "recovered");
    }

    /// <summary>
    ///  A concrete history write failure is reported once, and its successful retry reports one recovery.
    /// </summary>
    [TestMethod]
    public void AHistoryWriteReportsOneFailureAndOneRecovery()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-status-once.po");
        bool fail = false;
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            ChunkStaged = _ =>
            {
                if (Volatile.Read(ref fail)) { throw new IOException("one concrete failure"); }
            },
        };

        using HistoryKeeper keeper = new($"test-{Guid.NewGuid():N}", "Apple IIe", store);
        List<string?> statuses = [];
        keeper.Look([drive]);
        keeper.Flush();
        keeper.StatusChanged = statuses.Add;
        Write(drive, block: 7, 0x42);
        Volatile.Write(ref fail, value: true);
        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();
        Volatile.Write(ref fail, value: false);
        keeper.Look([], why: "checkpoint");
        keeper.Flush();

        statuses.Should().Equal("one concrete failure", null);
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

        JsonObject undo = [];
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
        MediaActions.Device(drive, "revert", [], Machine(drive));
        MediaActions.Device(drive, "saveVersion", Args(checkpoint))?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(image).AsSpan(3 * 512, 512).ToArray().Should().AllBeEquivalentTo((byte)0x55);
        drive.Media?.Changed.Should().BeTrue("the disk is the image as it was, not the version written over it");
        keeper.Flush();
        JsonObject written = (MediaActions.History(drive, []).Array("versions") ?? [])[0]?.AsObject() ?? [];
        written.String("why").Should().Be("saved", "the version written over the image is the one the image now matches");
        written.Object("image")?.String("sha256").Should().Be(Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(image))));

        // Save As makes the disk another image's, with its own history.
        string other = Path.Join(s_root, $"other-{Guid.NewGuid():N}.po");
        JsonObject save = [];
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

        JsonObject off = [];
        off["enabled"] = false;
        MediaActions.Device(drive, "history", off);
        Write(drive, block: 9, 0x77);
        keeper.Look([drive], why: "checkpoint");
        JsonObject on = [];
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
        MediaActions.Device(drive, "clearHistory", [])?.Int("cleared").Should().Be(1);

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
        JsonObject off = [];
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
        MediaActions.Device(drive, "save", [])?.String("backup").Should().NotBeNull("a save still keeps one backup");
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
            ["machine"] = "trs80-model1",
            ["disks"] = new JsonArray(image),
            ["recoveryId"] = id
        };

        using (Trs80DebugTarget running = Trs80DebugTarget.Launch((JsonObject)configuration.DeepClone()))
        using (HistoryKeeper keeper = new(id, "TRS-80 Model I"))
        {
            keeper.Look(running.Devices.Installed);
            FloppyDisk disk = running.Machine.Drives[0].Disk ?? throw new InvalidOperationException("The drive is empty.");
            disk.Write(disk.Track(0, 0)[4], [.. Enumerable.Repeat((byte)0x42, 256)], 0xFB);
            keeper.Look(running.Devices.Installed, why: "checkpoint");
            keeper.Flush();
        }

        JsonObject listed = OffMachine.History(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["arguments"] = new JsonObject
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
            ["configuration"] = configuration.DeepClone(),
            ["arguments"] = new JsonObject
            {
                ["id"] = "disk0"
            }
        })
            .Array("versions").Should().HaveCount(2, "the off machine never adds to the history");
    }

    /// <summary>
    ///  The Alto pack that a <c>bcpl</c> launch builds is in the history as built, before the operating system writes on
    ///  it, and the next launch keeps the last run's as <c>rebuilt</c>.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void ALaunchRebuildsAnAltoPack()
    {
        string folder = Path.Join(s_root, $"bcpl-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string source = Path.Join(folder, "hello.bcpl");
        File.WriteAllText(source, "external [ Ws; Main ]\nlet Main() be\n[\n  Ws(\"Hello*N\")\n  [ ] repeat\n]\n");
        JsonObject configuration = new()
        {
            ["machine"] = "alto",
            ["disks"] = new JsonArray(AltoDiskTests.MediaFile("tdisk4.dsk")),
            ["bcpl"] = new JsonArray(source),
            ["recoveryId"] = $"test-{Guid.NewGuid():N}"
        };

        Guid history = Run();
        MediaHistory store = new();
        store.Versions(history).Select(version => version.Why).Should().Equal("stopped", "built");
        Run().Should().Be(history);
        store.Versions(history).Select(version => version.Why).Should().Equal("stopped", "built", "rebuilt", "stopped", "built");

        Guid Run()
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", (JsonObject)configuration.DeepClone());
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            JsonObject media = Device(client.Request("retro/devices", []), "disk0").Object("media") ?? [];
            media.Object("source")?.String("kind").Should().Be("built");
            client.Request("disconnect", []);
            return Guid.Parse(media.Object("history")?.String("id") ?? "");
        }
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
            client.Request("initialize", []);
            client.Request("launch", (JsonObject)configuration.DeepClone());

            // A built disk goes in locked, so the program writes it once the person unlocks it.
            JsonObject unlock = [];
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

        // A slow run also leaves the checkpoint that is taken every few seconds.
        MediaHistory store = new();
        store.Versions(history).Select(version => version.Why)
            .Where(why => why != "checkpoint")
            .Should().Equal("stopped", "built");

        HistoryVersion changed = store.Versions(history)[0];

        // The next build waits at its own first address, so it writes nothing.
        File.WriteAllBytes(program, [0x4C, 0x00, 0x60]);
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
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
    ///  A newer successful save before a rebuild means the newest pre-launch version is saved, so no older checkpoint
    ///  is selected as rebuilt.
    /// </summary>
    [TestMethod]
    public void ALaunchDoesNotRebuildAnOlderCheckpointAfterASave()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"));

        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 21)), "built", "PO");
        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x77);
            last.Look([drive], why: "checkpoint");
            last.Flush();
            IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
            Guid lastHistory = MediaActions.HistoryId(medium, drive, last.RecoveryId);
            DateTime savedAt = store.Versions(lastHistory)[0].When.AddMilliseconds(1);
#pragma warning disable TOUKI0027 // A deliberately complete HistoryVersion setup.
            HistoryVersion saved = new(
                "",
                lastHistory,
                savedAt,
                "saved",
                medium.GetType().Name,
                "po",
                WriteProtected: false,
                0,
                [])
            {
                Image = (Path.Join(s_root, $"newer-save-{Guid.NewGuid():N}.po"), "saved-hash")
            };
#pragma warning restore TOUKI0027

            store.Add(lastHistory, saved.Type, medium.Snapshot(), saved.Why, saved, savedAt);
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 22)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store);
        List<HistoryVersion> told = [];
        next.Rebuilt = (_, _, version) => told.Add(version);
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        next.Look([drive]);
        next.Flush();

        told.Should().BeEmpty();
        store.Versions(history).Should().NotContain(version => version.Why == "rebuilt");
    }

    /// <summary>
    ///  A transient store failure while reading the previous run's version is retained and retried before the failed
    ///  rebuilt notification is forgotten.
    /// </summary>
    [TestMethod]
    public void AFailedLastRunReadIsRetriedAndReported()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        bool fail = false;
        bool failSaved = false;
        bool observe = false;
        int attempts = 0;
        List<string> retryOrder = [];
        void VersionsRead(Guid _)
        {
            if (Volatile.Read(ref fail))
            {
                Interlocked.Increment(ref attempts);
                throw new InvalidDataException("transient previous-run read");
            }
        }

        void AtomicStaged(string temporary)
        {
            JsonObject? manifest = JsonNode.Parse(File.ReadAllText(temporary)) as JsonObject;
            string? why = manifest?.String("why");
            if (Volatile.Read(ref failSaved) && why == "saved")
            {
                throw new InvalidDataException("transient saved write");
            }

            if (!Volatile.Read(ref observe)) { return; }
            if (why is "rebuilt" or "saved")
            {
                lock (retryOrder) { retryOrder.Add(why); }
            }
        }

#pragma warning disable TOUKI0027 // Three test hooks are clearer on one initializer line.
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"))
        {
            VersionsRead = VersionsRead,
            AtomicStaged = AtomicStaged
        };
#pragma warning restore TOUKI0027

        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 11)), "built", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x77);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 12)), "rebuilt", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store);
        List<HistoryVersion> told = [];
        next.Rebuilt = (_, _, version) => told.Add(version);
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        Volatile.Write(ref fail, value: true);
        next.Look([drive]);
        next.Flush();
        next.Failure.Should().Contain("transient previous-run read");
        told.Should().BeEmpty();

        Write(drive, block: 3, 0x79);
        next.Look([drive], why: "checkpoint");
        next.Flush();
        byte[] laterImage = drive.Medium?.Snapshot().Image.ToArray()
            ?? throw new InvalidOperationException("The drive is empty.");

        Volatile.Write(ref failSaved, value: true);
        string saved = Path.Join(s_root, $"history-last-run-order-{Guid.NewGuid():N}.po");
        JsonObject save = new() { ["path"] = saved };
        MediaActions.Device(drive, "save", save)?.String("outcome").Should().Be("saved");
        next.Flush();
        Volatile.Write(ref failSaved, value: false);
        Volatile.Write(ref fail, value: false);
        Volatile.Write(ref observe, value: true);

        next.Look([], why: "checkpoint");
        next.Flush();

        next.Failure.Should().BeNull();
        HistoryVersion rebuilt = told.Should().ContainSingle().Which;
        rebuilt.Why.Should().Be("rebuilt");
        HistoryVersion stopped = store.Versions(history).Single(version => version.Why == "stopped");
        rebuilt.Chunks.Should().Equal(stopped.Chunks);
        store.Read(rebuilt).Image.ToArray().Should().NotEqual(laterImage);
        retryOrder.Should().Equal(["rebuilt", "saved"], "mixed retries preserve capture order");
    }

    /// <summary>
    ///  A rebuild whose source chunk is gone remains a failed retry until the chunk returns, then keeps the exact old
    ///  run once and reports recovery once.
    /// </summary>
    [TestMethod]
    public void ALastRunRebuildWithAMissingChunkRemainsPending()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        bool failRead = false;
        int readFailures = 0;
        void VersionsRead(Guid history)
        {
            if (!Volatile.Read(ref failRead)) { return; }
            if (history == Guid.Empty) { return; }
            if (Interlocked.Increment(ref readFailures) != 1) { return; }
            throw new IOException("last-run read failed");
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { VersionsRead = VersionsRead };
        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 41)), "built", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x77);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid historyId = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        HistoryVersion stopped = store.Versions(historyId).Single(version => version.Why == "stopped");
        byte[] oldBytes = store.Read(stopped).Image.ToArray();
        string chunk = Path.Join(store.Root, "Chunks", stopped.Chunks[0][..2], stopped.Chunks[0]);
        byte[] chunkBytes = File.ReadAllBytes(chunk);

        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 42)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store);
        List<HistoryVersion> rebuilt = [];
        List<string?> statuses = [];
        next.Rebuilt = (_, _, version) => rebuilt.Add(version);
        next.StatusChanged = statuses.Add;
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        Volatile.Write(ref failRead, value: true);
        next.Look([drive]);
        next.Flush();
        next.Failure.Should().Contain("last-run read failed");
        rebuilt.Should().BeEmpty();

        File.Delete(chunk);
        Volatile.Write(ref failRead, value: false);
        next.Look([], why: "checkpoint");
        next.Flush();
        rebuilt.Should().BeEmpty("a missing source chunk is not a successful rebuilt version");
        next.Failure.Should().NotBeNull();

        File.WriteAllBytes(chunk, chunkBytes);
        next.Look([], why: "checkpoint");
        next.Flush();
        HistoryVersion copy = rebuilt.Should().ContainSingle().Which;
        store.Read(copy).Image.ToArray().Should().Equal(oldBytes);
        next.Failure.Should().BeNull();
        statuses.Should().Equal("last-run read failed", null);
    }

    /// <summary>
    ///  A retry never substitutes an older snapshot when the exact source selected for the last-run rebuild is deleted.
    /// </summary>
    [TestMethod]
    public void ADeletedLastRunSourceCancelsItsRebuild()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        bool failRebuilt = false;
        void AtomicStaged(string temporary)
        {
            JsonObject? manifest = JsonNode.Parse(File.ReadAllText(temporary)) as JsonObject;
            if (Volatile.Read(ref failRebuilt) && manifest?.String("why") == "rebuilt")
            {
                throw new IOException("rebuilt unavailable");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}")) { AtomicStaged = AtomicStaged };
        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 61)), "built", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x71);
            last.Look([drive], why: "checkpoint");
            Write(drive, block: 3, 0x72);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        HistoryVersion stopped = store.Versions(history).Single(version => version.Why == "stopped");
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 62)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store);
        List<HistoryVersion> rebuilt = [];
        next.Rebuilt = (_, _, version) => rebuilt.Add(version);
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        Volatile.Write(ref failRebuilt, value: true);
        next.Look([drive]);
        next.Flush();
        next.Failure.Should().Contain("rebuilt unavailable");

        store.Delete(history, stopped.Id);
        Volatile.Write(ref failRebuilt, value: false);
        next.Look([], why: "checkpoint");
        next.Flush();

        rebuilt.Should().BeEmpty("the deleted selected source cannot be replaced by an older snapshot");
        next.Failure.Should().BeNull();
    }

    /// <summary>
    ///  Thinning at 12:30 does not remove a 10:29 stopped snapshot while its 10:30 rebuilt retry is unresolved; the
    ///  successful retry keeps the exact old bytes, and maintenance resumes on the following look.
    /// </summary>
    [TestMethod]
    public void ThinWaitsForAPendingLastRunRebuild()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        DateTime now = new(2026, 9, 1, 10, 28, 0, DateTimeKind.Utc);
        bool failRebuilt = false;
        int maintenance = 0;
        int thinAttempts = 0;
        void AtomicStaged(string temporary)
        {
            JsonObject? manifest = JsonNode.Parse(File.ReadAllText(temporary)) as JsonObject;
            if (Volatile.Read(ref failRebuilt) && manifest?.String("why") == "rebuilt")
            {
                throw new IOException("rebuilt manifest unavailable");
            }
        }

#pragma warning disable TOUKI0027 // Both test hooks are clearer together.
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now)
        {
            AtomicStaged = AtomicStaged,
            CollectionStaged = () => Interlocked.Increment(ref maintenance),
        };
#pragma warning restore TOUKI0027
        Guid unrelated = Guid.NewGuid();
        now = new(2026, 9, 1, 8, 0, 0, DateTimeKind.Utc);
        HistoryVersion thinned = store.Add(unrelated, "Test", Snapshot(Bytes(128, seed: 71)), "checkpoint")
            ?? throw new InvalidOperationException("No old unrelated version.");
        now = new(2026, 9, 1, 8, 10, 0, DateTimeKind.Utc);
        HistoryVersion retained = store.Add(unrelated, "Test", Snapshot(Bytes(128, seed: 72)), "checkpoint")
            ?? throw new InvalidOperationException("No unrelated version.");
        now = new(2026, 9, 1, 10, 28, 0, DateTimeKind.Utc);

        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 31)), "first build", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x77);
            now = new(2026, 9, 1, 10, 29, 0, DateTimeKind.Utc);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        HistoryVersion stopped = store.Versions(history).Single(version => version.Why == "stopped");
        byte[] oldBytes = store.Read(stopped).Image.ToArray();

        now = new(2026, 9, 1, 10, 30, 0, DateTimeKind.Utc);
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 32)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store)
        {
            ThinStaged = () => Interlocked.Increment(ref thinAttempts),
        };

        List<HistoryVersion> rebuilt = [];
        next.Rebuilt = (_, _, version) => rebuilt.Add(version);
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        Volatile.Write(ref failRebuilt, value: true);
        next.Look([drive]);
        next.Flush();
        next.Failure.Should().Contain("rebuilt manifest unavailable");
        thinAttempts.Should().BeGreaterThan(0);
        maintenance.Should().BeGreaterThan(0, "only the rebuild source is protected from maintenance");

        now = new(2026, 9, 1, 12, 30, 0, DateTimeKind.Utc);
        Write(drive, block: 3, 0x78);
        next.Look([drive], why: "checkpoint");
        next.Flush();
        store.Versions(history).Should().Contain(version => version.Id == stopped.Id,
            "the 12:30 thin cannot remove the unresolved 10:29 source");
        store.Versions(unrelated).Should().ContainSingle()
            .Which.Id.Should().Be(retained.Id, "the failed rebuild does not block thinning another history");
        store.Versions(unrelated).Should().NotContain(version => version.Id == thinned.Id);

        Volatile.Write(ref failRebuilt, value: false);
        next.Look([], why: "checkpoint");
        next.Flush();
        HistoryVersion copy = rebuilt.Should().ContainSingle().Which;
        store.Read(copy).Image.ToArray().Should().Equal(oldBytes, "the rebuilt version is the exact stopped snapshot");

        next.Look([], why: "checkpoint");
        next.Flush();
        maintenance.Should().BeGreaterThan(0, "maintenance resumes after the rebuild retry succeeds");
    }

    /// <summary>
    ///  A capture-order failure after clock rollback protects the whole unresolved history from quota thinning until
    ///  the exact last-run source can be resolved.
    /// </summary>
    [TestMethod]
    public void UnresolvedLastRunOrderingProtectsItsHistoryFromThin()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        DateTime now = new(2026, 9, 1, 10, 0, 0, DateTimeKind.Utc);
        int captureReads = 0;
        bool failCaptureRead = false;
        void CaptureRead(Guid _)
        {
            if (Volatile.Read(ref failCaptureRead) && Interlocked.Increment(ref captureReads) == 1)
            {
                throw new IOException("capture order unavailable");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now)
        {
            CaptureRead = CaptureRead,
        };
        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 81)), "built", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x71);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        HistoryVersion stopped = store.Versions(history).Single(version => version.Why == "stopped");
        Volatile.Write(ref captureReads, 0);
        Volatile.Write(ref failCaptureRead, value: true);
        now = new(2026, 9, 1, 8, 0, 0, DateTimeKind.Utc);
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 82)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store)
        {
            ThinTarget = 1,
            ThinStaged = () => now = new(2026, 9, 1, 14, 0, 0, DateTimeKind.Utc),
        };
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        next.Look([drive]);
        next.Flush();

        next.Failure.Should().Contain("capture order unavailable");
        store.Versions(history).Should().Contain(version => version.Id == stopped.Id,
            "quota thinning must wait for the exact prior-run source");
    }

    /// <summary>
    ///  A resolved cutoff with a transient version-list failure protects that eligible source from quota thinning.
    /// </summary>
    [TestMethod]
    public void FailedLastRunSourceSelectionProtectsResolvedCutoff()
    {
        string id = $"test-{Guid.NewGuid():N}";
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, s_roms.Value);
        machine.Bus.InstallDisk35(5);
        Apple2Disk35Drive drive = machine.Bus.Disk35.Drives[0];
        DateTime now = new(2026, 9, 1, 10, 0, 0, DateTimeKind.Utc);
        bool failVersions = false;
        int failures = 0;
        void VersionsRead(Guid _)
        {
            if (Volatile.Read(ref failVersions) && Interlocked.Increment(ref failures) == 1)
            {
                throw new IOException("version list unavailable");
            }
        }

        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now)
        {
            VersionsRead = VersionsRead,
        };
        using (HistoryKeeper last = new(id, "Apple IIe", store))
        {
            drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 83)), "built", "PO");
            last.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
            last.Look([drive]);
            Write(drive, block: 2, 0x71);
            last.Look([drive], why: "stopped");
            last.Flush();
        }

        Guid history = Guid.Parse(MediaActions.HistoryState(drive)?.String("id") ?? "");
        HistoryVersion stopped = store.Versions(history).Single(version => version.Why == "stopped");
        now = new(2026, 9, 1, 8, 0, 0, DateTimeKind.Utc);
        Volatile.Write(ref failVersions, value: true);
        drive.Unmount();
        drive.Mount(Disk35Disk.Load(Bytes(1600 * 512, 84)), "fresh build", "PO");
        using HistoryKeeper next = new(id, "Apple IIe", store)
        {
            ThinTarget = 1,
            ThinStaged = () => now = new(2026, 9, 1, 14, 0, 0, DateTimeKind.Utc),
        };
        next.LaunchBuilt(drive.Medium ?? throw new InvalidOperationException("The drive is empty."));
        next.Look([drive]);
        next.Flush();

        next.Failure.Should().Contain("version list unavailable");
        store.Versions(history).Should().Contain(version => version.Id == stopped.Id,
            "the resolved cutoff's eligible source remains protected");
    }

    /// <summary>
    ///  A maximum-time damaged manifest cannot make the history worker overflow while taking another version.
    /// </summary>
    [TestMethod]
    public void MaximumDamagedHistoryTimestampDoesNotStopCapture()
    {
        (Apple2Disk35Drive drive, _) = Drive("history-maximum-timestamp.po");
        DateTime now = new(2026, 9, 1, 10, 0, 0, DateTimeKind.Utc);
        string id = $"test-{Guid.NewGuid():N}";
        MediaHistory store = Store(out _, () => now);
        IMedium medium = drive.Medium ?? throw new InvalidOperationException("The drive is empty.");
        Guid history;
        using (HistoryKeeper first = new(id, "Apple IIe", store))
        {
            first.Look([drive]);
            first.Flush();
            history = MediaActions.HistoryId(medium, drive, first.RecoveryId);
        }

        string damaged = Path.Join(store.Root, "Media", $"{history:N}", "99991231T235959999-ffffffff.json");
        File.WriteAllText(damaged, "{}");
        DateTime latest = new(9998, 12, 31, 23, 59, 59, 999, DateTimeKind.Utc);
        byte[] maximumBytes = medium.Snapshot().Image.ToArray();
        maximumBytes[0] ^= 0xFF;
        store.Add(history, medium.GetType().Name, Snapshot(maximumBytes), "checkpoint", captured: latest)
            .Should().NotBeNull("a valid but un-followable maximum-time version is still listed");
        store.Versions(history).Should().Contain(version => version.When == latest);
        now = now.AddSeconds(1);
        Write(drive, block: 2, 0x71);
        using HistoryKeeper keeper = new(id, "Apple IIe", store);

        keeper.Look([drive], why: "checkpoint");
        keeper.Flush();

        keeper.Failure.Should().BeNull();
        List<string> unreadable = [];
        store.Versions(history, unreadable).Should().HaveCount(3);
        unreadable.Should().ContainSingle().Which.Should().StartWith("99991231T235959999-ffffffff");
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

    /// <summary>
    ///  A new keeper seeds captures from persisted history when the clock moves back, while a retry keeps its
    ///  originally accepted capture.
    /// </summary>
    [TestMethod]
    public void ANewKeeperCapturesAfterPersistedHistoryWhenTheClockGoesBack()
    {
        DateTime now = new(2026, 12, 17, 12, 0, 0, DateTimeKind.Utc);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now);
        (Apple2Disk35Drive drive, _) = Drive("history-clock-rollback.po");
        string recovery = $"test-{Guid.NewGuid():N}";

        using (HistoryKeeper first = new(recovery, "Apple IIe", store))
        {
            first.Look([drive]);
            first.Flush();
        }

        Guid history = MediaActions.HistoryId(
            drive.Medium ?? throw new InvalidOperationException("The drive is empty."),
            drive,
            recovery);

        DateTime persisted = store.Versions(history).Single().When;
        now -= TimeSpan.FromHours(1);
        using HistoryKeeper second = new(recovery, "Apple IIe", store);
        second.Look([drive]);
        second.Flush();
        Write(drive, block: 7, 0x42);
        second.Look([drive], why: "checkpoint");
        second.Flush();

        HistoryVersion newest = store.Versions(history).First();
        newest.Why.Should().Be("checkpoint");
        newest.When.Should().BeAfter(persisted);
        store.Read(newest).Image.ToArray().Should().Equal(drive.Medium?.Snapshot().Image.ToArray());
    }

    /// <summary>
    ///  Future history does not advance captures in an unrelated history.
    /// </summary>
    [TestMethod]
    public void CaptureOrderingIsPerHistory()
    {
        DateTime now = new(2026, 12, 17, 12, 0, 0, DateTimeKind.Utc);
        MediaHistory store = new(Path.Join(s_root, $"store-{Guid.NewGuid():N}"), () => now);
        (Apple2Disk35Drive futureDrive, _) = Drive("history-capture-future.po");
        (Apple2Disk35Drive rollbackDrive, _) = Drive("history-capture-rollback.po");
        string recovery = $"test-{Guid.NewGuid():N}";
        using HistoryKeeper keeper = new(recovery, "Apple IIe", store);

        keeper.Look([futureDrive]);
        keeper.Flush();
        DateTime futureAt = now;
        now -= TimeSpan.FromHours(1);
        keeper.Look([rollbackDrive]);
        keeper.Flush();
        Guid future = MediaActions.HistoryId(
            futureDrive.Medium ?? throw new InvalidOperationException(),
            futureDrive,
            recovery);

        Guid rollback = MediaActions.HistoryId(
            rollbackDrive.Medium ?? throw new InvalidOperationException(),
            rollbackDrive,
            recovery);

        store.Versions(future).Single().When.Should().Be(futureAt);
        store.Versions(rollback).Single().When.Should().Be(now);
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
        }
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
        JsonObject args = [];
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

}