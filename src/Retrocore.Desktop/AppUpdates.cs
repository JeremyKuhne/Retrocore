// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Threading;
using Retrocore.Hosting;
using System.Diagnostics;
using System.Globalization;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;
using Velopack;
using Velopack.Sources;

namespace Retrocore.Desktop;

/// <summary>
///  The app's own version, and newer ones: looks for one, downloads it, and installs it once the app has closed.
///  Everything but the look is started by the person.
/// </summary>
/// <remarks>
///  <para>
///   Installing closes every copy that runs from the same folder, without asking them, so it waits until this is the
///   only one. Used from the window's thread.
///  </para>
/// </remarks>
internal sealed class AppUpdates
{
    /// <summary>
    ///  The environment variable that names another place to update from, a folder or an address, to try an update.
    /// </summary>
    internal const string SourceVariable = "RETROCORE_UPDATES";

    /// <summary>
    ///  The app's page.
    /// </summary>
    internal const string HomePage = "https://github.com/JeremyKuhne/Retrocore";

    /// <summary>
    ///  The page that says what is new in the newest version.
    /// </summary>
    internal const string NewsPage = $"{HomePage}/releases/latest";

    private const string Feed = $"{HomePage}/releases/latest/download";

    // With more of them, Velopack downloads the whole version instead: its default.
    private const int MostDeltas = 10;

    private readonly UpdateManager? _manager;
    private readonly string? _record;
    private UpdateInfo? _update;
    private VelopackAsset? _downloaded;
    private CancellationTokenSource? _download;
    private DispatcherTimer? _timer;
    private string? _skipped;
    private string? _found;
    private bool _isLater;
    private Task? _look;
    private bool _isAsked;
    private bool _hasLooked;
    private bool _isRetrying;

    /// <summary>
    ///  Creates the updates of a copy of the app.
    /// </summary>
    /// <param name="manager">What installs them, or null for a copy that can't update itself.</param>
    /// <param name="record">
    ///  The file that keeps when it last looked and which version to skip, or null for none.
    /// </param>
    internal AppUpdates(UpdateManager? manager, string? record)
    {
        if (manager is not { IsInstalled: true }) { return; }
        _manager = manager;
        _record = record;
        ReadRecord();
        if (manager.UpdatePendingRestart is { } pending)
        {
            _downloaded = pending;
            State = UpdateState.Ready;
        }
        else
        {
            State = Checked is null || IsFoundNewer ? UpdateState.Unchecked : UpdateState.Latest;
        }
    }

    /// <summary>
    ///  Gets the version of this copy, such as <c>0.2.0</c>.
    /// </summary>
    internal static string Version { get; } = ReadVersion();

    /// <summary>
    ///  Gets what is known of a newer version.
    /// </summary>
    internal UpdateState State
    {
        get;
        private set
        {
            field = value;
            Changed?.Invoke(this, EventArgs.Empty);
        }
    }

    /// <summary>
    ///  Raised when <see cref="State"/> or what goes with it changes.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Raised as the download goes on.
    /// </summary>
    internal event EventHandler? Progressed;

    /// <summary>
    ///  Gets the newer version, or null for none.
    /// </summary>
    internal string? NewVersion => (_downloaded ?? _update?.TargetFullRelease)?.Version.ToString();

    /// <summary>
    ///  Gets how many bytes the newer version is to download.
    /// </summary>
    internal long Size => _update switch
    {
        null => 0,
        { BaseRelease: not null, DeltasToTarget: { Length: > 0 and <= MostDeltas } deltas } =>
            Math.Min(deltas.Sum(delta => delta.Size), _update.TargetFullRelease.Size),
        _ => _update.TargetFullRelease.Size
    };

    /// <summary>
    ///  Gets how much of it is downloaded, in percent.
    /// </summary>
    internal int Percent { get; private set; }

    /// <summary>
    ///  Gets when it last looked, or null for never.
    /// </summary>
    internal DateTime? Checked { get; private set; }

    /// <summary>
    ///  Gets whether the person chose to skip the newer version.
    /// </summary>
    internal bool IsSkipped => NewVersion is { } version && version == _skipped;

    /// <summary>
    ///  Gets whether the status bar says there is a newer version.
    /// </summary>
    internal bool IsNoted => !_isLater && State switch
    {
        UpdateState.Available => _isRetrying || !IsSkipped,
        UpdateState.Checking => _isRetrying,
        UpdateState.Downloading or UpdateState.DownloadFailed or UpdateState.Ready => true,
        _ => false
    };

    /// <summary>
    ///  Gets whether the last look found a version newer than this copy is now.
    /// </summary>
    internal bool IsFoundNewer => SemanticVersion.TryParse(_found, out SemanticVersion? found)
        && _manager?.CurrentVersion is { } current
        && found > current;

    /// <summary>
    ///  Gets the updates of this copy of the app.
    /// </summary>
    /// <returns>The updates.</returns>
    internal static AppUpdates OfThisCopy()
    {
        string source = Environment.GetEnvironmentVariable(SourceVariable) is { Length: > 0 } other ? other : Feed;
        bool isAddress = source.StartsWith("https://", StringComparison.OrdinalIgnoreCase)
            || source.StartsWith("http://", StringComparison.OrdinalIgnoreCase);

        IUpdateSource from = isAddress ? new SimpleWebSource(source) : new SimpleFileSource(new DirectoryInfo(source));
        return new(new UpdateManager(from), Path.Join(RetrocorePlaces.Current.LocalData, "updates.json"));
    }

    /// <summary>
    ///  Looks as often as the settings say from now on, and says nothing of a look that fails.
    /// </summary>
    /// <param name="settings">The settings.</param>
    internal void Watch(DesktopSettings settings)
    {
        if (_manager is null) { return; }

        // Not while the window opens, and hourly after, as the app can stay open for days.
        _timer = new()
        {
            Interval = TimeSpan.FromSeconds(5)
        };

        _timer.Tick += (_, _) =>
        {
            _timer.Interval = TimeSpan.FromHours(1);
            if (!IsDue(settings.UpdateChecks)) { return; }
            _ = Check(asked: false);
        };

        _timer.Start();
    }

    /// <summary>
    ///  Gets whether it is time for a look. A version found before the app started is looked for again at once, so it is
    ///  offered again.
    /// </summary>
    /// <param name="checks">How often to look.</param>
    /// <returns>True if it is.</returns>
    internal bool IsDue(UpdateChecks checks) => checks != UpdateChecks.Never
        && (Checked?.ToUniversalTime() is not { } then
            || (IsFoundNewer && !_hasLooked)
            || then > DateTime.UtcNow
            || DateTime.UtcNow - then >= TimeSpan.FromDays(checks == UpdateChecks.Weekly ? 7 : 1));

    /// <summary>
    ///  Looks for a newer version.
    /// </summary>
    /// <param name="asked">Whether the person asked, so a failure is said.</param>
    /// <returns>A task that completes when it is known.</returns>
    internal async Task Check(bool asked)
    {
        if (_manager is null || State is UpdateState.Downloading or UpdateState.Ready) { return; }

        // What is shown stays while it looks by itself, unless the person asks meanwhile.
        if (asked)
        {
            _isAsked = true;
            State = UpdateState.Checking;
        }

        if (_look is null or { IsCompleted: true }) { _look = Look(_manager); }
        await _look;
    }

    private async Task Look(UpdateManager manager)
    {
        UpdateInfo? update;
        try
        {
            update = await Task.Run(manager.CheckForUpdatesAsync);
        }
        catch (Exception exception)
        {
            Trace.WriteLine($"No look for a newer version: {exception.Message}");
            if (_isAsked) { State = _isRetrying ? UpdateState.DownloadFailed : UpdateState.CheckFailed; }
            return;
        }
        finally
        {
            _isAsked = false;
        }

        // The person can have started the download of the one found before.
        if (State is UpdateState.Downloading or UpdateState.Ready) { return; }
        string? known = NewVersion;
        _update = update;
        _hasLooked = true;
        _isLater &= NewVersion == known;

        // Another window may have skipped a version since.
        ReadRecord();
        Checked = DateTime.Now;
        _found = NewVersion;
        WriteRecord();
        State = _update is null ? UpdateState.Latest : UpdateState.Available;
    }

    /// <summary>
    ///  Downloads the newer version.
    /// </summary>
    /// <returns>A task that completes when it is here, or is not going to be.</returns>
    internal async Task Download()
    {
        if (_manager is null || _update is not { } update || State != UpdateState.Available)
        {
            return;
        }

        using CancellationTokenSource cancel = new();
        _download = cancel;
        Percent = 0;
        _isLater = false;
        State = UpdateState.Downloading;
        try
        {
            await Task.Run(() => _manager.DownloadUpdatesAsync(update, percent => Dispatcher.UIThread.Post(() => Progress(percent)), cancel.Token));
            _downloaded = update.TargetFullRelease;
            State = UpdateState.Ready;
        }
        catch (Exception exception)
        {
            Trace.WriteLine($"No download of a newer version: {exception.Message}");
            State = cancel.IsCancellationRequested ? UpdateState.Available : UpdateState.DownloadFailed;
        }
        finally
        {
            _download = null;
        }

        void Progress(int percent)
        {
            Percent = percent;
            Progressed?.Invoke(this, EventArgs.Empty);
        }
    }

    /// <summary>
    ///  Downloads the newest version after a download failed, as the one that failed may no longer be there.
    /// </summary>
    /// <returns>A task that completes when it is here, or is not going to be.</returns>
    internal async Task TryAgain()
    {
        // The status bar goes on with it, and a look that fails is the download failing again.
        _isRetrying = true;
        await Check(asked: true);
        Task download = Download();
        _isRetrying = false;
        await download;
    }

    /// <summary>
    ///  Stops the download.
    /// </summary>
    internal void CancelDownload() => _download?.Cancel();

    /// <summary>
    ///  Says no more of the newer version until a look finds another, or one in another run of the app finds it again.
    /// </summary>
    internal void PutOff()
    {
        _isLater = true;
        Changed?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Says no more of the newer version, which the settings still offer.
    /// </summary>
    internal void Skip()
    {
        // Another window may have looked since.
        ReadRecord();
        _skipped = NewVersion;
        WriteRecord();
        Changed?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Gets or sets whether the newer version is installed, and the app started again, once it has closed.
    /// </summary>
    internal bool InstallsOnExit { get; set; }

    /// <summary>
    ///  Has the newer version installed once this process ends, if the person asked for it.
    /// </summary>
    internal void InstallAfterExit()
    {
        if (!InstallsOnExit || _manager is null || _downloaded is null || IsOpenElsewhere()) { return; }
        try
        {
            _manager.WaitExitThenApplyUpdates(_downloaded, silent: false, restart: true, restartArgs: []);
        }
        catch (Exception exception)
        {
            // The app has closed in order, so there is nothing to lose.
            Trace.WriteLine($"No install of a newer version: {exception.Message}");
        }
    }

    /// <summary>
    ///  Gets whether another copy runs from this one's folder, which installing would close.
    /// </summary>
    /// <returns>True if one does.</returns>
    internal static bool IsOpenElsewhere()
    {
        if (Environment.ProcessPath is not { } path) { return false; }
        bool found = false;
        foreach (Process process in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(path)))
        {
            using (process)
            {
                if (process.Id == Environment.ProcessId) { continue; }
                try
                {
                    found |= string.Equals(process.MainModule?.FileName, path, StringComparison.OrdinalIgnoreCase);
                }
                catch (Exception exception) when (exception is System.ComponentModel.Win32Exception or InvalidOperationException)
                {
                    // It has ended, or is another user's.
                }
            }
        }

        return found;
    }

    private static string ReadVersion()
    {
        string version = typeof(AppUpdates).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion ?? "unknown";

        // Without the commit it was built from.
        int plus = version.IndexOf('+', StringComparison.Ordinal);
        return plus < 0 ? version : version[..plus];
    }

    private void ReadRecord()
    {
        if (_record is null || !File.Exists(_record)) { return; }
        try
        {
            if (JsonNode.Parse(File.ReadAllText(_record)) is not JsonObject root) { return; }
            if (Text("checked") is { } time
                && DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTime then))
            {
                Checked = then.ToLocalTime();
            }

            _found = Text("found");
            _skipped = Text("skipped") ?? _skipped;
            string? Text(string name) => root[name] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            // It looks again.
        }
    }

    private void WriteRecord()
    {
        if (_record is null) { return; }
        JsonObject root = new()
        {
            ["checked"] = Checked?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            ["found"] = _found,
            ["skipped"] = _skipped,
        };

        try
        {
            if (Path.GetDirectoryName(_record) is { Length: > 0 } folder) { Directory.CreateDirectory(folder); }
            File.WriteAllText(_record, root.ToJsonString());
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It looks again at the next start.
        }
    }
}
