// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// A drive's disk's history: listing and comparing its versions, restoring one to the drive or to the image, saving one
// as another image, and pinning, labelling and deleting them.
internal static partial class MediaActions
{
    // The history each disk belongs to: its image's, found by its path, or a new one after Save As.
    private static readonly ConditionalWeakTable<IMedium, StrongBox<Guid>> s_histories = [];

    // Each disk a restore put in a drive, at the version it went in as: while unchanged, it is a version the history
    // has, so Undo puts back the disk it replaced without asking about it.
    private static readonly ConditionalWeakTable<IMedium, StrongBox<long>> s_restored = [];

    // Each history's own choice as a host with no keeper last read it, and when, so the device list, sent often while a
    // machine runs, reads the store at most every two seconds for it.
    private static readonly System.Collections.Concurrent.ConcurrentDictionary<Guid, (bool? Own, long At)> s_ownChoices = [];

    // The recovery id of each drive's machine, which names the history of a disk its launch built: its launch's, whether
    // or not the machine has a keeper.
    private static readonly ConditionalWeakTable<IDevice, string> s_machineIds = [];

    // The folder of each device's machine, where it has one.
    private static readonly ConditionalWeakTable<IDevice, MachineHome> s_homes = [];

    // What keeps each drive's history, in a host whose machine keeps a journal for its session.
    private static readonly ConditionalWeakTable<IDevice, HistoryKeeper> s_keepers = [];

    /// <summary>
    ///  Records what keeps a drive's history, as the keeper looks at the machine.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <param name="keeper">The keeper.</param>
    internal static void KeepHistory(IDevice device, HistoryKeeper keeper)
    {
        s_keepers.AddOrUpdate(device, keeper);
        if (keeper.RecoveryId is { } id) { s_machineIds.AddOrUpdate(device, id); }
    }

    /// <summary>
    ///  Gives a medium an existing history identity, as a restore or focused local recovery path already resolved it.
    /// </summary>
    /// <param name="medium">The medium.</param>
    /// <param name="history">The history identity.</param>
    internal static void KeepHistoryId(IMedium medium, Guid history) =>
        s_histories.AddOrUpdate(medium, new StrongBox<Guid>(history));

    /// <summary>
    ///  Records the recovery id of a machine's launch, whether or not the machine has a keeper (the off machine has
    ///  none), so a disk its launch built has the history of its drive in that machine.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="recoveryId">Its recovery id, or null for none.</param>
    internal static void MachineOf(IEnumerable<IDevice> devices, string? recoveryId)
    {
        if (recoveryId is null) { return; }
        foreach (IDevice device in devices) { s_machineIds.AddOrUpdate(device, recoveryId); }
    }

    /// <summary>
    ///  Records the machine's own folder, where its copies of archives' disks go.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="home">The folder, or null for a machine with none.</param>
    internal static void HomeOf(IEnumerable<IDevice> devices, MachineHome? home)
    {
        if (home is null) { return; }
        foreach (IDevice device in devices) { s_homes.AddOrUpdate(device, home); }
    }

    /// <summary>
    ///  Gets the folder of the machine a device is in.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <returns>The folder, or null for a machine with none.</returns>
    internal static MachineHome? HomeOf(IDevice device) => s_homes.TryGetValue(device, out MachineHome? home) ? home : null;

    /// <summary>
    ///  Has an insert of an archive's image put in the machine's own copy of it, when it has one, by changing the
    ///  request's <c>path</c>. A request with <c>original</c> puts in the archive's image. Each host asks before
    ///  it acts on a request; what else a machine puts in, as its saved media, is put in as it is named. Of those, one that is
    ///  compressed, or the only one in a .zip file or a ShrinkIt archive, is put in as the copy that <see cref="ArchivedImages"/> makes of it.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <param name="action">The action.</param>
    /// <param name="args">Its arguments.</param>
    /// <returns>The copy, now the request's <c>path</c>, or null when the request is as it was.</returns>
    /// <exception cref="ArgumentException">An archive is damaged, or doesn't have one image.</exception>
    /// <exception cref="InvalidOperationException">A cartridge's image changed since it was chosen.</exception>
    internal static string? UseCopy(IDevice device, string action, JsonObject args)
    {
        if (action != "insert" || args.String("path") is not { } path) { return null; }
        string file = args.Bool("original") != true
            && HomeOf(device)?.CopyOf(path) is { } copy
            && MediaLibraries.ArchiveOf(path) is not null ? copy : path;

        file = ArchivedImages.TakeOnly(file) ?? file;
        if (file == path) { return null; }

        // A cartridge's hash is of the file that was chosen.
        if (args.String("sha256") is { } sha256 && ArchivedImages.IsArchive(path))
        {
            if (!string.Equals(CartridgeHash(File.ReadAllBytes(path)), sha256, StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException("The cartridge image changed since it was chosen; choose it again.");
            }

            args["sha256"] = ImageHashes.Of(file);
        }

        args["path"] = file;
        return file;
    }

    /// <summary>
    ///  Forgets that the file a recording was just begun in was the machine's copy of an archive's image. Each host
    ///  calls it once it has acted on a request; one that wrote nothing changes nothing.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <param name="action">The action.</param>
    /// <param name="args">Its arguments.</param>
    /// <param name="answer">
    ///  The answer: null when the machine did it, or one that says what else was done or asks first.
    /// </param>
    internal static void ForgetCopy(IDevice device, string action, JsonObject args, JsonObject? answer)
    {
        if (action == "record"
            && answer?.String("outcome") is null or "discarded"
            && args.FullPath("path") is { } path
            && (device as IMediumSlot)?.Medium is { } written
            && string.Equals(Source(written)?.Path, path, LaunchMedia.PathComparison))
        {
            HomeOf(device)?.Add(path, original: null, sha256: null);
        }
    }

    /// <summary>
    ///  Gets the history a disk belongs to: the one it was given, else its image's, found by the image's path, so a
    ///  disk inserted again, in this session or another, goes on with the same history; a new one for an image with
    ///  none. A disk a launch built has the history of its drive in that machine, so each build's disk is in one.
    /// </summary>
    /// <param name="medium">The disk.</param>
    /// <param name="device">Its drive, or null.</param>
    /// <param name="recoveryId">The machine's recovery id, for a built disk's history; or null.</param>
    /// <returns>The history's id.</returns>
    internal static Guid HistoryId(IMedium medium, IDevice? device, string? recoveryId)
    {
        if (s_histories.TryGetValue(medium, out StrongBox<Guid>? known)) { return known.Value; }
        Guid id;
        if (Source(medium) is { } source)
        {
            id = new MediaHistory().Find(source.Path) ?? Guid.NewGuid();
        }
        else if (recoveryId is not null && device is not null)
        {
            byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes($"built|{recoveryId}|{device.Id}"));
            id = new Guid(hash.AsSpan(0, 16));
        }
        else
        {
            id = Guid.NewGuid();
        }

        return s_histories.GetValue(medium, _ => new StrongBox<Guid>(id)).Value;
    }

    /// <summary>
    ///  Gets how a drive's disk keeps its history, as the device list gives it: <c>{ enabled, own }</c>, its own choice
    ///  being null when it follows the setting; or null for an empty drive.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>The state, or null.</returns>
    internal static JsonObject? HistoryState(IDevice device)
    {
        if ((device as IMediumSlot)?.Medium is not { } medium) { return null; }
        HistoryKeeper? keeper = KeeperOf(device);
        Guid history = HistoryId(medium, device, MachineIdOf(device));
        bool? own = keeper is not null ? keeper.Own(history) : OwnChoice(history);
        return new JsonObject { ["enabled"] = own ?? MediaHistory.Enabled, ["own"] = own, ["id"] = $"{history:N}" };
    }

    /// <summary>
    ///  Answers <c>retro/mediaHistory</c>, as the debug adapter, the off machine and Retrocore Desktop take it, after
    ///  reading the history's settings from <c>settings.json</c> again (<see cref="MediaHistory.Configure"/>, so a change
    ///  another host wrote applies at once): <c>clearAll</c>, which empties every
    ///  medium's history; and with a drive's <c>id</c>, its disk's versions, or a comparison of two
    ///  (<see cref="History"/>). Without an id it answers how large the whole history is.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="args">The request's arguments.</param>
    /// <returns>The answer.</returns>
    /// <exception cref="ArgumentException">There is no such device.</exception>
    internal static JsonObject HistoryRequest(IReadOnlyList<IDevice> devices, JsonObject args) =>
        HistoryRequest(args, use => use(devices));

    /// <summary>
    ///  Answers a history request without holding the machine while listing or comparing persisted versions.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <param name="withDevices">Runs an action with access to the machine's devices.</param>
    /// <returns>The answer.</returns>
    internal static JsonObject HistoryRequest(JsonObject args, Action<Action<IReadOnlyList<IDevice>>> withDevices)
    {
        MediaHistory.Configure();
        MediaHistory store = new();
        JsonObject answer = [];
        bool clear = args.Bool("clearAll") == true;
        string? id = args.String("id");
        HistoryView? view = null;
        withDevices(devices =>
        {
            if (clear)
            {
                HashSet<HistoryKeeper> keepers = [.. devices.Select(KeeperOf).OfType<HistoryKeeper>()];
                answer["cleared"] = keepers.Count == 0
                    ? store.Clear(medium: null)
                    : keepers.Sum(keeper => keeper.Clear(history: null));
            }

            if (id is not null)
            {
                IDevice device = devices.FirstOrDefault(device => device.Id == id)
                    ?? throw new ArgumentException($"There is no device '{id}'.");

                view = OpenHistory(device, args);
            }
        });

        if (view is null)
        {
            answer["enabled"] = MediaHistory.Enabled;
            answer["total"] = store.Size(MediaHistory.TargetBytes).ToJson();
            return answer;
        }

        Guid history = ResolveHistory(view, store, resolve => withDevices(_ => resolve()));
        return WithAnswer(answer, ReadHistory(view, history, store, args));
    }

    /// <summary>
    ///  Lists a drive's disk's versions, or compares two, as <c>retro/mediaHistory</c> asks.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <param name="args">
    ///  <c>compare</c>, <c>{ version, with }</c>, where <c>with</c> is <c>disk</c>, <c>previous</c> or another version's
    ///  id, to compare rather than list.
    /// </param>
    /// <returns>
    ///  <c>{ device, history, enabled, own, versions, unreadable, damaged, size, total }</c>, each version as the store
    ///  describes it with <c>missing</c>, the chunks of it that are gone, and each version whose manifest cannot be read
    ///  in <c>damaged</c> as <c>{ id, when, reason }</c>, newest first, to be deleted as any version is; or for a
    ///  comparison <c>{ title, text, differences }</c>.
    /// </returns>
    /// <exception cref="InvalidOperationException">The drive is empty, or the version is not its disk's.</exception>
    internal static JsonObject History(IDevice device, JsonObject args)
    {
        HistoryView view = OpenHistory(device, args);
        MediaHistory store = new();
        return ReadHistory(view, ResolveHistory(view, store, static resolve => resolve()), store, args);
    }

    private static HistoryView OpenHistory(IDevice device, JsonObject args)
    {
        if (device is not IMediumSlot { Medium: { } disk } slot)
        {
            throw new InvalidOperationException($"{device.Info.Name} is empty.");
        }

        if (args.Int("generation") is { } generation && generation != slot.MountGeneration)
        {
            throw new InvalidOperationException($"The medium in {device.Info.Name} changed before its history was opened.");
        }

        DiskSource? source = Source(disk);
        Guid? history = s_histories.TryGetValue(disk, out StrongBox<Guid>? known) ? known.Value
            : source is null ? HistoryId(disk, device, MachineIdOf(device)) : null;

        JsonObject? compare = args.Object("compare");
        string? label = compare is null ? null : device.Media?.Label is { } named ? Path.GetFileName(named) : device.Info.Name;
        MediumSnapshot? snapshot = compare is not null && (compare.String("with") ?? "disk") == "disk" ? disk.Snapshot() : null;
        return new(device.Id, history, disk, source, KeeperOf(device), label, snapshot, disk.IsDirty);
    }

    private static Guid ResolveHistory(HistoryView view, MediaHistory store, Action<Action> withMachine)
    {
        if (view.History is { } history) { return history; }
        DiskSource source = view.Source ?? throw new InvalidOperationException("The medium has no image.");
        Guid found = store.Find(source.Path) ?? Guid.NewGuid();
        withMachine(() =>
        {
            // Bind the result only to the source we looked up, not to a Save As that ran meanwhile.
            if (ReferenceEquals(Source(view.Medium), source))
            {
                found = s_histories.GetValue(view.Medium, _ => new StrongBox<Guid>(found)).Value;
            }
        });

        return found;
    }

    private static JsonObject ReadHistory(HistoryView view, Guid history, MediaHistory store, JsonObject args)
    {
        if (args.Object("compare") is { } compare) { return Compare(view, history, store, compare); }

        List<string> unreadable = [];
        List<(string Id, string Reason)> damaged = [];
        List<HistoryVersion> versions = store.Versions(history, unreadable, damaged);

        // Each chunk is looked for once, however many versions share it.
        HashSet<string> gone = store.Gone(versions);
        JsonArray listed = [];
        foreach (HistoryVersion version in versions)
        {
            JsonObject described = version.Describe();
            int missing = gone.Count == 0 ? 0 : version.Chunks.Distinct().Count(gone.Contains);
            if (missing != 0) { described["missing"] = missing; }
            listed.Add((JsonNode)described);
        }

        bool? own = view.Keeper?.Own(history) ?? store.OwnChoice(history);
        (long size, HistorySize total) = store.ViewSize(history, versions, MediaHistory.TargetBytes);
        return new JsonObject
        {
            ["device"] = view.Device,
            ["history"] = $"{history:N}",
            ["enabled"] = own ?? MediaHistory.Enabled,
            ["own"] = own,
            ["versions"] = listed,
            ["unreadable"] = unreadable.ToJsonArray(),
            ["damaged"] = new JsonArray([.. damaged.Select(entry => (JsonNode)new JsonObject
            {
                ["id"] = entry.Id,
                ["when"] = HistoryVersion.TimeOf(entry.Id)?.ToString("O", CultureInfo.InvariantCulture),
                ["reason"] = entry.Reason,
            })]),
            ["size"] = size,
            ["total"] = total.ToJson(),
        };
    }

    // Acts on a drive's disk's history, for Device: restore, save, pin, delete, turn on or off, clear.
    private static JsonObject? HistoryAction(IDevice device, string action, JsonObject args)
    {
        switch (action)
        {
            case "restoreVersion": return RestoreVersion(device, args);
            case "saveVersion": return SaveVersion(device, args);
        }

        IMedium disk = (device as IMediumSlot)?.Medium ?? throw new InvalidOperationException($"{device.Info.Name} is empty.");
        Guid history = HistoryId(disk, device, MachineIdOf(device));
        MediaHistory store = new();
        JsonObject answer = Answer(device, action, Source(disk));
        answer["history"] = $"{history:N}";
        switch (action)
        {
            case "pinVersion":
                answer["outcome"] = "pinned";
                answer["version"] = store.Pin(history, args.String("version"), args.Bool("pinned"), args.String("label")).Describe();
                break;
            case "deleteVersion":
                HistoryKeeper? deleting = KeeperOf(device);
                if (deleting is null) { store.Delete(history, args.String("version")); }
                else { deleting.Delete(history, args.String("version")); }
                answer["outcome"] = "deleted";
                answer["version"] = args.String("version");
                break;
            case "history":
                // enabled: true or false is the disk's own choice; null follows the setting. clear: true empties it.
                bool? own = args["enabled"] is null ? null : args.Bool("enabled");
                store.Describe(history, Source(disk)?.Path, own, follow: own is null);
                KeeperOf(device)?.Chose(history, own);
                s_ownChoices.TryRemove(history, out _);
                if (args.Bool("clear") == true)
                {
                    HistoryKeeper? historyKeeper = KeeperOf(device);
                    answer["cleared"] = historyKeeper is not null ? historyKeeper.Clear(history) : store.Clear(history);
                }
                else
                {
                    KeeperOf(device)?.ForgetKept(history);
                }

                answer["outcome"] = "history";
                answer["enabled"] = own ?? MediaHistory.Enabled;
                answer["own"] = own;
                break;
            case "clearHistory":
                answer["outcome"] = "cleared";
                HistoryKeeper? clearing = KeeperOf(device);
                answer["cleared"] = clearing is not null ? clearing.Clear(history) : store.Clear(history);
                break;
            default:
                return null;
        }

        return answer;
    }

    // Makes the drive's disk the version asked for, changed against its image, keeping the disk it replaces in the
    // history first and for Undo. A version that is the image as the disk last read or saved it loads unchanged.
    private static JsonObject RestoreVersion(IDevice device, JsonObject args)
    {
        IMediumSlot drive = device as IMediumSlot ?? throw new ArgumentException($"{device.Info.Name} holds no medium to restore.");
        IMedium disk = drive.Medium ?? throw new InvalidOperationException($"{device.Info.Name} is empty.");
        MediaState media = device.Media ?? throw new InvalidOperationException($"{device.Info.Name} is empty.");
        if (!device.Info.Operations.HasFlag(MediaOperations.Insert))
        {
            throw new InvalidOperationException($"The {Medium(device)} in {device.Info.Name} goes in only as the machine starts, so it cannot be restored now.");
        }

        Guid history = HistoryId(disk, device, MachineIdOf(device));
        MediaHistory store = new();
        HistoryVersion version = store.Version(history, args.String("version"));
        if (version.Type != disk.GetType().Name)
        {
            throw new InvalidOperationException($"That version is a {version.Type}, which {device.Info.Name} cannot hold.");
        }

        // A changed disk is kept by the history and Undo only where a keeper keeps its history on; elsewhere, as on the
        // off machine, it is asked about first, as an eject asks.
        HistoryKeeper? keeper = KeeperOf(device);
        if ((keeper is null || !keeper.IsOn(history)) && Detach([device], args) is { } held)
        {
            return held;
        }

        IMedium restored = Load(version.Type, version.Kind, store.Read(version).Image.ToArray(), version.WriteProtected);

        // What the restore drops, kept first: in the history, and for Undo when it had changes.
        keeper?.Dropping(device, disk, media.Label, "restored");
        KeptDisk? outgoing = Outgoing(device);

        // A new medium id, so the journal keeps the restored disk afresh rather than take it for the one it replaced.
        DiskSource? source = Source(disk);
        drive.Unmount();
        drive.Mount(restored, media.Label, media.Format);
        s_histories.AddOrUpdate(restored, new StrongBox<Guid>(history));
        if (source is not null)
        {
            DiskSource fresh = new(Guid.NewGuid(), source.Path, source.Codec, source.Baseline) { Check = source.Check };
            Keep(restored, fresh);
        }

        if (source is not null && version.Image is { } image && image.Sha256 == source.Baseline.Sha256 && SameFile(image.Path, source.Path))
        {
            restored.MarkSaved();
        }
        else
        {
            restored.MarkChanged();
        }

        if (outgoing is not null) { s_undo.AddOrUpdate(device, outgoing); }
        s_restored.AddOrUpdate(restored, new StrongBox<long>(restored.Version));

        // The restored disk is that version already, so the keeper's next look does not take it again.
        keeper?.Seen(restored, history);
        JsonObject answer = Answer(device, "restored", Source(restored));
        answer["version"] = version.Id;
        answer["undo"] = outgoing?.Id;
        return answer;
    }

    // Writes a version to the drive's disk's image (Restore to Image), as a save does, or with path to another
    // (Save As...). Restoring to the image leaves the disk in the drive as it is, now changed against the image.
    private static JsonObject SaveVersion(IDevice device, JsonObject args)
    {
        IMediumSlot drive = device as IMediumSlot ?? throw new ArgumentException($"{device.Info.Name} holds no medium to save.");
        IMedium disk = drive.Medium ?? throw new InvalidOperationException($"{device.Info.Name} is empty.");
        Guid history = HistoryId(disk, device, MachineIdOf(device));
        MediaHistory store = new();
        HistoryVersion version = store.Version(history, args.String("version"));
        if (version.Type != disk.GetType().Name)
        {
            throw new InvalidOperationException($"That version is a {version.Type}, which {device.Info.Name} cannot hold.");
        }

        MediumSnapshot snapshot = store.Read(version);
        int generation = drive.MountGeneration;
        JsonObject answer = Save(
            device,
            disk,
            args,
            () => ReferenceEquals(drive.Medium, disk) && drive.MountGeneration == generation,
            (_, _, _) => { },
            snapshot);

        answer["version"] = version.Id;
        return answer;
    }

    // Compares a version with the disk in the drive now, with the version before it, or with another.
    private static JsonObject Compare(HistoryView view, Guid history, MediaHistory store, JsonObject compare)
    {
        HistoryVersion version = store.Version(history, compare.String("version"));
        string? label = view.Label;
        byte[] older;
        byte[] newer;
        string title;
        switch (compare.String("with") ?? "disk")
        {
            case "disk":
                MediumSnapshot now = view.Snapshot ?? throw new InvalidOperationException("No disk snapshot to compare.");
                older = store.Read(version).Image.ToArray();
                newer = now.Image.ToArray();
                if (now.Kind != version.Kind)
                {
                    throw new InvalidOperationException("That version is another kind of medium than the one in the drive.");
                }

                title = $"{label}: {Describe(version)} against now ({(view.Dirty ? "not saved" : "saved")})";
                break;
            case "previous":
                List<HistoryVersion> versions = store.Versions(history);
                int index = versions.FindIndex(candidate => candidate.Id == version.Id);
                HistoryVersion previous = index >= 0 && index + 1 < versions.Count
                    ? versions[index + 1]
                    : throw new InvalidOperationException("That is the oldest version, so there is none before it.");

                older = store.Read(previous).Image.ToArray();
                newer = store.Read(version).Image.ToArray();
                title = $"{label}: {Describe(previous)} against {Describe(version)}";
                break;
            case var other:
                HistoryVersion first = store.Version(history, other);
                older = store.Read(first).Image.ToArray();
                newer = store.Read(version).Image.ToArray();
                title = $"{label}: {Describe(first)} against {Describe(version)}";
                break;
        }

        HistoryComparison comparison = HistoryDifferences.Compare(version.Kind, older, newer);
        return new JsonObject
        {
            ["device"] = view.Device,
            ["title"] = title,
            ["text"] = HistoryDifferences.Document(title, comparison),
            ["differences"] = HistoryDifferences.Summary(comparison),
        };
    }

    // A version as a comparison's title names it: its time, local, and what took it.
    private static string Describe(HistoryVersion version) =>
        $"{version.When.ToLocalTime().ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture)} ({version.Label ?? version.Why})";

    // A history's own choice, read again once two seconds old; a change through this host is seen at once.
    private static bool? OwnChoice(Guid history)
    {
        long now = Environment.TickCount64;
        if (s_ownChoices.TryGetValue(history, out (bool? Own, long At) known) && now - known.At < 2000)
        {
            return known.Own;
        }

        bool? own = new MediaHistory().OwnChoice(history);
        s_ownChoices[history] = (own, now);
        return own;
    }

    // Whether a drive holds a disk a restore put there, unchanged since.
    private static bool HoldsRestored(IDevice device) =>
        (device as IMediumSlot)?.Medium is { } medium && s_restored.TryGetValue(medium, out StrongBox<long>? version) && version.Value == medium.Version;

    /// <summary>
    ///  Forgets what the keepers of a machine's drives kept, as every medium's history is cleared.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    internal static void ForgetHistory(IEnumerable<IDevice> devices)
    {
        foreach (IDevice device in devices) { KeeperOf(device)?.Forget(); }
    }

    private static string? MachineIdOf(IDevice device) => s_machineIds.TryGetValue(device, out string? id) ? id : null;

    private static HistoryKeeper? KeeperOf(IDevice device) => s_keepers.TryGetValue(device, out HistoryKeeper? keeper) ? keeper : null;
}
