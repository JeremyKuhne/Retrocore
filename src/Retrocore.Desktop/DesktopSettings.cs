// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The desktop app's own settings, its theme, zoom, pane opacity and fast drives, the machine it last showed with its
///  cards and media and recovery id, and the machines set aside for another, kept under <c>desktop</c> in
///  Retrocore's roaming <c>settings.json</c>, beside the settings the hosts share.
/// </summary>
internal sealed class DesktopSettings
{
    /// <summary>
    ///  The fewest zoom steps: 1.2 to the -3, about 58%.
    /// </summary>
    internal const int MinimumZoom = -3;

    /// <summary>
    ///  The most zoom steps: 1.2 to the 6, about 300%.
    /// </summary>
    internal const int MaximumZoom = 6;

    /// <summary>
    ///  The least opaque the side pane can be, in percent.
    /// </summary>
    internal const int MinimumPaneOpacity = 50;

    /// <summary>
    ///  How opaque the side pane is unless set, in percent: just enough that the machine shows faintly through it.
    /// </summary>
    internal const int DefaultPaneOpacity = 95;

    private readonly string? _path;

    private DesktopSettings(
        string? path, string theme, int zoom, int paneOpacity,
        MediaSpeed tapeSpeed, MediaSpeed diskSpeed, JsonObject? machine, JsonObject? machineState)
    {
        Machine = machine;
        MachineState = machineState;
        TapeSpeed = tapeSpeed;
        DiskSpeed = diskSpeed;
        _path = path;
        ThemeName = theme;
        Zoom = zoom;
        PaneOpacity = paneOpacity;
    }

    /// <summary>
    ///  Gets or sets the theme: <c>system</c>, <c>light</c> or <c>dark</c>.
    /// </summary>
    internal string ThemeName { get; set; }

    /// <summary>
    ///  Gets or sets the zoom, in VS Code's steps of 20%: 0 is 100%.
    /// </summary>
    internal int Zoom { get; set; }

    /// <summary>
    ///  Gets the zoom as a scale, 1.2 to the power of <see cref="Zoom"/>.
    /// </summary>
    internal double Scale => Math.Pow(1.2, Zoom);

    /// <summary>
    ///  Gets or sets how opaque the side pane's background is, in percent, from
    ///  <see cref="MinimumPaneOpacity"/> to 100.
    /// </summary>
    internal int PaneOpacity { get; set; }

    /// <summary>
    ///  Gets or sets the tape speed preference.
    /// </summary>
    internal MediaSpeed TapeSpeed { get; set; }

    /// <summary>
    ///  Gets or sets the disk speed preference.
    /// </summary>
    internal MediaSpeed DiskSpeed { get; set; }

    /// <summary>
    ///  Gets or sets the launch configuration of the machine last shown, or null for the Apple IIe.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Kept as the extension keeps its off machine in its workspace state, until machine files replace both
    ///   (<c>docs/backlog/MachineFiles.md</c>).
    ///  </para>
    /// </remarks>
    internal JsonObject? Machine { get; set; }

    /// <summary>
    ///  Gets or sets that machine's cards and media, as a saved machine keeps them, or null.
    /// </summary>
    internal JsonObject? MachineState { get; set; }

    /// <summary>
    ///  Gets or sets that machine's recovery id, which names its recovery journal in local data, or null for none yet.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The extension gives each launch configuration one, kept in its workspace state; the app has one machine kept in
    ///   its settings, and keeps its id beside it, until machine files give each machine an id of its own
    ///   (<c>docs/backlog/MachineFiles.md</c>). It stays with the settings as the machine shown changes, as the journal
    ///   is emptied for another machine, except that a <c>--machine</c> start of another machine sets it aside with that
    ///   machine (<see cref="ShowNamed"/>), and putting a machine set aside back takes that machine's own.
    ///  </para>
    /// </remarks>
    internal string? RecoveryId { get; set; }

    /// <summary>
    ///  Makes a new recovery id for the app's machine: <c>desktop-</c> and 32 hexadecimal digits.
    /// </summary>
    /// <returns>The id.</returns>
    internal static string NewRecoveryId() => $"desktop-{Guid.NewGuid():N}";

    /// <summary>
    ///  Gets the machines set aside for another, by a <c>--machine</c> start or by a set-aside machine put back in
    ///  place of the one shown, each with its recovery id, so what their journals keep is offered as the app starts
    ///  until the person shows the machine again or discards it.
    /// </summary>
    internal List<SetAsideMachine> SetAside { get; } = [];

    /// <summary>
    ///  Makes the machine a <c>--machine</c> start names the one kept: the machine kept until now, when it is another,
    ///  is set aside with its recovery id, and a machine set aside before that is the one named takes its own id and
    ///  its cards and media back; any other takes a new id, and none yet.
    /// </summary>
    /// <param name="configuration">The machine the command line names.</param>
    /// <returns>
    ///  The cards and media of the machine set aside that it takes the id of, to set it up with, or null for none.
    /// </returns>
    internal JsonObject? ShowNamed(JsonObject configuration)
    {
        if (JsonNode.DeepEquals(configuration, Machine)) { return null; }
        if (RecoveryId is { } id && Machine is { } machine)
        {
            SetAside.RemoveAll(entry => entry.RecoveryId == id);
            SetAside.Add(new(id, (JsonObject)machine.DeepClone(), (JsonObject?)MachineState?.DeepClone()));
        }

        // The machine named is the one kept from here, so the settings never name one machine with another's id.
        int back = SetAside.FindIndex(entry => JsonNode.DeepEquals(entry.Machine, configuration));
        SetAsideMachine? taken = back < 0 ? null : SetAside[back];
        if (taken is not null) { SetAside.RemoveAt(back); }
        Machine = (JsonObject)configuration.DeepClone();
        MachineState = (JsonObject?)taken?.MachineState?.DeepClone();
        RecoveryId = taken?.RecoveryId;
        return taken?.MachineState;
    }

    /// <summary>
    ///  Gets the roaming settings file: <c>%APPDATA%\Retrocore\settings.json</c> on Windows, or the file
    ///  <c>RETROCORE_SETTINGS</c> names (<see cref="RetrocorePlaces.Settings"/>).
    /// </summary>
    internal static string DefaultPath => RetrocorePlaces.Current.Settings;

    /// <summary>
    ///  Reads the settings, or the defaults when there are none.
    /// </summary>
    /// <param name="path">The settings file, or null to keep them in memory only, as a smoke run does.</param>
    /// <returns>The settings.</returns>
    internal static DesktopSettings Load(string? path)
    {
        string theme = "system";
        int zoom = 0;
        int paneOpacity = DefaultPaneOpacity;
        MediaSpeed tapeSpeed = MediaSpeed.Fast;
        MediaSpeed diskSpeed = MediaSpeed.Fast;
        JsonObject? machine = null;
        JsonObject? machineState = null;
        string? recoveryId = null;
        List<SetAsideMachine> setAside = [];
        if (path is not null && Read(path).Root?["desktop"] is JsonObject desktop)
        {
            if (desktop["theme"] is JsonValue themeValue && themeValue.GetValueKind() == JsonValueKind.String)
            {
                theme = themeValue.GetValue<string>();
            }

            // A number that is not a whole one in range, such as 1.5, keeps the default.
            if (desktop["zoom"] is JsonValue zoomValue && zoomValue.TryGetValue(out int zoomLevel))
            {
                zoom = zoomLevel;
            }

            if (desktop["paneOpacity"] is JsonValue opacityValue && opacityValue.TryGetValue(out int opacity))
            {
                paneOpacity = opacity;
            }

            if (desktop["fastDrives"] is JsonValue fastValue
                && fastValue.GetValueKind() is JsonValueKind.True or JsonValueKind.False)
            {
                tapeSpeed = diskSpeed = fastValue.GetValue<bool>() ? MediaSpeed.Fast : MediaSpeed.Normal;
            }

            MediaSpeed? savedTape = MediaSpeedPolicy.Read(desktop["tapeSpeed"]);
            MediaSpeed? savedDisk = MediaSpeedPolicy.Read(desktop["diskSpeed"]);
            tapeSpeed = savedTape ?? tapeSpeed;
            diskSpeed = savedDisk ?? diskSpeed;
            if ((savedTape is null && desktop["tapeSpeed"] is not null)
                || (savedDisk is null && desktop["diskSpeed"] is not null))
            {
                Console.Error.WriteLine("Invalid saved media speed; retaining the default or legacy speed.");
            }

            // A machine that is not an object naming one is left out, and the Apple IIe shown.
            if (desktop["machine"] is JsonObject { } kept && kept["machine"] is JsonValue named && named.GetValueKind() == JsonValueKind.String)
            {
                machine = (JsonObject)kept.DeepClone();
                machineState = desktop["machineState"] is JsonObject state ? (JsonObject)state.DeepClone() : null;
            }

            // An id that names no journal, as one edited by hand, is left out, and a new one made.
            if (IsRecoveryId(desktop["recoveryId"]) is { } id)
            {
                recoveryId = id;
            }

            // A machine set aside that is not a machine with an id is left out, as its journal cannot be named.
            foreach (JsonObject entry in (desktop["setAside"] as JsonArray ?? []).OfType<JsonObject>())
            {
                if (IsRecoveryId(entry["recoveryId"]) is { } asideId
                    && entry["machine"] is JsonObject { } asideMachine
                    && asideMachine["machine"] is JsonValue asideName
                    && asideName.GetValueKind() == JsonValueKind.String
                    && asideId != recoveryId
                    && setAside.All(kept => kept.RecoveryId != asideId))
                {
                    setAside.Add(new(asideId, (JsonObject)asideMachine.DeepClone(), entry["machineState"] is JsonObject asideState ? (JsonObject)asideState.DeepClone() : null));
                }
            }
        }

        DesktopSettings settings = new(
            path,
            theme is "light" or "dark" ? theme : "system",
            Math.Clamp(zoom, MinimumZoom, MaximumZoom),
            Math.Clamp(paneOpacity, MinimumPaneOpacity, 100),
            tapeSpeed,
            diskSpeed,
            machine,
            machineState)
        {
            RecoveryId = recoveryId
        };

        settings.SetAside.AddRange(setAside);
        return settings;
    }

    // An id that can name a journal: letters, digits, - and _, at most 64; or null.
    private static string? IsRecoveryId(JsonNode? node)
    {
        if (node is not JsonValue value || !value.TryGetValue(out string? id)) { return null; }
        bool named = id.Length is > 0 and <= 64 && id.All(character => char.IsAsciiLetterOrDigit(character) || character is '-' or '_');
        return named ? id : null;
    }

    /// <summary>
    ///  Writes the settings, keeping everything else in the file as it was.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The file is shared with the other hosts and other copies of the app, so its read, merge and replace hold a
    ///   lock file beside it, and each write goes to a temporary file of its own that is moved over the settings, so
    ///   a failed write leaves them as they were. A file that is there but is not a settings object, such as one
    ///   broken by hand, is left for its owner to fix rather than replaced with these settings alone.
    ///  </para>
    /// </remarks>
    /// <returns>Whether the settings were written.</returns>
    internal bool Save()
    {
        if (_path is null) { return false; }
        try
        {
            if (Path.GetDirectoryName(_path) is { Length: > 0 } directory) { Directory.CreateDirectory(directory); }
            using FileStream? held = Hold(_path + ".lock");
            if (held is null) { return false; }
            (JsonObject? read, bool broken) = Read(_path);
            if (broken) { return false; }
            JsonObject root = read ?? [];
            root["desktop"] = new JsonObject
            {
                ["theme"] = ThemeName,
                ["zoom"] = Zoom,
                ["paneOpacity"] = PaneOpacity,
                ["tapeSpeed"] = MediaSpeedPolicy.Name(TapeSpeed),
                ["diskSpeed"] = MediaSpeedPolicy.Name(DiskSpeed),
                ["machine"] = Machine?.DeepClone(),
                ["machineState"] = MachineState?.DeepClone(),
                ["recoveryId"] = RecoveryId,
                ["setAside"] = new JsonArray([.. SetAside.Select(entry => (JsonNode)new JsonObject
                {
                    ["recoveryId"] = entry.RecoveryId,
                    ["machine"] = entry.Machine.DeepClone(),
                    ["machineState"] = entry.MachineState?.DeepClone(),
                })]),
            };

            string temporary = $"{_path}.{Environment.ProcessId}.{Guid.NewGuid():N}.saving";
            try
            {
                File.WriteAllText(temporary, root.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
                File.Move(temporary, _path, overwrite: true);
            }
            finally
            {
                File.Delete(temporary);
            }

            return true;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A setting that cannot be kept now is kept in memory: the app goes on, and the next change tries again.
            return false;
        }
    }

    // Takes the lock file, waiting a little for another copy of the app that holds it, or null when it stays held.
    private static FileStream? Hold(string path)
    {
        for (int attempt = 0; attempt < 20; attempt++)
        {
            try
            {
                return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
            }
            catch (IOException)
            {
                Thread.Sleep(25);
            }
        }

        return null;
    }

    // Reads the file: its object, or null with Broken false when there is none, or null with Broken true when it is
    // there but is not a settings object or cannot be read, as when another program holds it or it may not be read.
    // Loading then keeps the defaults, and saving leaves the file alone.
    private static (JsonObject? Root, bool Broken) Read(string path)
    {
        if (!File.Exists(path)) { return (null, false); }
        try
        {
            return JsonNode.Parse(File.ReadAllText(path)) is JsonObject root ? (root, false) : (null, true);
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            // A file someone broke by hand is left for them to fix; the defaults hold until then.
            return (null, true);
        }
    }
}