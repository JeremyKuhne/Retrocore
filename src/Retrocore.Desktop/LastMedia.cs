// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The disk, tape or cartridge each drive held last, by machine, so that one ejected can go in again without finding
///  its file.
/// </summary>
internal sealed class LastMedia
{
    private const int Maximum = 200;

    // The latest first.
    private readonly List<(string Machine, string Device, string Path)> _entries = [];

    // The drives remembered since the list was last merged with the file's.
    private readonly HashSet<(string Machine, string Device)> _news = [];

    /// <summary>
    ///  Keeps what a drive holds.
    /// </summary>
    /// <param name="machine">The machine's id.</param>
    /// <param name="device">The drive's id.</param>
    /// <param name="path">The full path of the file in it.</param>
    /// <returns>Whether that is news.</returns>
    internal bool Remember(string machine, string device, string path)
    {
        int index = IndexOf(machine, device);
        if (index >= 0)
        {
            if (DesktopMachines.PathComparer.Equals(_entries[index].Path, path)) { return false; }
            _entries.RemoveAt(index);
        }

        _entries.Insert(0, (machine, device, path));
        _ = _news.Add((machine, device));
        if (_entries.Count > Maximum) { _entries.RemoveAt(Maximum); }
        return true;
    }

    /// <summary>
    ///  Takes what another copy of the app kept, under what was remembered here since the last time.
    /// </summary>
    /// <param name="other">What the other kept.</param>
    internal void Merge(LastMedia other)
    {
        List<(string Machine, string Device, string Path)> news = [.. _entries.Where(entry => _news.Contains((entry.Machine, entry.Device)))];
        _entries.Clear();
        _entries.AddRange(news);
        _entries.AddRange(other._entries.Where(entry => IndexOf(entry.Machine, entry.Device) < 0).ToList());
        if (_entries.Count > Maximum) { _entries.RemoveRange(Maximum, _entries.Count - Maximum); }
    }

    /// <summary>
    ///  Notes that the file has what was remembered here.
    /// </summary>
    internal void Saved() => _news.Clear();

    /// <summary>
    ///  Changes the paths that a file that moved had.
    /// </summary>
    /// <param name="change">Gives a path's new one, or null to leave it.</param>
    internal void ChangePaths(Func<string, string?> change)
    {
        for (int index = 0; index < _entries.Count; index++)
        {
            (string machine, string device, string path) = _entries[index];
            if (change(path) is { } changed) { _entries[index] = (machine, device, changed); }
        }
    }

    /// <summary>
    ///  Gets the file a drive held last.
    /// </summary>
    /// <param name="machine">The machine's id.</param>
    /// <param name="device">The drive's id.</param>
    /// <returns>Its full path, or null when none is known.</returns>
    internal string? Find(string machine, string device) => IndexOf(machine, device) is >= 0 and int index ? _entries[index].Path : null;

    /// <summary>
    ///  Gets the files that drives held last, the latest first.
    /// </summary>
    /// <param name="machine">The machine's id, or null for every machine's.</param>
    /// <returns>Their full paths.</returns>
    internal IReadOnlyList<string> Paths(string? machine = null) =>
        [.. _entries.Where(entry => machine is null || entry.Machine == machine).Select(entry => entry.Path).Distinct(DesktopMachines.PathComparer)];

    /// <summary>
    ///  Reads what <see cref="ToJson"/> wrote, leaving out what is not as it writes it.
    /// </summary>
    /// <param name="node">The JSON, or null for none.</param>
    internal void Read(JsonNode? node)
    {
        _entries.Clear();
        foreach (JsonNode? entry in node as JsonArray ?? [])
        {
            if (entry is JsonObject held
                && Text(held["machine"]) is { } machine
                && Text(held["device"]) is { } device
                && Text(held["path"]) is { } path
                && Path.IsPathFullyQualified(path)
                && IndexOf(machine, device) < 0
                && _entries.Count < Maximum)
            {
                _entries.Add((machine, device, path));
            }
        }

        static string? Text(JsonNode? value) => value is JsonValue text && text.TryGetValue(out string? found) ? found : null;
    }

    /// <summary>
    ///  Gets the list as JSON.
    /// </summary>
    /// <returns>An array of the machines, drives and paths.</returns>
    internal JsonArray ToJson() =>
    [
        .. _entries.Select(entry => (JsonNode)new JsonObject
        {
            ["machine"] = entry.Machine,
            ["device"] = entry.Device,
            ["path"] = entry.Path,
        }),
    ];

    private int IndexOf(string machine, string device) =>
        _entries.FindIndex(entry => entry.Machine == machine && entry.Device == device);
}