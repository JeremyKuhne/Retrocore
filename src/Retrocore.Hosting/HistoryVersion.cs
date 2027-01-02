// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  One version in a medium's history: its manifest, which names the chunks its snapshot is made of.
/// </summary>
/// <param name="Id">Its id, which sorts as its time does, such as <c>20261204T101530123-3f9c1a2b</c>.</param>
/// <param name="Medium">The history it belongs to.</param>
/// <param name="When">When it was taken, in UTC.</param>
/// <param name="Why">
///  What took it: <c>inserted</c>, <c>built</c>, <c>recovered</c>, <c>saved</c>, <c>checkpoint</c>, <c>stopped</c>,
///  <c>reverted</c>, <c>restored</c>, <c>discarded</c>, <c>ejected</c> or <c>rebuilt</c> (the last run's disk, as a launch built
///  its disk afresh).
/// </param>
/// <param name="Type">What kind of medium it is, such as <c>WozDisk</c>, to read it back as.</param>
/// <param name="Kind">The kind of lossless image its snapshot is, such as <c>woz2</c>.</param>
/// <param name="WriteProtected">The medium's lock when it was taken.</param>
/// <param name="Length">The snapshot's length in bytes.</param>
/// <param name="Chunks">Its chunks, in order, by their SHA-256.</param>
internal sealed record HistoryVersion(
    string Id,
    Guid Medium,
    DateTime When,
    string Why,
    string Type,
    string Kind,
    bool WriteProtected,
    long Length,
    IReadOnlyList<string> Chunks)
{
    private static readonly SearchValues<char> s_hashDigits = SearchValues.Create("0123456789abcdef");

    /// <summary>
    ///  Gets the machine that took it, as its launch or settings name it.
    /// </summary>
    internal string? Machine { get; init; }

    /// <summary>
    ///  Gets the drive it was in, by its device id, such as <c>disk0</c>.
    /// </summary>
    internal string? Drive { get; init; }

    /// <summary>
    ///  Gets the disk's label as its drive showed it, such as <c>work.woz</c>.
    /// </summary>
    internal string? Disk { get; init; }

    /// <summary>
    ///  Gets the image file this version is the same as, as it was loaded or saved: its path and SHA-256; or null.
    /// </summary>
    internal (string Path, string Sha256)? Image { get; init; }

    /// <summary>
    ///  Gets whether the user pinned it, so thinning never drops it.
    /// </summary>
    internal bool Pinned { get; init; }

    /// <summary>
    ///  Gets the ids of the saved states that need it, so thinning never drops it.
    /// </summary>
    internal IReadOnlyList<string> States { get; init; } = [];

    /// <summary>
    ///  Gets the label the user gave it, such as <c>before FORMAT</c>, or null.
    /// </summary>
    internal string? Label { get; init; }

    /// <summary>
    ///  Gets what changed since the version before it, as <c>{ unit, count, summary }</c>, or null when there was none.
    /// </summary>
    internal JsonObject? Differences { get; init; }

    /// <summary>
    ///  Gets whether a string is a version id this store makes, so one from a request names no other file.
    /// </summary>
    /// <param name="id">The id.</param>
    /// <returns>True when it is one.</returns>
    internal static bool IsId(string? id)
    {
        if (id is not { Length: 27 } || id[8] != 'T' || id[18] != '-') { return false; }
        for (int index = 0; index < id.Length; index++)
        {
            char character = id[index];
            bool ok = index switch
            {
                8 or 18 => true,
                < 18 => char.IsAsciiDigit(character),
                _ => char.IsAsciiHexDigitLower(character) || char.IsAsciiDigit(character),
            };

            if (!ok) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Makes a new version id for a time.
    /// </summary>
    /// <param name="when">The time, in UTC.</param>
    /// <returns>The id.</returns>
    internal static string NewId(DateTime when) =>
        $"{IdTime(when)}-{Convert.ToHexStringLower(Guid.NewGuid().ToByteArray().AsSpan(0, 4))}";

    /// <summary>
    ///  Gets the time past every version's: a manifest whose time is not before it is unreadable, and a version is
    ///  taken a millisecond after the newest only while that is before it (<see cref="CanFollow"/>).
    /// </summary>
    internal static DateTime Latest { get; } = new(9999, 1, 1, 0, 0, 0, DateTimeKind.Utc);

    /// <summary>
    ///  Gets whether a version can be taken a millisecond after one, at a time still before <see cref="Latest"/>.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>True when it can.</returns>
    internal static bool CanFollow(HistoryVersion version) => version.When < Latest.AddMilliseconds(-1);

    /// <summary>
    ///  Gets the time an id was made for, as a damaged version's row shows it when its manifest cannot be read.
    /// </summary>
    /// <param name="id">The id.</param>
    /// <returns>The time, in UTC; or null for an id this store does not make, or one whose time is no time.</returns>
    internal static DateTime? TimeOf(string? id) =>
        IsId(id) && DateTime.TryParseExact(id.AsSpan(0, 18), "yyyyMMdd'T'HHmmssfff", CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out DateTime when)
            ? when
            : null;

    // The part of an id its time makes: the time to the millisecond.
    private static string IdTime(DateTime when) => when.ToString("yyyyMMdd'T'HHmmssfff", CultureInfo.InvariantCulture);

    /// <summary>
    ///  Compares only the millisecond prefixes of two version ids.
    /// </summary>
    /// <param name="first">The first id.</param>
    /// <param name="second">The second id.</param>
    /// <returns>The sign of the difference in time.</returns>
    internal static int CompareIdTimes(string first, string second) =>
        first.AsSpan(0, 18).SequenceCompareTo(second.AsSpan(0, 18));

    /// <summary>
    ///  Compares a version id's millisecond prefix with a capture time truncated to milliseconds.
    /// </summary>
    /// <param name="id">The version id.</param>
    /// <param name="when">The capture time.</param>
    /// <returns>The sign of the difference in time.</returns>
    internal static int CompareIdTimes(string id, DateTime when) => CompareIdTimes(id, IdTime(when));

    /// <summary>
    ///  Writes the manifest as it is kept in the store.
    /// </summary>
    /// <returns>The manifest.</returns>
    internal JsonObject ToManifest()
    {
        JsonObject json = Describe();
        json["format"] = 1;
        json["type"] = Type;
        json["kind"] = Kind;
        json["chunks"] = new JsonArray([.. Chunks.Select(chunk => (JsonNode)chunk)]);
        if (States.Count != 0) { json["states"] = new JsonArray([.. States.Select(state => (JsonNode)state)]); }
        return json;
    }

    /// <summary>
    ///  Writes the version as the protocol lists it, without its chunks.
    /// </summary>
    /// <returns>Its description.</returns>
    internal JsonObject Describe()
    {
        JsonObject json = new()
        {
            ["id"] = Id,
            ["medium"] = $"{Medium:N}",
            ["when"] = When.ToString("O", CultureInfo.InvariantCulture),
            ["why"] = Why,
            ["machine"] = Machine,
            ["drive"] = Drive,
            ["disk"] = Disk,
            ["writeProtected"] = WriteProtected,
            ["length"] = Length,
            ["pinned"] = Pinned,
            ["inState"] = States.Count != 0,
            ["label"] = Label,
            ["differences"] = Differences?.DeepClone(),
        };

        if (Image is { } image) { json["image"] = new JsonObject { ["path"] = image.Path, ["sha256"] = image.Sha256 }; }
        return json;
    }

    /// <summary>
    ///  Reads a manifest as <see cref="ToManifest"/> writes it.
    /// </summary>
    /// <param name="json">The manifest.</param>
    /// <returns>The version.</returns>
    /// <exception cref="InvalidDataException">The manifest is not one.</exception>
    internal static HistoryVersion FromManifest(JsonObject json)
    {
        try
        {
            string id = json.String("id") is { } named && IsId(named) ? named : throw new InvalidDataException("It has no id.");
            List<string> chunks = [];
            foreach (JsonNode? chunk in json["chunks"] as JsonArray ?? throw new InvalidDataException("It names no chunks."))
            {
                string hash = chunk?.GetValue<string>() ?? "";
                if (!IsHash(hash)) { throw new InvalidDataException("A chunk it names is not a SHA-256."); }
                chunks.Add(hash);
            }

            // The length and the chunks agree, so reading the version back never allocates past what it names.
            long length = json.Long("length") ?? throw new InvalidDataException("It has no length.");
            if (length < 0 || length > int.MaxValue || chunks.Count != (length + MediaHistory.ChunkSize - 1) / MediaHistory.ChunkSize)
            {
                throw new InvalidDataException("Its length is not that of its chunks.");
            }

            // The time is the one its id was made for, so a manifest sorts as its time does, and before Latest, past any
            // time the store takes a version at; CanFollow, not this, decides whether one is taken a millisecond after.
            DateTime when = DateTime.Parse(
                json.String("when") ?? "",
                CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);

            if (when >= Latest || IdTime(when) != id[..18])
            {
                throw new InvalidDataException("Its time is not its id's.");
            }

            JsonObject? image = json["image"] as JsonObject;
            return new(
                id,
                Guid.ParseExact(json.String("medium") ?? "", "N"),
                when,
                json.String("why") ?? "",
                json.String("type") ?? throw new InvalidDataException("It names no type."),
                json.String("kind") ?? throw new InvalidDataException("It names no kind."),
                json.Bool("writeProtected") == true,
                length,
                chunks)
            {
                Machine = json.String("machine"),
                Drive = json.String("drive"),
                Disk = json.String("disk"),
                Image = image?.String("path") is { } path && image.String("sha256") is { } sha ? (path, sha) : null,
                Pinned = json.Bool("pinned") == true,
                States = [.. (json["states"] as JsonArray ?? []).Select(state => state?.GetValue<string>()).OfType<string>()],
                Label = json.String("label"),
                Differences = json["differences"] is JsonObject differences ? (JsonObject)differences.DeepClone() : null,
            };
        }
        catch (Exception exception) when (exception is FormatException or InvalidOperationException or ArgumentException)
        {
            throw new InvalidDataException(exception.Message, exception);
        }
    }

    /// <summary>
    ///  Gets whether a string is a chunk's name: a SHA-256 in lower-case hexadecimal.
    /// </summary>
    /// <param name="hash">The string.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsHash(string hash) =>
        hash.Length == 64 && !hash.AsSpan().ContainsAnyExcept(s_hashDigits);
}
