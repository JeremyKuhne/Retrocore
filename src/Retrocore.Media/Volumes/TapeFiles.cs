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
    private readonly int _end;

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="fileSystem">What the tape is of, such as <c>TRS-80 tape</c>.</param>
    /// <param name="tape">The image.</param>
    /// <param name="recordings">The files on it, in order, at least one unless <see cref="CanBeEmpty"/>.</param>
    /// <param name="end">
    ///  Where the last file's part ends, before a mark of the tape's end that stays after every file, or null for the
    ///  image's end.
    /// </param>
    protected TapeFiles(string fileSystem, byte[] tape, IReadOnlyList<TapeRecording> recordings, int? end = null)
    {
        _tape = tape;
        _end = end ?? tape.Length;
        Recordings = recordings;
        _files = new(fileSystem, "", space: null) { Listing = path => OnTape(path).ToUpperInvariant() };
        foreach (TapeRecording recording in recordings)
        {
            _files.Add(recording.File, recording.Contents, recording.HostName, recording.Inf);

            // A few are what a motor's start or stop left.
            if (recording.Loose > MostStray)
            {
                string path = _files.List()[^1].Path;
                _files.Report($"{recording.Loose:N0} bytes beside '{path}' are of no file that reads, and are moved, replaced or deleted with it.");
            }
        }
    }

    /// <summary>
    ///  The most bytes beside a file that are taken for noise.
    /// </summary>
    protected const int MostStray = 16;

    /// <summary>
    ///  Gets the bytes that the files are in, which are the image unless <see cref="ToImage"/> says otherwise.
    /// </summary>
    protected ReadOnlySpan<byte> Image => _tape;

    /// <summary>
    ///  Gets the files as they are on the tape.
    /// </summary>
    protected IReadOnlyList<TapeRecording> Recordings { get; }

    /// <summary>
    ///  Gets whether the image says what kind of tape it is without any file on it.
    /// </summary>
    protected virtual bool CanBeEmpty => false;

    /// <summary>
    ///  Gets how many bytes of the image play in a second.
    /// </summary>
    protected abstract double BytesPerSecond { get; }

    /// <summary>
    ///  Gives when a byte of the image plays.
    /// </summary>
    /// <param name="at">The byte, or the image's end.</param>
    /// <returns>The seconds from the tape's start.</returns>
    protected virtual double SecondsAt(int at) => at / BytesPerSecond;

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
    public virtual bool KeepsCase => false;

    /// <summary>
    ///  Gets whether a file on the tape can be locked.
    /// </summary>
    protected virtual bool HasLocks => false;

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
                    TimeSpan.FromSeconds(SecondsAt(recording.Start)),
                    TimeSpan.FromSeconds(SecondsAt(recording.End) - SecondsAt(recording.Start))))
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

    /// <summary>
    ///  Gives a file's name as the tape has it, from another way to write it.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name, in any case.</returns>
    protected virtual string OnTape(string name) => Stem(name);

    /// <summary>
    ///  Notes something wrong with the tape.
    /// </summary>
    /// <param name="problem">What is wrong.</param>
    protected void Report(string problem) => _files.Report(problem);

    /// <summary>
    ///  Makes the image of the tape.
    /// </summary>
    /// <param name="tape">The bytes that its files are in.</param>
    /// <returns>The image.</returns>
    protected virtual byte[] ToImage(byte[] tape) => tape;

    /// <inheritdoc/>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Locked && !HasLocks) { throw NoLocks(); }
        int index = _files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : _files.List()[index], overwrite);
        TapeRecording? there = index < 0 ? null : Recordings[index];
        byte[] recording = Record(path, contents, options, there);

        // A new file goes after the last one.
        List<byte[]> parts = Pieces();
        if (there is null) { parts.Add(Recordings.Count == 0 ? [.. _tape.AsSpan(0, _end), .. recording] : recording); }
        else { parts[index] = recording; }
        return Joined(parts);
    }

    // Each file's part of the tape. The first one's has what is before it.
    private List<byte[]> Pieces() => [.. Recordings.Select(recording => _tape[recording.Start..recording.End])];

    // The tape with its parts in another order, or some in others' places, once it reads back as just those: a file that
    // the tape ends in would take what follows it as its own, and so would one before a file with a short leader.
    private byte[] Joined(List<byte[]> parts)
    {
        if (parts.Sum(part => (long)part.Length) + _tape.Length - _end > Array.MaxLength)
        {
            throw new InvalidDataException("The tape would be larger than one can be here.");
        }

        byte[] tape = [.. parts.SelectMany(part => part), .. _tape.AsSpan(_end)];
        return AreApart(tape, parts)
            ? ToImage(tape)
            : throw new IOException(
                "The machine could not tell the tape's files apart then. One is cut short or has too short a leader to follow another, or "
                    + "two files of data would run together, or other data would go with another file than now.");
    }

    /// <summary>
    ///  Tells whether the files of a tape read back as those of its parts.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="parts">The parts, in order.</param>
    /// <returns>Whether they do.</returns>
    protected virtual bool AreApart(byte[] tape, List<byte[]> parts)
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
    ///  Tells whether the files of a tape, and what a reader counts as beside each, read back as each of its parts alone does, wherever a pause between two is found.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="parts">The parts, in order.</param>
    /// <returns>Whether they do.</returns>
    protected bool ReadAlike(byte[] tape, List<byte[]> parts)
    {
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return found.Count == parts.Count
            && parts.Index().All(part => Reads(part.Item) is [{ } alone] && IsAlike(alone, found[part.Index]));
    }

    private static bool IsAlike(TapeRecording one, TapeRecording other) =>
        IsSame(one, other) && Math.Abs(one.Loose - other.Loose) <= MostStray;

    /// <summary>
    ///  Tells whether two recordings are of the same file.
    /// </summary>
    /// <param name="one">One.</param>
    /// <param name="other">The other.</param>
    /// <returns>Whether they are.</returns>
    protected static bool IsSame(TapeRecording one, TapeRecording other) =>
        one.File == other.File && one.Contents.AsSpan().SequenceEqual(other.Contents);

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
        int index = Unlocked(path);
        List<byte[]> parts = Pieces();
        parts.RemoveAt(index);
        return (!CanBeEmpty || parts.Count != 0) && Reads([.. parts.SelectMany(part => part)]).Count == 0
            ? throw new IOException("Nothing left on the tape would say which machine it is for, so its last file is not deleted.")
            : Joined(parts);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        TapeRecording recording = Recordings[Unlocked(path)];
        if (recording.NameAt is not { } at)
        {
            throw new IOException($"'{path}' has no name on the tape.");
        }

        return ToImage(Renamed(at, name, recording));
    }

    /// <summary>
    ///  Gives the tape with another name for a file.
    /// </summary>
    /// <param name="at">Where the name is.</param>
    /// <param name="name">The name.</param>
    /// <param name="recording">The file.</param>
    /// <returns>The bytes that the files are in.</returns>
    /// <exception cref="ArgumentException">The file cannot have the name.</exception>
    protected abstract byte[] Renamed(int at, string name, TapeRecording recording);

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
        int index = _files.Require(path);
        return HasLocks ? ToImage(WithLock(Recordings[index], locked)) : throw NoLocks();
    }

    /// <summary>
    ///  Gives the tape with a file locked or not, when <see cref="HasLocks"/>.
    /// </summary>
    /// <param name="recording">The file.</param>
    /// <param name="locked">Whether to lock it.</param>
    /// <returns>The bytes that the files are in.</returns>
    protected virtual byte[] WithLock(TapeRecording recording, bool locked) => throw NoLocks();

    private int Unlocked(string path)
    {
        int index = _files.Require(path);
        MediaFile file = _files.List()[index];
        return HoldsLock(file) ? throw new IOException($"'{file.Path}' is locked.") : index;
    }

    /// <summary>
    ///  Tells whether a file is locked against a change.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    protected virtual bool HoldsLock(MediaFile file) => file.Locked;

    /// <summary>
    ///  Gives a file's name without the extension that a disk's or the computer's has, as a tape has none.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name.</returns>
    protected static string Stem(string name) => name.AsSpan().LastIndexOfAny('.', '/') is > 0 and int dot ? name[..dot] : name;

    private static NotSupportedException NoLocks() => new("A tape has no locked files.");
}
