// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Ti99;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Copies files into a volume, from local folders or from another volume.
/// </summary>
/// <remarks>
///  <para>
///   The bytes are copied as they are, but for a local <c>.txt</c> or <c>.bas</c> file, which gets the volume's form of
///   text or BASIC (<see cref="TextConversion"/>), and for what <paramref name="convert"/> says. An Apple II file's type and address go with it, from the volume it is on or from
///   the name of its exact copy (<see cref="HostFile"/>), to a volume that has them; so does a lock. A name the volume
///   does not take becomes the nearest that it does (<see cref="IEditableVolume.FitName"/>).
///  </para>
///  <para>
///   A file that cannot be copied is reported, and the rest are copied.
///  </para>
/// </remarks>
/// <param name="editor">The volume.</param>
/// <param name="taken">
///  What to do about a name that a file from before the copy has, given its path. It can stop the copy with an
///  <see cref="OperationCanceledException"/>.
/// </param>
/// <param name="convert">
///  Whether to convert other volumes' text and BASIC programs that this one's system would not read, asked once, with the
///  path of the first; or null to copy them as they are. It can stop the copy too.
/// </param>
internal sealed class VolumeImport(VolumeEditor editor, Func<string, NameTaken> taken, Func<string, bool>? convert = null)
{
    private static readonly string[] s_descriptions = [".inf", ".INF", ".Inf"];

    private readonly HashSet<string> _written = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly List<VolumeCopyProblem> _problems = [];
    private readonly List<MediaFile> _copied = [];
    private readonly List<(string From, string To)> _renamed = [];
    private bool? _converts;

    /// <summary>
    ///  Gets how many files were copied, without directories.
    /// </summary>
    internal int Copies { get; private set; }

    /// <summary>
    ///  Gets what was wrong with the files, in order.
    /// </summary>
    internal IReadOnlyList<VolumeCopyProblem> Problems => _problems;

    /// <summary>
    ///  Gets the files that have another name than they had, with it.
    /// </summary>
    internal IReadOnlyList<(string From, string To)> Renamed => _renamed;

    /// <summary>
    ///  Gets how many files were converted to the volume's form of text or BASIC.
    /// </summary>
    internal int Conversions { get; private set; }

    /// <summary>
    ///  Gets how many files had a type or an address that the volume has no place for.
    /// </summary>
    internal int Untyped { get; private set; }

    /// <summary>
    ///  Gets the files and directories given that were copied, with all in them and nothing damaged, for a move to
    ///  delete.
    /// </summary>
    internal IReadOnlyList<MediaFile> Copied => _copied;

    /// <summary>
    ///  Copies local files, and folders with all in them.
    /// </summary>
    /// <param name="paths">Their paths.</param>
    /// <param name="directory">The volume's directory they go in, or an empty string for its root.</param>
    internal void Files(IEnumerable<string> paths, string directory)
    {
        foreach (string path in paths) { _ = Try(path, () => Local(path, directory)); }
    }

    /// <summary>
    ///  Copies files from another volume, a directory with all in it.
    /// </summary>
    /// <param name="from">The volume they are on.</param>
    /// <param name="files">The files, as it lists them.</param>
    /// <param name="directory">The directory they go in, or an empty string for the root.</param>
    internal void Files(IMediaVolume from, IEnumerable<MediaFile> files, string directory)
    {
        foreach (MediaFile file in files)
        {
            if (Try(file.Path, () => On(from, file, directory))) { _copied.Add(file); }
        }
    }

    /// <summary>
    ///  Reads the <c>.inf</c> file beside the copy of an Acorn file.
    /// </summary>
    /// <param name="path">The copy.</param>
    /// <returns>The text, or null when there is none.</returns>
    internal static string? Description(string path) =>
        s_descriptions.Select(end => path + end).FirstOrDefault(System.IO.File.Exists) is { } description
            ? System.IO.File.ReadAllText(description)
            : null;

    // Whether a file, or a directory and all in it, was copied whole.
    private bool Try(string path, Func<bool> copy)
    {
        try
        {
            return copy();
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException or NotSupportedException or UnauthorizedAccessException)
        {
            _problems.Add(new(path, exception.Message, Copied: false));
            return false;
        }
    }

    private bool Local(string path, string directory)
    {
        string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(path));
        if (System.IO.Directory.Exists(path))
        {
            // A Macintosh's directory, as its files, has the name that its copy was made of.
            string own = FilePreview.IsMacintosh(editor.Volume.FileSystem) ? MacBinaryFile.NameOfLocal(name) : Cased(name);
            if (Directory(path, own, directory) is not { } inside) { return false; }

            // A link to a folder may lead back over this one.
            bool all = true;
            foreach (FileSystemInfo entry in new DirectoryInfo(path).EnumerateFileSystemInfos().OrderBy(entry => entry.Name, StringComparer.OrdinalIgnoreCase))
            {
                if (entry is DirectoryInfo { LinkTarget: not null }) { continue; }
                all &= Try(entry.FullName, () => Local(entry.FullName, inside));
            }

            return all;
        }

        if (editor.Volume.Space is { } space && new FileInfo(path).Length > (long)space.Total * space.UnitBytes)
        {
            throw new IOException("It is larger than the volume.");
        }

        // An Acorn file's description goes with it, not onto the disk.
        if (FilePreview.IsAcorn(editor.Volume.FileSystem))
        {
            bool describes = s_descriptions.Any(end => name.EndsWith(end, StringComparison.Ordinal) && System.IO.File.Exists(path[..^end.Length]));
            if (describes) { return true; }
            if (Description(path) is { } description)
            {
                (string original, MediaFileOptions options) = HostFile.ParseInf(description);
                return File(path, original, System.IO.File.ReadAllBytes(path), options, directory);
            }
        }

        (string stemmed, string? type, int? address) = HostFile.ParseName(name);
        bool apple = editor.Volume.HasAppleTypes;

        byte[] contents = System.IO.File.ReadAllBytes(path);
        bool text = name.EndsWith(".txt", StringComparison.OrdinalIgnoreCase);
        if ((text || name.EndsWith(".bas", StringComparison.OrdinalIgnoreCase))
            && TextConversion.FromLocal(editor.Volume.FileSystem, name, contents) is { } converted)
        {
            converted = converted with { Name = Cased(converted.Name) };
            return Converted(path, converted, contents, locked: false, directory);
        }

        if (FilePreview.IsCommodore(editor.Volume.FileSystem))
        {
            (string stem, type) = HostFile.ParseCommodoreName(name);
            return File(path, stem, contents, new(type), directory);
        }

        if (FilePreview.IsAdam(editor.Volume.FileSystem))
        {
            (string stem, type) = HostFile.ParseAdamName(name);
            return File(path, stem, contents, new(type), directory);
        }

        if (FilePreview.IsTi99(editor.Volume.FileSystem))
        {
            TiFilesFile kept = TiFilesFile.FromLocal(name, contents);
            return File(path, kept.Name, kept.Contents, new(kept.Type, Locked: kept.IsLocked), directory);
        }

        if (FilePreview.IsMacintosh(editor.Volume.FileSystem))
        {
            MacBinaryFile kept = MacBinaryFile.FromLocal(name, contents);
            return File(path, kept.Name, kept.Contents, MacintoshOptions(kept), directory);
        }

        // One whose name has an Apple's type is the bytes of a file there.
        if (type is null && MacBinaryFile.Read(contents) is { } forked && forked.IsFor(editor.Volume))
        {
            return File(path, forked.Name, forked.Contents, MacintoshOptions(forked), directory);
        }

        // Pascal's text files have a page of their own before the text, so there a name does not make one.
        if (apple && type is null && text && !FilePreview.IsPascal(editor.Volume.FileSystem)) { type = "TXT"; }

        // A type in the name says that the file came from an Apple, with its name in the case it had there.
        return File(
            path,
            stemmed == name ? Cased(name) : apple ? stemmed : name,
            contents,
            apple ? new(type, address) : FilePreview.IsLevel1Tape(editor.Volume.FileSystem) ? new(Address: address) : new(),
            directory);
    }

    /// <summary>
    ///  Gets the options that write a Macintosh's file with all that is known of it.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The options.</returns>
    internal static MediaFileOptions MacintoshOptions(MacBinaryFile file) => new(Locked: file.IsLocked, Macintosh: file.Attributes);

    // A local file's name as the volume's own names are: in capitals on most.
    private string Cased(string name) => editor.Volume.KeepsCase ? name : name.ToUpperInvariant();

    private bool On(IMediaVolume from, MediaFile file, string directory)
    {
        // A slash in a Macintosh's name shows as the colon that it doesn't allow.
        bool toMacintosh = FilePreview.IsMacintosh(editor.Volume.FileSystem);
        string own = toMacintosh && FilePreview.IsMacintosh(from.FileSystem) ? file.Name.Replace('/', ':') : file.Name;

        // A TI's hard disk shows a name's slashes as periods, which it cannot have.
        if (FilePreview.IsTi99(from.FileSystem) && FilePreview.IsTi99(editor.Volume.FileSystem))
        {
            own = own.Replace('.', '/');
        }

        if (file.IsDirectory)
        {
            if (Directory(file.Path, own, directory) is not { } inside) { return false; }
            bool all = true;
            foreach (MediaFile each in from.List(file.Path)) { all &= Try(each.Path, () => On(from, each, inside)); }
            return all;
        }

        // CP/M's user number is in a file's path, not its name, and only CP/M has them.
        string name = own;

        // The directory that an Acorn starts with says nothing elsewhere.
        const string Root = "$.";
        if (FilePreview.IsAcorn(from.FileSystem)
            && !FilePreview.IsAcorn(editor.Volume.FileSystem)
            && name.StartsWith(Root, StringComparison.Ordinal))
        {
            name = name[Root.Length..];
        }

        // A tape's names have no extensions, which a disk's need, but for a Commodore's.
        bool isCommodore = FilePreview.IsCommodore(from.FileSystem) && FilePreview.IsCommodore(editor.Volume.FileSystem);
        if (from is ITapeVolume && editor.Volume is not ITapeVolume && !isCommodore)
        {
            name = HostFile.ParseName(from.Export(file.Path).Name).Name;
        }

        if (!editor.Volume.HasAppleTypes && file.Path.EndsWith($":{name}", StringComparison.Ordinal))
        {
            string user = file.Path[..^name.Length];
            if (editor.Volume.FitName(file.Path).StartsWith(user, StringComparison.Ordinal)) { name = file.Path; }
        }

        HostFile copy = from.Export(file.Path);

        // A TI's copy has a header, which is only for local files.
        if (FilePreview.IsTi99(from.FileSystem))
        {
            copy = copy with { Contents = from.Read(file.Path) };
        }

        // A Macintosh's file is whole between two of its volumes, and an extended one of GS/OS's between those and ProDOS's.
        // Elsewhere it is text, or a MacBinary file.
        MacBinaryFile? whole = MacBinaryFile.From(from, file.Path);
        MacBinaryFile? kept = whole ?? (toMacintosh ? MacBinaryFile.Read(copy.Contents) : null);
        if (kept is { } macintosh && macintosh.IsFor(editor.Volume))
        {
            if (copy.Problem is not null) { _problems.Add(new(file.Path, copy.Problem, Copied: true)); }
            return File(file.Path, name, macintosh.Contents, MacintoshOptions(macintosh), directory) && copy.Problem is null;
        }

        // Whether the data fork is what may convert: a Macintosh's only when it is text.
        bool isData = whole is not null
            && (!FilePreview.IsMacintosh(from.FileSystem) || FilePreview.IsPlainText(from.FileSystem, file, whole.Contents));

        byte[] text = isData && whole is not null ? whole.Contents : copy.Contents;

        ConvertedFile? converted = null;
        string? refused = null;
        if (convert is not null)
        {
            try
            {
                converted = TextConversion.Between(from.FileSystem, file, text, editor.Volume.FileSystem, name);
            }
            catch (InvalidDataException exception)
            {
                refused = _converts == false ? null : $"{exception.Message} It was copied as it is stored.";
            }
        }

        // Text that both systems keep the same way may still have a type here, which is nothing to ask about.
        if (converted is not null
            && (converted.Contents.AsSpan().SequenceEqual(copy.Contents) || (_converts ??= convert?.Invoke(file.Path)) == true))
        {
            // One that lost something is not the original's equal, which a move then leaves.
            return Converted(file.Path, converted, copy.Contents, file.Locked, directory, name) && converted.Problem is null;
        }

        (_, string? type, int? address) = HostFile.ParseName(copy.Name);
        bool untyped = type is not null && !editor.Volume.HasAppleTypes;
        if (untyped) { (type, address) = (null, null); }

        // A Color Computer's types are not in its names, and only it has them.
        if (FilePreview.IsRsDos(from.FileSystem) && FilePreview.IsRsDos(editor.Volume.FileSystem))
        {
            type = file.Type;
        }

        // A Commodore's, an Adam's and a TI's are not in their names but in their copies' alone.
        if ((FilePreview.IsTi99(from.FileSystem) && FilePreview.IsTi99(editor.Volume.FileSystem))
            || isCommodore
            || (FilePreview.IsAdam(from.FileSystem) && FilePreview.IsAdam(editor.Volume.FileSystem)))
        {
            // Data on a TI's tape has no type of a disk's.
            type = file.Type is "data" ? null : file.Type;
        }

        // Only a Level I tape has a file's address beside its contents and no types.
        if (FilePreview.IsLevel1Tape(from.FileSystem) && FilePreview.IsLevel1Tape(editor.Volume.FileSystem))
        {
            (address, untyped) = ((int?)file.Address, false);
        }

        // Only an Acorn's have two.
        MediaFileOptions options = FilePreview.IsAcorn(from.FileSystem) && FilePreview.IsAcorn(editor.Volume.FileSystem)
            ? new(Address: file.Address, ExecutionAddress: file.ExecutionAddress, Locked: file.Locked)
            : new(type, address, Locked: file.Locked);

        if (copy.Problem is not null) { _problems.Add(new(file.Path, copy.Problem, Copied: true)); }
        if (!File(file.Path, name, copy.Contents, options, directory)) { return false; }
        if (untyped) { Untyped++; }

        // A move then leaves the original, which has more than its copy.
        if (TapeListing.LeavesOut(editor.Volume, copy.Contents) is not null) { return false; }
        if (refused is not null) { _problems.Add(new(file.Path, refused, Copied: true)); }
        return copy.Problem is null;
    }

    // Copies a file in the volume's form, saying what of it did not convert, and that its name is another than it had.
    private bool Converted(string from, ConvertedFile file, byte[] before, bool locked, string directory, string? name = null)
    {
        MediaFileOptions options = new(file.Type, file.Address, Locked: locked);
        if (!File(from, file.Name, file.Contents, options, directory, name)) { return false; }

        // One that had the system's form already is not said to be converted.
        if (!file.Contents.AsSpan().SequenceEqual(before)) { Conversions++; }
        if (file.Problem is not null) { _problems.Add(new(from, file.Problem, Copied: true)); }
        return true;
    }

    // Copies one file, unless its name is taken and it is not to go there.
    private bool File(string from, string name, byte[] contents, MediaFileOptions options, string directory, string? before = null)
    {
        if (Place(from, name, directory, isDirectory: false) is not { } place) { return false; }
        string path = Joined(directory, place.Name);
        Write(from, path, contents, options, place.Replaces);

        // A tape can keep less of a new file's name, which is its last.
        if (!place.Replaces && editor.Volume is ITapeVolume tape) { path = tape.Parts[^1].Path; }
        if (TapeListing.LeavesOut(editor.Volume, contents) is { } less)
        {
            _problems.Add(new(from, less, Copied: true));
        }

        Placed(before ?? name, editor.Volume is ITapeVolume ? path : place.Name, path, directory);
        Copies++;
        return true;
    }

    // Makes a directory, or joins one that is there, and gives its path.
    private string? Directory(string from, string name, string directory)
    {
        if (editor.Volume is not IDirectoryVolume)
        {
            throw new NotSupportedException($"It is a directory, and a {editor.Volume.FileSystem} volume has none.");
        }

        if (Place(from, name, directory, isDirectory: true) is not { } place) { return null; }
        string path = Joined(directory, place.Name);
        if (!place.Replaces) { editor.Change(volume => ((IDirectoryVolume)volume).MakeDirectory(path)); }
        Placed(name, place.Name, path, directory);
        return path;
    }

    private void Placed(string name, string given, string path, string directory)
    {
        _written.Add(At(path, directory)?.Path ?? path);

        // A TI's hard disk keeps a slash and shows it as a period.
        string shown = FilePreview.IsTi99(editor.Volume.FileSystem) && editor.Volume is IDirectoryVolume ? name.Replace('/', '.') : name;
        if (!string.Equals(shown, given, StringComparison.OrdinalIgnoreCase)) { _renamed.Add((name, path)); }
    }

    // Writes a file with its type and lock, or as near as the volume has them, saying what it lacks.
    private void Write(string from, string path, byte[] contents, MediaFileOptions options, bool replaces)
    {
        string system = editor.Volume.FileSystem;
        MediaFileOptions given = options;

        // Bytes at an address are what a file of a type the volume lacks still is; Pascal has not even those.
        for (int attempt = 0; ; attempt++)
        {
            try
            {
                Change(options);
                break;
            }
            catch (ArgumentException) when (options.Type is not null && editor.Volume.HasAppleTypes)
            {
                options = attempt == 0 ? options with { Type = "BIN" } : options with { Type = null, Address = null };
            }
        }

        if (options != given)
        {
            _problems.Add(new(from, $"{system} has no type {given.Type}, so the copy has another.", Copied: true));
        }

        void Change(MediaFileOptions options)
        {
            try
            {
                editor.Change(volume => volume.Write(path, contents, options, replaces));
            }
            catch (NotSupportedException) when (options.Locked)
            {
                editor.Change(volume => volume.Write(path, contents, options with { Locked = false }, replaces));
                _problems.Add(new(from, $"Its lock is not one that {system} keeps.", Copied: true));
            }
        }
    }

    /// <summary>
    ///  Refuses to move files of a volume to where deleting the originals would delete the copies too.
    /// </summary>
    /// <param name="files">The files.</param>
    /// <param name="from">The directory they are in, or an empty string for the root.</param>
    /// <param name="to">The directory they would be moved to.</param>
    /// <exception cref="IOException">They are there already, or would go into one moved.</exception>
    internal static void CheckMove(IReadOnlyList<MediaFile> files, string from, string to)
    {
        if (IsWithin(from, to) && IsWithin(to, from)) { throw new IOException("The files are there already."); }
        foreach (MediaFile directory in files.Where(file => file.IsDirectory))
        {
            if (IsWithin(to, directory.Path))
            {
                throw new IOException($"{directory.Path} cannot be moved into itself.");
            }

            // Its files would go among those it is one of, and could go into itself from there.
            string joined = Joined(to, directory.Name);
            if (IsWithin(from, joined))
            {
                throw new IOException($"{directory.Path} would join {joined}, which it is in. Copy it, then delete it.");
            }
        }

        static bool IsWithin(string path, string directory) =>
            directory.Length == 0 ? path.Length == 0 : $"{path}/".StartsWith($"{directory}/", StringComparison.OrdinalIgnoreCase);
    }

    // Where a file or directory goes, and whether something there is replaced or joined, or null when it goes nowhere.
    // Two of one copy never take the same name.
    private (string Name, bool Replaces)? Place(string from, string name, string directory, bool isDirectory)
    {
        NameTaken? answer = null;
        for (int number = 1; ; number++)
        {
            string fitted = editor.Volume.FitName(name, number);
            string path = Joined(directory, fitted);
            MediaFile? there = At(path, directory);
            if (there is null) { return (fitted, false); }
            if (_written.Contains(there.Path)) { continue; }
            if (isDirectory && there.IsDirectory) { return (fitted, true); }

            // Asked once for a file: a number that is taken too means the next.
            answer ??= taken(there.Path);
            switch (answer)
            {
                case NameTaken.KeepBoth:
                    continue;
                case NameTaken.Replace when !isDirectory && !there.IsDirectory:
                    return (fitted, true);
                case NameTaken.Skip:
                    return null;
                default:
                    _problems.Add(new(from, $"The volume already has '{there.Path}'.", Copied: false, Taken: !isDirectory && !there.IsDirectory));
                    return null;
            }
        }
    }

    // What a path finds, as the volume does: the file listed by it, in the same case first, or else
    // by the form that the system gives it.
    private MediaFile? At(string path, string directory)
    {
        IReadOnlyList<MediaFile> files = editor.Volume.List(directory);
        string listed = editor.Volume.Listed(path);
        return files.FirstOrDefault(file => file.Path == path)
            ?? files.FirstOrDefault(file => IsAt(file, path))
            ?? files.FirstOrDefault(file => IsAt(file, listed));
    }

    private static bool IsAt(MediaFile file, string path) => string.Equals(file.Path, path, StringComparison.OrdinalIgnoreCase);

    private static string Joined(string directory, string name) => directory.Length == 0 ? name : $"{directory}/{name}";
}
