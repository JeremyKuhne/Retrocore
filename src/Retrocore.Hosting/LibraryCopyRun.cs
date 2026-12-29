// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  Copies titles from one library to another once, for <see cref="LibraryCopier"/>.
/// </summary>
/// <param name="from">The library to copy from.</param>
/// <param name="to">The library to copy to.</param>
/// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
/// <param name="cancellation">Stops it.</param>
/// <param name="progress">Told how many images are done, and of how many; or null.</param>
internal sealed class LibraryCopyRun(MediaLibrary from, MediaLibrary to, string localData, CancellationToken cancellation, Action<int, int>? progress)
{
    private readonly LibraryEditor _from = new(from);
    private readonly LibraryEditor _to = new(to);
    private readonly LibraryIndex _theirs = LibraryIndex.Refresh(from, localData);
    private readonly LibraryIndex _mine = LibraryIndex.Refresh(to, localData);
    private readonly List<(string File, string Sha256)> _copied = [];
    private readonly HashSet<string> _described = [with(LibraryFile.PathComparer)];
    private readonly HashSet<string> _supplied = [with(LibraryFile.PathComparer)];
    private Dictionary<string, List<string>> _paths = [];
    private List<KeyValuePair<string, IndexedImage>> _large = [];
    private int _done;
    private int _of;
    private int _missing;

    /// <summary>
    ///  Gets the titles copied, as their library has them, with the file of each image by its id, null for one not there.
    /// </summary>
    internal List<(TitleCopy Copy, JsonObject Title, Dictionary<string, CopiedImage?> Files)> Ready { get; } = [];

    /// <summary>
    ///  Gets the other library's file for each that was copied, or that it had already, by the file it is the same as.
    /// </summary>
    internal Dictionary<string, string> Placed { get; } = [with(LibraryFile.PathComparer)];

    /// <summary>
    ///  Copies the titles.
    /// </summary>
    /// <param name="titles">The titles, with what was chosen for each.</param>
    /// <returns>What was copied.</returns>
    /// <inheritdoc cref="LibraryCopier.Copy"/>
    internal LibraryCopy Copy(IReadOnlyList<TitleCopy> titles)
    {
        LibraryFolders.RefuseReadOnly(to.Root);
        if (LibraryFile.PathComparer.Equals(MediaLibraries.RealPath(to.Root) ?? to.Root, MediaLibraries.RealPath(from.Root) ?? from.Root))
        {
            throw new ArgumentException("The titles are in that library already.");
        }

        List<(string, string)> left = [];
        LibraryFile source = _from.Read();
        foreach (TitleCopy copy in titles.Where(title => title.IsCopied))
        {
            cancellation.ThrowIfCancellationRequested();
            try
            {
                JsonObject title = source.Titles.Find(each => LibraryCopier.Id(each) == copy.Id) ?? throw LibraryCopier.Gone(from);
                Dictionary<string, CopiedImage?> files = [];
                foreach (JsonObject image in LibraryTitles.Releases(title).SelectMany(LibraryTitles.Images))
                {
                    cancellation.ThrowIfCancellationRequested();
                    files[LibraryCopier.Id(image)] = Read(image);
                }

                foreach (JsonObject extra in LibraryTitles.AllExtras(title))
                {
                    cancellation.ThrowIfCancellationRequested();
                    files[LibraryCopier.Id(extra)] = ReadExtra(extra);
                }

                Ready.Add((copy, title, files));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
            {
                left.Add((copy.Name, exception.Message));
            }
        }

        List<KeyValuePair<string, IndexedImage>> own = _to.Own(_mine);
        _paths = own.Where(image => image.Value.Sha256 is not null)
            .GroupBy(image => image.Value.Sha256 ?? "", image => image.Key, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(group => group.Key, group => group.ToList(), StringComparer.OrdinalIgnoreCase);

        _large = [.. own.Where(image => image.Value.Sha256 is null)];
        _of = Ready.Sum(each => each.Files.Count);
        try
        {
            TitlesChange change = new LibraryArranger(to).Change(file =>
            {
                _described.UnionWith(file.Items.Keys);
                _described.UnionWith(LibraryTitles.All(file.Titles).Select(each => LibraryTitles.Text(each.Image, "path")).OfType<string>());
                _described.UnionWith(file.Titles.SelectMany(LibraryTitles.AllExtras).Select(each => LibraryTitles.Text(each, "path")).OfType<string>());
                HashSet<string> ids = [with(StringComparer.OrdinalIgnoreCase), .. file.Titles.SelectMany(LibraryEditor.Within).Select(LibraryCopier.Id)];
                foreach ((TitleCopy copy, JsonObject title, Dictionary<string, CopiedImage?> files) in Ready)
                {
                    if (copy.Same is { } same && copy.Choice == TitleChoice.Add)
                    {
                        Join(file, copy, title, file.Titles.Find(each => LibraryCopier.Id(each) == same) ?? throw LibraryCopier.Gone(to), files, source, ids);
                        continue;
                    }

                    JsonObject made = (JsonObject)title.DeepClone();
                    Dictionary<string, CopiedImage?> of = Identify(made, files, ids);
                    file.Titles.Add(made);
                    Place(file, made, LibraryTitles.Releases(made).SelectMany(LibraryTitles.Images), of, source);
                    PlaceExtras(made, LibraryTitles.AllExtras(made), of);
                }
            });

            return new LibraryCopy(Ready.Count, _missing, change, _copied, left)
            {
                Supplied = _supplied
            };
        }
        catch
        {
            // The library does not say what they are, so they are not left in it.
            foreach ((string file, _) in _copied) { LibraryCopier.TryDelete(file); }
            throw;
        }
    }

    /// <summary>
    ///  Finds an image's file in the library copied from.
    /// </summary>
    /// <param name="image">The image, as a release has it.</param>
    /// <returns>The file's full path, or null when it is not there or cannot be used.</returns>
    internal string? FileOf(JsonObject image)
    {
        try
        {
            return _from.FileOf(image, _theirs);
        }
        catch (IOException)
        {
            return null;
        }
    }

    private CopiedImage? Read(JsonObject image)
    {
        string full;
        try
        {
            full = _from.FileOf(image, _theirs);
        }
        catch (FileNotFoundException)
        {
            // Only described, as in a pack of details.
            return null;
        }

        return new(
            from.PathOf(full) ?? "",
            [full, .. KryoFluxImage.Files(full).Select(file => file.FullName).Where(file => !LibraryFile.PathComparer.Equals(file, full))],
            ImageHashes.Of(full) ?? throw new IOException($"{full} cannot be read."));
    }

    // Adds what a title there lacks: details, releases, and images and starts of the releases that it has.
    private void Join(
        LibraryFile file,
        TitleCopy copy,
        JsonObject title,
        JsonObject there,
        Dictionary<string, CopiedImage?> files,
        LibraryFile source,
        HashSet<string> ids)
    {
        Dictionary<JsonObject, JsonObject> releases = LibraryCopier.Releases(title, there);
        if (copy.TakeDetails)
        {
            // The releases that only the library has keep what they had of the title.
            foreach (JsonObject release in LibraryTitles.Releases(there).Except(releases.Values))
            {
                foreach (string key in LibraryArranger.OfTitle.Where(key => release[key] is null && LibraryCopier.IsOther(title, there, key)))
                {
                    LibraryArranger.Take(release, there, key);
                }
            }
        }

        foreach (JsonObject release in LibraryTitles.Releases(title))
        {
            if (!releases.TryGetValue(release, out JsonObject? has))
            {
                JsonObject made = (JsonObject)release.DeepClone();
                if (!copy.TakeDetails) { LibraryArranger.KeepOfTitle(made, title, there); }
                Dictionary<string, CopiedImage?> of = Identify(made, files, ids);
                LibraryEditor.ListIn(there, "releases").Add((JsonNode)made);
                Place(file, there, LibraryTitles.Images(made), of, source);
                PlaceExtras(there, LibraryTitles.Extras(made), of);
                continue;
            }

            JoinExtras(there, release, has, files, ids, SayOfExtra);
            JsonObject? began = LibraryArranger.First(has);
            Say(has, release, LibraryTitles.ReleaseKeys);
            Dictionary<string, string> images = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (JsonObject image in LibraryTitles.Images(release))
            {
                CopiedImage? read = files.GetValueOrDefault(LibraryCopier.Id(image));
                string? sha256 = read?.Sha256 ?? LibraryCopier.HashOf(image);
                JsonObject? known = LibraryTitles.Images(has).FirstOrDefault(each => LibraryCopier.IsHash(LibraryCopier.HashOf(each), sha256))
                    ?? LibraryTitles.Images(has).FirstOrDefault(each => LibraryCopier.Id(each) == LibraryCopier.Id(image) && (sha256 is null || LibraryCopier.HashOf(each) is null));

                if (known is null)
                {
                    JsonObject made = (JsonObject)image.DeepClone();
                    Dictionary<string, CopiedImage?> of = Identify(made, files, ids);
                    LibraryEditor.ListIn(has, "images").Add((JsonNode)made);
                    Place(file, there, [made], of, source);
                    known = made;
                }
                else
                {
                    Say(known, image, LibraryTitles.ImageKeys, except: ["path", "sha256", "sectorsSha256"]);

                    // One that was only described there is there now.
                    if (read is not null && WhereIs(known) is null)
                    {
                        Place(file, there, [known], new() { [LibraryCopier.Id(known)] = read }, source);
                    }
                    else
                    {
                        if (read is not null && WhereIs(known) is { } full)
                        {
                            Note(read, full);
                            Describe(file, source, read.Inside, read.Sha256, LibraryTitles.Text(known, "path") ?? "");
                        }

                        Report();
                    }
                }

                images[LibraryCopier.Id(image)] = LibraryCopier.Id(known);
            }

            // How it starts is as it was said there, if it was. One that names no image starts the one that it did before.
            if (LibraryTitles.Starts(has).Any())
            {
                if (began is not null && LibraryArranger.First(has) != began)
                {
                    foreach (JsonObject start in LibraryTitles.Starts(has))
                    {
                        StartWith(start, LibraryCopier.Id(began));
                    }
                }
            }
            else
            {
                string? first = LibraryArranger.First(release) is { } begins ? images[LibraryCopier.Id(begins)] : null;
                foreach (JsonObject start in LibraryTitles.Starts(release))
                {
                    JsonObject made = (JsonObject)start.DeepClone();
                    Identify(made, files, ids);
                    Rename(made, images);
                    if (first is not null && first != LibraryCopier.Id(LibraryArranger.First(has) ?? has))
                    {
                        StartWith(made, first);
                    }

                    LibraryArranger.KeepMachine(made, release, has);
                    LibraryEditor.ListIn(has, "starts").Add((JsonNode)made);
                }
            }
        }

        JoinExtras(there, title, there, files, ids, SayOfExtra);
        Say(there, title, LibraryTitles.TitleKeys);

        void SayOfExtra(JsonObject entry, JsonObject other) => Say(entry, other, LibraryTitles.ExtraKeys, except: ["kind", "path", "sha256"]);

        void Say(JsonObject entry, JsonObject other, IReadOnlyList<string> keys, IReadOnlyList<string>? except = null)
        {
            LibraryArranger.Fill(entry, other, except ?? []);
            if (!copy.TakeDetails) { return; }
            foreach (string key in keys.Where(key => LibraryCopier.IsOther(other, entry, key)))
            {
                LibraryArranger.Take(entry, other, key);
            }
        }
    }

    // A file that goes with a title, or null when it is not there. A title with one that cannot be read, or that is not
    // what the library says, stays, as one with such an image does.
    private CopiedImage? ReadExtra(JsonObject extra)
    {
        try
        {
            string full = new LibraryExtras(from).FileOf(extra);
            return new(from.PathOf(full) ?? "", [full], ImageHashes.Of(full) ?? throw new IOException($"{full} cannot be read."));
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            return null;
        }
    }

    // Adds what goes with an entry to one that the library has, but for files that it has.
    private void JoinExtras(
        JsonObject title,
        JsonObject entry,
        JsonObject has,
        Dictionary<string, CopiedImage?> files,
        HashSet<string> ids,
        Action<JsonObject, JsonObject> say)
    {
        foreach (JsonObject extra in LibraryTitles.Extras(entry))
        {
            CopiedImage? read = files.GetValueOrDefault(LibraryCopier.Id(extra));
            string? sha256 = read?.Sha256 ?? LibraryCopier.HashOf(extra);
            (JsonObject? known, string? at) = LibraryCopier.SameExtra(to, has, extra, sha256, read: read is not null);
            if (known is not null)
            {
                say(known, extra);
                if (at is null && read is not null)
                {
                    PlaceExtras(title, [known], new() { [LibraryCopier.Id(known)] = read }, supply: true);
                    continue;
                }

                if (at is not null && read is not null) { Placed.TryAdd(read.Files[0], at); }
                Report();
                continue;
            }

            JsonObject made = (JsonObject)extra.DeepClone();
            Dictionary<string, CopiedImage?> of = Identify(made, files, ids);
            LibraryEditor.ListIn(has, "extras").Add((JsonNode)made);
            PlaceExtras(title, [made], of);
        }
    }

    // Copies the files that go with a title into the library: to the folder that they were in, or the title's, or to
    // where the library says that they are and they are missing.
    private void PlaceExtras(JsonObject title, IEnumerable<JsonObject> extras, Dictionary<string, CopiedImage?> files, bool supply = false)
    {
        string named = LibraryEditor.FolderFor(LibraryTitles.Text(title, "name") ?? "");
        foreach (JsonObject extra in extras)
        {
            cancellation.ThrowIfCancellationRequested();
            Report();
            CopiedImage? read = files.GetValueOrDefault(LibraryCopier.Id(extra));
            if (read is not null && Placed.TryGetValue(read.Files[0], out string? placed))
            {
                extra["path"] = to.PathOf(placed);
                continue;
            }

            string inside = (supply ? null : read?.Inside) ?? LibraryTitles.Text(extra, "path") ?? "";
            int slash = inside.LastIndexOf('/');
            string folder = slash > 0 && CanUse(inside[..slash]) ? inside[..slash] : named;
            string name = inside[(slash + 1)..];
            string at = $"{folder}/{name}";
            for (int number = 2; to.FullPathOf(at) is not { } full || Path.Exists(full) || (!supply && _described.Contains(at)); number++)
            {
                if (read is not null && to.FullPathOf(at) is { } there && File.Exists(there) && !IsLink(there) && LibraryCopier.IsHash(ImageHashes.Of(there), read.Sha256))
                {
                    Placed[read.Files[0]] = there;
                    break;
                }

                if (number == 1000) { throw new ArgumentException($"{name} is a name that files are not given."); }
                at = $"{folder}/{Path.GetFileNameWithoutExtension(name)} {number}{Path.GetExtension(name)}";
            }

            extra["path"] = at;
            if (read is not null) { CopyFile(read.Files[0], at); }
        }
    }

    // Gives an entry and all in it ids that no other has there, keeping those that none has. Gives the images' files by
    // the ids they then have.
    private static Dictionary<string, CopiedImage?> Identify(JsonObject entry, Dictionary<string, CopiedImage?> files, HashSet<string> ids)
    {
        Dictionary<string, string> renamed = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (JsonObject each in LibraryEditor.Within(entry))
        {
            string was = LibraryCopier.Id(each);
            if (ids.Add(was)) { continue; }

            // The same each time, so that copying again after it was taken back gives what changed since its ids.
            string id = was;
            for (int number = 1; !ids.Add(id); number++)
            {
                id = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes($"{was}/{number}")))[..32];
            }

            each["id"] = id;
            renamed[was] = id;
        }

        if (renamed.Count == 0) { return files; }
        foreach (JsonObject start in LibraryEditor.Within(entry)) { Rename(start, renamed); }
        Dictionary<string, CopiedImage?> named = [with(files)];
        foreach ((string was, string id) in renamed)
        {
            if (files.TryGetValue(was, out CopiedImage? file)) { named[id] = file; }
        }

        return named;
    }

    // Has a start that names no image name one.
    private static void StartWith(JsonObject start, string image)
    {
        if (!LibraryTitles.Texts(start["images"]).Any()) { start["images"] = new JsonArray(image); }
    }

    // Has a start name its images by other ids.
    private static void Rename(JsonObject start, Dictionary<string, string> ids)
    {
        if (LibraryTitles.Texts(start["images"]).ToList() is { Count: > 0 } images)
        {
            start["images"] = new JsonArray([.. images.Select(id => (JsonNode)ids.GetValueOrDefault(id, id))]);
        }
    }

    // Copies images' files into the library, but for those that it has, and says where they are. Those of one folder stay
    // together, as the tracks of a disk have to.
    private void Place(
        LibraryFile file,
        JsonObject title,
        IEnumerable<JsonObject> images,
        Dictionary<string, CopiedImage?> files,
        LibraryFile source)
    {
        foreach (IGrouping<string, (JsonObject Image, CopiedImage? Read, string Inside)> folder in images
            .Select(image => (Image: image, Read: files.GetValueOrDefault(LibraryCopier.Id(image))))
            .Select(each => (each.Image, each.Read, Inside: each.Read?.Inside ?? LibraryTitles.Text(each.Image, "path") ?? ""))
            .GroupBy(each => each.Inside[..Math.Max(0, each.Inside.LastIndexOf('/'))])
            .ToList())
        {
            List<(JsonObject Image, CopiedImage? Read, string Name)> left = [];
            foreach ((JsonObject image, CopiedImage? read, string inside) in folder)
            {
                if (read is not null) { ImageHashes.Keep(image, read.Sha256, ImageHashes.SectorsOf(read.Files[0])); }
                if (Known(image, read) is not { } path)
                {
                    string name = read?.Files.Count == 1 ? to.NameFor(read.Files[0]) : inside[(inside.LastIndexOf('/') + 1)..];
                    string first = name;
                    for (int number = 2; read?.Files.Count == 1 && left.Exists(each => LibraryFile.PathComparer.Equals(each.Name, name)); number++)
                    {
                        name = MediaLibrary.Numbered(first, $"{number}");
                    }

                    left.Add((image, read, name));
                    continue;
                }

                image["path"] = path;
                Describe(file, source, inside, LibraryCopier.HashOf(image), path);
                Report();
            }

            if (left.Count == 0) { continue; }
            string at = Free(file, folder.Key, LibraryEditor.FolderFor(LibraryTitles.Text(title, "name") ?? ""), left);
            foreach ((JsonObject image, CopiedImage? read, string name) in left)
            {
                cancellation.ThrowIfCancellationRequested();
                image["path"] = $"{at}/{name}";
                if (read is null) { _missing++; }
                foreach (string path in read?.Files ?? [])
                {
                    CopyFile(path, read?.Files.Count == 1 ? $"{at}/{name}" : $"{at}/{Path.GetFileName(path)}");
                }

                if (read is not null)
                {
                    if (!_paths.TryGetValue(read.Sha256, out List<string>? paths)) { _paths[read.Sha256] = paths = []; }
                    paths.Add($"{at}/{name}");
                }

                Describe(file, source, read?.Inside ?? $"{folder.Key}/{name}".TrimStart('/'), LibraryCopier.HashOf(image), $"{at}/{name}");

                Report();
            }
        }
    }

    private void CopyFile(string path, string inside)
    {
        if (Placed.ContainsKey(path)) { return; }
        string full = to.FullPathOf(inside) ?? throw new ArgumentException($"{inside} is not a path inside the library.");
        Directory.CreateDirectory(Path.GetDirectoryName(full) ?? to.Root);
        if (Path.Exists(full)) { throw new IOException($"{full} is there already."); }

        // Under a name of its own until it is whole, so that one that stops part way can be deleted.
        string making = $"{full}.{Guid.NewGuid():N}.saving";
        _copied.Add((making, ""));
        PackedImage.CopyAs(path, making, full);
        File.SetAttributes(making, File.GetAttributes(making) & ~FileAttributes.ReadOnly);
        File.Move(making, full);
        _copied[^1] = (full, "");
        _copied[^1] = (full, ImageHashes.Of(full) ?? throw new IOException($"{full} cannot be read."));
        if (_described.Contains(inside)) { _supplied.Add(inside); }
        Placed[path] = full;
    }

    // Where the library has an image already, with all of its tracks.
    private string? Known(JsonObject image, CopiedImage? read)
    {
        if (read is not null && Placed.TryGetValue(read.Files[0], out string? placed)) { return to.PathOf(placed); }
        if (LibraryCopier.HashOf(image) is not { } sha256) { return null; }
        return (_paths.GetValueOrDefault(sha256) ?? [])
            .Concat(read is null ? [] : Large(read.Files[0]))
            .FirstOrDefault(inside => to.FullPathOf(inside) is { } full && !IsLink(full) && (read is null || Note(read, full)));

        // One of its length that is too large for the index is read here.
        IEnumerable<string> Large(string file)
        {
            long? length = PackedImage.LengthOf(file);
            return _large.Where(each => _to.LengthOf(each) == length && LibraryCopier.IsHash(_to.HashOf(each), sha256)).Select(each => each.Key);
        }
    }

    // Remembers which of the library's files are an image that it has already. Gives whether they all are the same.
    private bool Note(CopiedImage read, string full)
    {
        List<string> theirs = [.. read.Files.OrderBy(Path.GetFileName, StringComparer.OrdinalIgnoreCase)];
        List<string> mine = [.. KryoFluxImage.Files(full).Select(file => file.FullName)];
        if (theirs.Count != mine.Count
            || !LibraryFile.PathComparer.Equals(mine[theirs.IndexOf(read.Files[0])], full)
            || theirs.Zip(mine).Any(pair => IsLink(pair.Second) || !LibraryCopier.IsHash(ImageHashes.Of(pair.First), ImageHashes.Of(pair.Second))))
        {
            return false;
        }

        foreach ((string file, string same) in theirs.Zip(mine)) { Placed.TryAdd(file, same); }
        return true;
    }

    // What the user gave of the image itself goes with it, unless the library says something of that image.
    private void Describe(LibraryFile file, LibraryFile source, string inside, string? sha256, string path)
    {
        if (file.Items.ContainsKey(path) || (sha256 is not null && file.Items.Values.Any(item => LibraryCopier.IsHash(LibraryCopier.HashOf(item), sha256))))
        {
            return;
        }

        // One whose image was moved is found by its hash.
        JsonObject? item = source.Items.GetValueOrDefault(inside)
            ?? source.Items.FirstOrDefault(each => !_theirs.Images.ContainsKey(each.Key) && LibraryCopier.IsHash(LibraryCopier.HashOf(each.Value), sha256)).Value;

        if (item is null) { return; }
        JsonObject said = (JsonObject)item.DeepClone();
        if (sha256 is not null && !LibraryCopier.IsHash(LibraryCopier.HashOf(said), sha256))
        {
            ImageHashes.Keep(said, sha256, sectors: null);
        }

        file.Items[path] = said;
    }

    // An image's file in the library copied to, which one copied just now has too, or null when it is not there. A link is
    // not one, as it is not followed.
    private string? WhereIs(JsonObject image)
    {
        try
        {
            return _to.FileOf(image, _mine);
        }
        catch (FileNotFoundException)
        {
            return LibraryTitles.Text(image, "path") is { } path && to.FullPathOf(path) is { } full && _copied.Exists(each => each.File == full) ? full : null;
        }
        catch (IOException)
        {
            return null;
        }
    }

    private static bool IsLink(string file) => new FileInfo(file).LinkTarget is not null;

    // A folder of the library where none of the images' names is taken: the one that they were in, or the title's.
    private string Free(LibraryFile file, string folder, string named, List<(JsonObject Image, CopiedImage? Read, string Name)> images)
    {
        string wanted = folder.Length == 0 ? named : folder;
        if (!CanUse(wanted)) { wanted = named; }
        HashSet<JsonObject> own = [.. images.Select(each => each.Image)];
        for (int number = 1; ; number++)
        {
            string at = number == 1 ? wanted : $"{wanted} {number}";
            if (CanUse(at) && !images.Exists(each => IsTaken(at, each.Name, each.Image) || HasTrack(at, each.Read)))
            {
                return at;
            }

            if (number == 1000) { throw new ArgumentException($"{named} is a folder that images are not put in."); }
        }

        bool HasTrack(string at, CopiedImage? read) =>
            read is { Files.Count: > 1 } && read.Files.Any(path => Exists($"{at}/{Path.GetFileName(path)}"));

        bool Exists(string inside) => to.FullPathOf(inside) is not { } full || Path.Exists(full);

        // By a file, or by what the library says of another image, which was moved from there.
        bool IsTaken(string at, string name, JsonObject image)
        {
            string inside = $"{at}/{name}";
            string? sha256 = LibraryCopier.HashOf(image);
            return Exists(inside)
                || (file.Items.TryGetValue(inside, out JsonObject? item) && !LibraryCopier.IsHash(LibraryCopier.HashOf(item), sha256))
                || LibraryTitles.All(file.Titles).Any(each => !own.Contains(each.Image)
                    && !LibraryCopier.IsHash(LibraryCopier.HashOf(each.Image), sha256)
                    && LibraryFile.PathComparer.Equals(LibraryTitles.Text(each.Image, "path"), inside));
        }
    }

    private bool CanUse(string at)
    {
        try
        {
            _to.RefuseFolder(to.FullPathOf(at) ?? throw new ArgumentException($"{at} is not a folder inside the library."));
            return true;
        }
        catch (ArgumentException)
        {
            return false;
        }
    }

    private void Report() => progress?.Invoke(++_done, _of);
}
