// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Project;
using Retrocore.Hosting;
using System.Collections.Concurrent;

namespace Retrocore.Debug.Language;

/// <summary>
///  The open documents and the assemblies they belong to.
/// </summary>
/// <remarks>
///  <para>
///   Each file is assembled as a root unless a root already assembled includes it (or, for a MACRO-10 base,
///   an overlay names it), in which case the root is assembled instead. Open documents override disk for every
///   include.
///  </para>
/// </remarks>
internal sealed partial class LanguageWorkspace
{
    private static readonly TimeSpan s_settle = TimeSpan.FromMilliseconds(250);

    private readonly ILanguageClient _server;
    private readonly ConcurrentDictionary<string, (string Text, string[] Lines)> _open = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, SourceAnalysis> _analyses = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, SourceAnalysis> _lastGood = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, string> _owners = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, CancellationTokenSource> _pending = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, HashSet<string>> _published = new(StringComparer.OrdinalIgnoreCase);

    // Each root's diagnostics from its last static analyses, by file, which its next publish carries until they run.
    private readonly ConcurrentDictionary<string, (Dictionary<string, List<Diagnostic>> Found, Dictionary<string, int> Lines)> _analysisPublished =
        new(StringComparer.OrdinalIgnoreCase);
    private readonly Lazy<(SdkIndex Index, Task Completion)> _sdk;
    private volatile (string Folder, HashSet<string> Words)[] _unlinkedWords = [];
    private volatile IReadOnlyCollection<string> _enabledRules = [];

    // Set once the SDK's ROM sources are indexed; links to other modules resolve only after that.
    private volatile bool _sdkIndexed;

    // Each root's latest scheduled analysis, from when it is scheduled until it ends: stored, failed, skipped, or
    // replaced by a newer one, which then takes its place.
    private readonly ConcurrentDictionary<string, CancellationTokenSource> _inFlight = new(StringComparer.OrdinalIgnoreCase);
    private readonly Lock _scheduling = new();

    // The roots with something new to assemble that no stored analysis has yet, from when it is scheduled until an analysis is
    // stored or the latest attempt ends. Used under _scheduling.
    private readonly HashSet<string> _outdated = [with(StringComparer.OrdinalIgnoreCase)];

    // Requests waiting on a root, released each time an analysis of it is stored and when its latest attempt ends.
    private readonly ConcurrentDictionary<string, TaskCompletionSource> _assembled = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Creates the workspace. Its first assembly analysis or SDK lookup starts indexing the SDK's ROM sources.
    /// </summary>
    /// <param name="server">The connection, for publishing diagnostics.</param>
    public LanguageWorkspace(ILanguageClient server)
    {
        _server = server;
        _sdk = new(AttachSdkIndex);
    }

    private (SdkIndex Index, Task Completion) AttachSdkIndex()
    {
        SdkIndex index = SdkIndex.For(SdkModules.RomDirectory);
        // A failed index leaves the documentation checks off, because missing modules would make every link to them
        // look broken. The failure is reported here, so it is observed.
        Task completion = index.Completion.ContinueWith(
            indexing =>
            {
                if (indexing.Exception is { } failure)
                {
                    Console.Error.WriteLine($"The SDK's ROM sources could not be indexed: {failure.GetBaseException()}");
                    return;
                }

                SdkIndexed();
            },
            CancellationToken.None,
            TaskContinuationOptions.None,
            TaskScheduler.Default);

        return (index, completion);
    }

    /// <summary>
    ///  Gets whether the SDK's ROM sources have finished indexing.
    /// </summary>
    internal bool IsSdkIndexed => _sdkIndexed;

    /// <summary>
    ///  Gets whether the workspace has needed the SDK index yet.
    /// </summary>
    internal bool HasStartedSdkIndexing => _sdk.IsValueCreated;

    /// <summary>
    ///  Starts SDK indexing if needed, without waiting for any modules to be available.
    /// </summary>
    /// <returns>A task that completes after indexing and rescheduling any pre-index analyses.</returns>
    internal Task StartSdkIndexing() => _sdk.Value.Completion;

    /// <summary>
    ///  Gets the text of an open document.
    /// </summary>
    /// <param name="path">The full path.</param>
    /// <returns>The text, or null when it is not open.</returns>
    internal string? OpenText(string path) => _open.TryGetValue(path, out (string Text, string[] Lines) entry) ? entry.Text : null;

    /// <summary>
    ///  Records a document's text and schedules its assembly.
    /// </summary>
    /// <param name="path">The full path.</param>
    /// <param name="text">The text.</param>
    internal void Update(string path, string text)
    {
        string[] lines = SourceText.Lines(text);
        if (Path.GetFileName(path).Equals("Bibliography.md", StringComparison.OrdinalIgnoreCase))
        {
            ClearBibliographyCache();
        }

        // The text changes and its root is marked outdated together, so that IsCurrent never sees the new text with the old
        // analysis as current.
        lock (_scheduling)
        {
            _open[path] = (text, lines);
            if (Path.GetExtension(path).Equals(".cfg", StringComparison.OrdinalIgnoreCase))
            {
                ConfigurationChanged(path);
                return;
            }

            _ = StartSdkIndexing();
            Schedule(RootOf(path));
        }
    }

    /// <summary>
    ///  Forgets a closed document; disk is used for it from now on.
    /// </summary>
    /// <param name="path">The full path.</param>
    internal void Close(string path)
    {
        if (Path.GetFileName(path).Equals("Bibliography.md", StringComparison.OrdinalIgnoreCase))
        {
            ClearBibliographyCache();
        }

        lock (_scheduling)
        {
            _open.TryRemove(path, out _);

            // A root with no open document left keeps no analyses for the next edit, which a new open makes afresh,
            // nor their last findings to carry, as the files may change on disk while closed.
            string closed = RootOf(path);
            if (!_open.Keys.Any(open => string.Equals(RootOf(open), closed, StringComparison.OrdinalIgnoreCase)))
            {
                _lints.TryRemove(closed, out _);
                _analysisPublished.TryRemove(closed, out _);
            }

            if (Path.GetExtension(path).Equals(".cfg", StringComparison.OrdinalIgnoreCase))
            {
                ConfigurationChanged(path);
                return;
            }

            Schedule(RootOf(path));
        }
    }

    /// <summary>
    ///  Reanalyzes roots that use a changed companion configuration, or a project's targets when its
    ///  <c>retrocore.json</c> changed.
    /// </summary>
    /// <param name="path">The configuration's full path.</param>
    internal void ConfigurationChanged(string path)
    {
        if (Path.GetFileName(path).Equals(Project.RetrocoreProject.FileName, StringComparison.OrdinalIgnoreCase))
        {
            ProjectChanged(path);
            return;
        }

        foreach (string root in _analyses.Keys.Concat(_pending.Keys).Distinct(StringComparer.OrdinalIgnoreCase))
        {
            string? configuration = root.EndsWith(ProjectSources.Extension, StringComparison.OrdinalIgnoreCase)
                ? ProjectSources.Target(root)?.LinkerConfiguration
                : Path.ChangeExtension(root, ".cfg");

            if (string.Equals(configuration, path, StringComparison.OrdinalIgnoreCase)) { Schedule(root); }
        }
    }

    /// <summary>
    ///  Reanalyzes the roots that read a file changed on disk, such as an include several roots share that no editor
    ///  has open; an open file's text is the editor's, so its changes on disk change nothing.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A root is analyzed again when its latest analysis, or the last one that assembled, read the file. So is any
    ///   root whose analysis is scheduled or running, as which files it reads is not known until it ends, and, when the
    ///   file is new, a root whose latest analysis failed, as one may for the include that was missing, and a project
    ///   target whose sources now include it. The SDK's ROM sources are indexed once and never change while the server
    ///   runs.
    ///  </para>
    /// </remarks>
    /// <param name="path">The file's full path.</param>
    /// <param name="created">Whether the file was created, rather than changed or deleted.</param>
    internal void SourceChanged(string path, bool created)
    {
        if (Path.GetFileName(path).Equals(".git", StringComparison.OrdinalIgnoreCase))
        {
            ClearRepositoryRootCache();
        }

        if (Path.GetFileName(path).Equals("Bibliography.md", StringComparison.OrdinalIgnoreCase))
        {
            ClearBibliographyCache();
            lock (_scheduling)
            {
                foreach (string root in _analyses.Keys.Concat(_inFlight.Keys).Distinct(LibraryFile.PathComparer))
                {
                    Schedule(root, isOutdated: false);
                }
            }

            return;
        }

        bool source = SourceIncludes.IsAssemblySource(path);

        // Listing a target's sources walks the disk, so it is done before taking the lock, which edits wait on.
        List<string> roots = created && source && !_open.ContainsKey(path)
            ? [.. _analyses.Keys.Where(root => ProjectSources.AssemblesAfresh(root, path))]
            : [];

        lock (_scheduling)
        {
            if (_open.ContainsKey(path)) { return; }

            // A target its project dropped since is not analyzed again.
            roots.RemoveAll(root => !_analyses.ContainsKey(root));
            foreach ((string root, SourceAnalysis latest) in _analyses)
            {
                if (latest.Members.Contains(path)
                    || (_lastGood.TryGetValue(root, out SourceAnalysis? good) && good.Members.Contains(path))
                    || (created && source && !latest.Result.Success))
                {
                    roots.Add(root);
                }
            }

            if (source) { roots.AddRange(_inFlight.Keys); }
            foreach (string root in roots.Distinct(StringComparer.OrdinalIgnoreCase)) { Schedule(root); }
        }
    }

    /// <summary>
    ///  Analyzes a project's targets and open sources again, each source through the target it now belongs to, after
    ///  its file or its active target changed. Its targets' analyses are forgotten and their diagnostics cleared
    ///  first, since a source may now be analyzed through another target.
    /// </summary>
    /// <param name="projectFile">The project's <c>retrocore.json</c>.</param>
    internal void ProjectChanged(string projectFile)
    {
        string folder = (Path.GetDirectoryName(Path.GetFullPath(projectFile)) ?? "") + Path.DirectorySeparatorChar;
        bool InProject(string path) => path.StartsWith(folder, StringComparison.OrdinalIgnoreCase);
        bool IsTarget(string root) => root.EndsWith(ProjectSources.Extension, StringComparison.OrdinalIgnoreCase) && InProject(root);

        ProjectSources.Forget(folder);
        List<string> releasedHeaders = [];
        foreach ((string path, string root) in _owners)
        {
            if ((IsTarget(root) || InProject(path))
                && _owners.TryRemove(KeyValuePair.Create(path, root))
                && SdkHeaderMarker(path) is not null)
            {
                releasedHeaders.Add(path);
            }
        }

        List<string> dropped = [.. _analyses.Keys.Concat(_pending.Keys).Where(IsTarget).Distinct(StringComparer.OrdinalIgnoreCase)];
        foreach (string root in dropped)
        {
            _analyses.TryRemove(root, out _);
            _lastGood.TryRemove(root, out _);
            _lints.TryRemove(root, out _);
            _analysisPublished.TryRemove(root, out _);
            if (!_published.TryRemove(root, out HashSet<string>? published)) { continue; }
            lock (published)
            {
                foreach (string path in published)
                {
                    _server.PublishDiagnostics(DocumentUri.FromFileSystemPath(path), []);
                }
            }
        }

        // Every target analyzed before is analyzed again, for workspace search, as is each open source's, which may be
        // another target now; scheduling a root again cancels an attempt still running. A target the project no longer
        // has is gone, with its diagnostics, rather than analyzed into an error; while the project file cannot be read,
        // as in the middle of an edit, its targets are kept, showing why.
        List<string> roots =
        [
            .. dropped.Where(root => ProjectSources.Target(root) is not null || ProjectSources.ErrorOf(root) is not null || RomSources.Of(root) is not null),
            .. _open.Keys.Where(InProject).Select(RootOf)
        ];

        foreach (string root in roots.Distinct(StringComparer.OrdinalIgnoreCase))
        {
            Schedule(root);
        }

        // A dropped target still waiting or running is not stored or published after all.
        lock (_scheduling)
        {
            foreach (string root in dropped.Except(roots, StringComparer.OrdinalIgnoreCase))
            {
                if (_pending.TryRemove(root, out CancellationTokenSource? waiting)) { waiting.Cancel(); }
            }

            foreach (string header in releasedHeaders) { RecheckReleasedHeader(header); }
        }
    }

    /// <summary>
    ///  Gets the lines of a file that its analysis's conditional assembly left out, for the editor to dim.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <param name="cancellation">Cancels the wait for its analysis.</param>
    /// <returns>
    ///  The runs of lines left out, or null when no project target's analysis opened the file, so nothing says which
    ///  lines its build leaves out, as for <see cref="InactiveHints"/>.
    /// </returns>
    internal async Task<IReadOnlyList<AssemblyLineRange>?> InactiveLinesAsync(string path, CancellationToken cancellation)
    {
        await AnalysisOfAsync(path, cancellation).ConfigureAwait(continueOnCapturedContext: false);

        // The latest analysis, as its hints are the ones published, of the root the file belongs to after the wait.
        if (!_analyses.TryGetValue(RootOf(path), out SourceAnalysis? latest)
            || !latest.IsTarget
            || latest.Result.SkippedLines is not { } skipped)
        {
            return null;
        }

        return skipped.Skipped.TryGetValue(path, out IReadOnlyList<AssemblyLineRange>? lines) ? lines : null;
    }

    /// <summary>
    ///  Updates the configured prose words and rechecks the open sources.
    /// </summary>
    /// <param name="common">User and workspace words.</param>
    /// <param name="folders">Words for each workspace folder, including its user and workspace words.</param>
    internal void SetUnlinkedWords(HashSet<string> common, IReadOnlyList<(string Folder, HashSet<string> Words)> folders)
    {
        _unlinkedWords = [("", common), .. folders];
        foreach (string root in _analyses.Keys.Concat(_pending.Keys).Distinct(StringComparer.OrdinalIgnoreCase))
        {
            Schedule(root, isOutdated: false);
        }
    }

    /// <summary>
    ///  Updates the opt-in and style lint rules the user turned on and rechecks the open sources.
    /// </summary>
    /// <param name="rules">The rules' IDs.</param>
    internal void SetEnabledRules(IReadOnlyCollection<string> rules)
    {
        if (rules.ToHashSet(StringComparer.Ordinal).SetEquals(_enabledRules)) { return; }
        _enabledRules = rules;
        foreach (string root in _analyses.Keys.Concat(_pending.Keys).Distinct(StringComparer.OrdinalIgnoreCase))
        {
            Schedule(root, isOutdated: false);
        }
    }

    private bool IgnoreUnlinkedName(string path, string name)
    {
        (string Folder, HashSet<string> Words)[] words = _unlinkedWords;
        string full = Path.GetFullPath(path);
        (string Folder, HashSet<string> Words)? closest = null;
        foreach ((string folder, HashSet<string> entries) in words)
        {
            string prefix = Path.EndsInDirectorySeparator(folder) ? folder : folder + Path.DirectorySeparatorChar;
            if ((folder.Length == 0
                    || full.Equals(folder, LaunchMedia.PathComparison)
                    || full.StartsWith(prefix, LaunchMedia.PathComparison))
                && (closest is null || folder.Length > closest.Value.Folder.Length))
            {
                closest = (folder, entries);
            }
        }

        return closest?.Words.Contains(name) == true;
    }

    /// <summary>
    ///  Gets the analysis a file belongs to, preferring one whose definitions are complete.
    /// </summary>
    /// <param name="path">The full path.</param>
    /// <returns>The analysis, or null before the first assembly finishes.</returns>
    internal SourceAnalysis? AnalysisOf(string path)
    {
        string root = RootOf(path);
        _analyses.TryGetValue(root, out SourceAnalysis? latest);
        if (latest is { Result.Success: true }) { return latest; }
        return _lastGood.TryGetValue(root, out SourceAnalysis? good) ? good : latest;
    }

    /// <summary>
    ///  Gets whether an analysis is of a file's root as it is now: the latest, with nothing newer to assemble,
    ///  and assembled from the text each of its open files has now, which an edit to a file another root owns (an
    ///  include several roots share) changes without scheduling this one.
    /// </summary>
    /// <param name="analysis">The analysis, as <see cref="AnalysisOf"/> gave it.</param>
    /// <param name="path">The full path.</param>
    /// <returns>Whether no edit since has yet to be analyzed.</returns>
    internal bool IsCurrent(SourceAnalysis analysis, string path)
    {
        string root = RootOf(path);
        lock (_scheduling)
        {
            if (_outdated.Contains(root)
                || !_analyses.TryGetValue(root, out SourceAnalysis? latest)
                || !ReferenceEquals(latest, analysis))
            {
                return false;
            }

            foreach (string member in analysis.Members)
            {
                if (_open.TryGetValue(member, out (string Text, string[] Lines) entry)
                    && !analysis.LinesOf(member).AsSpan().SequenceEqual(entry.Lines))
                {
                    return false;
                }
            }

            return true;
        }
    }

    /// <summary>
    ///  Gets the analysis a file belongs to, waiting for its first assembly when it has none yet.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   For requests whose empty answer a client keeps, such as VS Code's outline: it asks for a document's
    ///   symbols as the document opens, and asks again only when the document changes.
    ///  </para>
    ///  <para>
    ///   The wait has no fixed limit: a large root, such as AppleSoft's, takes seconds on a slow or busy machine, and
    ///   an answer given up early stays empty though the analysis goes on. It lasts while an analysis of the root is
    ///   scheduled or running, and ends when one is stored or the latest attempt ends without one, as when it fails
    ///   or the file is gone; with nothing scheduled, it answers at once.
    ///  </para>
    /// </remarks>
    /// <param name="path">The full path.</param>
    /// <param name="cancellation">Cancels the wait.</param>
    /// <returns>The analysis, or null when the file has none and none is coming.</returns>
    internal async Task<SourceAnalysis?> AnalysisOfAsync(string path, CancellationToken cancellation)
    {
        string root = RootOf(path);
        while (true)
        {
            if (AnalysisOf(path) is { } analysis) { return analysis; }
            TaskCompletionSource released = Released(root);

            // The assembly may have finished between the first look and registering the wait.
            if (AnalysisOf(path) is { } finished) { return finished; }
            if (!_inFlight.ContainsKey(root)) { return null; }
            await released.Task.WaitAsync(cancellation).ConfigureAwait(continueOnCapturedContext: false);
        }
    }

    /// <summary>
    ///  Waits until no analysis of a file's root is scheduled or running: every edit made so far is analyzed, or its
    ///  attempt has ended.
    /// </summary>
    /// <param name="path">The full path.</param>
    /// <param name="cancellation">Cancels the wait.</param>
    /// <returns>A task that completes when the root is idle.</returns>
    internal Task IdleAsync(string path, CancellationToken cancellation) => IdleRootAsync(RootOf(path), cancellation);

    /// <summary>
    ///  Waits for the given root's attempt, even if another root has since taken ownership of its file.
    /// </summary>
    /// <param name="root">The scheduled root's full path.</param>
    /// <param name="cancellation">Cancels the wait.</param>
    /// <returns>A task that completes when the root is idle.</returns>
    internal async Task IdleRootAsync(string root, CancellationToken cancellation)
    {
        while (true)
        {
            TaskCompletionSource released = Released(root);
            if (!_inFlight.ContainsKey(root)) { return; }
            await released.Task.WaitAsync(cancellation).ConfigureAwait(continueOnCapturedContext: false);
        }
    }

    // The task Release completes next for a root. A waiter takes it before checking whether an attempt is in flight,
    // and an attempt leaves _inFlight before it releases, so a waiter that saw one in flight is released.
    private TaskCompletionSource Released(string root) =>
        _assembled.GetOrAdd(root, _ => new(TaskCreationOptions.RunContinuationsAsynchronously));

    /// <summary>
    ///  Gets every analysis, including the SDK's ROM sources, for workspace-wide search.
    /// </summary>
    /// <returns>The analyses.</returns>
    internal IEnumerable<SourceAnalysis> AllAnalyses() => [.. _analyses.Values, .. SdkAnalyses()];

    /// <summary>
    ///  Gets the analyses of the SDK's ROM sources.
    /// </summary>
    /// <returns>The analyses.</returns>
    internal IEnumerable<SourceAnalysis> SdkAnalyses() => _sdk.Value.Index.Analyses();

    /// <summary>
    ///  Gets a file's lines: the open text, or disk.
    /// </summary>
    /// <param name="path">The full path.</param>
    /// <returns>The lines.</returns>
    internal string[] LinesOf(string path) =>
        _open.TryGetValue(path, out (string Text, string[] Lines) entry)
            ? entry.Lines
            : SourceText.Lines(File.Exists(path) ? File.ReadAllText(path) : "");

    private string RootOf(string path)
    {
        // A project's source goes by the target the project prefers now, which a new file in a pattern or a file the
        // target no longer lists can change without an analysis; files a source includes go by the last that did.
        if (ProjectSources.RootOf(path) is { } target) { return target; }
        if (_owners.TryGetValue(path, out string? root)) { return root; }
        return SdkHeaderMarker(path) is not null ? path : SourceIncludes.RootOf(path);
    }

    // Schedules a root's analysis. When no text has changed, only what the documentation's checks use, the root isn't
    // outdated: its stored analysis stays current until the new one is stored.
    private void Schedule(string root, bool isOutdated = true)
    {
        CancellationTokenSource next = new();

        // Edits and the reanalysis after the SDK is indexed schedule from different threads; one at a time, each
        // replaces the one before. The new attempt is in flight before the old one is canceled, so the old one's end,
        // which may run inline in Cancel, does not release the waiters.
        lock (_scheduling)
        {
            _inFlight[root] = next;
            if (isOutdated) { _outdated.Add(root); }
            if (_pending.TryGetValue(root, out CancellationTokenSource? previous)) { previous.Cancel(); }
            _pending[root] = next;
        }

        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(s_settle, next.Token);
                Analyze(root, next.Token);
            }
            catch (OperationCanceledException)
            {
                // A newer edit replaced this one.
            }
            finally
            {
                // Waiters go on with what there is once the latest attempt ends, whether or not it stored one.
                lock (_scheduling)
                {
                    if (_inFlight.TryRemove(KeyValuePair.Create(root, next)))
                    {
                        _outdated.Remove(root);
                        Release(root);
                    }
                }
            }
        });
    }

    // Lets the requests waiting on a root look again.
    private void Release(string root)
    {
        if (_assembled.TryRemove(root, out TaskCompletionSource? waiting)) { waiting.TrySetResult(); }
    }

    private void Analyze(string root, CancellationToken cancellation)
    {
        bool target = root.EndsWith(ProjectSources.Extension, StringComparison.OrdinalIgnoreCase);
        if (!target && OpenText(root) is null && !File.Exists(root)) { return; }
        _ = StartSdkIndexing();
        string? headerMarker = SdkHeaderMarker(root);
        bool standaloneHeader = headerMarker is not null;
        SourceAnalysis analysis = SourceAnalysis.Assemble(root, OpenText, headerMarker: headerMarker);
        List<string> releasedHeaders = [];
        lock (_scheduling)
        {
            if (!Current(root, cancellation)) { return; }
            if (_analyses.TryGetValue(root, out SourceAnalysis? previous))
            {
                foreach (string member in previous.Members.Where(member => !analysis.Members.Contains(member)))
                {
                    if (_owners.TryRemove(KeyValuePair.Create(member, root))
                        && SdkHeaderMarker(member) is not null)
                    {
                        releasedHeaders.Add(member);
                    }
                }
            }

            _analyses[root] = analysis;
            _outdated.Remove(root);
            if (analysis.Result.Success) { _lastGood[root] = analysis; }

            // Browsing owns only the header, not its dependencies, and cannot take it away from an assembly.
            if (standaloneHeader)
            {
                _owners.TryAdd(root, root);
            }
            else
            {
                foreach (string member in analysis.Members.Where(analysis.Owns)) { _owners[member] = root; }
            }

            foreach (string member in releasedHeaders) { RecheckReleasedHeader(member); }
            Release(root);
        }

        // Until the analyses run again, what they found last stays, so their diagnostics do not flicker off with each
        // edit while typing; an assembly they will not run on, as one with errors, drops them.
        bool analyzing = _sdkIndexed && analysis.Result.Success;

        // Built outside the lock, as the documentation lint takes a while; the analyses' last findings are taken, or
        // dropped, and the result sent under it, as below, so an attempt a newer edit replaced neither sends nor
        // changes what the newer one carries.
        Dictionary<string, List<Diagnostic>> published = Diagnostics(analysis);
        Dictionary<string, List<Diagnostic>>? last = null;
        lock (_scheduling)
        {
            if (!Current(root, cancellation)) { return; }
            if (!analyzing)
            {
                _analysisPublished.TryRemove(root, out _);
            }
            else if (_analysisPublished.TryGetValue(root, out var earlier))
            {
                last = Unmoved(analysis, earlier.Found, earlier.Lines);
            }

            Send(analysis, Joined(published, last), standaloneHeader);
        }

        // The static analyses come after, off the edit path: the next edit cancels them, and what they find joins
        // what was published.
        Dictionary<string, List<Diagnostic>> found;
        try
        {
            found = AnalysisDiagnostics(analysis, cancellation);
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            // A fault in the analyses leaves the other diagnostics as published, without the analyses' last.
            Console.Error.WriteLine($"The static analysis of {root} failed: {exception}");
            lock (_scheduling)
            {
                if (!Current(root, cancellation)) { return; }
                _analysisPublished.TryRemove(root, out _);
                Send(analysis, published, standaloneHeader);
            }

            return;
        }

        Dictionary<string, List<Diagnostic>> all = Joined(published, found);

        // Kept and sent only while this is still the root's latest attempt: Schedule replaces it under the same lock,
        // so a newer edit either comes after this send, or this attempt sees it and stops, and stale findings
        // neither overwrite the newer attempt's nor reach the client after its diagnostics.
        lock (_scheduling)
        {
            if (!Current(root, cancellation)) { return; }
            _analysisPublished[root] = (found, found.Keys.ToDictionary(path => path, path => analysis.LinesOf(path).Length, StringComparer.OrdinalIgnoreCase));
            if (found.Count == 0 && last is not { Count: > 0 }) { return; }
            Send(analysis, all, standaloneHeader);
        }
    }

    // The analyses' last findings in the files whose lines an edit has not added or removed, so that none is carried
    // to a line that has moved; the next analyses replace them all.
    private static Dictionary<string, List<Diagnostic>> Unmoved(
        SourceAnalysis analysis,
        Dictionary<string, List<Diagnostic>> found,
        Dictionary<string, int> lines)
    {
        Dictionary<string, List<Diagnostic>> unmoved = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string path, List<Diagnostic> list) in found)
        {
            if (lines.TryGetValue(path, out int count) && analysis.LinesOf(path).Length == count)
            {
                unmoved[path] = list;
            }
        }

        return unmoved;
    }

    // Whether an attempt is still a root's latest, and not canceled; called under _scheduling.
    private bool Current(string root, CancellationToken cancellation) =>
        !cancellation.IsCancellationRequested
            && _inFlight.TryGetValue(root, out CancellationTokenSource? latest)
            && latest.Token == cancellation;

    // Diagnostics by file with others added, in new lists, as the client may still hold those already published.
    private static Dictionary<string, List<Diagnostic>> Joined(
        Dictionary<string, List<Diagnostic>> diagnostics,
        Dictionary<string, List<Diagnostic>>? more)
    {
        Dictionary<string, List<Diagnostic>> all = new(diagnostics, StringComparer.OrdinalIgnoreCase);
        foreach ((string path, List<Diagnostic> list) in more ?? [])
        {
            all[path] = [.. all.TryGetValue(path, out List<Diagnostic>? existing) ? existing : [], .. list];
        }

        return all;
    }

    /// <summary>
    ///  Gets an analysis's first diagnostics, before the static analyses run.
    /// </summary>
    /// <param name="analysis">The assembly and source analysis.</param>
    /// <returns>The diagnostics by file.</returns>
    internal Dictionary<string, List<Diagnostic>> Diagnostics(SourceAnalysis analysis)
    {
        Dictionary<string, List<Diagnostic>> byFile = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string member in analysis.Members) { byFile[member] = []; }

        foreach (AssemblyDiagnostic diagnostic in analysis.Result.Diagnostics)
        {
            (string path, Diagnostic item) = Convert(diagnostic, analysis.Root, analysis);
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            list.Add(item);
        }

        // Notes that are not errors, such as a .using nothing needs, show as unnecessary code.
        foreach (AssemblyDiagnostic note in analysis.Result.Information)
        {
            (string path, Diagnostic item) = Convert(note, analysis.Root);
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            list.Add(item.Unnecessary());
        }

        // Before the SDK is indexed, every link to another module would look broken; SdkIndexed checks again.
        IEnumerable<KeyValuePair<string, List<Diagnostic>>> documentationDiagnostics = _sdkIndexed
            ? DocumentationDiagnostics(analysis)
            : [];

        foreach ((string path, List<Diagnostic> documentation) in documentationDiagnostics)
        {
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            list.AddRange(documentation);
        }

        // The lines the conditional assembly left out fade, as hints an editor leaves out of its problems.
        foreach ((string path, List<Diagnostic> list) in byFile)
        {
            list.AddRange(InactiveHints(analysis, path));
        }

        return byFile;
    }

    private string? SdkHeaderMarker(string root)
    {
        if (!Path.GetExtension(root).Equals(".inc", LaunchMedia.PathComparison)) { return null; }
        string? sdk = Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(SdkModules.RomDirectory));
        return TargetDefines.HeaderMarker(root, SdkModules.SdkDirectory)
            ?? (sdk is not null ? TargetDefines.HeaderMarker(root, sdk) : null)
            ?? (RepositoryRoot(root) is { } repository
                ? TargetDefines.HeaderMarker(root, Path.Join(repository, "sdk")) : null);
    }

    // Called under _scheduling, after the previous owning analysis no longer includes the header.
    private void RecheckReleasedHeader(string path)
    {
        string? including = _analyses.Values
            .Where(other => other.Members.Contains(path) && other.Owns(path) && SdkHeaderMarker(other.Root) is null)
            .Select(other => other.Root)
            .Min(StringComparer.OrdinalIgnoreCase);

        if (including is not null && _owners.TryAdd(path, including))
        {
            Schedule(including);
        }
        else if (OpenText(path) is not null)
        {
            Schedule(RootOf(path));
        }
    }

    // Publishes diagnostics by file: on the files the analysis owns, and none on those it reported on before but no
    // longer includes.
    private void Send(SourceAnalysis analysis, Dictionary<string, List<Diagnostic>> diagnostics, bool standaloneHeader)
    {
        Dictionary<string, List<Diagnostic>> byFile = new(diagnostics, StringComparer.OrdinalIgnoreCase);

        bool NoOtherOwner(string path) => !_owners.TryGetValue(path, out string? owner)
            || string.Equals(owner, analysis.Root, StringComparison.OrdinalIgnoreCase);

        // Browsing owns only the header, and not even that if an including assembly has taken over.
        bool Owns(string path) => standaloneHeader
            ? string.Equals(path, analysis.Root, StringComparison.OrdinalIgnoreCase) && NoOtherOwner(path)
            : analysis.Owns(path);

        foreach (string path in byFile.Keys.Where(path => !Owns(path)).ToList()) { byFile.Remove(path); }

        // Files this root reported before but no longer includes get their diagnostics cleared.
        HashSet<string> previous = _published.GetOrAdd(analysis.Root, _ => [with(StringComparer.OrdinalIgnoreCase)]);
        lock (previous)
        {
            // A file that another target owns now is that target's to report on, so it is not cleared here.
            foreach (string stale in previous.Where(path =>
                !byFile.ContainsKey(path) && Owns(path) && NoOtherOwner(path)).ToList())
            {
                byFile[stale] = [];
            }

            previous.Clear();
            previous.UnionWith(byFile.Where(pair => pair.Value.Count != 0).Select(pair => pair.Key));
        }

        foreach ((string path, List<Diagnostic> list) in byFile)
        {
            _server.PublishDiagnostics(DocumentUri.FromFileSystemPath(path), list);
        }
    }

    /// <summary>
    ///  Gets a hint marking each run of a file's lines that a project target's build leaves out as unnecessary, which
    ///  an editor fades: the branches of its <c>.if</c> blocks its defines turn off, and also the bodies of macros it
    ///  never invokes and of <c>.repeat</c>s it repeats no times. Sources analyzed alone get none, as they have no
    ///  target to choose their branches.
    /// </summary>
    /// <param name="analysis">The analysis.</param>
    /// <param name="path">A file the analysis opened.</param>
    /// <returns>The hints, none when the file had nothing left out or the analysis is not a target's.</returns>
    internal static IEnumerable<Diagnostic> InactiveHints(SourceAnalysis analysis, string path)
    {
        if (!analysis.IsTarget
            || analysis.Result.SkippedLines is not { } skipped
            || !skipped.Skipped.TryGetValue(path, out IReadOnlyList<AssemblyLineRange>? lines))
        {
            return [];
        }

        return lines.Select(range => new Diagnostic
        {
            Range = new LspRange(range.Start, 0, range.End, 0),
            Severity = DiagnosticSeverity.Hint,
            Source = "retrocore",
            Message = "This target's build does not assemble these lines.",
            IsUnnecessary = true
        });
    }

    private (string Path, Diagnostic Diagnostic) Convert(
        AssemblyDiagnostic diagnostic, string root, SourceAnalysis? analysis = null)
    {
        // Report where the error is; the include and macro chain is the related information.
        AssemblyLocation? location = diagnostic.Location;
        while (location is not null && !Path.IsPathFullyQualified(location.Path) && location.ExpandedFrom is not null)
        {
            location = location.ExpandedFrom;
        }

        string path = location is null || location.Path.Length == 0 ? root : Path.GetFullPath(location.Path);
        int line = location?.Line ?? 0;
        int column = location?.Column ?? 0;
        List<DiagnosticRelatedInformation> related = [];
        for (AssemblyLocation? from = location?.ExpandedFrom; from is not null; from = from.ExpandedFrom)
        {
            if (from.Path.Length == 0) { continue; }
            string fromPath = Path.GetFullPath(from.Path);
            related.Add(new()
            {
                Location = new()
                {
                    Uri = DocumentUri.FromFileSystemPath(fromPath),
                    Range = LineRange(fromPath, from.Line, from.Column)
                },
                Message = from.IsMacroExpansion ? "in this macro invocation" : "included here"
            });
        }

        // A borrowed equates file is linted in its own ROM, but assembly errors in the borrowing ROM still matter.
        if (analysis is { IsTarget: false } && !analysis.Owns(path))
        {
            DiagnosticRelatedInformation? include = related.Find(item =>
                string.Equals(item.Location.Uri.GetFileSystemPath(), root, StringComparison.OrdinalIgnoreCase));

            related.Add(new()
            {
                Location = new() { Uri = DocumentUri.FromFileSystemPath(path), Range = LineRange(path, line, column) },
                Message = "error in the included file"
            });

            path = root;
            line = include?.Location.Range.Start.Line ?? 0;
            column = include?.Location.Range.Start.Character ?? 0;
        }

        return (path, new Diagnostic
        {
            Range = LineRange(path, line, column),
            Severity = DiagnosticSeverity.Error,
            Code = diagnostic.Code,
            Source = "retrocore",
            Message = diagnostic.Message,
            RelatedInformation = related.Count == 0 ? null : related
        });
    }

    private LspRange LineRange(string path, int line, int column)
    {
        string[] lines = LinesOf(path);
        int length = line < lines.Length ? lines[line].Length : column;
        int start = Math.Min(column, length);
        return new LspRange(line, start, line, Math.Max(length, start));
    }

    private void SdkIndexed()
    {
        // Check the documentation of what was analyzed while the index was building.
        _sdkIndexed = true;
        foreach (string root in _pending.Keys) { Schedule(root, isOutdated: false); }
    }

}
