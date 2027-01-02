// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;
using System.Globalization;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's state: what its parts hold, its disks and tapes, its screen, and how the machine is set up.
/// </summary>
/// <remarks>
///  <para>
///   Its file is a zip with <c>state.json</c>, <c>values</c>, <c>screen.png</c> and each floppy and tape in
///   <c>disks</c>. A hard disk is a version in this PC's media history, kept there for it, except in an exported state, which
///   has it too. A machine's kept place
///   (<see cref="IsPlace"/>) only names its hard disk's contents, as the recovery journal has them until it is opened again.
///  </para>
/// </remarks>
internal sealed class SavedState
{
    /// <summary>
    ///  The end of a state file's name.
    /// </summary>
    internal const string Extension = ".state.retrocore";

    private const int FormatVersion = 1;
    private const string FactsEntry = "state.json";
    private const string ValuesEntry = "values";
    private const string ScreenEntry = "screen.png";

    // A file can come from anywhere, so its parts are bounded; a disk can be as large as an array.
    private const long MostFacts = 16 * 1024 * 1024;
    private const long MostValues = 256 * 1024 * 1024;

    // A disk larger than any floppy is a hard disk, which the media history keeps.
    private const int LargestFloppy = 4 * 1024 * 1024;

    private readonly JsonObject _facts;
    private readonly ReadOnlyMemory<byte> _values;
    private readonly IReadOnlyList<SavedMedium> _media;

    private SavedState(JsonObject facts, ReadOnlyMemory<byte> values, IReadOnlyList<SavedMedium> media, ReadOnlyMemory<byte> screen)
    {
        _facts = facts;
        _values = values;
        _media = media;
        Screen = screen;
    }

    /// <summary>
    ///  Gets the picture on the machine's screen, as a PNG, or nothing for a machine that had drawn none.
    /// </summary>
    internal ReadOnlyMemory<byte> Screen { get; }

    /// <summary>
    ///  Gets when it was saved.
    /// </summary>
    internal DateTime When => DateTime.TryParse(_facts.String("when"), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTime when)
        ? when.ToLocalTime()
        : default;

    /// <summary>
    ///  Gets the name the person gave it, or null.
    /// </summary>
    internal string? Name => _facts.String("name");

    /// <summary>
    ///  Gets the id of the machine it is of, or null for one kept nowhere.
    /// </summary>
    internal string? Machine => _facts.String("machine");

    /// <summary>
    ///  Gets whether it is where a machine was as it was closed.
    /// </summary>
    internal bool IsPlace => _facts.Bool("place") == true;

    /// <summary>
    ///  Gets whether it is the machine as it was before another state was loaded.
    /// </summary>
    internal bool IsBeforeLoad => _facts.Bool("beforeLoad") == true;

    /// <summary>
    ///  Gets whether the machine was off, so there is only its media to go back to.
    /// </summary>
    internal bool IsOff => _facts.Bool("off") == true;

    /// <summary>
    ///  Gets whether the person had paused the machine.
    /// </summary>
    internal bool Paused => _facts.Bool("paused") == true;

    /// <summary>
    ///  Gets the cards, their settings and the media the machine had, as a machine file keeps them.
    /// </summary>
    internal JsonObject Saved => _facts.Object("saved") ?? [];

    /// <summary>
    ///  Gets the names of the disks and tapes in its drives.
    /// </summary>
    internal IReadOnlyList<string> Media => [.. Drives().Select(drive => drive.String("label")).OfType<string>().Select(MediaName)];

    /// <summary>
    ///  Gets the names of its hard disks, which only this PC's media history has.
    /// </summary>
    internal IReadOnlyList<string> HardDisks =>
        [.. Drives().Where(drive => drive["version"] is not null).Select(drive => MediaName(drive.String("label") ?? ""))];

    // A state can name an image by another system's path.
    private static string MediaName(string path) => path[(path.LastIndexOfAny(['/', '\\']) + 1)..];

    /// <summary>
    ///  Gets each drive, and what was in it.
    /// </summary>
    /// <returns>The drives.</returns>
    internal IEnumerable<JsonObject> Drives() => (_facts["drives"] as JsonArray ?? []).OfType<JsonObject>();

    /// <summary>
    ///  Gets why a machine's state cannot be saved, or null when it can.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <returns>The reason, or null.</returns>
    internal static string? Refusal(IDebugTarget target)
    {
        if (target is not IStateTarget states) { return "This machine can't save its state yet."; }
        try
        {
            _ = states.StatefulMachine;
            return null;
        }
        catch (SaveStateException exception)
        {
            return exception.Message;
        }
    }

    /// <summary>
    ///  Takes a machine's state, while nothing runs it.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <param name="machine">Its id, or null.</param>
    /// <param name="saved">
    ///  Its cards, their settings and its media (<see cref="MachineConfiguration.Capture"/>).
    /// </param>
    /// <param name="screen">The picture on its screen, as a PNG.</param>
    /// <param name="paused">Whether the person paused it.</param>
    /// <param name="place">Whether it is where the machine is as it is closed.</param>
    /// <param name="beforeLoad">Whether it is taken as another state is loaded.</param>
    /// <param name="off">Whether the machine is off.</param>
    /// <returns>The state, which holds no part of the machine.</returns>
    /// <exception cref="SaveStateException">The machine's state cannot be saved yet.</exception>
    internal static SavedState Of(
        IDebugTarget target,
        string? machine,
        JsonObject saved,
        ReadOnlyMemory<byte> screen,
        bool paused = false,
        bool place = false,
        bool beforeLoad = false,
        bool off = false)
    {
        if (target is not IStateTarget states)
        {
            throw new SaveStateException("This machine can't save its state yet.");
        }

        StateWriter values = new();
        values.Object(states.StatefulMachine);
        JsonArray drives = [];
        List<SavedMedium> media = [];
        foreach (IDevice device in target.Devices.Installed.Where(device => device is IMediumSlot))
        {
            if (MediaActions.SaveMedium(device) is not { } medium)
            {
                drives.Add((JsonNode)new JsonObject { ["drive"] = device.Id });
                continue;
            }

            medium = medium with { InHistory = medium.Snapshot.Image.Length > LargestFloppy };
            media.Add(medium);
            drives.Add((JsonNode)medium.Json);
        }

        JsonObject facts = new()
        {
            ["version"] = FormatVersion,
            ["id"] = $"{Guid.NewGuid():N}",
            ["machine"] = machine,
            ["when"] = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture),
            ["roms"] = states.RomHash,
            ["saved"] = saved.DeepClone(),
            ["drives"] = drives,
        };

        if (paused) { facts["paused"] = true; }
        if (place) { facts["place"] = true; }
        if (beforeLoad) { facts["beforeLoad"] = true; }
        if (off) { facts["off"] = true; }
        return new(facts, values.Written, media, screen);
    }

    /// <summary>
    ///  Writes the state to a file, and its hard disks to the media history.
    /// </summary>
    /// <param name="path">The file, which is replaced.</param>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Write(string path)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? ".");
        string partial = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            using (ZipArchive zip = new(File.Create(partial), ZipArchiveMode.Create))
            {
                int number = 0;
                foreach (SavedMedium medium in _media)
                {
                    medium.Json["sha256"] = Hash(medium.Snapshot.Image.Span);
                    if (!medium.InHistory)
                    {
                        string entry = $"disks/{number++}";
                        medium.Json["entry"] = entry;
                        medium.Json["length"] = medium.Snapshot.Image.Length;
                        Add(zip, entry, medium.Snapshot.Image);
                    }
                    else if (!IsPlace)
                    {
                        medium.Json["version"] = KeepInHistory(medium, _facts.String("id") ?? "");
                    }
                }

                Add(zip, ValuesEntry, _values);
                if (!Screen.IsEmpty) { Add(zip, ScreenEntry, Screen); }
                Add(zip, FactsEntry, Encoding.UTF8.GetBytes(_facts.ToJsonString()));
            }

            File.Move(partial, path, overwrite: true);
        }
        catch
        {
            File.Delete(partial);
            LetGo();
            throw;
        }
    }

    // Keeps a hard disk as it is in the media history, so it is there for as long as the state is.
    private static string KeepInHistory(SavedMedium medium, string state)
    {
        MediaHistory store = new();
        HistoryVersion version = store.Add(medium.History, medium.Json.String("type") ?? "", medium.Snapshot, "state")
            ?? store.Versions(medium.History)[0];

        store.KeepForState(medium.History, version.Id, state, needed: true);
        return version.Id;
    }

    private static void Add(ZipArchive zip, string name, ReadOnlyMemory<byte> bytes)
    {
        using Stream entry = zip.CreateEntry(name, CompressionLevel.Fastest).Open();
        entry.Write(bytes.Span);
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexStringLower(SHA256.HashData(bytes));

    /// <summary>
    ///  Reads a state.
    /// </summary>
    /// <param name="path">Its file.</param>
    /// <param name="whole">Whether to load it, rather than only show what it is.</param>
    /// <returns>The state.</returns>
    /// <exception cref="SaveStateException">
    ///  It is damaged, from a newer Retrocore, or its hard disk is gone.
    /// </exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static SavedState Read(string path, bool whole = true)
    {
        try
        {
            using ZipArchive zip = ZipFile.OpenRead(path);
            JsonObject facts = JsonNode.Parse(Entry(zip, FactsEntry, MostFacts)) as JsonObject
                ?? throw new InvalidDataException();

            if (facts.Int("version") != FormatVersion)
            {
                throw new SaveStateException($"{Path.GetFileName(path)} is from a newer version of Retrocore.");
            }

            byte[] screen = zip.GetEntry(ScreenEntry) is null ? [] : Entry(zip, ScreenEntry, MostFacts);
            if (!whole) { return new(facts, values: default, [], screen); }
            List<SavedMedium> media = [];
            foreach (JsonObject drive in (facts["drives"] as JsonArray ?? []).OfType<JsonObject>())
            {
                if (drive.String("type") is not { } type) { continue; }
                string kind = drive.String("kind") ?? throw new InvalidDataException();
                _ = Guid.TryParseExact(drive.String("history"), "N", out Guid history);
                MediumSnapshot snapshot;
                bool inHistory = drive.String("entry") is null;
                if (!inHistory)
                {
                    byte[] image = Entry(zip, drive.String("entry") ?? "", Array.MaxLength);
                    if (Hash(image) != drive.String("sha256")) { throw new InvalidDataException(); }
                    snapshot = new(kind, Version: 0, drive.Bool("writeProtected") == true, image);
                }
                else if (drive.String("version") is { } version)
                {
                    snapshot = FromHistory(history, version, type, MediaName(drive.String("label") ?? ""));
                }
                else
                {
                    // A kept place's hard disk, which is in its drive already.
                    snapshot = new(kind, Version: 0, drive.Bool("writeProtected") == true, Image: default);
                }

                media.Add(new(drive, snapshot, history, inHistory));
            }

            return new(facts, Entry(zip, ValuesEntry, MostValues), media, screen);
        }
        catch (Exception exception) when (exception is InvalidDataException or JsonException or FormatException or ArgumentException)
        {
            throw new SaveStateException($"{Path.GetFileName(path)} is damaged, or is not a saved state.");
        }
    }

    private static MediumSnapshot FromHistory(Guid history, string version, string type, string name)
    {
        try
        {
            MediaHistory store = new();
            HistoryVersion kept = store.Version(history, version);
            if (kept.Type == type) { return store.Read(kept); }
        }
        catch (Exception exception) when (exception is InvalidOperationException or InvalidDataException or IOException or ArgumentException)
        {
            // Said below, as what the person can do is the same.
        }

        throw new SaveStateException(
            $"This state's hard disk, {name}, is not in this PC's media history. Export the state on the PC that saved it, and load that file here.");
    }

    private static byte[] Entry(ZipArchive zip, string name, long most)
    {
        ZipArchiveEntry entry = zip.GetEntry(name) ?? throw new InvalidDataException();
        if (entry.Length > most) { throw new InvalidDataException(); }
        byte[] bytes = new byte[entry.Length];
        using Stream stream = entry.Open();
        stream.ReadExactly(bytes);
        return bytes;
    }

    /// <summary>
    ///  Refuses a machine whose ROMs are not those the state was saved with.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <exception cref="SaveStateException">They are not, or the machine can't load a state.</exception>
    internal void CheckRoms(IDebugTarget target)
    {
        if (target is not IStateTarget states) { throw new SaveStateException("This machine can't load a state yet."); }
        if (states.RomHash != _facts.String("roms"))
        {
            throw new SaveStateException("The machine has other ROMs now than when this state was saved, or is another model.");
        }
    }

    /// <summary>
    ///  Puts the state in a machine just built with its cards and not yet run: its disks and tapes, then what its parts hold.
    /// </summary>
    /// <param name="target">The machine, which is of no use when this fails.</param>
    /// <exception cref="SaveStateException">The state does not fit the machine.</exception>
    internal void Load(IDebugTarget target)
    {
        CheckRoms(target);
        IStateTarget states = (IStateTarget)target;
        if (!JsonNode.DeepEquals(MachineConfiguration.Capture(target).Object("cards"), Saved.Object("cards")))
        {
            throw new SaveStateException("The machine has other cards now than when this state was saved.");
        }

        IReadOnlyList<IDevice> devices = target.Devices.Installed;
        foreach (JsonObject drive in Drives())
        {
            string? id = drive.String("drive");
            if (devices.FirstOrDefault(device => device.Id == id) is not IMediumSlot)
            {
                throw new SaveStateException("The machine has other drives now than when this state was saved.");
            }
        }

        foreach (IDevice device in devices.Where(device => device is IMediumSlot))
        {
            SavedMedium? medium = _media.FirstOrDefault(medium => medium.Json.String("drive") == device.Id);
            MediaActions.LoadMedium(device, medium, IsPlace);
        }

        if (IsOff) { return; }
        StateReader values = new(_values);
        values.Object(states.StatefulMachine);
        if (!values.IsAtEnd) { throw new SaveStateException("The state is of a machine with other parts."); }
        states.StateLoaded();
    }

    /// <summary>
    ///  Names a state.
    /// </summary>
    /// <param name="path">Its file.</param>
    /// <param name="name">The name, or nothing for none.</param>
    /// <exception cref="SaveStateException">The file is damaged.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Rename(string path, string name)
    {
        JsonObject facts = Read(path, whole: false)._facts;
        facts["name"] = name.Length == 0 ? null : name;
        string partial = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            File.Copy(path, partial);
            using (ZipArchive zip = ZipFile.Open(partial, ZipArchiveMode.Update))
            {
                zip.GetEntry(FactsEntry)?.Delete();
                Add(zip, FactsEntry, Encoding.UTF8.GetBytes(facts.ToJsonString()));
            }

            File.Move(partial, path, overwrite: true);
        }
        catch
        {
            File.Delete(partial);
            throw;
        }
    }

    /// <summary>
    ///  Writes a copy of a state that has everything it needs in it, its hard disks too, so that another PC can load it.
    /// </summary>
    /// <param name="path">The state's file.</param>
    /// <param name="to">The file to write, which is replaced.</param>
    /// <inheritdoc cref="Read" path="/exception"/>
    internal static void Export(string path, string to)
    {
        SavedState state = Read(path);
        foreach (SavedMedium medium in state._media) { medium.Json.Remove("version"); }
        SavedState? replaced = File.Exists(to) ? Known(to) : null;

        // A copy of this state made by hand has the same id, and this one still needs its hard disks.
        bool isCopy = replaced?._facts.String("id") == state._facts.String("id") && !IsSameFile(path, to);
        if (isCopy) { replaced = null; }
        state._facts.Remove("id");
        new SavedState(
            state._facts,
            state._values,
            [.. state._media.Select(medium => medium with { InHistory = false })],
            state.Screen).Write(to);

        replaced?.LetGo();
    }

    /// <summary>
    ///  Deletes a state for good, and lets the media history thin out the hard disks that no other state needs.
    /// </summary>
    /// <param name="path">Its file.</param>
    /// <exception cref="IOException">It cannot be deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Delete(string path)
    {
        SavedState? state = Known(path);
        File.Delete(path);
        state?.LetGo();
    }

    /// <summary>
    ///  Moves a state's file to another's place, which is deleted for good as <see cref="Delete"/> does.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="to">The file it takes the place of, if there is one.</param>
    /// <exception cref="IOException">It cannot be moved.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Replace(string path, string to)
    {
        SavedState? replaced = File.Exists(to) ? Known(to) : null;
        File.Move(path, to, overwrite: true);
        replaced?.LetGo();
    }

    private static bool IsSameFile(string path, string other) =>
        string.Equals(Path.GetFullPath(path), Path.GetFullPath(other), LaunchMedia.PathComparison);

    private static SavedState? Known(string path)
    {
        try
        {
            return Read(path, whole: false);
        }
        catch (SaveStateException)
        {
            // One that is damaged, or from a newer Retrocore, leaves what it needs in the history.
            return null;
        }
    }

    // Lets the media history thin out this state's hard disks, unless another state or a pin keeps them.
    private void LetGo()
    {
        if (_facts.String("id") is not { } id) { return; }
        MediaHistory store = new();
        foreach (JsonObject drive in Drives())
        {
            if (drive.String("version") is not { } version || !Guid.TryParseExact(drive.String("history"), "N", out Guid history))
            {
                continue;
            }

            try
            {
                store.KeepForState(history, version, id, needed: false);
            }
            catch (Exception exception) when (exception is InvalidOperationException
                or InvalidDataException
                or IOException
                or UnauthorizedAccessException
                or ArgumentException)
            {
                // It stays, or is gone already, and the state is deleted all the same.
            }
        }
    }

    /// <summary>
    ///  Gets a machine's states, the newest first.
    /// </summary>
    /// <param name="folder">The folder they are in.</param>
    /// <param name="machine">The machine's id.</param>
    /// <returns>Each state's file, and what it is.</returns>
    internal static IReadOnlyList<(string Path, SavedState State)> In(string folder, string? machine)
    {
        if (!Directory.Exists(folder)) { return []; }
        List<(string Path, SavedState State)> states = [];
        foreach (string path in Directory.EnumerateFiles(folder, "*" + Extension))
        {
            try
            {
                SavedState state = Read(path, whole: false);
                if (state.Machine == machine) { states.Add((path, state)); }
            }
            catch (Exception exception) when (exception is SaveStateException or IOException or UnauthorizedAccessException)
            {
                // Not a state, or one that is being written.
            }
        }

        return [.. states.OrderByDescending(state => state.State.When)];
    }
}
