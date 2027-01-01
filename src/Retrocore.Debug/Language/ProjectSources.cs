// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using Retrocore.Hosting.Project;
using Retrocore.Hosting.Roms;
using System.Collections.Concurrent;

namespace Retrocore.Debug.Language;

/// <summary>
///  The editor's view of <c>retrocore.json</c> projects: which target a source is analyzed through, and the active
///  target the client chose.
/// </summary>
/// <remarks>
///  <para>
///   A source a project's target assembles is analyzed with the whole target, as <c>retrocore build</c> assembles it:
///   its platform folders, its sources, its SDK headers and its defines. The analysis's root is then a target root, a
///   path in the project's folder named <c>&lt;project&gt;.&lt;target&gt;.retrocore-target</c>, which no file has:
///   <see cref="Target"/> maps it back. A source in several targets is analyzed through the active target when that
///   assembles it, and otherwise through the first of the project's targets that does, in the order the file lists
///   them.
///  </para>
///  <para>
///   The client is to tell the server of a change to a project file by sending <c>retrocore/activeTarget</c> again,
///   or by a watched-files change for it; either analyzes the project's targets again. A project file is read again
///   when it changes on disk; each target's source list is kept for a second, so a
///   source added to a folder a pattern names is found soon after.
///  </para>
/// </remarks>
internal static class ProjectSources
{
    /// <summary>
    ///  The extension of a target root's name.
    /// </summary>
    internal const string Extension = ".retrocore-target";

    private static readonly TimeSpan s_sourcesLife = TimeSpan.FromSeconds(1);

    // Every folder below, skipping those that cannot be read, as SourceIncludes.Roots searches.
    private static readonly EnumerationOptions s_searchAll = new()
    {
        IgnoreInaccessible = true,
        RecurseSubdirectories = true
    };

    private static readonly ConcurrentDictionary<string, (DateTime Written, IReadOnlyList<RetrocoreProject>? Projects, string? Error)> s_projects =
        new(StringComparer.OrdinalIgnoreCase);

    private static readonly ConcurrentDictionary<string, (string File, string Target)> s_roots = new(StringComparer.OrdinalIgnoreCase);

    private static readonly ConcurrentDictionary<(string File, string Target), (long Read, HashSet<string> Files)> s_sources = new();

    private static volatile Tuple<string, string>? s_active;

    /// <summary>
    ///  Gets the active target: the project file, a project's own <c>retrocore.json</c>, and the target's name.
    /// </summary>
    internal static (string File, string Target)? Active => s_active is { } active ? (active.Item1, active.Item2) : null;

    /// <summary>
    ///  Sets the active target, which the client chose.
    /// </summary>
    /// <param name="project">A <c>retrocore.json</c> or its folder, or null to clear it.</param>
    /// <param name="target">
    ///  The target's name, or <c>project/target</c> for a project a root file lists; null clears it.
    /// </param>
    internal static void SetActive(string? project, string? target)
    {
        (string File, string Target)? active = null;
        if (project is not null && target is not null)
        {
            string file = Directory.Exists(project) ? Path.Join(project, RetrocoreProject.FileName) : project;
            file = Path.GetFullPath(file);
            string name = target;
            if (Projects(file) is { } projects)
            {
                foreach (RetrocoreProject candidate in projects)
                {
                    string prefix = candidate.Name + "/";
                    string own = target.StartsWith(prefix, StringComparison.Ordinal) ? target[prefix.Length..] : target;
                    if (candidate.Targets.Any(each => each.Name == own))
                    {
                        (file, name) = (candidate.File, own);
                        break;
                    }
                }
            }

            active = (file, name);
        }

        s_active = active is { } set ? Tuple.Create(set.File, set.Target) : null;
    }

    /// <summary>
    ///  Forgets the source lists of the targets of the projects in a folder, so the next lookup lists them again:
    ///  after a project file changed, or the files its patterns match.
    /// </summary>
    /// <param name="folder">The folder, with its separator at the end.</param>
    internal static void Forget(string folder)
    {
        foreach ((string File, string Target) key in s_sources.Keys)
        {
            if (key.File.StartsWith(folder, StringComparison.OrdinalIgnoreCase)) { s_sources.TryRemove(key, out _); }
        }
    }

    /// <summary>
    ///  Gets why a target root's project file cannot be read, or why the file gets its target wrong.
    /// </summary>
    /// <param name="root">The target root.</param>
    /// <returns>
    ///  The error, or the target's problem when the file reads but gets the target wrong; null when the target is
    ///  valid, the file no longer has it, or the path is not a target root.
    /// </returns>
    internal static string? ErrorOf(string root)
    {
        if (!s_roots.TryGetValue(root, out var named)) { return null; }
        IReadOnlyList<RetrocoreProject>? projects = Projects(named.File);
        if (s_projects.TryGetValue(named.File, out var known) && known.Error is { } error) { return error; }
        return projects?.FirstOrDefault(project => string.Equals(project.File, named.File, StringComparison.OrdinalIgnoreCase))
            ?.InvalidTargets.FirstOrDefault(target => target.Name == named.Target)?.Problem;
    }

    /// <summary>
    ///  Gets the project file a target root's target is in.
    /// </summary>
    /// <param name="root">The target root.</param>
    /// <returns>The project file, or null for a path that is not a target root.</returns>
    internal static string? FileOf(string root) => s_roots.TryGetValue(root, out var named) ? named.File : null;

    /// <summary>
    ///  Gets the target root a source is analyzed through.
    /// </summary>
    /// <param name="path">The source's full path.</param>
    /// <returns>The target root, or null when no project's target assembles it.</returns>
    internal static string? RootOf(string path)
    {
        if (path.EndsWith(Extension, StringComparison.OrdinalIgnoreCase)) { return path; }
        if (ProjectFileOf(path) is not { } file) { return null; }
        string full = Path.GetFullPath(path);
        if (RomSources.RootOf(file, full) is { } rom) { return rom; }
        if (Projects(file) is not { } projects) { return null; }
        (string File, string Target)? active = Active;
        ProjectTarget? first = null;
        foreach (RetrocoreProject project in projects)
        {
            foreach (ProjectTarget target in project.Targets)
            {
                if (!Assembles(target, full)) { continue; }
                if (active is { } chosen && string.Equals(chosen.File, project.File, StringComparison.OrdinalIgnoreCase) && chosen.Target == target.Name)
                {
                    return RootFor(target);
                }

                first ??= target;
            }
        }

        return first is null ? null : RootFor(first);
    }

    /// <summary>
    ///  Gets every target root of the projects in a folder and its subfolders, one for each target.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A target its file gets wrong has no root: the editor shows its problem only for a root it had while the
    ///   target was valid (<see cref="ErrorOf"/>), and <c>retrocore build</c> reports it.
    ///  </para>
    /// </remarks>
    /// <param name="folder">The folder.</param>
    /// <returns>The target roots.</returns>
    internal static List<string> RootsIn(string folder)
    {
        List<string> roots = [];
        foreach (string file in Directory.EnumerateFiles(folder, RetrocoreProject.FileName, s_searchAll))
        {
            // A root file's projects have their own files, found in their own folders.
            string full = Path.GetFullPath(file);
            foreach (RetrocoreProject project in (Projects(full) ?? []).Where(project => string.Equals(project.File, full, StringComparison.OrdinalIgnoreCase)))
            {
                roots.AddRange(project.Targets.Select(RootFor));
            }
        }

        return roots;
    }

    /// <summary>
    ///  Gets the target a target root names.
    /// </summary>
    /// <param name="root">The target root.</param>
    /// <returns>
    ///  The target, or null when the root names none, its project no longer has it, or its project gets it wrong
    ///  (<see cref="ErrorOf"/>).
    /// </returns>
    internal static ProjectTarget? Target(string root) =>
        root.EndsWith(Extension, StringComparison.OrdinalIgnoreCase) && s_roots.TryGetValue(root, out var named) ? Find(named) : null;

    /// <summary>
    ///  Gets the active target, or null when there is none or its project no longer has it.
    /// </summary>
    internal static ProjectTarget? ActiveTarget => Active is { } active ? Find(active) : null;

    private static ProjectTarget? Find((string File, string Target) named) =>
        Projects(named.File)?.FirstOrDefault(project => string.Equals(project.File, named.File, StringComparison.OrdinalIgnoreCase))
            ?.Targets.FirstOrDefault(target => target.Name == named.Target);

    /// <summary>
    ///  Gets the target root of a target.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The root's path, in the project's folder.</returns>
    internal static string RootFor(ProjectTarget target)
    {
        string root = Path.Join(target.Project.Directory, $"{target.Project.Name}.{target.Name}{Extension}");
        s_roots[root] = (target.Project.File, target.Name);
        return root;
    }

    /// <summary>
    ///  Gets whether a target root's target assembles a file, listing its sources afresh, as after the file was
    ///  created.
    /// </summary>
    /// <param name="root">The target root.</param>
    /// <param name="path">The file's full path.</param>
    /// <returns>Whether the target's sources include the file; false when the root names no target.</returns>
    internal static bool AssemblesAfresh(string root, string path)
    {
        if (Target(root) is not { } target) { return false; }
        s_sources.TryRemove((target.Project.File, target.Name), out _);
        return Assembles(target, Path.GetFullPath(path));
    }

    // Whether a target assembles a file: its platform folders' and sources' files, as the build lists them.
    private static bool Assembles(ProjectTarget target, string path)
    {
        (string File, string Target) key = (target.Project.File, target.Name);
        long now = Environment.TickCount64;
        if (!s_sources.TryGetValue(key, out var sources) || now - sources.Read > s_sourcesLife.TotalMilliseconds)
        {
            HashSet<string> files = [with(StringComparer.OrdinalIgnoreCase)];
            try
            {
                files.UnionWith(target.SourceFiles().Select(file => file.Path));
            }
            catch (Exception exception) when (exception is ProjectException or IOException or UnauthorizedAccessException)
            {
                // A target whose sources are missing still has the ones that exist analyzed alone.
            }

            s_sources[key] = sources = (now, files);
        }

        return sources.Files.Contains(path);
    }

    // The nearest retrocore.json at or above a file's folder.
    private static string? ProjectFileOf(string path)
    {
        for (string? folder = Path.GetDirectoryName(Path.GetFullPath(path)); folder is not null; folder = Path.GetDirectoryName(folder))
        {
            string file = Path.Join(folder, RetrocoreProject.FileName);
            if (File.Exists(file)) { return file; }
        }

        return null;
    }

    // A project file's projects, read again when it changes on disk; null when it cannot be read or has errors.
    private static IReadOnlyList<RetrocoreProject>? Projects(string file)
    {
        // Someone else's: its ordinary targets, whose sources can be anywhere, aren't analyzed.
        if (RomPackage.FolderOf(file) is not null) { return null; }
        DateTime written;
        try
        {
            written = File.GetLastWriteTimeUtc(file);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }

        // A project file that is gone is no project, and no error: its targets go with it.
        if (!File.Exists(file))
        {
            s_projects.TryRemove(file, out _);
            return null;
        }

        if (s_projects.TryGetValue(file, out var known) && known.Written == written) { return known.Projects; }
        IReadOnlyList<RetrocoreProject>? projects = null;
        string? error = null;
        try
        {
            projects = RetrocoreProject.LoadAll(file);
        }
        catch (Exception exception) when (exception is ProjectException or IOException or UnauthorizedAccessException or ArgumentException)
        {
            error = exception.Message;
        }

        s_projects[file] = (written, projects, error);
        return projects;
    }
}
