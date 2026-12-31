// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Documentation;
using Retrocore.Hosting;

namespace Retrocore.Debug.Language;

/// <summary>
///  The SDK's ROM sources, each assembled and its documentation parsed, for links to other modules and
///  workspace-wide search.
/// </summary>
/// <remarks>
///  <para>
///   The SDK's sources are read from disk, never from open documents, so one index serves every workspace in the
///   process; it is built once for each ROM directory unless that fails, on a thread of its own, as it takes seconds
///   and would otherwise hold a thread pool thread that a request or an analysis needs. A source changed on disk after it is
///   indexed is not read again until the process restarts.
///  </para>
///  <para>
///   An unreadable source is left out. Any other failure fails the whole index, because otherwise every link to the
///   missing modules would be reported as broken. A workspace given a failed index leaves the documentation checks
///   off, though it still searches what was indexed. A workspace created later builds the index again; the language
///   server has one workspace, so for it that takes a restart.
///  </para>
/// </remarks>
internal sealed class SdkIndex
{
    private static readonly ConcurrentDictionary<string, Lazy<SdkIndex>> s_indexes = new(StringComparer.Ordinal);

    private readonly List<SourceAnalysis> _analyses = [];
    private volatile SourceAnalysis[] _snapshot = [];
    private volatile DocumentationNames? _knownNames;
    private SdkNameDiagnostics? _nameDiagnostics;

    private SdkIndex(string roms) => Completion = Task.Factory.StartNew(
        () => Build(roms),
        CancellationToken.None,
        TaskCreationOptions.LongRunning,
        TaskScheduler.Default);

    /// <summary>
    ///  Gets a task that completes once every source is indexed, or faults when the index failed.
    /// </summary>
    internal Task Completion { get; }

    /// <summary>
    ///  Gets the SDK name index once it covers the entire snapshot.
    /// </summary>
    internal DocumentationNames? KnownNames => _knownNames;

    /// <summary>
    ///  Gets the diagnostics data after indexing completes.
    /// </summary>
    internal SdkNameDiagnostics NameDiagnostics =>
        _nameDiagnostics ?? throw new InvalidOperationException("The SDK index is not complete.");

    /// <summary>
    ///  Gets the index of a ROM directory, starting to build it on first use, or again after it failed.
    /// </summary>
    /// <param name="roms">The SDK's ROM source directory.</param>
    /// <returns>The index.</returns>
    internal static SdkIndex For(string roms)
    {
        Lazy<SdkIndex> entry = s_indexes.GetOrAdd(roms, Start);
        if (entry.Value.Completion.IsFaulted)
        {
            // Only the failed entry is replaced, so workspaces asking at once share one new build.
            s_indexes.TryRemove(KeyValuePair.Create(roms, entry));
            entry = s_indexes.GetOrAdd(roms, Start);
        }

        return entry.Value;

        static Lazy<SdkIndex> Start(string directory) => new(() => new(directory));
    }

    /// <summary>
    ///  Gets the sources indexed so far.
    /// </summary>
    /// <returns>Their analyses; callers must not mutate the returned snapshot array.</returns>
    internal SourceAnalysis[] Analyses() => _snapshot;

    /// <summary>
    ///  Indexes one of the SDK's root sources, from disk: its assembly, and its documentation parsed.
    /// </summary>
    /// <param name="root">The root's full path.</param>
    /// <param name="files">
    ///  The files read so far, shared by the roots of one build, as they include the same files.
    /// </param>
    /// <returns>The analysis.</returns>
    internal static SourceAnalysis Index(string root, SourceFileCache files)
    {
        SourceAnalysis analysis = SourceAnalysis.Assemble(root, _ => null, files);

        analysis.KeepSdkLookupData();
        return analysis;
    }

    /// <summary>
    ///  Gets the roots to index: the SDK's, with the user's own in place of the same ones or of their symbol files.
    /// </summary>
    /// <param name="roms">The SDK's ROM source directory.</param>
    /// <returns>The roots, in one order on every PC, as a link to a name of several is to the first.</returns>
    internal static IEnumerable<string> Roots(string roms)
    {
        List<string> roots = Directory.Exists(roms) ? SourceIncludes.Roots(roms) : [];
        string users = Path.GetFullPath(Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, roms)));
        if (SdkFiles.IsUsers(users) && Directory.Exists(users))
        {
            foreach (string own in SourceIncludes.Roots(users))
            {
                string path = Path.GetFullPath(Path.Join(roms, Path.GetRelativePath(users, own)));
                int replaced = roots.RemoveAll(root => string.Equals(root, path, StringComparison.OrdinalIgnoreCase)
                    || SourceIncludes.StandsFor(root, path));

                if (replaced != 0) { roots.Add(own); }
            }
        }

        return roots.Order(StringComparer.OrdinalIgnoreCase);
    }

    private void Build(string roms)
    {
        IEnumerable<string> roots = Roots(roms);

        // Model3.asm includes Level II, but SDK headers link to the Model I ROM under its own module name.
        string level2 = Path.Join(roms, "Trs80", "Level2.asm");
        if (File.Exists(level2)) { roots = roots.Append(level2).Distinct(StringComparer.OrdinalIgnoreCase); }

        SourceFileCache files = new();
        foreach (string root in roots)
        {
            try
            {
                SourceAnalysis analysis = Index(root, files);
                lock (_analyses)
                {
                    _analyses.Add(analysis);
                    _snapshot = [.. _analyses];
                }
            }
            catch (IOException exception)
            {
                // An unreadable SDK file leaves its module out of search and of other modules' links.
                Console.Error.WriteLine($"The SDK source {root} could not be read: {exception.Message}");
            }
        }

        _knownNames = new(_snapshot.Select(source => source.Documentation));
        _nameDiagnostics = new(_snapshot);
    }
}
