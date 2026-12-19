// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The media history with damaged or hostile files in its store: a manifest or <c>medium.json</c> of the wrong JSON
///  types, missing fields, torn, empty, not UTF-8, naming chunks that are not SHA-256s or that would lead out of the
///  store, with a time that is not its id's, or too large. Each is told as unreadable, or ignored, and listing,
///  sizing, adding, thinning, clearing and reading back the good versions go on; a chunk a good version names is never
///  collected. A number or boolean where text belongs, as in <c>why</c>, is read as its JSON text, as
///  <see cref="JsonArgs.String"/> reads one.
/// </summary>
[TestClass]
public sealed class MediaHistoryDamageTests
{
    // A version id for the damaged manifest, older than any the store makes now.
    private const string DamagedId = "20200101T000000000-0000dead";

    // A file too large to be one of the store's: past 2 GB off Windows, where its usual file systems keep it sparse; on
    // Windows, where it would take the space, just past the 64 MB the store reads of a manifest.
    private static readonly long Huge = OperatingSystem.IsWindows() ? 64 * 1024 * 1024 + 1 : 3L * 1024 * 1024 * 1024;

    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-history-damage-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Gets the damaged manifests' names: the keys of the cases, each of which makes its file from a good manifest.
    /// </summary>
    public static IEnumerable<object[]> DamagedManifests => Manifests.Select(entry => new object[] { entry.Key });

    // Every damage case, by name: what the manifest's file holds, made from a good manifest of the damaged id.
    private static readonly Dictionary<string, Func<JsonObject, byte[]>> Manifests = new()
    {
        // The chunks: wrong JSON types, and names that are no SHA-256 or that would lead out of the store.
        ["chunk is a number"] = good => With(good, "chunks", new JsonArray((JsonNode)1)),
        ["chunk is null"] = good => With(good, "chunks", new JsonArray((JsonNode?)null)),
        ["chunk is true"] = good => With(good, "chunks", new JsonArray((JsonNode)true)),
        ["chunk is an array"] = good => With(good, "chunks", new JsonArray(new JsonArray("a"))),
        ["chunk is an object"] = good => With(good, "chunks", new JsonArray(Image("a", 1))),
        ["chunks is a string"] = good => With(good, "chunks", Hash('a')),
        ["chunks is an object"] = good => With(good, "chunks", new JsonObject()),
        ["chunks is null"] = good => With(good, "chunks", value: null),
        ["chunks missing"] = good => Without(good, "chunks"),
        ["chunk leads up out of the store"] = good => With(good, "chunks", new JsonArray("../../../../../../../../etc/passwd")),
        ["chunk is a rooted path"] = good => With(good, "chunks", new JsonArray("/" + Hash('a')[1..])),
        ["chunk is a Windows path"] = good => With(good, "chunks", new JsonArray("..\\..\\" + Hash('a')[6..])),
        ["chunk is upper case"] = good => With(good, "chunks", new JsonArray(Hash('A'))),
        ["chunk is too short"] = good => With(good, "chunks", new JsonArray(Hash('a')[1..])),
        ["chunk is too long"] = good => With(good, "chunks", new JsonArray(Hash('a') + "a")),
        ["chunk is empty"] = good => With(good, "chunks", new JsonArray("")),
        ["chunk has a NUL"] = good => With(good, "chunks", new JsonArray(Hash('a')[1..] + "\0")),
        ["chunk is not ASCII"] = good => With(good, "chunks", new JsonArray(Hash('a')[1..] + "\u0663")),

        // Every other field: wrong JSON types and missing.
        ["id is a number"] = good => With(good, "id", value: 20200101),
        ["id is an object"] = good => With(good, "id", new JsonObject()),
        ["id missing"] = good => Without(good, "id"),
        ["id is another version's"] = good => With(good, "id", "20200101T000000000-0000beef"),
        ["medium is an array"] = good => With(good, "medium", new JsonArray()),
        ["medium is a number"] = good => With(good, "medium", value: 7),
        ["medium missing"] = good => Without(good, "medium"),
        ["medium is another's"] = good => With(good, "medium", $"{Guid.NewGuid():N}"),
        ["when is an object"] = good => With(good, "when", new JsonObject()),
        ["when is a number"] = good => With(good, "when", value: 12),
        ["when is not a time"] = good => With(good, "when", "yesterday"),
        ["when missing"] = good => Without(good, "when"),
        ["why is an array"] = good => With(good, "why", new JsonArray()),
        ["type is an object"] = good => With(good, "type", new JsonObject()),
        ["type missing"] = good => Without(good, "type"),
        ["kind is an array"] = good => With(good, "kind", new JsonArray()),
        ["kind missing"] = good => Without(good, "kind"),
        ["length is a string"] = good => With(good, "length", "long"),
        ["length is true"] = good => With(good, "length", value: true),
        ["length is an object"] = good => With(good, "length", new JsonObject()),
        ["length is a fraction"] = good => With(good, "length", value: 4096.5),
        ["length is negative"] = good => With(good, "length", value: -1),
        ["length is huge"] = good => With(good, "length", long.MaxValue),
        ["length is past a long"] = good => Replace(good, "\"length\": 4096", "\"length\": 1e300"),
        ["length is past an int"] = good => With(good, "length", (long)int.MaxValue + 1),
        ["length is not its chunks'"] = good => With(good, "length", 2 * MediaHistory.ChunkSize),
        ["length missing"] = good => Without(good, "length"),
        ["writeProtected is a string"] = good => With(good, "writeProtected", "maybe"),
        ["writeProtected is an object"] = good => With(good, "writeProtected", new JsonObject()),
        ["pinned is an array"] = good => With(good, "pinned", new JsonArray()),
        ["pinned is a number"] = good => With(good, "pinned", value: 2),
        ["machine is an object"] = good => With(good, "machine", new JsonObject()),
        ["drive is an array"] = good => With(good, "drive", new JsonArray()),
        ["disk is an object"] = good => With(good, "disk", new JsonObject()),
        ["label is an array"] = good => With(good, "label", new JsonArray()),
        ["image path is an object"] = good => With(good, "image", Image(new JsonObject(), "x")),
        ["image sha256 is an array"] = good => With(good, "image", Image("a.dsk", new JsonArray())),

        // The file: torn, empty, not JSON, not UTF-8, not an object, repeated names, deep.
        ["empty"] = _ => [],
        ["whitespace"] = _ => "  \n"u8.ToArray(),
        ["torn"] = good => Text(good)[..(Text(good).Length / 2)],
        ["torn at the first byte"] = good => Text(good)[..1],
        ["not JSON"] = _ => "this is not a manifest"u8.ToArray(),
        ["null"] = _ => "null"u8.ToArray(),
        ["an array"] = _ => "[1]"u8.ToArray(),
        ["a string"] = _ => "\"manifest\""u8.ToArray(),
        ["NUL bytes"] = _ => new byte[64],
        ["not UTF-8 outside a string"] = good => [0xFF, 0xFE, .. Text(good)],
        ["not UTF-8 in why"] = good => Replace(good, "\"why\": \"inserted\"", "\"why\": \"in\u00FFserted\"", invalid: true),
        ["not UTF-8 in a chunk"] = good => Replace(good, $"\"{Chunk(good)}\"", $"\"{Chunk(good)[1..]}\u00FF\"", invalid: true),
        ["not UTF-8 in id"] = good => Replace(good, $"\"id\": \"{DamagedId}\"", $"\"id\": \"{DamagedId[..^1]}\u00FF\"", invalid: true),
        ["not UTF-8 in a name"] = good => Replace(good, "\"why\": \"inserted\"", "\"wh\u00FFy\": \"inserted\"", invalid: true),
        ["a lone surrogate escaped in a name"] = good => Replace(good, "\"why\": \"inserted\"", "\"\\udc00\": \"inserted\""),
        ["a lone surrogate escaped in a chunk"] = good => Replace(good, $"\"{Chunk(good)}\"", $"\"{Chunk(good)[1..]}\\ud800\""),
        ["a lone surrogate escaped in why"] = good => Replace(good, "\"why\": \"inserted\"", "\"why\": \"\\udc00\""),
        ["UTF-16"] = good => Encoding.Unicode.GetBytes(Encoding.UTF8.GetString(Text(good))),
        ["the chunks named twice"] = good => Replace(good, "\"chunks\": [", $"\"chunks\": [\"{Hash('b')}\"], \"chunks\": ["),
        ["the id named twice"] = good => Replace(good, $"\"id\": \"{DamagedId}\"", $"\"id\": \"{DamagedId}\", \"id\": \"{DamagedId}\""),
        ["nested past the reader's depth"] = good => Replace(good, "\"differences\": null", $"\"differences\": {new string('[', 2000)}{new string(']', 2000)}"),
    };

    /// <summary>
    ///  A damaged manifest is told as unreadable, not taken for a version and not a failure: the good version beside it
    ///  lists, sizes and reads back as a restore reads it, a new version is added, thinning and clearing go on, and
    ///  the good version's chunks are never collected while it names them.
    /// </summary>
    /// <param name="damage">The damage, by name.</param>
    [TestMethod]
    [DynamicData(nameof(DamagedManifests))]
    public void ADamagedManifestIsSkippedAndTheRestGoOn(string damage)
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(3 * MediaHistory.ChunkSize, seed: 1);
        HistoryVersion good = store.Add(medium, "Test", Snapshot(bytes), "inserted") ?? throw new InvalidOperationException("No version.");
        string folder = Path.Join(root, "Media", $"{medium:N}");
        File.WriteAllBytes(Path.Join(folder, DamagedId + ".json"), Manifests[damage](Template(medium)));

        // Listed, sized and read back, the damaged one told.
        List<string> unreadable = [];
        store.Versions(medium, unreadable).Select(version => version.Id).Should().Equal(good.Id);
        unreadable.Should().ContainSingle().Which.Should().StartWith(DamagedId);
        store.SizeOf(medium).Should().Be(bytes.Length);
        store.Size(long.MaxValue).Bytes.Should().Be(bytes.Length);
        store.Read(good).Image.ToArray().Should().Equal(bytes);
        Action version = () => store.Version(medium, DamagedId);
        version.Should().Throw<InvalidDataException>();
        Action pin = () => store.Pin(medium, DamagedId, pinned: true, label: null);
        pin.Should().Throw<InvalidDataException>();

        // A version is added after it, and thinning past the grace window keeps every chunk the good versions name.
        // The first is pinned, so thinning keeps it; the newer one is kept as the medium's newest.
        store.Pin(medium, good.Id, pinned: true, label: null);
        byte[] changed = (byte[])bytes.Clone();
        changed[5] ^= 0xFF;
        HistoryVersion newer = store.Add(medium, "Test", Snapshot(changed), "checkpoint") ?? throw new InvalidOperationException("No version.");
        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.Read(good).Image.ToArray().Should().Equal(bytes);
        store.Read(newer).Image.ToArray().Should().Equal(changed);
        store.AddAgain(newer, "rebuilt").Should().NotBeNull();

        // Clearing removes it with the versions, and with no manifest left each chunk goes.
        store.Clear(medium).Should().Be(4);
        Directory.EnumerateFiles(Path.Join(root, "Chunks"), "*", SearchOption.AllDirectories).Should().BeEmpty();
    }

    /// <summary>
    ///  A damaged manifest in another medium's history does not stop the store's thinning or clearing, or keep this
    ///  medium's unnamed chunks past the grace window.
    /// </summary>
    /// <param name="damage">The damage, by name.</param>
    [TestMethod]
    [DynamicData(nameof(DamagedManifests))]
    public void ADamagedManifestInAnotherHistoryDoesNotStopCollection(string damage)
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        Guid other = Guid.NewGuid();
        HistoryVersion gone = store.Add(medium, "Test", Snapshot(Bytes(MediaHistory.ChunkSize, seed: 2)), "inserted") ?? throw new InvalidOperationException("No version.");
        HistoryVersion kept = store.Add(medium, "Test", Snapshot(Bytes(MediaHistory.ChunkSize, seed: 3)), "checkpoint") ?? throw new InvalidOperationException("No version.");
        Directory.CreateDirectory(Path.Join(root, "Media", $"{other:N}"));
        File.WriteAllBytes(Path.Join(root, "Media", $"{other:N}", DamagedId + ".json"), Manifests[damage](Template(other)));

        store.Delete(medium, gone.Id);
        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.HasChunk(gone.Chunks[0]).Should().BeFalse("its chunk is no longer named and is past the grace window");
        store.Read(kept).Image.Length.Should().Be(MediaHistory.ChunkSize);
        store.Clear(medium: null).Should().Be(2);
    }

    /// <summary>
    ///  A manifest damaged only outside its chunks, or beside a chunk it names, is unreadable as a version, but the
    ///  chunks it names are not collected, so a repair can still read it back.
    /// </summary>
    /// <param name="damage">The damage, by name.</param>
    [TestMethod]
    [DataRow("not UTF-8 in why")]
    [DataRow("a lone surrogate escaped in why")]
    [DataRow("when is not a time")]
    [DataRow("type missing")]
    [DataRow("a chunk is a number beside it")]
    [DataRow("a chunk is a lone surrogate beside it")]
    public void AManifestDamagedOutsideItsChunksKeepsThem(string damage)
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(MediaHistory.ChunkSize, seed: 8);
        HistoryVersion version = store.Add(medium, "Test", Snapshot(bytes), "inserted") ?? throw new InvalidOperationException("No version.");
        string file = Path.Join(root, "Media", $"{medium:N}", version.Id + ".json");
        JsonObject manifest = Template(medium);
        // Beside the chunk it names, one that is not text, or one that cannot be read as text.
        JsonArray chunks = [version.Chunks[0]];
        if (damage == "a chunk is a number beside it") { chunks.Add(1); }
        if (damage == "a chunk is a lone surrogate beside it") { chunks.Add("beside"); }
        manifest["chunks"] = chunks;
        File.Delete(file);
        byte[] damaged = Text(manifest);
        if (Manifests.TryGetValue(damage, out Func<JsonObject, byte[]>? make)) { damaged = make(manifest); }
        if (damage == "a chunk is a lone surrogate beside it")
        {
            damaged = Replace(manifest, "\"beside\"", "\"\\ud800\"");
        }

        File.WriteAllBytes(Path.Join(root, "Media", $"{medium:N}", DamagedId + ".json"), damaged);

        store.Versions(medium).Should().BeEmpty();
        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.HasChunk(version.Chunks[0]).Should().BeTrue("the damaged manifest still names it");
    }

    /// <summary>
    ///  A manifest too large to be one is told as unreadable without reading it whole: past 2 GB, which cannot be read
    ///  into one array, where a sparse file makes one cheaply; on Windows, where it would not be sparse, just past what
    ///  the store reads.
    /// </summary>
    [TestMethod]
    public void AManifestTooLargeToBeOneIsUnreadable()
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        HistoryVersion good = store.Add(medium, "Test", Snapshot(Bytes(MediaHistory.ChunkSize, seed: 4)), "inserted") ?? throw new InvalidOperationException("No version.");
        using (FileStream huge = new(Path.Join(root, "Media", $"{medium:N}", DamagedId + ".json"), FileMode.CreateNew))
        {
            huge.SetLength(Huge);
        }

        List<string> unreadable = [];
        store.Versions(medium, unreadable).Select(version => version.Id).Should().Equal(good.Id);
        unreadable.Should().ContainSingle();
        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.Read(good).Image.Length.Should().Be(MediaHistory.ChunkSize);
        store.Clear(medium).Should().Be(2);
    }

    /// <summary>
    ///  A chunk file damaged in the store, as one empty, of the wrong length or bytes, huge, or a folder where it should
    ///  be, is told as gone from the version, never read whole or taken for the chunk.
    /// </summary>
    /// <param name="damage">How the chunk is damaged.</param>
    [TestMethod]
    [DataRow("short")]
    [DataRow("long")]
    [DataRow("huge")]
    [DataRow("other bytes")]
    [DataRow("empty")]
    [DataRow("a folder")]
    public void ADamagedChunkIsToldAsGone(string damage)
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        HistoryVersion version = store.Add(medium, "Test", Snapshot(Bytes(2 * MediaHistory.ChunkSize, seed: 5)), "inserted") ?? throw new InvalidOperationException("No version.");
        string chunk = Path.Join(root, "Chunks", version.Chunks[1][..2], version.Chunks[1]);
        File.Delete(chunk);
        switch (damage)
        {
            case "short": File.WriteAllBytes(chunk, new byte[10]); break;
            case "long": File.WriteAllBytes(chunk, new byte[MediaHistory.ChunkSize + 1]); break;
            case "huge":
                using (FileStream huge = new(chunk, FileMode.CreateNew)) { huge.SetLength(Huge); }
                break;
            case "other bytes": File.WriteAllBytes(chunk, Bytes(MediaHistory.ChunkSize, seed: 6)); break;
            case "empty": File.WriteAllBytes(chunk, []); break;
            case "a folder": Directory.CreateDirectory(chunk); break;
        }

        Action read = () => store.Read(version);
        read.Should().Throw<InvalidDataException>().WithMessage("1 of the 2 parts*");
        store.Versions(medium).Should().ContainSingle();
    }

    /// <summary>
    ///  A damaged version, one whose manifest cannot be read, is deleted on its own as a readable one is; the good
    ///  versions beside it stay, and collection keeps every chunk they name while the damaged one's own go.
    /// </summary>
    /// <param name="damage">The damage, by name.</param>
    [TestMethod]
    [DynamicData(nameof(DamagedManifests))]
    public void ADamagedVersionIsDeletedOnItsOwn(string damage)
    {
        DateTime now = DateTime.UtcNow;
        MediaHistory store = Store(out string root, () => now);
        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(2 * MediaHistory.ChunkSize, seed: 22);
        HistoryVersion good = store.Add(medium, "Test", Snapshot(bytes), "inserted") ?? throw new InvalidOperationException("No version.");

        // The damaged one names a chunk of its own.
        byte[] own = Bytes(MediaHistory.ChunkSize, seed: 23);
        HistoryVersion ownVersion = store.Add(Guid.NewGuid(), "Test", Snapshot(own), "inserted") ?? throw new InvalidOperationException("No version.");
        store.Delete(ownVersion.Medium, ownVersion.Id);
        JsonObject manifest = Template(medium);
        manifest["chunks"] = new JsonArray(ownVersion.Chunks[0]);
        string file = Path.Join(root, "Media", $"{medium:N}", DamagedId + ".json");
        File.WriteAllBytes(file, Manifests[damage](manifest));
        List<string> unreadable = [];
        store.Versions(medium, unreadable).Should().ContainSingle();
        unreadable.Should().ContainSingle().Which.Should().StartWith(DamagedId);

        store.Delete(medium, DamagedId);
        File.Exists(file).Should().BeFalse();
        unreadable.Clear();
        store.Versions(medium, unreadable).Select(version => version.Id).Should().Equal(good.Id);
        unreadable.Should().BeEmpty();
        Action twice = () => store.Delete(medium, DamagedId);
        twice.Should().Throw<InvalidOperationException>();

        now += TimeSpan.FromHours(2);
        store.Thin(long.MaxValue);
        store.Read(good).Image.ToArray().Should().Equal(bytes);
        store.HasChunk(ownVersion.Chunks[0]).Should().BeFalse("no version names it now, and the grace window has passed");
    }

    /// <summary>
    ///  A damaged version's time, as the listing gives it for its row, is the one its id was made for; an id whose time
    ///  is no time, or that is no version's, says none.
    /// </summary>
    /// <param name="id">The id.</param>
    /// <param name="when">The time it says, as round-trip text, or null.</param>
    [TestMethod]
    [DataRow("20261204T105230123-3f9c1a2b", "2026-12-04T10:52:30.1230000Z")]
    [DataRow("20261304T090000000-00000000", null)]
    [DataRow("20261204T106000000-00000002", null)]
    [DataRow("2026120", null)]
    [DataRow(null, null)]
    public void AnIdSaysItsTime(string? id, string? when) =>
        (HistoryVersion.TimeOf(id)?.ToString("O", System.Globalization.CultureInfo.InvariantCulture)).Should().Be(when);

    /// <summary>
    ///  Deleting a version takes only a version's id, so no request can name another file, and a folder where a manifest
    ///  should be is no version.
    /// </summary>
    /// <param name="id">The id asked for.</param>
    /// <param name="error">The exception's type's name.</param>
    [TestMethod]
    [DataRow("../medium", nameof(ArgumentException))]
    [DataRow("", nameof(ArgumentException))]
    [DataRow(null, nameof(ArgumentException))]
    [DataRow(DamagedId + "/..", nameof(ArgumentException))]
    [DataRow(DamagedId, nameof(InvalidOperationException))]
    public void DeletingTakesOnlyAVersionsId(string? id, string error)
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        _ = store.Add(medium, "Test", Snapshot(Bytes(100, seed: 24)), "inserted") ?? throw new InvalidOperationException("No version.");
        Directory.CreateDirectory(Path.Join(root, "Media", $"{medium:N}", DamagedId + ".json"));

        Action delete = () => store.Delete(medium, id);
        delete.Should().Throw<Exception>().Which.GetType().Name.Should().Be(error);
        File.Exists(Path.Join(root, "Media", $"{medium:N}", "medium.json")).Should().BeTrue();
        store.Versions(medium).Should().ContainSingle();
    }

    /// <summary>
    ///  A manifest whose time is not its id's, or is not before the latest a version can be, is unreadable: it is not
    ///  taken for the newest, so versions are still added after the good ones and taken again.
    /// </summary>
    /// <param name="id">The manifest's id, which is also its file's name.</param>
    /// <param name="when">Its time.</param>
    [TestMethod]
    [DataRow("99991231T235959999-ffffffff", "9999-12-31T23:59:59.9990000Z")]
    [DataRow("99991231T235959999-ffffffff", "9999-12-31T23:59:59.9999999Z")]
    [DataRow("99991231T235959999-ffffffff", "2020-01-01T00:00:00.0000000Z")]
    [DataRow("20200101T000000000-0000dead", "9999-12-31T23:59:59.9999999Z")]
    [DataRow("20200101T000000000-0000dead", "2020-01-01T00:00:00.0010000Z")]
    [DataRow("20200101T000000000-0000dead", "2020-01-01T00:00:00.0000000+01:00")]
    public void AManifestWhoseTimeIsNotItsIdsIsUnreadable(string id, string when)
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        HistoryVersion good = store.Add(medium, "Test", Snapshot(Bytes(100, seed: 9)), "inserted") ?? throw new InvalidOperationException("No version.");
        JsonObject manifest = Template(medium);
        manifest["id"] = id;
        manifest["when"] = when;
        File.WriteAllBytes(Path.Join(root, "Media", $"{medium:N}", id + ".json"), Text(manifest));

        List<string> unreadable = [];
        store.Versions(medium, unreadable).Select(version => version.Id).Should().Equal(good.Id);
        unreadable.Should().ContainSingle();
        HistoryVersion newer = store.Add(medium, "Test", Snapshot(Bytes(100, seed: 10)), "checkpoint") ?? throw new InvalidOperationException("No version.");
        store.AddAgain(newer, "rebuilt").Should().NotBeNull();
        store.Versions(medium).Should().HaveCount(3);
    }

    /// <summary>
    ///  A version far ahead, as a clock far ahead or a hostile file leaves, does not stop versions being added: after
    ///  one a version can follow, as in 2999, it is taken a millisecond later; after one in the last millisecond a
    ///  version can be, it is taken at its own time, and the late one stays the newest. Every one lists, and the
    ///  version taken again reads back.
    /// </summary>
    /// <param name="id">The late version's id.</param>
    /// <param name="when">Its time.</param>
    [TestMethod]
    [DataRow("99981231T235959999-ffffffff", "9998-12-31T23:59:59.9990000Z")]
    [DataRow("99981231T235959999-ffffffff", "9998-12-31T23:59:59.9999999Z")]
    [DataRow("29990101T000000000-ffffffff", "2999-01-01T00:00:00.0000000Z")]
    public void AVersionTooLateToFollowDoesNotStopAdding(string id, string when)
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        byte[] bytes = Bytes(100, seed: 12);
        _ = store.Add(medium, "Test", Snapshot(Bytes(100, seed: 13)), "inserted") ?? throw new InvalidOperationException("No version.");
        JsonObject manifest = Template(medium);
        manifest["id"] = id;
        manifest["when"] = when;
        File.WriteAllBytes(Path.Join(root, "Media", $"{medium:N}", id + ".json"), Text(manifest));
        store.Versions(medium).Should().HaveCount(2);
        store.Missing(store.Version(medium, id)).Should().Be(1, "the future successor has an incomplete snapshot");

        HistoryVersion? added = store.Add(medium, "Test", Snapshot(bytes), "checkpoint");
        if (added is null)
        {
            throw new InvalidOperationException("A damaged successor must not prevent a new version.");
        }

        HistoryVersion newer = added;
        HistoryVersion again = store.AddAgain(newer, "rebuilt") ?? throw new InvalidOperationException("No version.");
        List<string> unreadable = [];
        store.Versions(medium, unreadable).Select(version => version.Id).Should().Contain([newer.Id, again.Id]).And.HaveCount(4);
        unreadable.Should().BeEmpty();
        store.Read(store.Version(medium, again.Id)).Image.ToArray().Should().Equal(bytes);
        string newest = id.StartsWith("9998", StringComparison.Ordinal) ? id : again.Id;
        store.Versions(medium)[0].Id.Should().Be(newest, "a version that can be followed is, and one that cannot stays the newest");
    }

    /// <summary>
    ///  A chunk name that is not a SHA-256 never becomes a path: the store refuses it rather than look outside its
    ///  chunks.
    /// </summary>
    /// <param name="name">The name.</param>
    [TestMethod]
    [DataRow("../../../../../../etc/passwd")]
    [DataRow("..")]
    [DataRow("")]
    [DataRow("/etc/passwd")]
    [DataRow("C:\\Windows\\win.ini")]
    [DataRow("ab/../../medium.json")]
    public void AChunkNameThatIsNoHashIsNeverAPath(string name)
    {
        MediaHistory store = Store(out _);
        store.HasChunk(name).Should().BeFalse();
        HistoryVersion forged = new(DamagedId, Guid.NewGuid(), DateTime.UtcNow, "inserted", "Test", "test", WriteProtected: false, Length: 3, [name]);
        Action read = () => store.Read(forged);
        read.Should().Throw<InvalidDataException>();
        store.Missing(forged).Should().Be(1);
    }

    /// <summary>
    ///  A damaged <c>medium.json</c> is a history that follows no image and makes no choice of its own: finding the
    ///  image's history, reading its choice, describing it and adding versions go on.
    /// </summary>
    /// <param name="content">What the file holds.</param>
    [TestMethod]
    [DataRow("{\"path\": {}, \"history\": []}")]
    [DataRow("{\"path\": 5, \"history\": \"maybe\"}")]
    [DataRow("{\"path\": \"a\", \"path\": \"b\", \"history\": true, \"history\": false}")]
    [DataRow("{\"path\": \"\\ud800\"}")]
    [DataRow("[1]")]
    [DataRow("")]
    [DataRow("{\"pa")]
    public void ADamagedMediumFileIsIgnored(string content)
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        Directory.CreateDirectory(Path.Join(root, "Media", $"{medium:N}"));
        string file = Path.Join(root, "Media", $"{medium:N}", "medium.json");
        File.WriteAllText(file, content);

        store.Find(Path.Join(root, "a")).Should().BeNull();
        store.OwnChoice(medium).Should().BeNull();
        store.Add(medium, "Test", Snapshot(Bytes(100, seed: 7)), "inserted").Should().NotBeNull();
        store.Describe(medium, Path.Join(root, "work.dsk"), own: false);
        store.OwnChoice(medium).Should().BeFalse();
        store.Find(Path.Join(root, "work.dsk")).Should().Be(medium);
    }

    /// <summary>
    ///  A <c>medium.json</c> with bytes that are not UTF-8 is likewise ignored.
    /// </summary>
    [TestMethod]
    public void AMediumFileNotUtf8IsIgnored()
    {
        MediaHistory store = Store(out string root);
        Guid medium = Guid.NewGuid();
        Directory.CreateDirectory(Path.Join(root, "Media", $"{medium:N}"));
        File.WriteAllBytes(Path.Join(root, "Media", $"{medium:N}", "medium.json"), [.. "{\"path\": \"a"u8, 0xFF, .. "\"}"u8]);

        store.Find(Path.Join(root, "a")).Should().BeNull();
        store.OwnChoice(medium).Should().BeNull();
        store.Describe(medium, Path.Join(root, "work.dsk"), own: true);
        store.OwnChoice(medium).Should().BeTrue();
    }

    // A good manifest of the damaged id, one chunk long, as the store writes it.
    private static JsonObject Template(Guid medium) =>
        new HistoryVersion(DamagedId, medium, new DateTime(2020, 1, 1, 0, 0, 0, DateTimeKind.Utc), "inserted", "Test", "test", WriteProtected: false, MediaHistory.ChunkSize, [Hash('c')])
            .ToManifest();

    private static JsonObject Image(JsonNode path, JsonNode sha256) => new()
    {
        ["path"] = path,
        ["sha256"] = sha256,
    };

    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };

    private static byte[] Text(JsonObject json) =>
        Encoding.UTF8.GetBytes(json.ToJsonString(s_indented).Replace("\r\n", "\n", StringComparison.Ordinal));

    private static byte[] With(JsonObject good, string name, JsonNode? value)
    {
        good[name] = value;
        return Text(good);
    }

    private static byte[] Without(JsonObject good, string name)
    {
        good.Remove(name);
        return Text(good);
    }

    // The manifest's text with one string replaced; with invalid, each U+00FF in the replacement is written as the lone
    // byte 0xFF, which is not UTF-8.
    private static byte[] Replace(JsonObject good, string from, string to, bool invalid = false)
    {
        string text = Encoding.UTF8.GetString(Text(good));
        text.Should().Contain(from, "the damage replaces what the manifest holds");
        string[] parts = text.Replace(from, to, StringComparison.Ordinal).Split(invalid ? '\u00FF' : '\uFFFF');
        List<byte> bytes = [];
        for (int index = 0; index < parts.Length; index++)
        {
            if (index != 0) { bytes.Add(0xFF); }
            bytes.AddRange(Encoding.UTF8.GetBytes(parts[index]));
        }

        return [.. bytes];
    }

    private static string Chunk(JsonObject good) => good["chunks"]?[0]?.GetValue<string>() ?? "";

    private static string Hash(char digit) => new(digit, 64);

    private static MediaHistory Store(out string root, Func<DateTime>? clock = null)
    {
        root = Path.Join(s_root, $"store-{Guid.NewGuid():N}");
        return new MediaHistory(root, clock);
    }

    private static MediumSnapshot Snapshot(byte[] bytes) => new("test", 0, WriteProtected: false, bytes);

    private static byte[] Bytes(int length, int seed)
    {
        byte[] bytes = new byte[length];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }
}
