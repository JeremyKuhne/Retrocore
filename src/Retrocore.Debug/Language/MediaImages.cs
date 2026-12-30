// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using Touki;

namespace Retrocore.Debug.Language;

/// <summary>
///  Disk and tape images for the editor's Disk Images view: what they hold, their files, copies of those, and changes.
/// </summary>
/// <remarks>
///  <para>
///   An image stays read until it is closed. One whose file changed since is read again when it is next asked about,
///   unless it has changes that are not saved.
///  </para>
/// </remarks>
internal sealed partial class MediaImages : DisposableBase
{
    // As Retrocore Desktop's image explorer: the largest image made is an Alto's T-300 pack, of 276 MB.
    private const long Longest = 288 * 1024 * 1024;

    private readonly Dictionary<string, OpenMediaImage> _open = [with(StringComparer.FromComparison(LaunchMedia.PathComparison))];

    // The images that have been changed, and where the changes are kept in case the server stops.
    private readonly Dictionary<string, ImageEdit> _edits = [with(StringComparer.FromComparison(LaunchMedia.PathComparison))];
    private readonly UnsavedImages _kept = new(UnsavedImages.Editors);

    // The images that files moved between, together with others so: what is not saved of them is saved, forgotten and
    // brought back together, as a file could else be left on none. They are apart again once none has changes.
    private readonly List<HashSet<string>> _together = [];

    // Those whose changes were discarded, and new ones: what servers left of them is not looked for while they stay open.
    private readonly HashSet<string> _discarded = [with(StringComparer.FromComparison(LaunchMedia.PathComparison))];
    private readonly Lock _lock = new();

    /// <summary>
    ///  Reads an image: <c>retrocore/media/open</c>, with its <c>path</c>.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  Its <c>path</c>, <c>name</c>, what it is an image of (<c>medium</c>), whether it has or can have <c>partitions</c>, <c>readings</c>, each with a
    ///  <c>format</c>, <c>notes</c> and <c>volumes</c>, as <c>retrocore media info --json</c> gives them with
    ///  whether each is <c>editable</c> and <c>makesDirectories</c>, is <c>mapped</c>, and can have its deleted
    ///  files listed as it is <c>recoverable</c>, or is a <c>tape</c>; whether it is <c>changed</c>, with the names
    ///  of the changes that <c>undo</c> and <c>redo</c> would step; the other images whose changes go
    ///  <c>together</c> with its, as files moved between them; and <c>readOnly</c>, why it cannot be saved.
    /// </returns>
    /// <exception cref="IOException">The file does not read.</exception>
    /// <exception cref="InvalidDataException">The file is too large to be an image.</exception>
    internal JsonObject Open(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        JsonArray readings = [];
        int number = 0;
        foreach (MediaReading reading in image.Readings)
        {
            JsonArray volumes = [];
            foreach (IMediaVolume volume in reading.Volumes)
            {
                JsonObject entry = MediaCommand.Json(volume, ++number);
                entry["editable"] = volume is IEditableVolume;
                entry["makesDirectories"] = volume is IDirectoryVolume;
                entry["mapped"] = volume is ISectorVolume or ITapeVolume;
                entry["recoverable"] = volume is IRecoverableVolume;
                entry["tape"] = volume is ITapeVolume;
                volumes.Add((JsonNode)entry);
            }

            readings.Add((JsonNode)new JsonObject
            {
                ["format"] = reading.Format,
                ["notes"] = MediaCommand.Strings(reading.Notes),
                ["volumes"] = volumes
            });
        }

        JsonObject opened = new()
        {
            ["path"] = image.Path,
            ["name"] = Path.GetFileName(image.Path),
            ["medium"] = ImageMedia.Named(image.Path, reads: true),
            ["readings"] = readings,
            ["partitions"] = PartitionTables.Takes(image.Bytes, image.Extension, image.Readings)
        };

        lock (_lock)
        {
            if (_edits.TryGetValue(image.Path, out ImageEdit? edit))
            {
                opened["changed"] = edit.IsChanged;
                if (edit.LastDone is { } done) { opened["undo"] = done.Name; }
                if (edit.NextUndone is { } undone) { opened["redo"] = undone.Name; }
                if (Group(image.Path) is { } together)
                {
                    opened["together"] = MediaCommand.Strings([.. together.Where(each => !together.Comparer.Equals(each, image.Path))]);
                }
            }
        }

        if (WhyReadOnly(image) is { } reason) { opened["readOnly"] = reason; }
        return opened;
    }

    /// <summary>
    ///  Lists a directory: <c>retrocore/media/list</c>, with the image's <c>path</c>, the <c>volume</c>'s number and the
    ///  <c>directory</c>, the volume's own when left out.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>Its <c>files</c>, as <c>retrocore media ls --json</c> gives them.</returns>
    /// <exception cref="InvalidDataException">The directory does not read.</exception>
    /// <exception cref="ArgumentException">The image has no such volume.</exception>
    internal JsonObject List(JsonObject parameters)
    {
        IMediaVolume volume = Volume(Image(parameters), parameters);
        return new()
        {
            ["files"] = new JsonArray([.. volume.List(parameters.String("directory") ?? "").Select(file => (JsonNode)MediaCommand.Json(file))])
        };
    }

    /// <summary>
    ///  Shows a file: <c>retrocore/media/view</c>, with the image's <c>path</c>, the <c>volume</c>'s number, the
    ///  <c>directory</c> the file is listed in, the <c>file</c>'s own path, and <c>show</c>: <c>bytes</c> in hex,
    ///  <c>code</c> or its <c>raw</c> contents, or what its type and contents say when left out. Or <c>show</c> is
    ///  <c>sector</c>, and the <c>file</c> the address of one of the disk's, whatever its files are. That gives the disk's
    ///  <c>format</c>, which a request with it as the <c>directory</c> goes by, whatever the disk now looks like.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  Its <c>text</c>, or <c>data</c> in base 64 for its raw contents; the <c>dialect</c> of a BASIC program's listing;
    ///  whether it is <c>editable</c> as shown, with <see cref="Write"/>; and the file's <c>problem</c>. With its raw
    ///  contents come the <c>address</c> that their first byte loads at, or 0, and whether its processor is
    ///  <c>bigEndian</c>.
    /// </returns>
    /// <exception cref="InvalidDataException">The file does not read.</exception>
    /// <exception cref="ArgumentException">The image has no such volume.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    internal JsonObject View(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        string? show = parameters.String("show");
        if (show == Sector) { return ViewSector(image, parameters); }
        IMediaVolume volume = Volume(image, parameters);
        MediaFile file = Find(volume, parameters);
        byte[] contents = volume.Read(file.Path);
        JsonObject view = [];
        bool canChange = volume is IEditableVolume
            && file is { Problem: null, Locked: false }
            && WhyReadOnly(image) is null;

        if (show == "raw")
        {
            view["data"] = Convert.ToBase64String(contents);
            view["editable"] = canChange;
            view["address"] = FilePreview.FirstAddress(volume.FileSystem, file);
            view["bigEndian"] = CodeListing.IsBigEndian(volume.FileSystem, file);
        }
        else if (canChange && show is not ("bytes" or "code") && AsText(volume.FileSystem, file, contents) is { } text)
        {
            view["text"] = text.Text;
            view["editable"] = true;
            if (text.DialectName is { } dialect) { view["dialect"] = dialect; }
        }
        else
        {
            FilePreview shown = show switch
            {
                "bytes" => FilePreview.Bytes(volume.FileSystem, file, contents),
                "code" => CodeListing.Of(volume.FileSystem, file, contents),
                _ => FilePreview.Of(volume.FileSystem, file, contents)
            };

            view["text"] = shown.Text;
            view["editable"] = false;
            if (shown.DialectName is { } dialect) { view["dialect"] = dialect; }
        }

        if (file.Problem is { } problem) { view["problem"] = problem; }
        return view;
    }

    /// <summary>
    ///  Copies files out: <c>retrocore/media/copy</c>, with the <c>sources</c>, each an image's <c>path</c>, a
    ///  <c>volume</c>'s number and the <c>files</c>, each a <c>directory</c> and a <c>file</c>, all the volume's when left
    ///  out; the local <c>folder</c>; whether text and programs become <c>readable</c> here; and what to do about a name
    ///  that is <c>taken</c> there: <c>replace</c>, <c>keepBoth</c> or <c>skip</c>. When that is left out and a name is
    ///  taken, nothing is copied.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The paths of the <c>copies</c>, how many were <c>skipped</c>, and the <c>problems</c>, each a <c>path</c>, a
    ///  <c>problem</c> and whether the file was <c>copied</c>; or, when nothing was copied as names are taken, those
    ///  local paths as <c>taken</c>.
    /// </returns>
    /// <exception cref="InvalidDataException">A directory does not read.</exception>
    /// <exception cref="ArgumentException">An image has no such volume, or no folder is given.</exception>
    /// <exception cref="FileNotFoundException">A volume has no such file.</exception>
    internal JsonObject Copy(JsonObject parameters)
    {
        string folder = parameters.FullPath("folder") ?? throw new ArgumentException("No folder is given to copy to.");
        bool readable = parameters.Bool("readable") ?? false;
        List<(IMediaVolume Volume, IReadOnlyList<MediaFile> Files)> sources = [];
        foreach (JsonObject source in parameters.Array("sources")?.OfType<JsonObject>() ?? [])
        {
            IMediaVolume volume = Volume(Image(source), source);
            sources.Add((volume, source.Array("files")?.Select(file => Find(volume, file)).ToList() ?? volume.List()));
        }

        NameTaken? answer = parameters.String("taken") switch
        {
            "replace" => NameTaken.Replace,
            "keepBoth" => NameTaken.KeepBoth,
            "skip" => NameTaken.Skip,
            _ => null
        };

        if (answer is null)
        {
            List<string> taken = [];
            CopyAll(onlyTries: true, path =>
            {
                taken.Add(path);
                return NameTaken.Skip;
            });

            if (taken.Count != 0)
            {
                return new() { ["taken"] = MediaCommand.Strings(taken) };
            }
        }

        // A name taken since the trial is not written over.
        Directory.CreateDirectory(folder);
        List<VolumeCopy> copies = CopyAll(onlyTries: false, _ => answer ?? NameTaken.Refuse);
        return new()
        {
            ["copies"] = MediaCommand.Strings([.. copies.SelectMany(copy => copy.Copies)]),
            ["skipped"] = copies.Sum(copy => copy.Skipped),
            ["problems"] = new JsonArray([.. copies.SelectMany(copy => copy.Problems).Select(Problem)])
        };

        // Every source as one copy, so that two files of theirs never take one name.
        List<VolumeCopy> CopyAll(bool onlyTries, Func<string, NameTaken> whenTaken)
        {
            List<VolumeCopy> made = [];
            foreach ((IMediaVolume volume, IReadOnlyList<MediaFile> files) in sources)
            {
                VolumeCopy copy = new(volume, whenTaken, made.LastOrDefault())
                {
                    Readable = readable,
                    OnlyTries = onlyTries
                };

                copy.Files(files, folder);
                made.Add(copy);
            }

            return made;
        }
    }

    /// <summary>
    ///  Lets go of an image, and of its changes that are not saved: <c>retrocore/media/close</c>, with its <c>path</c>,
    ///  and whether to only <c>discard</c> the changes of one that stays open. The changes that go together with its own go
    ///  too; when it has none, those of the others stay.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>.</returns>
    internal JsonObject Close(JsonObject parameters)
    {
        lock (_lock)
        {
            string path = PathOf(parameters);
            HashSet<string>? together = Group(path);
            List<ImageEdit> forgotten = [];
            bool isChanged = _edits.GetValueOrDefault(path)?.IsChanged == true;
            foreach (string each in isChanged && together is not null ? together.ToArray() : [path])
            {
                if (_edits.GetValueOrDefault(each) is not { } edit) { continue; }
                if (isChanged && !edit.IsChanged) { continue; }
                forgotten.Add(edit);
                _open.Remove(each);
                _edits.Remove(each);
                _discarded.Add(each);
            }

            if (isChanged && together is not null) { _together.Remove(together); }
            _open.Remove(path);
            if (parameters.Bool("discard") != true) { _discarded.Remove(path); }
            return Changed(forgotten);
        }
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        // The changes that are not saved stay kept, for the next server to find.
        if (_kept.Images.Count == 0) { _kept.Discard(); }
        _kept.Dispose();
    }

    private static JsonNode Problem(VolumeCopyProblem problem) => new JsonObject
    {
        ["path"] = problem.Path,
        ["problem"] = problem.Problem,
        ["copied"] = problem.Copied
    };

    private static string PathOf(JsonObject parameters) =>
        parameters.FullPath("path") ?? throw new ArgumentException("No image is given.");

    private OpenMediaImage Image(JsonObject parameters)
    {
        lock (_lock) { return Image(PathOf(parameters)); }
    }

    // An image as it is now, under the lock.
    private OpenMediaImage Image(string path)
    {
        _open.TryGetValue(path, out OpenMediaImage? there);
        if (there is null) { Recover(path); }
        if (_edits.TryGetValue(path, out ImageEdit? edit) && edit.IsChanged)
        {
            return there is not null && ReferenceEquals(there.Bytes, edit.Bytes)
                ? there
                : _open[path] = new(path, Modified: default, 0, edit.Bytes, edit.Extension, MediaRecognizer.Read(edit.Bytes, edit.Extension));
        }

        FileInfo file = new(path);
        if (!file.Exists) { throw new FileNotFoundException($"{path} is not there."); }
        if (file.Length > Longest)
        {
            throw new InvalidDataException($"{file.Name} is larger than the 288 MB opened here.");
        }

        // A KryoFlux disk's tracks are a file each.
        IReadOnlyList<FileInfo> files = KryoFluxImage.Files(path);
        (DateTime modified, long length) = (files.Max(track => track.LastWriteTimeUtc), files.Sum(track => track.Length));
        if (there is not null && there.Modified == modified && there.Length == length)
        {
            return there;
        }

        (byte[] bytes, string extension) = PackedImage.ReadFile(path);

        // What was undone and can be made again is of the file as it was.
        if (edit is not null && !edit.IsOf(bytes)) { _edits.Remove(path); }
        return _open[path] = new(path, modified, length, bytes, extension, MediaRecognizer.Read(bytes, extension));
    }

    private static IMediaVolume Volume(OpenMediaImage image, JsonObject parameters)
    {
        int number = parameters.Int("volume") ?? 1;
        return image.Readings
            .SelectMany(reading => reading.Volumes)
            .ElementAtOrDefault(number - 1)
            ?? throw new ArgumentException($"{Path.GetFileName(image.Path)} has no volume {number}.");
    }

    // A file by its own path, in the directory that lists it.
    private static MediaFile Find(IMediaVolume volume, JsonNode? named)
    {
        string path = named.String("file") ?? "";
        return volume.List(named.String("directory") ?? "").FirstOrDefault(file => file.Path == path)
            ?? throw new FileNotFoundException($"There is no {path} there now.");
    }
}
