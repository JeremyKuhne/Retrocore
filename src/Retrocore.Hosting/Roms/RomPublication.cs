// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A ROM that an SDK folder builds, ready to be published: its bytes as they are now, the original it changes, and the
///  files of the folder that it is built from.
/// </summary>
internal sealed class RomPublication
{
    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };
    private readonly RomBuild _built;

    // The folder's files as they were built, so that what is shared is what the hash is of.
    private readonly Dictionary<string, byte[]> _files;

    private RomPublication(RomTarget target, RomBuild built, byte[] project, RomPatch? patch)
    {
        Target = target;
        _built = built;
        Patch = patch;
        _files = new(built.Files) { [ProjectFile] = project };
    }

    /// <summary>
    ///  Gets what builds it.
    /// </summary>
    internal RomTarget Target { get; }

    /// <summary>
    ///  Gets what it changes in the original, or null when none of the places has one.
    /// </summary>
    internal RomPatch? Patch { get; }

    /// <summary>
    ///  Gets how many bytes it changes.
    /// </summary>
    internal int Changed => Patch?.Changes.Sum(change => change.Bytes.Length) ?? 0;

    /// <summary>
    ///  Gets the files of the folder that it is built from.
    /// </summary>
    internal IEnumerable<string> Files => _built.Files.Keys;

    private string ProjectFile => Path.Join(Target.Folder, RomProject.FileName);

    /// <summary>
    ///  Gets why its sources can't be shared, or null when they can.
    /// </summary>
    internal string? SourceProblem => _built.Outside is { } outside ? $"{outside} is outside the folder, so the source can't be shared." : null;

    /// <summary>
    ///  Gets the version to offer: the first, or the one after the last.
    /// </summary>
    internal string NextVersion
    {
        get
        {
            if (Target.Version is not { } last) { return "1.0"; }
            int digits = last.Length - last.AsSpan().TrimEnd("0123456789").Length;
            return digits is > 0 and < 9
                ? $"{last[..^digits]}{(int.Parse(last.AsSpan(last.Length - digits), CultureInfo.InvariantCulture) + 1).ToString($"D{digits}", CultureInfo.InvariantCulture)}"
                : $"{last}.1";
        }
    }

    /// <summary>
    ///  Builds a ROM, and finds the original it is closest to.
    /// </summary>
    /// <param name="target">What builds it.</param>
    /// <param name="survey">What the places have.</param>
    /// <returns>The publication.</returns>
    /// <exception cref="InvalidDataException">It can't be built, or is the same as an original.</exception>
    internal static RomPublication Prepare(RomTarget target, RomSurvey survey)
    {
        // The folder's file may have changed since the places were looked through.
        string file = Path.Join(target.Folder, RomProject.FileName);
        byte[] text = File.ReadAllBytes(file);
        RomProject? project = RomProject.In(target.Folder);
        target = project?.Targets.FirstOrDefault(each => each.Name == target.Name)
            ?? throw new InvalidDataException(project?.Problem ?? $"{target.Folder} doesn't build {target.Name} any more.");

        RomBuild built = target.Build();
        if (RomCatalog.BuiltIn.Identify(RomKey.Of(built.Bytes), out _) is { } same)
        {
            throw new InvalidDataException($"{target.DisplayName} builds the same bytes as {same.Id}, so there is nothing to publish.");
        }

        RomPatch? closest = null;
        int fewest = int.MaxValue;
        foreach (RomEntry rom in RomCatalog.BuiltIn.Roms.Where(rom => rom.Key.Size == built.Bytes.Length && rom.Fits.Intersect(target.Fits).Any()))
        {
            foreach (RomFound found in survey.FoundIn(rom))
            {
                byte[] bytes = found.Read();
                if (RomKey.Of(bytes) != rom.Key) { continue; }
                int differ = bytes.Zip(built.Bytes).Count(pair => pair.First != pair.Second);
                if (differ < fewest) { (fewest, closest) = (differ, RomPatch.Between(rom, bytes, built.Bytes)); }
                break;
            }
        }

        return new(target, built, text, closest);
    }

    /// <summary>
    ///  Gets the id a version has in the library, which its file is named after.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>The id, such as <c>my-iie-fixes-1.0</c>.</returns>
    internal string IdOf(string version)
    {
        bool isOnly = RomProject.In(Target.Folder)?.Targets.Count == 1;
        return string.Concat($"{Target.Project}{(isOnly ? "" : $"-{Target.Name}")}-{version}".Select(letter => IsPlain(letter) ? letter : '-'));
    }

    /// <summary>
    ///  Gets why a version can't be used.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>The reason, or null when it can.</returns>
    internal static string? VersionProblem(string version) => version.Length == 0
        ? "Enter a version."
        : version.All(IsPlain) && char.IsAsciiLetterOrDigit(version[^1]) ? null : "A version has only letters, digits, points, hyphens and underscores, such as 1.0.";

    /// <summary>
    ///  Writes the published file, and the title, description, version and hash in the folder's <c>retrocore.json</c>.
    /// </summary>
    /// <param name="kind">What it is published as.</param>
    /// <param name="title">What the ROM is called.</param>
    /// <param name="version">Its version.</param>
    /// <param name="description">More about it, or null.</param>
    /// <param name="withSource">Whether a patch has the sources too.</param>
    /// <param name="path">The file to write.</param>
    /// <exception cref="InvalidDataException">It can't be published that way.</exception>
    /// <exception cref="IOException">A file can't be read or written.</exception>
    internal void Save(RomPublishKind kind, string title, string version, string? description, bool withSource, string path)
    {
        if (_files.FirstOrDefault(file => !File.Exists(file.Key) || !File.ReadAllBytes(file.Key).SequenceEqual(file.Value)).Key is { } changed)
        {
            throw new InvalidDataException($"{Path.GetFileName(changed)} has changed since this was opened. Cancel, and publish it again.");
        }

        string id = IdOf(version);
        RomKey key = RomKey.Of(_built.Bytes);
        JsonObject rom = new()
        {
            ["id"] = id,
            ["title"] = title,
            ["version"] = version,
            ["size"] = key.Size,
            ["sha256"] = key.Sha256,
            ["fits"] = Target.Fits.ToJsonArray(),
            ["names"] = new JsonArray($"{id}.rom"),
        };

        if (description is not null) { rom["description"] = description; }
        if (kind == RomPublishKind.Patch)
        {
            rom["patch"] = Patch?.ToJson() ?? throw new InvalidDataException("None of the places that are on has the original ROM, so there is no patch.");
        }

        bool hasSource = kind == RomPublishKind.Source || (kind == RomPublishKind.Patch && withSource);
        if (hasSource && SourceProblem is { } problem) { throw new InvalidDataException(problem); }

        // The folder's own file, with what was entered.
        string project = File.ReadAllText(ProjectFile);
        string[] at = ["targets", Target.Name];
        project = JsonText.Set(project, at, "title", title, after: "kind");

        // One that was cleared stays as an empty text, which is the same as none.
        bool isDescribed = description is not null || Target.Description is not null;
        if (isDescribed) { project = JsonText.Set(project, at, "description", description ?? "", after: "title"); }
        project = JsonText.Set(project, at, "version", version, after: isDescribed ? "description" : "title");
        project = JsonText.Set(project, at, "sha256", key.Sha256, after: "version");

        using MemoryStream written = new();
        using (ZipArchive zip = new(written, ZipArchiveMode.Create, leaveOpen: true))
        {
            JsonObject catalog = new() { ["roms"] = new JsonArray(rom) };
            Add(zip, RomSetFile.FileName, System.Text.Encoding.UTF8.GetBytes(catalog.ToJsonString(s_indented)));
            if (kind == RomPublishKind.Built) { Add(zip, $"{id}.rom", _built.Bytes); }
            if (hasSource)
            {
                Add(zip, RomProject.FileName, System.Text.Encoding.UTF8.GetBytes(OnlyThis(project)));
                foreach (string each in Files)
                {
                    string name = Path.GetRelativePath(Target.Folder, each).Replace(Path.DirectorySeparatorChar, '/');
                    Add(zip, name, _files[each]);
                }
            }
        }

        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(path)) ?? ".");
        AtomicFile.WriteAllBytes(path, written.ToArray());
        AtomicFile.WriteAllText(ProjectFile, project);
    }

    private static bool IsPlain(char letter) => char.IsAsciiLetterOrDigit(letter) || letter is '.' or '-' or '_';

    // The folder's other targets are left out, as their files are.
    private string OnlyThis(string project)
    {
        JsonObject json = JsonNode.Parse(project, documentOptions: RomProject.Json) as JsonObject ?? [];
        JsonNode? target = json.Object("targets")?[Target.Name]?.DeepClone();
        json["targets"] = new JsonObject { [Target.Name] = target };
        return json.ToJsonString(s_indented);
    }

    private static void Add(ZipArchive zip, string name, byte[] bytes)
    {
        using Stream stream = zip.CreateEntry(name, CompressionLevel.SmallestSize).Open();
        stream.Write(bytes);
    }
}
