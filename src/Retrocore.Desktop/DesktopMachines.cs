// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machines the app keeps track of on this PC: the machine file it shows, and the machines it set aside for
///  another while their recovery journals keep anything, the disk images opened last, and what each drive held last,
///  kept in local data's <c>desktop.json</c>, as paths are one PC's and roaming settings hold none.
/// </summary>
/// <remarks>
///  <para>
///   Every machine the app shows is a machine file: one opened, or a recent quick start that Start Machine, New
///   Machine or a <c>--machine</c> start made (<see cref="MachineLibrary"/>). A machine put aside for another keeps its
///   journal, which nothing empties unasked, so what it keeps is offered as the app starts until the person shows it
///   again or discards it. The file is written atomically; a file that cannot be read is read as none, so the app
///   starts with a new quick start, and the machines are still listed where they are.
///  </para>
/// </remarks>
internal sealed class DesktopMachines
{
    private const int MaximumRecentImages = 10;

    private readonly string? _path;
    private string? _readText;
    private bool _isRead;

    // The places as they were last read or written.
    private List<RomPlace> _romPlacesBefore = RomPlace.Read(list: null);

    // ES-DE's folder as it was last read or written, which tells whether it was changed here since.
    private string? _esDeFolderBefore;

    // The images opened here since the last save, the latest first, and the folders that moved, to put in a file that
    // another copy of the app may have written since.
    private readonly List<string> _newImages = [];
    private readonly List<(string From, string To)> _movedFolders = [];

    // The machine files moved or renamed in a launcher's window. Their new paths go into desktop.json with the next save.
    private readonly List<(string From, string To)> _moved = [];

    private DesktopMachines(string? path, RetrocorePlaces places)
    {
        _path = path;
        Places = places;
        Library = new MachineLibrary(places);
    }

    /// <summary>
    ///  Gets the places the machines are in.
    /// </summary>
    internal RetrocorePlaces Places { get; }

    /// <summary>
    ///  Gets the data folders' machines and the recent quick starts.
    /// </summary>
    internal MachineLibrary Library { get; }

    /// <summary>
    ///  Gets or sets the machine file shown, or null for none yet.
    /// </summary>
    internal string? MachineFile { get; set; }

    /// <summary>
    ///  Gets the machine files set aside for another, by full path.
    /// </summary>
    internal List<string> SetAside { get; } = [];

    /// <summary>
    ///  Gets the disk images the image explorer opened last, the latest first, by full path.
    /// </summary>
    internal List<string> RecentImages { get; } = [];

    /// <summary>
    ///  Gets the places ROMs are looked for in, in order: the folders the person chose, and the SDK.
    /// </summary>
    internal List<RomPlace> RomPlaces { get; } = RomPlace.Read(list: null);

    /// <summary>
    ///  Gets the folders among <see cref="RomPlaces"/> that are looked in, by full path.
    /// </summary>
    internal IReadOnlyList<string> RomFolders => LaunchRoms.FoldersOf(RomPlaces);

    /// <summary>
    ///  Gets or sets the folder the person chose for ES-DE, or null to look where its installer puts it.
    /// </summary>
    internal string? EsDeFolder { get; set; }

    /// <summary>
    ///  Gets what each machine's drives held last.
    /// </summary>
    internal LastMedia LastMedia { get; } = new();

    /// <summary>
    ///  Gets the file the machines are kept in: <c>desktop.json</c> in local data.
    /// </summary>
    /// <param name="places">The places.</param>
    /// <returns>Its path.</returns>
    internal static string FileFor(RetrocorePlaces places) => Path.Join(places.LocalData, "desktop.json");

    /// <summary>
    ///  Reads the machines kept, or none when there is no file or it cannot be read.
    /// </summary>
    /// <param name="places">The places, whose local data holds the file.</param>
    /// <returns>The machines.</returns>
    internal static DesktopMachines Load(RetrocorePlaces places)
    {
        string path = FileFor(places);
        DesktopMachines machines = new(path, places);
        JsonObject? root = null;
        try
        {
            if (File.Exists(path))
            {
                machines._readText = File.ReadAllText(path);
                root = JsonNode.Parse(machines._readText) as JsonObject;
                machines._isRead = root is not null;
            }
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            // Read as none: a new quick start is shown, and the machines are still listed where they are.
        }

        if (root?["machineFile"] is JsonValue file && file.TryGetValue(out string? shown) && Path.IsPathFullyQualified(shown))
        {
            machines.MachineFile = shown;
        }

        foreach (JsonNode? node in root?["setAside"] as JsonArray ?? [])
        {
            if (node is JsonValue value
                && value.TryGetValue(out string? aside)
                && Path.IsPathFullyQualified(aside)
                && !machines.SetAside.Contains(aside, PathComparer)
                && !PathComparer.Equals(aside, machines.MachineFile))
            {
                machines.SetAside.Add(aside);
            }
        }

        machines.RecentImages.AddRange(Paths("recentImages").Take(MaximumRecentImages));
        try
        {
            machines.TakeRomPlaces(Locations.Load(places.LocationsFile).RomPlaces);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // The media libraries say what is wrong with it. The usual places are used, and nothing is written over it.
        }

        if (root?["esDeFolder"] is JsonValue folder && folder.TryGetValue(out string? chosen) && Path.IsPathFullyQualified(chosen))
        {
            machines.EsDeFolder = chosen;
        }

        machines._esDeFolderBefore = machines.EsDeFolder;
        machines.LastMedia.Read(root?["lastMedia"]);
        return machines;

        IEnumerable<string> Paths(string name) => (root?[name] as JsonArray ?? [])
            .OfType<JsonValue>()
            .Select(value => value.TryGetValue(out string? path) ? path : null)
            .OfType<string>()
            .Where(Path.IsPathFullyQualified);
    }

    /// <summary>
    ///  Gets whether these are for a game that a launcher starts, whose window leaves the machine shown last, the images
    ///  opened last and what drives held last as they are.
    /// </summary>
    internal bool IsForLauncher { get; private init; }

    /// <summary>
    ///  Reads the machines kept for a game that a launcher starts, with none shown yet. Those set aside are read as they
    ///  are written, as the app may let some go meanwhile.
    /// </summary>
    /// <param name="places">The places, whose local data holds the file.</param>
    /// <returns>The machines.</returns>
    internal static DesktopMachines ForLauncher(RetrocorePlaces places)
    {
        DesktopMachines kept = Load(places);
        DesktopMachines machines = new(kept._path, places) { IsForLauncher = true };
        machines.RecentImages.AddRange(kept.RecentImages);
        machines.TakeRomPlaces(kept.RomPlaces);
        machines.EsDeFolder = machines._esDeFolderBefore = kept.EsDeFolder;
        machines.LastMedia.Read(kept.LastMedia.ToJson());
        return machines;
    }

    /// <summary>
    ///  Puts an image first among those opened last. <see cref="Save"/> writes it.
    /// </summary>
    /// <param name="path">Its full path.</param>
    internal void AddRecentImage(string path)
    {
        PutFirst(RecentImages, path);
        PutFirst(_newImages, path);
    }

    private static void PutFirst(List<string> images, string path)
    {
        images.RemoveAll(recent => PathComparer.Equals(recent, path));
        images.Insert(0, path);
        if (images.Count > MaximumRecentImages) { images.RemoveAt(MaximumRecentImages); }
    }

    /// <summary>
    ///  Changes the paths of the images in a folder that moved. <see cref="Save"/> writes them.
    /// </summary>
    /// <param name="from">The folder's full path before.</param>
    /// <param name="to">Its full path now.</param>
    internal void MoveImages(string from, string to)
    {
        _movedFolders.Add((from, to));
        foreach (List<string> images in (List<string>[])[RecentImages, _newImages])
        {
            for (int index = 0; index < images.Count; index++) { images[index] = Now(images[index]) ?? images[index]; }
        }

        LastMedia.ChangePaths(Now);

        string? Now(string path) => MediaLibrary.Inside(from, path) is { } inside
            ? Path.Join(to, MediaReferences.Separated(inside))
            : null;
    }

    /// <summary>
    ///  Notes that a machine file was moved or renamed, so that <see cref="Save"/> changes its path in the state it
    ///  otherwise leaves alone for a launcher's window. Does nothing for the app's own.
    /// </summary>
    /// <param name="from">The machine file's full path before.</param>
    /// <param name="to">Its full path now.</param>
    internal void NoteMoved(string from, string to)
    {
        if (IsForLauncher) { _moved.Add((from, to)); }
    }

    /// <summary>
    ///  Gets the machines of places kept only in memory, as a test's that writes nothing are.
    /// </summary>
    /// <param name="places">The places.</param>
    /// <returns>The machines.</returns>
    internal static DesktopMachines InMemory(RetrocorePlaces places) => new(path: null, places);

    /// <summary>
    ///  Takes what other windows wrote since into the machines kept, and writes them when they differ from the state just
    ///  read from disk.
    /// </summary>
    /// <param name="current">The most recent read, with what other windows wrote.</param>
    /// <returns>
    ///  Whether the state is on disk: false when it, or a change to where ROMs come from, cannot be written and is kept in
    ///  memory.
    /// </returns>
    internal bool Save(DesktopMachines current)
    {
        if (_path is null) { return false; }
        DesktopMachines shown = IsForLauncher ? current : this;
        if (current._isRead)
        {
            if (!IsForLauncher) { Merge(current); }

            // Every window, a launcher's too, can choose ES-DE's folder. One that did not takes the folder on disk.
            if (PathComparer.Equals(EsDeFolder, _esDeFolderBefore)) { EsDeFolder = current.EsDeFolder; }
        }

        foreach ((string from, string to) in _moved)
        {
            if (PathComparer.Equals(current.MachineFile, from)) { current.MachineFile = to; }
            current.MoveImages(Path.GetDirectoryName(from) ?? "", Path.GetDirectoryName(to) ?? "");
        }

        JsonObject root = new()
        {
            ["machineFile"] = shown.MachineFile,
            ["setAside"] = new JsonArray([.. SetAside.Select(path => (JsonNode)path)]),
            ["recentImages"] = new JsonArray([.. shown.RecentImages.Select(path => (JsonNode)path)]),
            ["lastMedia"] = shown.LastMedia.ToJson(),
        };

        if (EsDeFolder is not null) { root["esDeFolder"] = EsDeFolder; }

        try
        {
            // The places go last, as what is wrong with their file is no reason to lose the rest.
            string text = root.ToJsonString(s_indented);
            if (text != current._readText) { AtomicFile.WriteAllText(_path, text); }
            _moved.Clear();
            _movedFolders.Clear();
            _newImages.Clear();
            LastMedia.Saved();
            _esDeFolderBefore = EsDeFolder;
            SaveRomPlaces();
            return true;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // What isn't written is kept in memory: the next change tries again.
            return false;
        }
    }

    // Takes what another copy of the app wrote since this one read or wrote the file, under what was changed here.
    private void Merge(DesktopMachines current)
    {
        foreach ((string from, string to) in _movedFolders) { current.MoveImages(from, to); }
        RecentImages.Clear();
        RecentImages.AddRange(_newImages.Concat(current.RecentImages).Distinct(PathComparer).Take(MaximumRecentImages));
        LastMedia.Merge(current.LastMedia);
    }

    /// <summary>
    ///  Reads the places ROMs are looked for in again, as they can be changed by hand or in another window. Those changed
    ///  here and not written yet stay.
    /// </summary>
    internal void ReadRomPlaces()
    {
        if (_path is null || !RomPlaces.SequenceEqual(_romPlacesBefore)) { return; }
        try
        {
            TakeRomPlaces(Locations.Load(Places.LocationsFile).RomPlaces);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // Those read last are still used.
        }
    }

    private void TakeRomPlaces(IReadOnlyList<RomPlace> places)
    {
        RomPlaces.Clear();
        RomPlaces.AddRange(places);
        _romPlacesBefore = [.. places];
    }

    // The places are in the file that VS Code and the command line read too, so they are written only when changed here.
    private void SaveRomPlaces()
    {
        if (RomPlaces.SequenceEqual(_romPlacesBefore)) { return; }
        Locations locations = Locations.Load(Places.LocationsFile);
        locations.RomPlaces.Clear();
        locations.RomPlaces.AddRange(RomPlaces);
        locations.Save(Places.LocationsFile);
        _romPlacesBefore = [.. RomPlaces];
    }

    /// <summary>
    ///  Gets how paths compare: as the system's file names do.
    /// </summary>
    internal static StringComparer PathComparer { get; } =
        LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;

    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };
}
