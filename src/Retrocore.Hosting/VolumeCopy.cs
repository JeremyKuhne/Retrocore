// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Copies files out of a volume into local folders, exactly: a copy's name keeps the type and address its file system
///  gives the file (<see cref="HostFile"/>), and directories become folders.
/// </summary>
/// <remarks>
///  <para>
///   A file that does not read or write is reported and the rest are copied. Two files of one copy never take the same
///   name, compared without case as Windows and macOS compare them: the second gets a number.
///  </para>
/// </remarks>
/// <param name="volume">The volume.</param>
/// <param name="taken">
///  What to do about a name that something from before the copy has, given its path. It can stop the copy with an
///  <see cref="OperationCanceledException"/>, which leaves the files copied so far.
/// </param>
/// <param name="after">The copy from another volume that this one goes on from, as one copy with it, or null.</param>
public sealed partial class VolumeCopy(IMediaVolume volume, Func<string, NameTaken> taken, VolumeCopy? after = null)
{
    private readonly HashSet<string> _written = after?._written ?? [with(StringComparer.OrdinalIgnoreCase)];
    private readonly List<VolumeCopyProblem> _problems = [];

    /// <summary>
    ///  Creates a copy that does the same about every name that is taken.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="taken">What to do about a name that something from before the copy has.</param>
    public VolumeCopy(IMediaVolume volume, NameTaken taken = NameTaken.Refuse) : this(volume, _ => taken) { }

    /// <summary>
    ///  Gets whether text and BASIC programs are copied as text that can be read here
    ///  (<see cref="TextConversion.Readable"/>), and not as they are stored.
    /// </summary>
    public bool Readable { get; init; }

    /// <summary>
    ///  Gets whether the copy only says what it would do: each name that is taken is asked about, and no file or folder
    ///  is made.
    /// </summary>
    public bool OnlyTries { get; init; }

    /// <summary>
    ///  Gets the paths of the copies made, or that would be (<see cref="OnlyTries"/>), in order.
    /// </summary>
    public List<string> Copies { get; } = [];

    /// <summary>
    ///  Gets how many files and directories were left out as their names were taken, with nothing said of them.
    /// </summary>
    public int Skipped { get; private set; }

    /// <summary>
    ///  Gets what was wrong with the files, in order.
    /// </summary>
    public IReadOnlyList<VolumeCopyProblem> Problems => _problems;

    /// <summary>
    ///  Copies a directory's files, and the directories in it.
    /// </summary>
    /// <param name="directory">The directory's path, or an empty string for the volume's root.</param>
    /// <param name="folder">The local folder its files go in, made if it is not there.</param>
    /// <exception cref="FileNotFoundException">The volume has no such directory.</exception>
    /// <exception cref="InvalidDataException">The directory is damaged.</exception>
    /// <exception cref="IOException">The folder cannot be made.</exception>
    /// <exception cref="UnauthorizedAccessException">The folder cannot be made.</exception>
    public void Directory(string directory, string folder)
    {
        IReadOnlyList<MediaFile> files = volume.List(directory);
        if (!OnlyTries) { System.IO.Directory.CreateDirectory(folder); }

        Files(files, folder);
    }

    /// <summary>
    ///  Copies files, a directory with all in it.
    /// </summary>
    /// <param name="files">The files, as the volume lists them.</param>
    /// <param name="folder">The local folder they go in.</param>
    public void Files(IEnumerable<MediaFile> files, string folder)
    {
        ArgumentNullException.ThrowIfNull(files);
        ArgumentNullException.ThrowIfNull(folder);
        foreach (MediaFile file in files)
        {
            try
            {
                if (file.IsDirectory)
                {
                    if (Place(file, folder, HostFile.SafeName(file.Name), copy: null) is not { } inner) { continue; }
                    Directory(file.Path, inner);
                    if (file.Problem is not null) { _problems.Add(new(file.Path, file.Problem, Copied: true)); }
                    continue;
                }

                HostFile copy = Readable ? TextConversion.Readable(volume, file) : volume.Export(file.Path);
                if (Place(file, folder, copy.Name, copy) is not { } path) { continue; }
                if (!OnlyTries) { Write(copy, path); }
                Copies.Add(path);
                if (copy.Problem is not null) { _problems.Add(new(file.Path, copy.Problem, Copied: true)); }
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException or NotSupportedException or UnauthorizedAccessException)
            {
                _problems.Add(new(file.Path, exception.Message, Copied: false));
            }
        }
    }

    /// <summary>
    ///  Writes a copy, and its <c>.inf</c> file beside it.
    /// </summary>
    /// <param name="file">The copy.</param>
    /// <param name="path">Its path.</param>
    /// <param name="overwrite">Whether a file that is there may be replaced.</param>
    /// <exception cref="IOException">A file is there, or it cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be written.</exception>
    public static void Write(HostFile file, string path, bool overwrite)
    {
        ArgumentNullException.ThrowIfNull(file);
        ArgumentNullException.ThrowIfNull(path);
        if (!overwrite && Taken(path, file) is { } there) { throw new IOException($"{there} already exists."); }
        if (Path.GetDirectoryName(path) is { Length: > 0 } folder) { System.IO.Directory.CreateDirectory(folder); }
        Write(file, path);
    }

    private static void Write(HostFile file, string path)
    {
        File.WriteAllBytes(path, file.Contents);
        if (file.Inf is not null) { File.WriteAllText($"{path}.inf", file.Inf); }
    }

    /// <summary>
    ///  Finds what is already where a copy would go.
    /// </summary>
    /// <param name="path">The copy's path.</param>
    /// <param name="file">The copy.</param>
    /// <returns>The path that is taken, the copy's or its <c>.inf</c> file's, or null when neither is.</returns>
    public static string? Taken(string path, HostFile file)
    {
        ArgumentNullException.ThrowIfNull(file);
        string inf = $"{path}.inf";
        return Path.Exists(path) ? path : file.Inf is not null && Path.Exists(inf) ? inf : null;
    }

    // Where a copy goes, or a directory when there is no copy, or null when it does not go anywhere. A directory joins
    // one from before the copy; one of another volume of the same copy gets a number, which keeps the two apart.
    private string? Place(MediaFile file, string folder, string name, HostFile? copy)
    {
        NameTaken? answer = null;
        for (int number = 1; ; number++)
        {
            string path = Path.Join(folder, number == 1 ? name : Numbered(name, number, copy));
            string inf = $"{path}.inf";
            if (_written.Contains(path) || (copy?.Inf is not null && _written.Contains(inf))) { continue; }
            string? there = copy is not null ? Taken(path, copy) : File.Exists(path) ? path : null;

            // Asked once for a file: a number that is taken too means the next.
            if (there is not null) { answer ??= taken(there); }
            if (there is not null && answer == NameTaken.KeepBoth) { continue; }
            _written.Add(path);
            if (copy?.Inf is not null) { _written.Add(inf); }
            if (there is null || answer == NameTaken.Replace) { return path; }
            if (answer == NameTaken.Refuse)
            {
                _problems.Add(new(file.Path, $"{there} already exists.", Copied: false, Taken: copy is not null && File.Exists(there)));
            }

            if (answer == NameTaken.Skip) { Skipped++; }

            return null;
        }
    }

    // A name with a number, before the type and address of an Apple's file or the extension of another's, which say what
    // the file is. A directory's name and an Acorn's have neither.
    private static string Numbered(string name, int number, HostFile? copy)
    {
        int type = copy is null or { Inf: not null } ? 0 : Path.GetExtension(name).Length;
        if (AppleType().IsMatch(name)) { type = "#TTAAAA".Length; }
        int end = name.Length - type;
        return $"{name[..end]} ({number}){name[end..]}";
    }

    [GeneratedRegex("#[0-9A-F]{6}$")]
    private static partial Regex AppleType();
}
