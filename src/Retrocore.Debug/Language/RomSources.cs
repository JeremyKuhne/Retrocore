// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using System.Collections.Concurrent;

namespace Retrocore.Debug.Language;

/// <summary>
///  The sources of the ROMs that an SDK folder's <c>retrocore.json</c> builds, for the language features.
/// </summary>
/// <remarks>
///  <para>
///   Such a folder has only the files it changes, so one alone may be a part of a source that only Retrocore's SDK has. It
///   is analyzed through the ROM's source that includes it, with the rest of its files from the SDK, as the ROM is built.
///   The analysis's root is a path in the folder that no file has, as a project's target's is (<see cref="ProjectSources"/>).
///  </para>
/// </remarks>
internal static class RomSources
{
    private static readonly ConcurrentDictionary<string, (string Folder, string Target, int Source)> s_roots = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets the root a file of an SDK folder is analyzed through.
    /// </summary>
    /// <param name="projectFile">The nearest <c>retrocore.json</c> above the file.</param>
    /// <param name="path">The file's full path.</param>
    /// <returns>The root, or null when none of the folder's ROMs is built from the file.</returns>
    internal static string? RootOf(string projectFile, string path)
    {
        string folder = Path.GetDirectoryName(projectFile) ?? "";
        foreach (RomTarget target in RomProject.In(folder)?.Targets ?? [])
        {
            for (int source = 0; source < target.Sources.Count; source++)
            {
                string first = RomSourceResolver.PathOf(folder, target.Sources[source].Path);
                if (RomSourceResolver.IsRefused(projectFile, first) || !Reaches(folder, first, path)) { continue; }
                string root = Path.Join(folder, $"{target.Project}.{target.Name}.{source}{ProjectSources.Extension}");
                s_roots[root] = (folder, target.Name, source);
                return root;
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the ROM, and the one of its sources, that a root is for.
    /// </summary>
    /// <param name="root">The root.</param>
    /// <returns>Both, or null for another kind of root, or when the folder no longer builds the ROM.</returns>
    internal static (RomTarget Target, RomSource Source)? Of(string root)
    {
        if (!s_roots.TryGetValue(root, out var named)) { return null; }
        RomTarget? target = RomProject.In(named.Folder)?.Targets.FirstOrDefault(each => each.Name == named.Target);
        return target is not null && named.Source < target.Sources.Count ? (target, target.Sources[named.Source]) : null;
    }

    // Whether a source is a file, or includes it.
    private static bool Reaches(string folder, string source, string path)
    {
        HashSet<string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        Stack<string> left = new([source]);
        while (left.TryPop(out string? next))
        {
            if (string.Equals(next, path, LaunchMedia.PathComparison)) { return true; }
            if (!seen.Add(next) || !SdkFiles.Exists(next)) { continue; }
            foreach ((int _, string file) in SourceIncludes.IncludeLines(next, SdkFiles.ReadAllLines(next)))
            {
                string chosen = RomSourceResolver.Chosen(folder, file);
                if (!RomSourceResolver.IsRefused(path, chosen)) { left.Push(chosen); }
            }
        }

        return false;
    }
}
