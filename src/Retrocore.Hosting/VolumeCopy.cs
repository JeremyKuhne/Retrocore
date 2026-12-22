// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
///   name, compared without case as Windows and macOS compare them: the second gets a number after it.
///  </para>
/// </remarks>
/// <param name="volume">The volume.</param>
/// <param name="taken">What to do about a name that a file from before the copy has.</param>
public sealed class VolumeCopy(IMediaVolume volume, NameTaken taken = NameTaken.Refuse)
{
    private readonly HashSet<string> _written = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly List<VolumeCopyProblem> _problems = [];

    /// <summary>
    ///  Gets the paths of the copies made, in order.
    /// </summary>
    public List<string> Copies { get; } = [];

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
        System.IO.Directory.CreateDirectory(folder);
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
                    Directory(file.Path, Unique(folder, HostFile.SafeName(file.Name)));
                    if (file.Problem is not null) { _problems.Add(new(file.Path, file.Problem, Copied: true)); }
                    continue;
                }

                HostFile copy = volume.Export(file.Path);
                string? path = Place(Unique(folder, copy.Name), copy);
                if (path is null) { continue; }
                Write(copy, path);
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
        if (!overwrite && IsTaken(path, file)) { throw new IOException($"{path} already exists."); }
        if (Path.GetDirectoryName(path) is { Length: > 0 } folder) { System.IO.Directory.CreateDirectory(folder); }
        Write(file, path);
    }

    private static void Write(HostFile file, string path)
    {
        File.WriteAllBytes(path, file.Contents);
        if (file.Inf is not null) { File.WriteAllText($"{path}.inf", file.Inf); }
    }

    private static bool IsTaken(string path, HostFile file) => Path.Exists(path) || (file.Inf is not null && Path.Exists($"{path}.inf"));

    // A name no other file of this copy has.
    private string Unique(string folder, string name)
    {
        string path = Path.Join(folder, name);
        for (int next = 2; !_written.Add(path); next++) { path = Path.Join(folder, $"{name} ({next})"); }
        return path;
    }

    // Where a copy goes when a file from before may be there, or null when it is to be skipped.
    private string? Place(string path, HostFile copy)
    {
        if (!IsTaken(path, copy)) { return path; }
        switch (taken)
        {
            case NameTaken.Replace:
                return path;
            case NameTaken.Skip:
                return null;
            case NameTaken.KeepBoth:
                string folder = Path.GetDirectoryName(path) ?? "";
                string name = Path.GetFileName(path);
                string free = path;
                while (IsTaken(free, copy)) { free = Unique(folder, name); }
                return free;
            default:
                throw new IOException($"{path} already exists.");
        }
    }
}
