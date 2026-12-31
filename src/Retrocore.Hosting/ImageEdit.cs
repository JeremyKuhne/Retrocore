// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  An image file being changed: the image as it was read, the changes made to it since, each of which can be undone,
///  and a save that writes it back.
/// </summary>
/// <remarks>
///  <para>
///   A change is kept as the parts of the image it differs in, so a hard disk's changes do not each keep the whole disk.
///   Nothing is written until <see cref="Save"/>, which can be undone past too: the image then differs from its file
///   again.
///  </para>
///  <para>
///   The image given out is never altered; a change replaces it. One thread at a time changes it.
///  </para>
/// </remarks>
internal sealed class ImageEdit
{
    // A sector of most disks, so a changed sector keeps little that did not change.
    private const int BlockSize = 256;

    private readonly List<ImageStep> _steps = [];
    private readonly DriveDisk? _drive;

    // The drive's disk as it was read, and as each save left it. The last is the one that the image is of.
    private readonly List<DiskStamp> _stamps = [];

    // The drives' disks whose changes were made as one with changes that are saved here, and undone for good.
    private readonly List<ImageEdit> _undone = [];

    // The disk that a save found instead of that one.
    private DiskStamp _other;
    private FileRevision _revision;

    // The hash of the image as its file was last read or written, which is the file's own unless that is compressed. Null
    // when it isn't known, as of a compressed file that is another now.
    private string? _imageHash;

    // How many steps the image has now, and had as its file was last written, or -1 when that can no longer be reached.
    private int _at;
    private int _savedAt;

    /// <summary>
    ///  Starts from an image as it was read.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="bytes">Its bytes, just read.</param>
    /// <exception cref="IOException">Its file cannot be looked at.</exception>
    /// <exception cref="InvalidDataException">Its file is compressed, and damaged.</exception>
    /// <exception cref="UnauthorizedAccessException">Its file cannot be looked at.</exception>
    internal ImageEdit(string path, byte[] bytes) : this(path, bytes, RevisionOf(path, bytes)) =>
        _imageHash = Hash(bytes);

    /// <summary>
    ///  Starts from the disk in a machine's drive.
    /// </summary>
    /// <param name="drive">The disk.</param>
    /// <param name="bytes">Its image.</param>
    internal ImageEdit(DriveDisk drive, byte[] bytes)
    {
        _drive = drive;
        _stamps.Add(drive.Stamp);
        _revision = new(0, Written: default, "");
        Path = drive.Key;
        Bytes = bytes;
    }

    private ImageEdit(string path, byte[] bytes, FileRevision revision)
    {
        Path = System.IO.Path.GetFullPath(path);
        Bytes = bytes;
        _revision = revision;
        _imageHash = PackedImage.IsCompressed(path) ? null : revision.Sha256;
    }

    /// <summary>
    ///  Reads the image that a file has: what is in it when it is a compressed image, and else the file's bytes.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">It is compressed, and damaged.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static byte[] FileImage(string path) =>
        PackedImage.IsCompressed(path) ? PackedImage.ReadFile(path).Bytes : File.ReadAllBytes(path);

    private static string Hash(byte[] bytes) => Convert.ToHexStringLower(SHA256.HashData(bytes));

    // The revision of the file that an image was just read from, whose own bytes are others when it is compressed.
    private static FileRevision RevisionOf(string path, byte[] bytes)
    {
        if (!PackedImage.IsCompressed(path)) { return FileRevision.Of(path, bytes); }
        byte[] file = File.ReadAllBytes(path);
        string name = System.IO.Path.GetFileName(path);
        return PackedImage.Unpack(file, name).AsSpan().SequenceEqual(bytes)
            ? FileRevision.Of(path, file)
            : throw new IOException($"{name} changed since it was read. Read it again first.");
    }

    /// <summary>
    ///  Brings back an image with changes that were not saved. They are one change to undo, unless the file is another
    ///  now, or cannot be read: there is then nothing to undo them to. Saving asks before it replaces another file.
    /// </summary>
    /// <param name="image">The image as it was kept.</param>
    /// <param name="images">The images brought back as one with it, which it joins when it can be undone.</param>
    /// <returns>The image.</returns>
    internal static ImageEdit Recovered(UnsavedImage image, List<ImageEdit> images)
    {
        try
        {
            ImageEdit edit = new(image.Path, FileImage(image.Path));
            if (edit._revision.SameAs(image.Revision))
            {
                edit.Apply("Recovered Changes", image.Bytes, images);
                return edit;
            }
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            // The changes are kept all the same.
        }

        return new(image.Path, image.Bytes, image.Revision) { _savedAt = -1 };
    }

    /// <summary>
    ///  Brings back images that were changed as one, as a file moved between them is. They are one change to undo only when
    ///  every one can be undone: a file could else be left on none.
    /// </summary>
    /// <param name="images">The images as they were kept.</param>
    /// <returns>The images.</returns>
    internal static IReadOnlyList<ImageEdit> Recovered(IReadOnlyList<UnsavedImage> images)
    {
        List<ImageEdit> together = [];
        ImageEdit[] edits = [.. images.Select(image => Recovered(image, together))];
        return together.Count == images.Count
            ? edits
            : [.. images.Select(image => new ImageEdit(image.Path, image.Bytes, image.Revision) { _savedAt = -1 })];
    }

    /// <summary>
    ///  Gets the image's full path, or its drive's key (<see cref="DriveDisk.Key"/>).
    /// </summary>
    internal string Path { get; }

    /// <summary>
    ///  Gets the image's file name, or its drive's.
    /// </summary>
    internal string Name => _drive?.Name ?? System.IO.Path.GetFileName(Path);

    /// <summary>
    ///  Gets the image's extension, which can start with the dot or not.
    /// </summary>
    internal string Extension => _drive?.Extension ?? PackedImage.ExtensionOf(Path);

    /// <summary>
    ///  Gets the machine's drive that has the disk, or null for an image file.
    /// </summary>
    internal DriveDisk? Drive => _drive;

    /// <summary>
    ///  Gets the image as it is kept in case the window does not close as it should.
    /// </summary>
    internal UnsavedImage Unsaved => new(Path, _revision, Bytes);

    /// <summary>
    ///  Gets the changed disk that the last save took out of the drive, for the drive's Undo, or null when it was
    ///  unchanged.
    /// </summary>
    internal string? Replaced { get; private set; }

    /// <summary>
    ///  Gets the image with its changes.
    /// </summary>
    internal byte[] Bytes { get; private set; }

    /// <summary>
    ///  Gets whether it differs from its file as last read or written.
    /// </summary>
    internal bool IsChanged => _at != _savedAt;

    /// <summary>
    ///  Gets the change that <see cref="Undo"/> takes back, or null when there is none.
    /// </summary>
    internal ImageStep? LastDone => _at == 0 ? null : _steps[_at - 1];

    /// <summary>
    ///  Gets the change that <see cref="Redo"/> makes again, or null when there is none.
    /// </summary>
    internal ImageStep? NextUndone => _at == _steps.Count ? null : _steps[_at];

    /// <summary>
    ///  Refuses an image that a save may not write: a read-only one, or one in a library that is, or a drive's
    ///  disk that cannot be replaced, or a KryoFlux disk's track, whose image here is of all the disk's files, or a
    ///  compressed one that can't be (<see cref="WhyPacked"/>).
    /// </summary>
    /// <exception cref="IOException">It may not be written.</exception>
    internal void CheckWritable()
    {
        if (_drive is { } drive)
        {
            if (drive.WhyFixed() is { } reason) { throw new IOException(reason); }
            return;
        }

        if (WhyFixed(Path, Bytes) is { } why) { throw new IOException(why); }
    }

    /// <summary>
    ///  Finds why an image file may not be written.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="bytes">The image.</param>
    /// <returns>The reason, a sentence, or null when it can.</returns>
    internal static string? WhyFixed(string path, byte[] bytes)
    {
        string name = System.IO.Path.GetFileName(path);
        if (WhyPacked(path) is { } packed) { return packed; }

        if (KryoFluxImage.IsTrack(path) && KryoFluxImage.IsKryoFlux(bytes))
        {
            return $"{name} is a track of a disk that a KryoFlux read, which is only read.";
        }

        return MediaActions.IsReadOnlyImage(path) || MediaActions.IsReadOnlyImage(ImageWriter.Resolve(path))
            ? $"{name} is read-only, or in a library that is."
            : null;
    }

    /// <summary>
    ///  Finds why the image in a compressed file can't be changed: a gzip file is written again, but not a .zip file, nor
    ///  a gzip file whose name doesn't say what kind of image it has, as the name in it would be lost.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The reason, or null when it can, or isn't compressed.</returns>
    internal static string? WhyPacked(string path)
    {
        if (!PackedImage.IsPacked(path) || PackedImage.IsCompressed(path)) { return null; }
        string why = PackedImage.IsGzip(path)
            ? "Its name doesn't say what kind of image it holds."
            : "Images inside zip files can't be changed.";

        return $"Can't edit {System.IO.Path.GetFileName(path)}. {why} Extract the image to edit it.";
    }

    /// <summary>
    ///  Gets the image as it is kept in case Retrocore stops. A drive's disk is not kept, so a file moved to or from one
    ///  could else be left on neither.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   While a drive's disk has changes that are not in the drive yet, a change made as one with them is left out, with
    ///   those after it. If it is saved in this image and was undone, it is kept as saved instead; and once another change
    ///   follows that undo, nothing is kept.
    ///  </para>
    /// </remarks>
    /// <returns>The image, or null when none of its changes are kept.</returns>
    internal UnsavedImage? ToKeep()
    {
        if (_drive is not null || !IsChanged) { return null; }
        if (_undone.Any(image => image.IsChanged)) { return null; }
        byte[] image = Bytes;
        if (_savedAt > _at)
        {
            // Changes that are saved were undone, so the last such one and those before it are left done.
            int last = _steps.FindLastIndex(_savedAt - 1, _savedAt - _at, WaitsForDrive);
            if (last < 0) { return Unsaved; }
            if (last == _savedAt - 1) { return null; }
            foreach (ImageStep step in _steps[_at..(last + 1)])
            {
                image = Patched(image, step.After, step.Differences.Select(difference => (difference.Offset, difference.After)));
            }

            return new(Path, _revision, image);
        }

        int first = _steps.FindIndex(Math.Max(_savedAt, 0), WaitsForDrive);
        if (first < 0 || first >= _at) { return Unsaved; }
        if (first == _savedAt) { return null; }
        for (int at = _at; at > first; at--)
        {
            ImageStep step = _steps[at - 1];
            image = Patched(image, step.Before, step.Differences.Select(difference => (difference.Offset, difference.Before)));
        }

        return new(Path, _revision, image);

        static bool WaitsForDrive(ImageStep step) => step.Images?.Any(image => image._drive is not null && image.IsChanged) == true;
    }

    /// <summary>
    ///  Makes a change, which forgets those undone before it.
    /// </summary>
    /// <param name="name">What it does, such as <c>Delete HELLO</c>.</param>
    /// <param name="changed">The image with the change.</param>
    /// <param name="images">The images that are changed as one with this one, which joins them, or null.</param>
    /// <returns>Whether the image differs from it; one that changes nothing is no change.</returns>
    internal bool Apply(string name, byte[] changed, List<ImageEdit>? images = null)
    {
        if (changed.AsSpan().SequenceEqual(Bytes)) { return false; }
        if (_savedAt > _at)
        {
            _undone.AddRange(_steps[_at.._savedAt].SelectMany(step => step.Images ?? []).Where(image => image._drive is not null));
            _savedAt = -1;
        }

        _steps.RemoveRange(_at, _steps.Count - _at);
        images?.Add(this);
        _steps.Add(new(name, images, Bytes.Length, changed.Length, Differences(Bytes, changed)));
        _at++;
        Bytes = changed;
        return true;
    }

    /// <summary>
    ///  Takes the last change back.
    /// </summary>
    /// <exception cref="InvalidOperationException">There is none.</exception>
    internal void Undo()
    {
        ImageStep step = LastDone ?? throw new InvalidOperationException("There is nothing to undo.");
        Bytes = Patched(Bytes, step.Before, step.Differences.Select(difference => (difference.Offset, difference.Before)));
        _at--;
    }

    /// <summary>
    ///  Makes the change last taken back again.
    /// </summary>
    /// <exception cref="InvalidOperationException">There is none.</exception>
    internal void Redo()
    {
        ImageStep step = NextUndone ?? throw new InvalidOperationException("There is nothing to redo.");
        Bytes = Patched(Bytes, step.After, step.Differences.Select(difference => (difference.Offset, difference.After)));
        _at++;
    }

    /// <summary>
    ///  Takes back an image's last change, or makes the one last taken back again, on every image that the change was
    ///  made to, or on none: a file moved could else be left on neither.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <param name="find">Finds an image being changed by its path.</param>
    /// <param name="undo">Whether to take a change back.</param>
    /// <returns>The images changed; none when there is nothing to undo or make again.</returns>
    /// <exception cref="IOException">Another image of the change was changed since.</exception>
    internal static IReadOnlyCollection<ImageEdit> Step(ImageEdit edit, Func<string, ImageEdit?> find, bool undo)
    {
        if (Next(edit) is not { } first) { return []; }
        IReadOnlyCollection<ImageEdit> images = first.Images ?? [edit];
        foreach (ImageEdit image in images)
        {
            if (image != edit && (find(image.Path) != image || Next(image)?.Images != images))
            {
                string verb = undo ? "Undo" : "Redo";
                throw new IOException($"{verb} {first.Name} would change {image.Name} too, which was changed since.");
            }
        }

        foreach (ImageEdit image in images)
        {
            if (undo) { image.Undo(); }
            else { image.Redo(); }
        }

        return images;

        ImageStep? Next(ImageEdit image) => undo ? image.LastDone : image.NextUndone;
    }

    /// <summary>
    ///  Finds whether <see cref="Save"/> would replace another file than the one read, writing nothing.
    /// </summary>
    /// <param name="authorized">Another revision of the file that the user agreed to replace, or null.</param>
    /// <returns>
    ///  The hash of the file that is there, or an empty string when there is none; or null when the file can be written.
    /// </returns>
    /// <exception cref="IOException">The file does not read.</exception>
    internal string? Conflict(Overwrite? authorized)
    {
        FileRevision? now = FileRevision.Read(ImageWriter.Resolve(Path));
        return _revision.SameAs(now) || (authorized is not null && authorized.Sha256 == now?.Sha256) ? null : now?.Sha256 ?? "";
    }

    /// <summary>
    ///  Writes the image over its file, unless the file changed since, and keeps what it replaces as its backup. A
    ///  drive's disk goes in the drive, unless the machine wrote to the one there since.
    /// </summary>
    /// <param name="authorized">Another revision of the file that the user agreed to replace, or null.</param>
    /// <returns>What came of it, and what to say about the library that has the image, or null.</returns>
    /// <exception cref="IOException">It could not be written.</exception>
    internal (ImageWrite Write, string? Note) Save(Overwrite? authorized = null)
    {
        if (_drive is { } drive)
        {
            DriveWrite put = drive.Write(Bytes, authorized is null ? _stamps[^1] : _other);
            if (!put.Written)
            {
                _other = put.Stamp;
                return (new("conflict", _revision), null);
            }

            Replaced = put.Undo;
            _stamps.Add(put.Stamp);
            _savedAt = _at;
            return (new("written", _revision), null);
        }

        ImageWrite written = ImageWriter.Write(Path, PackedImage.IsCompressed(Path) ? PackedImage.Compress(Bytes) : Bytes, _revision, authorized);
        if (written is not { Outcome: "written", Revision: { } now }) { return (written, null); }

        // A library's item for the image follows it by its hash, which is the image's own also when the file is compressed.
        string hash = PackedImage.IsCompressed(Path) ? Hash(Bytes) : now.Sha256;
        string? note = MediaLibraries.Saved(Path, _imageHash, hash);
        _imageHash = hash;
        _revision = now;
        _savedAt = _at;
        _undone.Clear();
        return (written, note);
    }

    /// <summary>
    ///  Gets whether a drive's disk is the one that was read here, or that a save left in the drive.
    /// </summary>
    /// <param name="drive">The disk.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsOf(DriveDisk drive) => _stamps.Contains(drive.Stamp);

    /// <summary>
    ///  Gets whether the image is still as its file was last read or written here.
    /// </summary>
    /// <param name="bytes">The image that the file has now.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsOf(byte[] bytes) => Hash(bytes) == _imageHash;

    // The runs of blocks that differ, up to the shorter image's end, and all past it.
    private static List<ImageDifference> Differences(byte[] before, byte[] after)
    {
        List<ImageDifference> differences = [];
        int longest = Math.Max(before.Length, after.Length);
        int start = -1;
        for (int offset = 0; offset < longest; offset += BlockSize)
        {
            bool same = Part(before, offset, offset + BlockSize).SequenceEqual(Part(after, offset, offset + BlockSize));
            if (!same && start < 0) { start = offset; }
            if (same && start >= 0)
            {
                Add(offset);
                start = -1;
            }
        }

        if (start >= 0) { Add(longest); }
        return differences;

        void Add(int end) => differences.Add(new(start, Part(before, start, end).ToArray(), Part(after, start, end).ToArray()));

        static ReadOnlySpan<byte> Part(byte[] image, int from, int to) =>
            image.AsSpan()[Math.Min(from, image.Length)..Math.Min(to, image.Length)];
    }

    private static byte[] Patched(byte[] from, int length, IEnumerable<(int Offset, byte[] Data)> parts)
    {
        byte[] image = new byte[length];
        from.AsSpan(0, Math.Min(length, from.Length)).CopyTo(image);
        foreach ((int offset, byte[] data) in parts) { data.CopyTo(image, offset); }
        return image;
    }
}
