// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A tape's files, which can be changed: each keeps the part of the tape from its leader to the next one's, and a change
///  gives the tape with those parts taken out, put in or moved.
/// </summary>
internal abstract class TapeFiles : ITapeVolume
{
    private readonly byte[] _tape;
    private readonly FlatVolume _files;

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="fileSystem">What the tape is of, such as <c>TRS-80 tape</c>.</param>
    /// <param name="tape">The image.</param>
    /// <param name="recordings">The files on it, in order, at least one.</param>
    protected TapeFiles(string fileSystem, byte[] tape, IReadOnlyList<TapeRecording> recordings)
    {
        _tape = tape;
        Recordings = recordings;
        _files = new(fileSystem, "", space: null) { Listing = path => Stem(path).ToUpperInvariant() };
        foreach (TapeRecording recording in recordings)
        {
            _files.Add(recording.File, recording.Contents, recording.HostName);

            // A few are what a motor's start or stop left.
            if (recording.Loose > 16)
            {
                string path = _files.List()[^1].Path;
                _files.Report($"{recording.Loose:N0} bytes beside '{path}' are of no file that reads, and are moved or deleted with it.");
            }
        }
    }

    /// <summary>
    ///  Gets the image.
    /// </summary>
    protected ReadOnlySpan<byte> Image => _tape;

    /// <summary>
    ///  Gets the files as they are on the tape.
    /// </summary>
    protected IReadOnlyList<TapeRecording> Recordings { get; }

    /// <summary>
    ///  Gets how many bytes of the image play in a second.
    /// </summary>
    protected abstract double BytesPerSecond { get; }

    /// <inheritdoc/>
    public string FileSystem => _files.FileSystem;

    /// <inheritdoc/>
    public string Name => "";

    /// <inheritdoc/>
    public VolumeSpace? Space => null;

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => _files.Problems;

    /// <inheritdoc/>
    public bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => false;

    /// <inheritdoc/>
    public IReadOnlyList<TapePart> Parts
    {
        get
        {
            IReadOnlyList<MediaFile> files = _files.List();
            return
            [
                .. Recordings.Select((recording, index) => new TapePart(
                    files[index].Path,
                    TimeSpan.FromSeconds(recording.Start / BytesPerSecond),
                    TimeSpan.FromSeconds((recording.End - recording.Start) / BytesPerSecond)))
            ];
        }
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "") => _files.List(directory);

    /// <inheritdoc/>
    public byte[] Read(string path) => _files.Read(path);

    /// <inheritdoc/>
    public HostFile Export(string path) => _files.Export(path);

    /// <inheritdoc/>
    public string Listed(string path) => _files.Listed(path);

    /// <inheritdoc/>
    public abstract string FitName(string name, int number = 1);

    /// <inheritdoc/>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Locked) { throw NoLocks(); }
        int index = _files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : _files.List()[index], overwrite);
        TapeRecording? there = index < 0 ? null : Recordings[index];
        byte[] recording = Record(path, contents, options, there);

        // A new file goes after the last one.
        List<byte[]> parts = Pieces();
        if (there is null) { parts.Add(recording); }
        else { parts[index] = recording; }
        return Joined(parts);
    }

    // Each file's part of the tape. The first one's has what is before it.
    private List<byte[]> Pieces() => [.. Recordings.Select(recording => _tape[recording.Start..recording.End])];

    // The tape with its parts in another order, or some in others' places, once it reads back as just those: a file that
    // the tape ends in would take what follows it as its own, and so would one before a file with a short leader.
    private byte[] Joined(List<byte[]> parts)
    {
        byte[] tape = [.. parts.SelectMany(part => part)];
        return AreApart(tape, parts)
            ? tape
            : throw new IOException(
                "The machine could not tell the tape's files apart then. One is cut short or has too short a leader to follow another, or "
                    + "two files of data would run together.");
    }

    private bool AreApart(byte[] tape, List<byte[]> parts)
    {
        IReadOnlyList<TapeRecording> found = Reads(tape);
        if (found.Count != parts.Count) { return false; }
        int at = 0;
        for (int index = 0; index < found.Count; at += parts[index++].Length)
        {
            // What a file has after it can be more of the next one's leader.
            int start = found[index].Start;
            bool isApart = start <= at
                ? !tape.AsSpan(start, at - start).ContainsAnyExcept(tape[at])
                : start - at <= ShortBy;

            if (!isApart) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Gets how many bytes of the leader after it a whole file can take for its own.
    /// </summary>
    protected virtual int ShortBy => 0;

    /// <summary>
    ///  Finds the files on a tape.
    /// </summary>
    /// <param name="tape">The image.</param>
    /// <returns>The files, or an empty list for an image that is no such tape.</returns>
    protected abstract IReadOnlyList<TapeRecording> Reads(byte[] tape);

    /// <summary>
    ///  Makes a file's part of the tape.
    /// </summary>
    /// <param name="name">Its name. One that replaces another keeps that one's.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="options">Its type and addresses.</param>
    /// <param name="there">The one it replaces, or null for a new one.</param>
    /// <returns>The bytes, from the leader on.</returns>
    /// <exception cref="ArgumentException">The tape takes no such name, type, address or contents.</exception>
    /// <exception cref="IOException">The one it replaces is not changed.</exception>
    protected abstract byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there);

    /// <inheritdoc/>
    public byte[] Delete(string path)
    {
        int index = _files.Require(path);
        List<byte[]> parts = Pieces();
        parts.RemoveAt(index);
        return Reads([.. parts.SelectMany(part => part)]).Count == 0
            ? throw new IOException("Nothing left on the tape would say which machine it is for, so its last program is not deleted.")
            : Joined(parts);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        TapeRecording recording = Recordings[_files.Require(path)];
        if (recording.NameAt is not { } at)
        {
            throw new IOException($"'{path}' has no name on the tape.");
        }

        byte[] changed = [.. _tape];
        Rename(changed, at, name, recording);
        return changed;
    }

    /// <summary>
    ///  Writes a file's name over the one it has.
    /// </summary>
    /// <param name="tape">The image to change.</param>
    /// <param name="at">Where the name is.</param>
    /// <param name="name">The name.</param>
    /// <param name="recording">The file.</param>
    /// <exception cref="ArgumentException">The file cannot have the name.</exception>
    protected abstract void Rename(byte[] tape, int at, string name, TapeRecording recording);

    /// <inheritdoc/>
    public byte[] Move(string path, int place)
    {
        int index = _files.Require(path);
        ArgumentOutOfRangeException.ThrowIfNegative(place);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(place, Recordings.Count);
        List<byte[]> parts = Pieces();
        byte[] moved = parts[index];
        parts.RemoveAt(index);
        parts.Insert(place, moved);
        return Joined(parts);
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        _ = _files.Require(path);
        throw NoLocks();
    }

    /// <summary>
    ///  Gives a file's name without the extension that a disk's or the computer's has, as a tape has none.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name.</returns>
    protected static string Stem(string name) => name.AsSpan().LastIndexOfAny('.', '/') is > 0 and int dot ? name[..dot] : name;

    private static NotSupportedException NoLocks() => new("A tape has no locked files.");
}
