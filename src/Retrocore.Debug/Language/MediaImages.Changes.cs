// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug.Language;

// The changes to the images, which reach their files as they are saved.
internal sealed partial class MediaImages
{
    /// <summary>
    ///  Copies files into a volume: <c>retrocore/media/add</c>, with the image's <c>path</c>, the <c>volume</c>'s number
    ///  and the <c>directory</c> they go in; the local <c>files</c> and folders, or the <c>sources</c> on images, as
    ///  <see cref="Copy"/> takes them, and whether to <c>move</c> those; and the answers about names that are
    ///  <c>taken</c>, as <see cref="Copy"/> has them, and whether to <c>convert</c> text and programs that the volume's
    ///  system does not read as they are stored.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The images <c>changed</c>, how many files were <c>copied</c> and <c>converted</c>, and how many lost their type;
    ///  the <c>renamed</c> files; how many of those to move <c>stayed</c>; and the <c>problems</c>. Or, when nothing was
    ///  copied as an answer is needed, a file to convert as <c>converts</c>, or once that is answered, as it changes names,
    ///  the names <c>taken</c>.
    /// </returns>
    /// <exception cref="ArgumentException">An image has no such volume.</exception>
    /// <exception cref="IOException">Files are moved between volumes of one image, or into themselves.</exception>
    /// <exception cref="NotSupportedException">The volume or image is only read.</exception>
    internal JsonObject Add(JsonObject parameters)
    {
        NameTaken? answer = parameters.String("taken") switch
        {
            "replace" => NameTaken.Replace,
            "keepBoth" => NameTaken.KeepBoth,
            "skip" => NameTaken.Skip,
            _ => null
        };

        bool? convert = parameters.Bool("convert");
        lock (_lock)
        {
            if (convert is null)
            {
                string? converts = null;
                Import(parameters, _ => NameTaken.Skip, Converts, isTrial: true);
                if (converts is not null) { return new() { ["converts"] = converts }; }

                bool Converts(string path)
                {
                    converts ??= path;
                    return true;
                }
            }

            if (answer is null)
            {
                List<string> taken = [];
                Import(parameters, Taken, _ => convert ?? false, isTrial: true);
                if (taken.Count != 0) { return new() { ["taken"] = MediaCommand.Strings(taken) }; }

                NameTaken Taken(string path)
                {
                    taken.Add(path);
                    return NameTaken.Skip;
                }
            }

            return Import(parameters, _ => answer ?? NameTaken.Refuse, _ => convert ?? false, isTrial: false);
        }
    }

    /// <summary>
    ///  Puts a file's changed contents in its image: <c>retrocore/media/write</c>, with what <see cref="View"/> takes and
    ///  the changed <c>text</c>, or <c>data</c> in base 64 for raw contents.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>, and a <c>note</c> on what the change left out of the file.</returns>
    /// <exception cref="ArgumentException">The image has no such volume, or neither text nor data is given.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">
    ///  The text is no program in the file's BASIC, or has characters that the file cannot.
    /// </exception>
    /// <exception cref="IOException">The volume has no room for it.</exception>
    /// <exception cref="NotSupportedException">The volume or image is only read, or the file is not text.</exception>
    internal JsonObject Write(JsonObject parameters)
    {
        lock (_lock)
        {
            ImageEdit edit = Edit(PathOf(parameters));
            if (parameters.String("show") == Sector) { return WriteSector(edit, parameters); }
            int number = parameters.Int("volume") ?? 1;
            VolumeEditor editor = new(edit, number);
            MediaFile file = Find(editor.Volume, parameters);
            byte[] before = editor.Volume.Read(file.Path);
            string? note = null;
            byte[] contents;
            if (parameters.String("data") is { } data)
            {
                contents = Convert.FromBase64String(data);
            }
            else
            {
                FileText source = FileText.Open(editor.Volume.FileSystem, file, before);
                string text = parameters.String("text") ?? throw new ArgumentException("Neither text nor data is given.");
                note = source.Warning;
                contents = source.ToContents(text, out IReadOnlyList<BasicDiagnostic> problems) ?? throw new InvalidDataException(Say(problems));
            }

            if (contents.AsSpan().SequenceEqual(before)) { return Changed([]); }
            if (new VolumeEditor(edit, number).TryStore(file, before) is { } more)
            {
                note = note is null ? more : $"{note} {more}";
            }

            editor.Change(volume => volume.Write(file.Path, contents, overwrite: true));
            JsonObject done = Commit(editor, $"Edit {file.Name}");
            if (note is not null) { done["note"] = note; }
            return done;
        }

        static string Say(IReadOnlyList<BasicDiagnostic> problems)
        {
            if (problems.Count == 0) { return "The file cannot have this text."; }
            BasicDiagnostic first = problems.OrderByDescending(each => each.Severity).First();
            string more = problems.Count > 1 ? $" (and {problems.Count - 1:N0} more)" : "";
            return $"{(first.Line < 0 ? "" : $"Line {first.Line + 1}: ")}{first.Message}{more}";
        }
    }

    /// <summary>
    ///  Changes a volume's directory: <c>retrocore/media/change</c>, with the image's <c>path</c>, the <c>volume</c>'s
    ///  number and the <c>action</c>: <c>delete</c>, <c>lock</c> or <c>unlock</c> with the <c>files</c>, each a
    ///  <c>directory</c> and a <c>file</c>; <c>rename</c> with one and its new <c>name</c>; or <c>makeDirectory</c> with a
    ///  <c>directory</c> to make one of that <c>name</c> in.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>.</returns>
    /// <exception cref="ArgumentException">
    ///  The image has no such volume, there is no such action, or the system takes no such name.
    /// </exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="IOException">The name is taken, or there is no room.</exception>
    /// <exception cref="NotSupportedException">The volume or image is only read, or has no directories.</exception>
    internal JsonObject Change(JsonObject parameters)
    {
        lock (_lock)
        {
            VolumeEditor editor = new(Edit(PathOf(parameters)), parameters.Int("volume") ?? 1);
            List<(string Directory, MediaFile File)> files =
                parameters.Array("files") is null ? [] : FilesOf(editor.Volume, parameters);

            string named = files is [(_, { } only)] ? only.Name : $"{files.Count:N0} Files";
            string name = parameters.String("name") ?? "";
            switch (parameters.String("action"))
            {
                case "delete":
                    foreach (IGrouping<string, (string, MediaFile File)> directory in files.GroupBy(each => each.Directory))
                    {
                        editor.Delete(directory.Select(each => each.File), directory.Key);
                    }

                    return Commit(editor, $"Delete {named}");
                case "lock":
                case "unlock":
                    bool locked = parameters.String("action") == "lock";
                    foreach ((_, MediaFile file) in files)
                    {
                        editor.Change(volume => volume.SetLocked(file.Path, locked));
                    }

                    return Commit(editor, $"{(locked ? "Lock" : "Unlock")} {named}");
                case "rename" when files.Count == 1:
                    editor.Change(volume => volume.Rename(files[0].File.Path, name));
                    return Commit(editor, $"Rename {named}");
                case "makeDirectory":
                    string directoryOf = parameters.String("directory") ?? "";
                    string path = directoryOf.Length == 0 ? name : $"{directoryOf}/{name}";
                    if (editor.Volume is not IDirectoryVolume)
                    {
                        throw new NotSupportedException($"Retrocore makes no directories on a {editor.Volume.FileSystem} volume.");
                    }

                    editor.Change(volume => ((IDirectoryVolume)volume).MakeDirectory(path));
                    return Commit(editor, $"Make {name}");
                default:
                    throw new ArgumentException("There is no such change.");
            }
        }
    }

    /// <summary>
    ///  Takes an image's last change back, or makes it again: <c>retrocore/media/step</c>, with its <c>path</c> and
    ///  whether to <c>undo</c>. A change to two images, as of a file moved, is stepped on both.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>.</returns>
    /// <exception cref="IOException">The other image of the change was changed since.</exception>
    internal JsonObject Step(JsonObject parameters)
    {
        lock (_lock)
        {
            if (!_edits.TryGetValue(PathOf(parameters), out ImageEdit? edit)) { return Changed([]); }
            IReadOnlyCollection<ImageEdit> stepped =
                ImageEdit.Step(edit, path => _edits.GetValueOrDefault(path), parameters.Bool("undo") ?? true);

            Join(stepped);
            return Changed(stepped);
        }
    }

    /// <summary>
    ///  Writes an image over its file, and those whose changes go together with its: <c>retrocore/media/save</c>, with its
    ///  <c>path</c>, and as <c>replace</c> the files that changed and that the person agreed to replace: for each one's
    ///  path the hash that the conflict gave, which is an empty string for a file that is gone.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The images <c>changed</c> and a <c>note</c>. Or, when nothing was written as an answer is needed, a
    ///  <c>conflict</c>: the <c>path</c> of a file that is another than the one read, and its <c>hash</c>. When some were
    ///  written and one could not be, <c>failed</c> says so.
    /// </returns>
    /// <exception cref="IOException">One of the files cannot be written, so none was.</exception>
    internal JsonObject Save(JsonObject parameters)
    {
        lock (_lock)
        {
            string path = PathOf(parameters);
            JsonObject? agreed = parameters["replace"] as JsonObject;
            List<ImageEdit> edits = [];
            foreach (string each in Group(path)?.ToArray() ?? [path])
            {
                if (_edits.TryGetValue(each, out ImageEdit? edit) && edit.IsChanged) { edits.Add(edit); }
            }

            // Every answer comes before the first is written, and so does what would keep one from it: a file moved between
            // two could else be left in neither file.
            foreach (ImageEdit edit in edits)
            {
                if (edit.Conflict(Replace(edit)) is { } hash)
                {
                    return new() { ["conflict"] = new JsonObject { ["path"] = edit.Path, ["hash"] = hash } };
                }
            }

            foreach (ImageEdit edit in edits)
            {
                try
                {
                    edit.CheckWritable();
                    ImageWriter.Try(edit.Path);
                }
                catch (UnauthorizedAccessException)
                {
                    throw new IOException($"{edit.Name} could not be written: it or its folder is read-only.");
                }
            }

            List<string> notes = [];
            List<ImageEdit> written = [];
            foreach (ImageEdit edit in edits)
            {
                if (Write(edit) is not { } problem)
                {
                    written.Add(edit);
                    continue;
                }

                problem = $"{edit.Name} could not be written: {problem}";
                if (written.Count == 0) { throw new IOException(problem); }
                JsonObject failed = Changed(written);
                failed["failed"] = $"{problem} Files that moved between it and {string.Join(", ", written.Select(each => each.Name))}"
                    + $" can be only in its changes now, so save {edit.Name} before you close it.";

                if (notes.Count != 0) { failed["note"] = string.Join(' ', notes); }
                return failed;
            }

            JsonObject saved = Changed(edits);
            if (notes.Count != 0) { saved["note"] = string.Join(' ', notes); }
            return saved;

            // Gives what kept the image from its file, or null.
            string? Write(ImageEdit edit)
            {
                try
                {
                    (ImageWrite write, string? note) = edit.Save(Replace(edit));
                    if (note is not null) { notes.Add(note); }
                    return write.Outcome == "written" ? null : "it or its folder is read-only, or it changed again.";
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    return exception.Message;
                }
            }

            Overwrite? Replace(ImageEdit edit) => agreed.String(edit.Path) is { } hash ? new(hash.Length == 0 ? null : hash) : null;
        }
    }

    /// <summary>
    ///  Lists the kinds of new image there are: <c>retrocore/media/kinds</c>.
    /// </summary>
    /// <returns>
    ///  The <c>kinds</c>, each with its <c>id</c>, <c>system</c>, <c>extensions</c>, the length of the
    ///  <c>longestName</c> its volume can have, 0 for none, whether one that <c>boots</c> can be made, and whether
    ///  its <c>partitions</c> can be chosen. One of any size has as <c>kilobytes</c> the <c>least</c>, the
    ///  <c>most</c> and the <c>usual</c>.
    /// </returns>
    internal static JsonObject Kinds() => new()
    {
        ["kinds"] = new JsonArray([.. NewImage.All.Select(Json)])
    };

    /// <summary>
    ///  Makes a new, formatted image: <c>retrocore/media/create</c>, with its <c>path</c>, the <c>kind</c>'s id, the
    ///  volume's <c>name</c>, what it holds in <c>kilobytes</c>, a hard disk's <c>partitions</c> as sizes with commas
    ///  between them, or none for the usual ones, and as <c>system</c> the path of a disk whose system it is
    ///  to start with. A file there is replaced, as the person chose its name.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>Nothing to tell.</returns>
    /// <exception cref="ArgumentException">There is no such kind, or the system takes no such name.</exception>
    /// <exception cref="IOException">
    ///  The file could not be written, or is an image with changes that are not saved.
    /// </exception>
    internal JsonObject Create(JsonObject parameters)
    {
        string path = PathOf(parameters);
        string id = parameters.String("kind") ?? "";
        NewImageKind kind = NewImage.All.FirstOrDefault(each => each.Id == id) ?? throw new ArgumentException($"There is no {id} image.");
        string? name = parameters.String("name");
        lock (_lock)
        {
            Replaced(path);
            NewImageFile.Write(
                path,
                kind,
                string.IsNullOrEmpty(name) ? null : name,
                parameters.Int("kilobytes"),
                parameters.FullPath("system"),
                overwrite: true,
                parameters.String("partitions") is { Length: > 0 } sizes ? PartitionSize.ReadAll(sizes) : null);

            Forget(path);
        }

        return [];
    }

    private static JsonNode Json(NewImageKind kind)
    {
        JsonObject each = new()
        {
            ["id"] = kind.Id,
            ["system"] = kind.System,
            ["extensions"] = MediaCommand.Strings(kind.Extensions),
            ["longestName"] = kind.LongestName,
            ["boots"] = kind.Boots,
            ["partitions"] = PartitionTables.HasPartitions(kind)
        };

        if (kind.Kilobytes is { } sizes)
        {
            each["kilobytes"] = new JsonObject
            {
                ["least"] = sizes.Least,
                ["most"] = sizes.Most,
                ["usual"] = sizes.Usual
            };
        }

        return each;
    }

    private static JsonNode Json((string From, string To) renamed) => new JsonObject
    {
        ["from"] = renamed.From,
        ["to"] = renamed.To
    };

    // Copies the files of a request in, all of them as one change, or only tries to.
    private JsonObject Import(JsonObject parameters, Func<string, NameTaken> taken, Func<string, bool> convert, bool isTrial)
    {
        string path = PathOf(parameters);
        int number = parameters.Int("volume") ?? 1;
        string directory = parameters.String("directory") ?? "";
        bool isMove = parameters.Bool("move") ?? false;
        ImageEdit edit = Edit(path);
        VolumeEditor editor = new(edit, number);
        VolumeImport import = new(editor, taken, convert);
        import.Files((parameters.Array("files") ?? []).Select(file => (string?)file).OfType<string>(), directory);
        Dictionary<ImageEdit, VolumeEditor> originals = [];
        int given = 0;
        foreach (JsonObject source in parameters.Array("sources")?.OfType<JsonObject>() ?? [])
        {
            OpenMediaImage image = Image(PathOf(source));
            IMediaVolume from = Volume(image, source);
            List<(string Directory, MediaFile File)> files = FilesOf(from, source);
            given += files.Count;
            VolumeEditor? original = null;
            if (isMove)
            {
                ImageEdit moved = Edit(image.Path);
                if (moved == edit && (source.Int("volume") ?? 1) != number)
                {
                    throw new IOException("Files are not moved between the volumes of one image. Copy them, then delete them.");
                }

                // The volumes of one image are changed as one.
                int volume = source.Int("volume") ?? 1;
                original = moved == edit ? editor : originals.GetValueOrDefault(moved);
                if (original is null) { originals[moved] = original = new(moved, volume); }
                else if (original != editor) { original.Select(volume); }
            }

            foreach (IGrouping<string, (string, MediaFile File)> group in files.GroupBy(each => each.Directory))
            {
                List<MediaFile> together = [.. group.Select(each => each.File)];
                if (original == editor) { VolumeImport.CheckMove(together, group.Key, directory); }
                int before = import.Copied.Count;
                import.Files(from, together, directory);
                if (!isTrial) { original?.Delete(import.Copied.Skip(before), group.Key); }
            }
        }

        if (isTrial) { return []; }
        List<ImageEdit> changed = [];
        string name = $"{(isMove ? "Move" : "Copy")} {(import.Copies == 1 ? "1 File" : $"{import.Copies:N0} Files")}";
        editor.Commit(name, changed);
        foreach (VolumeEditor original in originals.Values) { original.Commit(name, changed); }
        Join(changed);
        JsonObject done = Changed(changed);
        done["copied"] = import.Copies;
        done["converted"] = import.Conversions;
        done["untyped"] = import.Untyped;
        done["stayed"] = isMove ? given - import.Copied.Count : 0;
        done["renamed"] = new JsonArray([.. import.Renamed.Select(Json)]);
        done["problems"] = new JsonArray([.. import.Problems.Select(Problem)]);
        return done;
    }

    // The files that a request names, with the directories that list them, or all of the volume's when it names none.
    private static List<(string Directory, MediaFile File)> FilesOf(IMediaVolume volume, JsonObject request)
    {
        List<(string Directory, MediaFile File)> files = [];
        if (request.Array("files") is not { } named)
        {
            foreach (MediaFile file in volume.List()) { files.Add(("", file)); }
            return files;
        }

        foreach (JsonNode? each in named) { files.Add((each.String("directory") ?? "", Find(volume, each))); }
        return files;
    }

    private static FileText? AsText(string fileSystem, MediaFile file, byte[] contents)
    {
        try
        {
            return FileText.Open(fileSystem, file, contents);
        }
        catch (NotSupportedException)
        {
            // It is shown, and not edited.
            return null;
        }
    }

    private static string? WhyReadOnly(OpenMediaImage image)
    {
        try
        {
            new ImageEdit(image.Path, image.Bytes).CheckWritable();
            return null;
        }
        catch (Exception exception) when (exception is IOException or NotSupportedException or UnauthorizedAccessException)
        {
            return exception.Message;
        }
    }

    // The changes of an image, which starts with none.
    private ImageEdit Edit(string path)
    {
        OpenMediaImage image = Image(path);
        if (_edits.TryGetValue(path, out ImageEdit? edit)) { return edit; }
        return _edits[path] = new(path, image.Bytes);
    }

    private JsonObject Commit(VolumeEditor editor, string name)
    {
        List<ImageEdit> changed = [];
        editor.Commit(name, changed);
        return Changed(changed);
    }

    // Keeps every change in case the server stops, and tells which images these were to.
    private JsonObject Changed(IReadOnlyCollection<ImageEdit> images)
    {
        JsonObject done = new() { ["changed"] = MediaCommand.Strings([.. images.Select(edit => edit.Path)]) };
        try
        {
            Keep();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            done["note"] = $"Changes are not kept if VS Code stops before they are saved: {exception.Message}";
        }

        return done;
    }

    private void Keep()
    {
        _together.RemoveAll(group => !group.Any(path => _edits.GetValueOrDefault(path)?.IsChanged == true));
        int alone = _together.Count;
        List<UnsavedImage> unsaved = [];
        foreach (ImageEdit edit in _edits.Values.Where(edit => edit.IsChanged))
        {
            int group = _together.FindIndex(group => group.Contains(edit.Path));
            unsaved.Add(edit.Unsaved with { Group = group < 0 ? alone++ : group });
        }

        _kept.Keep(unsaved);
    }

    // The images whose changes go together with an image's, itself among them, or null when it is alone.
    private HashSet<string>? Group(string path) => _together.Find(group => group.Contains(path));

    // Has the changes of images go together from now on, with those that each went together with.
    private void Join(IReadOnlyCollection<ImageEdit> images)
    {
        if (images.Count < 2) { return; }
        HashSet<string> joined = new(images.Select(edit => edit.Path), StringComparer.FromComparison(LaunchMedia.PathComparison));
        foreach (HashSet<string> group in _together.Where(joined.Overlaps).ToArray())
        {
            joined.UnionWith(group);
            _together.Remove(group);
        }

        _together.Add(joined);
    }

    // Brings back the changes to an image that a server left as it stopped, with those to others that were made as one
    // with them. Those stay left when one of the others has been changed here since.
    private void Recover(string path)
    {
        if (_edits.ContainsKey(path) || _discarded.Contains(path)) { return; }
        foreach (UnsavedImages left in UnsavedImages.Left(UnsavedImages.Editors, path))
        {
            using (left)
            {
                if (_edits.ContainsKey(path) || left.Images.FirstOrDefault(IsIt) is not { } image) { continue; }
                List<UnsavedImage> together = [.. left.Images.Where(each => each.Group == image.Group)];
                if (together.Any(each => _edits.GetValueOrDefault(each.Path)?.IsChanged == true)) { continue; }
                IReadOnlyList<ImageEdit> images = ImageEdit.Recovered(together);
                foreach (ImageEdit edit in images)
                {
                    _edits[edit.Path] = edit;
                    _open.Remove(edit.Path);
                }

                Join(images);

                try
                {
                    // They are kept here before they are let go of there.
                    Keep();
                    UnsavedImage[] others = [.. left.Images.Except(together)];
                    if (others.Length == 0) { left.Discard(); }
                    else { left.Keep(others); }
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    // They stay there as well.
                }
            }
        }

        bool IsIt(UnsavedImage image) => string.Equals(image.Path, path, LaunchMedia.PathComparison);
    }
}
