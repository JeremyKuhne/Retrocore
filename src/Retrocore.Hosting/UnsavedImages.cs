// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  Keeps the images that an image explorer has changed and not saved, so that they outlive the window when it does not
///  close as it should.
/// </summary>
/// <remarks>
///  <para>
///   Each window has a folder of its own in the local data, from its first change until it closes: the changed images,
///   whole, and a list of them. The list is written last, over the one before it, so that it always names images that are
///   all there, those of one change together. The window holds a lock file open: a folder whose lock can be taken is one
///   that a window left behind.
///  </para>
/// </remarks>
internal sealed class UnsavedImages : DisposableBase
{
    /// <summary>
    ///  The folder of the desktop's windows.
    /// </summary>
    internal const string Windows = "Unsaved Images";

    /// <summary>
    ///  The folder of the editors' language servers.
    /// </summary>
    internal const string Editors = "Unsaved Images in Editors";

    private const string ListFile = "images.json";
    private const string LockFile = "window.lock";

    // Another window reads the list for a moment as it looks for its own images, and Windows does not replace it then.
    private static readonly TimeSpan s_listWait = TimeSpan.FromSeconds(2);

    private readonly string _folder;
    private readonly Lock _writing = new();

    // The images the list has now, and each one's file.
    private Dictionary<UnsavedImage, string> _files = [];
    private FileStream? _lock;
    private int _next;
    private bool _ended;

    /// <summary>
    ///  Creates a place for one window's images, with nothing written until there is one.
    /// </summary>
    /// <param name="folder">The folder in local data that all such places are in.</param>
    internal UnsavedImages(string folder = Windows)
        : this(Path.Join(Root(folder), Guid.NewGuid().ToString("N")), held: null)
    {
    }

    private UnsavedImages(string folder, FileStream? held)
    {
        _folder = folder;
        _lock = held;
    }

    /// <summary>
    ///  Gets the images that were kept, as they were when a window left them.
    /// </summary>
    internal IReadOnlyCollection<UnsavedImage> Images => _files.Keys;

    private static string Root(string folder) => Path.Join(LocalData.Root, folder);

    /// <summary>
    ///  Finds what windows left behind that did not close as they should, and holds it, so that no other window finds it
    ///  too. An image that is as its file is now has nothing to bring back.
    /// </summary>
    /// <param name="folder">The folder in local data that all such places are in.</param>
    /// <param name="path">
    ///  An image to find only the places of, or null for all. The others are not held, not even for a moment, so that who
    ///  looks for theirs finds them; those with an empty list are deleted.
    /// </param>
    /// <returns>Each window's images, to be disposed, which lets go of them.</returns>
    internal static IReadOnlyList<UnsavedImages> Left(string folder = Windows, string? path = null)
    {
        List<UnsavedImages> left = [];
        string root = Root(folder);
        if (!Directory.Exists(root)) { return left; }
        foreach (string place in Directory.EnumerateDirectories(root))
        {
            FileStream? held = null;
            try
            {
                if (path is not null && !Concerns(place, path)) { continue; }
                held = Take(place);
                UnsavedImages images = new(place, held);
                images.Read();
                if (images._files.Count == 0)
                {
                    images.Discard();
                    continue;
                }

                left.Add(images);
            }
            catch (Exception exception) when (IsUnreadable(exception))
            {
                // Another window's, or one that does not read, which is left as it is.
                held?.Dispose();
            }
        }

        return left;
    }

    /// <summary>
    ///  Keeps these images, and no others.
    /// </summary>
    /// <param name="images">Every image with changes that are not saved.</param>
    /// <exception cref="IOException">They cannot be written; those kept before still are.</exception>
    /// <exception cref="UnauthorizedAccessException">They cannot be written; those kept before still are.</exception>
    internal void Keep(IReadOnlyCollection<UnsavedImage> images)
    {
        lock (_writing)
        {
            if (_ended || (images.Count == 0 && _files.Count == 0)) { return; }
            Directory.CreateDirectory(_folder);
            _lock ??= Take(_folder);
            Dictionary<UnsavedImage, string> old = _files;
            Dictionary<UnsavedImage, string> files = [];
            try
            {
                JsonArray list = [];
                foreach (UnsavedImage image in images)
                {
                    // An image's bytes are never changed in place, so one kept already is known by its array.
                    string? file = old.FirstOrDefault(each => ReferenceEquals(each.Key.Bytes, image.Bytes)).Value;
                    bool isNew = file is null;
                    file ??= $"{++_next}.image";
                    files.Add(image, file);
                    if (isNew)
                    {
                        AtomicFile.WriteAllBytes(Path.Join(_folder, file), image.Bytes);
                    }

                    list.Add((JsonNode)new JsonObject
                    {
                        ["path"] = image.Path,
                        ["revision"] = image.Revision.ToJson(),
                        ["file"] = file,
                        ["group"] = image.Group
                    });
                }

                JsonObject kept = new() { ["images"] = list };
                AtomicFile.WriteAllText(Path.Join(_folder, ListFile), kept.ToJsonString(), s_listWait);
                _files = files;
            }
            finally
            {
                // Those the list no longer names, or, when it was not written, those it does not name yet.
                IEnumerable<string> unlisted = _files == files ? old.Values.Except(files.Values) : files.Values.Except(old.Values);
                foreach (string file in unlisted) { Delete(file); }
            }
        }

        // One that stays takes room until the folder is deleted, and nothing else.
        void Delete(string file)
        {
            try
            {
                File.Delete(Path.Join(_folder, file));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException) { }
        }
    }

    /// <summary>
    ///  Deletes what is kept, as its changes are saved, brought back or given up, and keeps nothing more.
    /// </summary>
    internal void Discard()
    {
        lock (_writing)
        {
            _ended = true;
            if (_lock is null) { return; }

            // Without its list the folder has nothing to bring back, whatever of it cannot be deleted.
            try
            {
                File.Delete(Path.Join(_folder, ListFile));
                Dispose();
                Directory.Delete(_folder, recursive: true);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Dispose();
            }
        }
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        // What is kept stays, for a window to find.
        _lock?.Dispose();
        _lock = null;
    }

    private static FileStream Take(string folder) =>
        new(Path.Join(folder, LockFile), FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);

    private static bool IsUnreadable(Exception exception) =>
        exception is IOException or UnauthorizedAccessException or InvalidDataException or JsonException
            || exception is InvalidOperationException or FormatException or ArgumentException;

    // Whether a place's list has an image, or none at all. Its window can be there, and write the list again meanwhile.
    private static bool Concerns(string place, string path)
    {
        string list = Path.Join(place, ListFile);
        if (!File.Exists(list)) { return false; }
        using FileStream stream = new(list, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        JsonArray images = JsonNode.Parse(stream)?["images"] as JsonArray ?? [];
        return images.Count == 0 || images.Any(image => string.Equals(image.String("path"), path, LaunchMedia.PathComparison));
    }

    private void Read()
    {
        string path = Path.Join(_folder, ListFile);

        // A window that stopped before its first list was written.
        if (!File.Exists(path)) { return; }
        JsonArray list = JsonNode.Parse(File.ReadAllText(path))?["images"] as JsonArray
            ?? throw new InvalidDataException("It has no list of images.");

        foreach (JsonNode? each in list)
        {
            if (each is not JsonObject image
                || image.String("path") is not { } file
                || image["revision"] is not JsonObject revision
                || image.String("file") is not { } kept
                || Path.GetFileName(kept) != kept)
            {
                throw new InvalidDataException("An image in the list is not one.");
            }

            byte[] bytes = File.ReadAllBytes(Path.Join(_folder, kept));
            if (!IsSaved(file, bytes))
            {
                _files.Add(new(file, FileRevision.FromJson(revision), bytes, image.Int("group") ?? 0), kept);
            }
        }

        static bool IsSaved(string path, byte[] bytes)
        {
            try
            {
                return PackedImage.IsCompressed(path)
                    ? ImageEdit.FileImage(path).AsSpan().SequenceEqual(bytes)
                    : FileRevision.Of(path, bytes).SameAs(FileRevision.Read(path));
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
            {
                // Such as one on a server that cannot be reached now.
                return false;
            }
        }
    }
}
