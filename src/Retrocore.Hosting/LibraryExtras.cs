// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  What goes with a library's titles and releases beside their images: cheat sheets, manuals, and pictures of boxes,
///  labels, maps and screens.
/// </summary>
/// <remarks>
///  <para>
///   Each is an ordinary file in the library's folder, a Markdown file, a PDF or a picture, listed in the
///   <c>extras</c> of its title or release. As a library can be anyone's, a file is given only when its first bytes are
///   what its name says, and never through a link.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
internal sealed class LibraryExtras(MediaLibrary library)
{
    /// <summary>
    ///  The kind of a cheat sheet, which is Markdown.
    /// </summary>
    internal const string CheatSheet = "cheat-sheet";

    /// <summary>
    ///  The longest Markdown file that is read, in bytes.
    /// </summary>
    internal const int LongestText = 1024 * 1024;

    // More than any scan, so that a picture that is shown fits in memory.
    private const long LongestPicture = 64 * 1024 * 1024;

    // A box scanned at 1,200 dots an inch fits in it. A small file can say that it has far more.
    private const long MostPixels = 150_000_000;

    // Which files each kind can be.
    private static readonly Dictionary<string, ExtraType[]> s_kinds = new()
    {
        [CheatSheet] = [ExtraType.Text],
        ["manual"] = [ExtraType.Pdf, ExtraType.Text, ExtraType.Picture],
        ["box"] = [ExtraType.Picture],
        ["label"] = [ExtraType.Picture],
        ["map"] = [ExtraType.Picture, ExtraType.Pdf],
        ["screenshot"] = [ExtraType.Picture],
    };

    private readonly LibraryEditor _editor = new(library);

    /// <summary>
    ///  Gets the kinds there are.
    /// </summary>
    internal static IReadOnlyCollection<string> Kinds => s_kinds.Keys;

    /// <summary>
    ///  Gets what a file is by its name's extension.
    /// </summary>
    /// <param name="name">The file's name or path.</param>
    /// <returns>What it is, or null for none that a library shows.</returns>
    internal static ExtraType? TypeOf(ReadOnlySpan<char> name)
    {
        ReadOnlySpan<char> extension = Path.GetExtension(name);
        return Is(extension, ".md") ? ExtraType.Text
            : Is(extension, ".pdf") ? ExtraType.Pdf
                : Is(extension, ".png") || Is(extension, ".jpg") || Is(extension, ".jpeg") || Is(extension, ".gif") ? ExtraType.Picture
                    : null;

        static bool Is(ReadOnlySpan<char> extension, string other) => extension.Equals(other, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Adds files to a title or a release. One outside the library is copied into the title's folder, unless the same
    ///  file is there already.
    /// </summary>
    /// <param name="what">The title or release, as <see cref="LibraryEditor.Set"/> takes it.</param>
    /// <param name="files">The files' full paths.</param>
    /// <param name="kind">
    ///  Their kind, or null for a Markdown file to be a cheat sheet and a PDF a manual. A picture needs one.
    /// </param>
    /// <param name="name">The name of one file, or null.</param>
    /// <param name="origin">Where they were downloaded, or null.</param>
    /// <param name="from">Where an agent or a program found these details, or null for a person's own.</param>
    /// <returns>Each file's entry, which can be one that was there before.</returns>
    /// <exception cref="ArgumentException">
    ///  Nothing that can have them is named so, or a file is not what its name or kind says.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal IReadOnlyList<JsonObject> Add(string what, IReadOnlyList<string> files, string? kind, string? name, string? origin, string? from)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        if (name is not null && files.Count != 1) { throw new ArgumentException("A name is for one file at a time."); }
        List<(string File, string? Kind)> kinds = [.. files.Select(Path.GetFullPath).Select(file => (file, KindOf(file, kind)))];
        List<string> copied = [];
        try
        {
            return _editor.Change(file =>
            {
                (JsonObject entry, _, string found) = LibraryEditor.Find(file, what);
                if (found is not ("a title" or "a release"))
                {
                    throw new ArgumentException($"{what} is {found}. Name a title or a release.");
                }

                JsonObject title = file.Titles.Find(title => title == entry || LibraryTitles.Releases(title).Contains(entry)) ?? entry;
                string folder = LibraryEditor.FolderFor(LibraryTitles.Text(title, "name") ?? "");
                List<JsonObject> added = [];
                foreach ((string source, string? each) in kinds)
                {
                    string path = library.PathOf(source) is { } inside ? Own(source, inside) : Copy(file, source, folder, copied);
                    JsonObject? extra = LibraryTitles.Extras(entry)
                        .FirstOrDefault(other => LibraryFile.PathComparer.Equals(LibraryTitles.Text(other, "path"), path));

                    if (extra is null)
                    {
                        extra = new() { ["id"] = LibraryTitles.NewId() };
                        LibraryEditor.ListIn(entry, "extras").Add((JsonNode)extra);
                    }

                    // One that is listed stays what it was, unless it is said to be another.
                    if (kind is not null || !IsKind(extra, path))
                    {
                        extra["kind"] = each ?? throw new ArgumentException($"Say which kind of picture {source} is: box, label, map, screenshot or manual.");
                    }

                    extra["path"] = path;

                    // A cheat sheet is written in, so it has no hash to be held to.
                    if (TypeOf(path) == ExtraType.Text)
                    {
                        extra.Remove("sha256");
                    }
                    else
                    {
                        extra["sha256"] = ImageHashes.Of(source);
                    }

                    if (name is not null) { LibraryEditor.Give(extra, "name", name, from); }
                    if (origin is not null) { LibraryEditor.Give(extra, "origin", origin, from); }
                    added.Add((JsonObject)extra.DeepClone());
                }

                return added;
            });
        }
        catch
        {
            // The library does not say what they are, so they are not left in it.
            foreach (string copy in copied) { File.Delete(copy); }
            throw;
        }
    }

    /// <summary>
    ///  Finds the file of an extra, and checks that it is what the library says.
    /// </summary>
    /// <param name="extra">The extra, as a title or release has it.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="FileNotFoundException">It is not in the library.</exception>
    /// <exception cref="IOException">It is a link, is not what it says, or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal string FileOf(JsonObject extra)
    {
        string path = LibraryTitles.Text(extra, "path") ?? "";
        if (library.FullPathOf(path) is not { } full || !File.Exists(full))
        {
            throw new FileNotFoundException($"{path} is not in the library.");
        }

        RefuseLinks(full, path);
        string kind = LibraryTitles.Text(extra, "kind") ?? "";
        if (Problem(full, kind) is { } problem) { throw new IOException($"{path} {problem}"); }
        return full;
    }

    /// <summary>
    ///  Writes a machine's picture as a PNG file, to be kept as a screenshot.
    /// </summary>
    /// <param name="pixels">Its rows from the top, a pixel's red, green, blue and alpha a byte each.</param>
    /// <param name="width">Its width in pixels.</param>
    /// <param name="height">Its height in pixels.</param>
    /// <returns>The file.</returns>
    internal static byte[] ToPng(ReadOnlySpan<byte> pixels, int width, int height) => PngImage.WriteColors(pixels, width, height);

    /// <summary>
    ///  Gets the name to show for an extra.
    /// </summary>
    /// <param name="extra">The extra.</param>
    /// <returns>The name it was given, or its kind.</returns>
    internal static string NameOf(JsonObject extra) => LibraryTitles.Text(extra, "name") ?? LibraryTitles.Text(extra, "kind") switch
    {
        CheatSheet => "Cheat sheet",
        { Length: > 0 } kind => $"{char.ToUpperInvariant(kind[0])}{kind[1..]}",
        _ => Path.GetFileName(LibraryTitles.Text(extra, "path")) ?? "",
    };

    /// <summary>
    ///  Says what is wrong with the extras of a title and its releases.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>What is wrong with each that is not as the library says.</returns>
    internal IEnumerable<string> Problems(JsonObject title)
    {
        foreach (JsonObject extra in LibraryTitles.AllExtras(title))
        {
            string? problem = null;
            try
            {
                string full = FileOf(extra);
                if (LibraryTitles.Text(extra, "sha256") is { } sha256
                    && ImageHashes.Of(full) is { } now
                    && !string.Equals(now, sha256, StringComparison.OrdinalIgnoreCase))
                {
                    problem = $"{LibraryTitles.Text(extra, "path")} is not the file it was: its hash is {now}, not {sha256}.";
                }
            }
            catch (FileNotFoundException)
            {
                problem = $"{LibraryTitles.Text(extra, "path")} is missing.";
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                problem = exception.Message;
            }

            if (problem is not null) { yield return $"{LibraryTitles.Text(title, "name")}: {problem}"; }
        }
    }

    /// <summary>
    ///  Refuses a file that is a link, or in a folder of the library that is one, as it could lead to any file of the
    ///  user's.
    /// </summary>
    /// <param name="full">The file's full path, inside the library.</param>
    /// <param name="path">Its path inside the library, to say.</param>
    /// <exception cref="IOException">It is one.</exception>
    internal void RefuseLinks(string full, string path)
    {
        bool link = new FileInfo(full).LinkTarget is not null;
        for (string? folder = Path.GetDirectoryName(full); !link && folder is not null && library.PathOf(folder) is not null; folder = Path.GetDirectoryName(folder))
        {
            link = MediaLibrary.IsLink(folder);
        }

        if (link)
        {
            throw new IOException($"{path} is a link, or in a folder that is one, which is not followed in a library.");
        }
    }

    // Whether an extra has a kind that its file can be.
    private static bool IsKind(JsonObject extra, string path) =>
        LibraryTitles.Text(extra, "kind") is { } kind && s_kinds.TryGetValue(kind, out ExtraType[]? types) && TypeOf(path) is { } type && types.Contains(type);

    // Checks a file, and gives its kind: the one asked for, or the one that its type is by itself. A picture has none.
    private static string? KindOf(string file, string? kind)
    {
        if (!File.Exists(file)) { throw new FileNotFoundException($"{file} is not there."); }
        ExtraType type = TypeOf(file) ?? throw new ArgumentException($"{file} is not a Markdown file (.md), a PDF or a picture (.png, .jpg or .gif).");
        string? of = kind ?? type switch
        {
            ExtraType.Text => CheatSheet,
            ExtraType.Pdf => "manual",
            _ => null,
        };

        if (of is not null && !s_kinds.ContainsKey(of))
        {
            throw new ArgumentException($"There is no kind {of}. The kinds are {string.Join(", ", Kinds)}.");
        }

        return Problem(file, of ?? "screenshot") is { } problem ? throw new ArgumentException($"{file} {problem}") : of;
    }

    // What is wrong with a file of a kind, or null.
    private static string? Problem(string file, string kind)
    {
        if (TypeOf(file) is not { } type || !s_kinds.TryGetValue(kind, out ExtraType[]? types) || !types.Contains(type))
        {
            return $"is not a file that a {(kind.Length == 0 ? "library" : kind.Replace('-', ' '))} can be.";
        }

        using FileStream stream = new(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        if (type == ExtraType.Text)
        {
            if (stream.Length > LongestText) { return "is too long for a Markdown file."; }
            byte[] all = new byte[stream.Length];
            stream.ReadExactly(all);
            return IsText(all) ? null : "is not text.";
        }

        if (type == ExtraType.Picture && stream.Length > LongestPicture) { return "is too large for a picture."; }
        byte[] start = new byte[1024];
        ReadOnlySpan<byte> read = start.AsSpan(0, stream.ReadAtLeast(start, start.Length, throwOnEndOfStream: false));

        // Readers take a PDF whose header is anywhere in its first 1024 bytes.
        bool right = type == ExtraType.Pdf
            ? read.IndexOf("%PDF-"u8) >= 0
            : Path.GetExtension(file).ToLowerInvariant() switch
            {
                ".png" => read.StartsWith((ReadOnlySpan<byte>)[0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A]),
                ".gif" => read.StartsWith("GIF87a"u8) || read.StartsWith("GIF89a"u8),
                _ => read.StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF]),
            };

        if (!right) { return $"is not the {(type == ExtraType.Pdf ? "PDF" : "picture")} that its name says."; }
        if (type == ExtraType.Pdf) { return null; }
        stream.Position = 0;
        return PictureSize.Read(stream) switch
        {
            null => "is not a whole picture.",
            (int width, int height) when (long)width * height > MostPixels => $"is too large a picture, {width:N0} by {height:N0}.",
            _ => null,
        };
    }

    private static bool IsText(byte[] bytes)
    {
        try
        {
            return !new UTF8Encoding(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: true).GetString(bytes).Contains('\0');
        }
        catch (DecoderFallbackException)
        {
            return false;
        }
    }

    // A file that is in the library already, which stays where it is.
    private string Own(string source, string inside)
    {
        RefuseLinks(source, inside);
        return library.IsInner(inside) ? throw new ArgumentException($"{inside} is of a library inside {library.Name}.") : inside;
    }

    private string Copy(LibraryFile file, string source, string folder, List<string> copied)
    {
        string extension = Path.GetExtension(source);
        string stem = Path.GetFileNameWithoutExtension(source);
        string? sha256 = ImageHashes.Of(source);
        for (int number = 1; ; number++)
        {
            string inside = $"{folder}/{stem}{(number == 1 ? "" : $" {number}")}{extension}";
            string full = library.FullPathOf(inside) ?? throw new ArgumentException($"{inside} is not a path inside the library.");
            string into = Path.GetDirectoryName(full) ?? library.Root;
            _editor.RefuseFolder(into);
            if (File.Exists(full) && new FileInfo(full).LinkTarget is null && sha256 is not null && ImageHashes.Of(full) == sha256)
            {
                return inside;
            }

            if (Path.Exists(full)) { continue; }

            // Nor a path where the library still describes another file, which is missing.
            if (file.Titles.SelectMany(LibraryTitles.AllExtras).Any(each => LibraryFile.PathComparer.Equals(LibraryTitles.Text(each, "path"), inside)
                && LibraryTitles.Text(each, "sha256") is { } was
                && !string.Equals(was, sha256, StringComparison.OrdinalIgnoreCase)))
            {
                continue;
            }

            Directory.CreateDirectory(into);
            copied.Add(full);
            File.Copy(source, full);
            File.SetAttributes(full, File.GetAttributes(full) & ~FileAttributes.ReadOnly);
            return inside;
        }
    }
}
