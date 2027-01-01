// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Immutable;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Reads the SDK's files from its folder beside the program, or from <see cref="SdkArchive"/> when there is no folder.
/// </summary>
/// <remarks>
///  <para>
///   The archive's files have the paths they would have in the folder, <c>Sdk\Roms\...</c> beside the program, so the
///   machines' builders name them the same way wherever they are. A path anywhere else is a file's, so these take the
///   place of <see cref="File"/> and <see cref="Directory"/> for every path that can be the SDK's or a folder of the
///   user's (<c>sdkRoms</c>). Reading one of the SDK's that isn't there is a <see cref="MissingSourceException"/>.
///  </para>
/// </remarks>
internal static class SdkFiles
{
    private static readonly Lock s_lock = new();

    // The archives, by the folder each stands for, with a separator at its end. The one beside the program opens when a
    // file of it is first asked for, so what is wrong with it is that launch's error.
    private static ImmutableArray<(string Folder, Lazy<SdkArchive> Archive)> s_archives = Beside(AppContext.BaseDirectory);

    /// <summary>
    ///  Makes an archive's files readable as those of a folder that isn't there.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <param name="archive">The archive.</param>
    internal static void Mount(string folder, SdkArchive archive)
    {
        lock (s_lock) { s_archives = s_archives.Add((Rooted(folder), new(archive))); }
    }

    /// <inheritdoc cref="File.Exists(string?)"/>
    internal static bool Exists(string path) =>
        Find(path) is { } found ? found.Archive.Contains(found.Name) : File.Exists(path);

    /// <inheritdoc cref="Directory.Exists(string?)"/>
    internal static bool DirectoryExists(string path) =>
        Find(path) is { } found ? found.Archive.ContainsFolder(found.Name) : Directory.Exists(path);

    /// <inheritdoc cref="File.ReadAllText(string)"/>
    internal static string ReadAllText(string path)
    {
        using RomBuildSpan time = RomBuildTimes.Reading();
        return Find(path) is { } found ? Read(found, path, Text) : ReadFile(path, File.ReadAllText);
    }

    /// <inheritdoc cref="File.ReadAllLines(string)"/>
    internal static string[] ReadAllLines(string path)
    {
        if (Find(path) is null) { return ReadFile(path, File.ReadAllLines); }
        List<string> lines = [];
        using StringReader reader = new(ReadAllText(path));
        while (reader.ReadLine() is { } line) { lines.Add(line); }
        return [.. lines];
    }

    /// <inheritdoc cref="File.ReadAllBytes(string)"/>
    internal static byte[] ReadAllBytes(string path) =>
        Find(path) is { } found ? Read(found, path, static bytes => bytes.ToArray()) : ReadFile(path, File.ReadAllBytes);

    /// <summary>
    ///  Makes the exception for a ROM's source that isn't there.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="message">What to say of one in a folder that the launch names, not in the SDK's own.</param>
    /// <returns>The exception.</returns>
    internal static Exception NoSource(string path, string message) =>
        IsSdks(path) ? new MissingSourceException(path) : new ArgumentException(message);

    private static bool IsSdks(string path) => Path.GetFullPath(path).StartsWith(Rooted(SdkModules.SdkDirectory), Comparison);

    private static T ReadFile<T>(string path, Func<string, T> read)
    {
        try
        {
            return read(path);
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException && IsSdks(path))
        {
            throw new MissingSourceException(Path.GetFullPath(path));
        }
    }

    /// <summary>
    ///  Gets the archive that a path is in, whose files don't change while the program runs, and its name there.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The archive and the name, with forward slashes, or null for a path outside them.</returns>
    internal static (SdkArchive Archive, string Name)? Find(string path)
    {
        ImmutableArray<(string Folder, Lazy<SdkArchive> Archive)> archives = s_archives;
        if (archives.IsEmpty || path.Length == 0) { return null; }
        string full = Path.GetFullPath(path);
        foreach ((string folder, Lazy<SdkArchive> archive) in archives)
        {
            // The folder itself, without its separator, is in it too.
            if (full.Length >= folder.Length - 1
                && full.AsSpan().StartsWith(folder.AsSpan(0, Math.Min(full.Length, folder.Length)), Comparison))
            {
                string name = full.Length <= folder.Length ? "" : full[folder.Length..];
                return (archive.Value, name.Replace('\\', '/').TrimEnd('/'));
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the user's folder of sources, laid out as the SDK's. The debugger uses a source there of a ROM that has symbol files
    ///  (<see cref="RomSymbolSet"/>) in place of the SDK's of the same path, or where the SDK has none.
    /// </summary>
    internal static string UserFolder => Path.Join(RetrocorePlaces.Current.DataFolder, "Sdk");

    /// <summary>
    ///  Gets the file to read for one of the SDK's: the user's, where there is one, or the SDK's own.
    /// </summary>
    /// <param name="path">The path in the SDK's folder, or in the user's, whose files include the SDK's too.</param>
    /// <returns>The path to read.</returns>
    internal static string Chosen(string path)
    {
        if (path.Length == 0) { return path; }
        string full = Path.GetFullPath(path);
        string sdk = Rooted(SdkModules.SdkDirectory), user = Rooted(UserFolder);
        string? name = null;
        if (full.StartsWith(sdk, Comparison)) { name = full[sdk.Length..]; }
        else if (full.StartsWith(user, Comparison)) { name = full[user.Length..]; }

        if (name is null) { return path; }
        string own = Path.Join(user, name);
        return File.Exists(own) ? own : Path.Join(sdk, name);
    }

    /// <summary>
    ///  Gets whether a path is in the user's folder of sources.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsUsers(string path) => Path.GetFullPath(path).StartsWith(Rooted(UserFolder), Comparison);

    private static StringComparison Comparison => OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
        ? StringComparison.OrdinalIgnoreCase
        : StringComparison.Ordinal;

    private static T Read<T>((SdkArchive Archive, string Name) found, string path, Func<ReadOnlySpan<byte>, T> make) =>
        found.Archive.TryRead(found.Name, make, out T? result)
            ? result
            : throw (IsSdks(path) ? new MissingSourceException(path) : new FileNotFoundException($"The SDK's archive has no {found.Name}.", path));

    // The SDK's sources are UTF-8, a few of them with its mark.
    private static string Text(ReadOnlySpan<byte> bytes) =>
        Encoding.UTF8.GetString(bytes.StartsWith(Encoding.UTF8.Preamble) ? bytes[Encoding.UTF8.Preamble.Length..] : bytes);

    private static string Rooted(string folder) => Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder)) + Path.DirectorySeparatorChar;

    // A folder wins: someone who edits the sources extracts the archive there.
    private static ImmutableArray<(string Folder, Lazy<SdkArchive> Archive)> Beside(string program)
    {
        string folder = Path.Join(program, "Sdk");
        string archive = Path.Join(program, SdkArchive.FileName);
        return Directory.Exists(folder) || !File.Exists(archive) ? [] : [(Rooted(folder), new(() => SdkArchive.Open(archive)))];
    }
}
