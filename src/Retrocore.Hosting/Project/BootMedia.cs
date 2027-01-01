// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Project;

/// <summary>
///  The boot media and device dumps the SDK's environments use that are not SDK sources, as
///  <c>Sdk/1/boot-media.json</c> lists them, and where a launch finds them: by each file's hash, whatever its name.
/// </summary>
/// <remarks>
///  <para>
///   Each set is identified by the SHA-1 of each file, from its source where that gives one (MAME's sets do), else of
///   the file the source publishes (ProDOS 2.4.3's release gives only a SHA-256). The files are looked for in a
///   target's <c>bootImage</c> folder; where the environment takes a launch's ROM folder, in it and the set's folder
///   beside it; where the set has an environment variable, in the folder it names (such as <c>RETROCORE_PET_ROMS</c>);
///   and in <c>RETROCORE_CACHE</c> (by default <c>%USERPROFILE%\Retrocore</c>), each searched with its subfolders, a
///   linked file read as its target is and a linked folder left out, so no search loops. Only files of a set's sizes
///   are read. A set is found when every file is.
///  </para>
/// </remarks>
internal static class BootMedia
{
    /// <summary>
    ///  The catalog's file name, in the SDK's major version's folder.
    /// </summary>
    internal const string FileName = "boot-media.json";

    // Refuses an object that names a key twice, anywhere in the file, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    /// <summary>
    ///  Reads the catalog.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <param name="version">The SDK's major version.</param>
    /// <returns>The sets.</returns>
    /// <exception cref="ProjectException">The catalog cannot be read, or is malformed.</exception>
    internal static IReadOnlyList<BootMediaSet> Catalog(string sdk, string version = "1")
    {
        string file = Path.Join(sdk, version, FileName);
        try
        {
            JsonNode root = JsonNode.Parse(SdkFiles.ReadAllText(file), documentOptions: s_strict)
                ?? throw new JsonException("The catalog is empty.");

            List<BootMediaSet> sets = [];
            foreach (JsonNode? node in root["media"]?.AsArray() ?? [])
            {
                JsonObject set = node?.AsObject() ?? throw new JsonException("A set is null.");
                sets.Add(new(
                    Required(set, "id"),
                    Required(set, "title"),
                    Required(set, "for"),
                    Required(set, "source"),
                    set["variable"]?.GetValue<string>(),
                    Required(set, "folder"),
                    [.. (set["files"]?.AsArray() ?? []).Select(entry => new BootMediaFile(
                        Required(entry?.AsObject() ?? throw new JsonException("A file is null."), "name"),
                        entry["size"]?.GetValue<int>() ?? throw new JsonException("A file gives no size."),
                        Required(entry.AsObject(), "sha1").ToLowerInvariant(),
                        entry["start"]?.GetValue<int>()))]));
            }

            return sets;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or JsonException or InvalidOperationException or FormatException)
        {
            throw new ProjectException($"{file}: the SDK's catalog of boot media cannot be read: {exception.Message}");
        }

        static string Required(JsonObject json, string field) =>
            json[field]?.GetValue<string>() ?? throw new JsonException($"A set or file gives no '{field}'.");
    }

    /// <summary>
    ///  Finds a set by its id.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <param name="id">The set's id, such as <c>c4040</c>.</param>
    /// <returns>The set.</returns>
    /// <exception cref="ProjectException">The catalog cannot be read, or has no such set.</exception>
    internal static BootMediaSet Named(string sdk, string id) =>
        Catalog(sdk).FirstOrDefault(set => set.Id == id)
            ?? throw new ProjectException($"The SDK's catalog of boot media has no set '{id}'.");

    /// <summary>
    ///  Gets the folder <c>RETROCORE_CACHE</c> names, or its default, <c>%USERPROFILE%\Retrocore</c>
    ///  (<see cref="RetrocorePlaces.Cache"/>).
    /// </summary>
    internal static string CacheDirectory => RetrocorePlaces.Current.Cache;

    /// <summary>
    ///  Gets the folders a set's files are looked for in, in order: a target's <c>bootImage</c>, the launch's ROM
    ///  folder and the set's folder beside it, the folder the set's variable names, and the cache.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="bootImage">The target's <c>bootImage</c>, or null.</param>
    /// <param name="romDirectory">The launch's ROM folder, such as a PET's <c>romDirectory</c>, or null.</param>
    /// <returns>The folders, those that exist.</returns>
    internal static List<string> Roots(BootMediaSet set, string? bootImage, string? romDirectory = null)
    {
        List<string> roots = [];
        if (bootImage is not null) { roots.Add(bootImage); }
        if (!string.IsNullOrWhiteSpace(romDirectory))
        {
            // The machine's folder, and the set's folder beside it, as a MAME folder of sets has them.
            string full = Path.GetFullPath(romDirectory);
            roots.Add(full);
            if (Path.GetDirectoryName(full) is { } parent) { roots.Add(Path.Join(parent, set.Folder)); }
        }

        string? folder = set.Variable is { } variable ? Environment.GetEnvironmentVariable(variable) : null;
        if (!string.IsNullOrEmpty(folder)) { roots.Add(folder); }
        roots.Add(CacheDirectory);
        return [.. roots.Where(Directory.Exists).Distinct(StringComparer.OrdinalIgnoreCase)];
    }

    /// <summary>
    ///  Finds each of a set's files by its size and hash in folders and their subfolders.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="roots">The folders, searched in order.</param>
    /// <returns>Each file's path, by its catalog name, or null when one is not found.</returns>
    internal static Dictionary<string, string>? Find(BootMediaSet set, IEnumerable<string> roots)
    {
        HashSet<long> sizes = [.. set.Files.Select(file => (long)file.Size)];
        Dictionary<string, string> found = [];
        foreach (string root in roots)
        {
            foreach (FileInfo file in Files(root))
            {
                byte[] bytes;
                try
                {
                    // A linked file's size is its target's, as its bytes are; a broken link is passed over.
                    FileInfo target = file.Attributes.HasFlag(FileAttributes.ReparsePoint)
                        ? file.ResolveLinkTarget(returnFinalTarget: true) as FileInfo ?? file
                        : file;

                    if (!target.Exists || !sizes.Contains(target.Length)) { continue; }
                    bytes = File.ReadAllBytes(file.FullName);
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    continue;
                }

                foreach (IGrouping<int, BootMediaFile> part in set.Files.Where(wanted => wanted.Size == bytes.Length).GroupBy(wanted => wanted.Start ?? wanted.Size))
                {
                    string hash = Convert.ToHexStringLower(SHA1.HashData(bytes.AsSpan(0, part.Key)));
                    if (part.FirstOrDefault(wanted => wanted.Sha1 == hash) is { } match)
                    {
                        found.TryAdd(match.Name, file.FullName);
                    }
                }

                if (found.Count == set.Files.Count) { return found; }
            }
        }

        return null;
    }

    /// <summary>
    ///  Finds the first of several sets of one file that is there, such as the versions of a system's disk: one in the
    ///  target's <c>bootImage</c>, if any is, and otherwise one in the other folders.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <param name="ids">The sets' ids, in the order they are wanted.</param>
    /// <param name="bootImage">The target's <c>bootImage</c>, or null.</param>
    /// <returns>The file's path, or null when none is found.</returns>
    /// <exception cref="ProjectException">The catalog cannot be read, or has no such set.</exception>
    internal static string? FindFirst(string sdk, IReadOnlyList<string> ids, string? bootImage)
    {
        // Any of them in the folder the project names, before one that is somewhere else.
        BootMediaSet[] sets = [.. ids.Select(id => Named(sdk, id))];
        return (Directory.Exists(bootImage) ? FirstIn(_ => [bootImage]) : null) ?? FirstIn(set => Roots(set, bootImage: null));

        string? FirstIn(Func<BootMediaSet, List<string>> roots) =>
            sets.Select(set => Find(set, roots(set))?.Values.Single()).FirstOrDefault(found => found is not null);
    }

    /// <summary>
    ///  Says that none of several sets of one file was found: all about the first, and the others' titles.
    /// </summary>
    /// <param name="sdk">The SDK's root.</param>
    /// <param name="ids">The sets' ids, in the order they are wanted.</param>
    /// <param name="bootImage">The target's <c>bootImage</c>, or null.</param>
    /// <returns>The text, which ends a sentence.</returns>
    /// <exception cref="ProjectException">The catalog cannot be read, or has no such set.</exception>
    internal static string MissingFirst(string sdk, IReadOnlyList<string> ids, string? bootImage)
    {
        BootMediaSet first = Named(sdk, ids[0]);
        string missing = Missing(first, Roots(first, bootImage));
        return ids.Count == 1
            ? missing
            : $"{missing}; or instead, {string.Join(", or ", ids.Skip(1).Select(id => Named(sdk, id).Title))}";
    }

    // A folder's files and its subfolders', a linked file among them, but not a linked folder's, so no search loops.
    private static IEnumerable<FileInfo> Files(string root)
    {
        EnumerationOptions options = new() { IgnoreInaccessible = true, AttributesToSkip = 0 };
        Stack<DirectoryInfo> folders = new([new DirectoryInfo(root)]);
        while (folders.TryPop(out DirectoryInfo? folder))
        {
            foreach (FileInfo file in folder.EnumerateFiles("*", options)) { yield return file; }
            foreach (DirectoryInfo child in folder.EnumerateDirectories("*", options))
            {
                if (!child.Attributes.HasFlag(FileAttributes.ReparsePoint)) { folders.Push(child); }
            }
        }
    }

    /// <summary>
    ///  Copies a set's files, found by hash, to a folder under their catalog names, as a launch that loads them by name
    ///  takes them.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="found">Each file's path, by its catalog name.</param>
    /// <param name="destination">The folder to put the set's folder in.</param>
    /// <returns>The set's folder there.</returns>
    /// <exception cref="IOException">A file cannot be copied.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be copied.</exception>
    internal static string Gather(BootMediaSet set, IReadOnlyDictionary<string, string> found, string destination)
    {
        string folder = Path.Join(destination, set.Folder);
        Directory.CreateDirectory(folder);
        foreach ((string name, string path) in found)
        {
            // A later launch may find the copy an earlier one made, which is already in place.
            string copy = Path.Join(folder, name);
            if (!ProjectGlob.FileNames.Equals(Path.GetFullPath(path), Path.GetFullPath(copy)))
            {
                File.Copy(path, copy, overwrite: true);
            }
        }

        return folder;
    }

    /// <summary>
    ///  Says that a set was not found: what it is, its files, where they were looked for and where to put them.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="roots">The folders searched.</param>
    /// <returns>The text, which ends a sentence.</returns>
    internal static string Missing(BootMediaSet set, IReadOnlyList<string> roots)
    {
        string files = string.Join(", ", set.Files.Select(file => $"{file.Name} (SHA-1 {(file.Start is { } start ? $"of its first {start} bytes " : "")}{file.Sha1})"));
        string searched = roots.Count == 0 ? "any folder, as no folder to look in exists" : string.Join(", ", roots);
        string variable = set.Variable is { } name ? $", or the folder {name} names" : "";
        // A set of one file, such as a system's disk, is named as one thing.
        (string were, string their, string hashes, string they, string them) = set.Files.Count == 1
            ? ("was", "its", "hash", "It is", "it")
            : ("were", "their", "hashes", "They are", "them");

        return string.Create(
            CultureInfo.InvariantCulture,
            $"{set.Title}, for {set.For}, {were} not found by {their} {hashes} in {searched}. {they} {set.Source}: {files}. Put {them} in {CacheDirectory}{variable}, or name {their} folder with the target's 'bootImage'");
    }
}
