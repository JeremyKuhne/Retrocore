// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.Macintosh;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.NorthStar;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The host's part in media: where each disk came from, saving one safely, and the one way a changed disk leaves its
///  drive. Every host, the debug adapter and Retrocore Desktop, sends a device's actions and a card's removal through
///  here before the machine acts.
/// </summary>
/// <remarks>
///  <para>
///   The outcomes a person decides on come back as answers rather than errors: <c>saved</c>, <c>changed</c>,
///   <c>conflict</c>, <c>losses</c> and <c>readOnly</c>, each naming its device, and the medium id and mount generation
///   it is about where it has them. Every client hears them: Retrocore Desktop and the VS Code extension answer each.
///  </para>
///  <para>
///   An answer holds only for the disk it was about: a request that answers one gives that mount's
///   <c>generation</c>, or lists it in <c>discards</c>, so a question left open while another disk went in never
///   saves or lets go of the new one.
///  </para>
/// </remarks>
internal static partial class MediaActions
{
    // Where each disk read from an image came from, by the disk itself, so it goes when the disk does.
    private static readonly ConditionalWeakTable<IMedium, DiskSource> s_sources = [];

    // The lock each disk read from an image loaded with, which the machine's state records a drive's choice against.
    private static readonly ConditionalWeakTable<IMedium, StrongBox<bool>> s_defaultLocks = [];

    // Held while an image is checked, so checks run one at a time.
    private static readonly Lock s_rechecking = new();

    /// <summary>
    ///  Records where a disk read from an image came from, as it goes in a drive, and gives it its default lock.
    /// </summary>
    /// <param name="medium">The disk, with the lock its image stores, or unlocked when it stores none.</param>
    /// <param name="path">The image's full path.</param>
    /// <param name="codec">The codec that writes the image back, or null for one that can only be read.</param>
    /// <param name="bytes">The image's bytes, as read.</param>
    /// <remarks>
    ///  <para>
    ///   The default lock depends on the source: a disk from a read-only image (<see cref="IsReadOnlyImage"/>) that is
    ///   not in an archive, or from a library that loads its disks locked (<see cref="MediaLibraries.LoadsLocked"/>),
    ///   loads locked, and any other with the lock its image stores. A tape keeps its own, as its deck plays or records
    ///   it. The machine's saved state keeps a drive's choice, which wins over the default.
    ///  </para>
    /// </remarks>
    internal static void Register(IMedium medium, string path, IImageCodec? codec, ReadOnlySpan<byte> bytes)
    {
        if (!IsTape(medium.GetType().Name) && LoadsLockedFrom(path)) { medium.IsWriteProtected = true; }
        Keep(medium, new DiskSource(Guid.NewGuid(), path, codec, FileRevision.Of(path, bytes)), loaded: medium.IsWriteProtected);
    }

    /// <summary>
    ///  Gets the lock a disk loads with from its image: the one it loaded with, or since a save or a recovery gave it
    ///  its image, the one it would load with from there, by the lock the disk has; or null for one no image gave.
    /// </summary>
    /// <param name="medium">The disk.</param>
    /// <returns>Whether it loads locked, or null.</returns>
    internal static bool? DefaultLock(IMedium medium) => s_defaultLocks.TryGetValue(medium, out StrongBox<bool>? locked) ? locked.Value : null;

    /// <summary>
    ///  Gets whether an image is one the host does not write in place: a file marked read-only, one under
    ///  <c>RETROCORE_CACHE</c> (<see cref="Project.BootMedia.CacheDirectory"/>), which the SDK's boot media come from,
    ///  or one in a read-only library, or whose own link leads into one
    ///  (<see cref="MediaLibraries.WritesIntoReadOnly"/>).
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsReadOnlyImage(string path) =>
        ImageCheck.IsReadOnly(path) || IsCached(path) || MediaLibraries.WritesIntoReadOnly(path);

    // Whether a disk from an image loads locked: one in a library that loads its disks locked, or a read-only image,
    // unless it is in an archive, as a machine saves what it writes there to a copy of its own.
    private static bool LoadsLockedFrom(string path) =>
        MediaLibraries.LoadsLocked(path) || (IsReadOnlyImage(path) && MediaLibraries.ArchiveOf(path) is null);

    /// <summary>
    ///  Gets whether an image is under <c>RETROCORE_CACHE</c>, which saves only as another file.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsCached(string path)
    {
        try
        {
            string within = Path.GetRelativePath(Path.GetFullPath(Project.BootMedia.CacheDirectory), Path.GetFullPath(path));
            // Outside, the relative path is the cache itself, climbs out of it, or is another drive's whole path.
            if (within is "." or "..") { return false; }
            if (within.StartsWith(".." + Path.DirectorySeparatorChar, StringComparison.Ordinal)) { return false; }
            return !Path.IsPathFullyQualified(within);
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            // A RETROCORE_CACHE that names no folder holds no image.
            return false;
        }
    }

    /// <summary>
    ///  Occurs when an image a disk came from changes on disk, or is marked read-only or writable, as the device list
    ///  then shows; raised on the thread pool, after the change is in the disk's source.
    /// </summary>
    internal static event Action? SourcesChanged;

    /// <summary>
    ///  Checks an image as it is now, for each disk read from it, and says so when any of them sees it differently.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>False when the file could not be read, so the check should be tried again.</returns>
    /// <remarks>
    ///  <para>
    ///   Checks run one at a time, so each reads the file after the one before it, and the last to finish has the file
    ///   as it is now; an older check never lands over a newer one.
    ///  </para>
    /// </remarks>
    internal static bool Recheck(string path)
    {
        bool changed = false;
        lock (s_rechecking)
        {
            List<DiskSource> sources = [.. s_sources.Select(pair => pair.Value).Where(source => SameFile(path, source.Path))];
            if (sources.Count == 0) { return true; }
            if (ImageCheck.Of(path) is not { } check) { return false; }
            foreach (DiskSource source in sources)
            {
                if (source.Check == check) { continue; }
                source.Check = check;
                changed = true;
            }
        }

        // Told on the thread pool, not the watcher's thread: a session's handler waits for its machine, which must not
        // hold up every other image's checks. The change is already in each source, whenever the handlers run.
        if (changed && SourcesChanged is { } handlers)
        {
            ThreadPool.UnsafeQueueUserWorkItem(static handlers => handlers(), handlers, preferLocal: false);
        }

        return true;
    }

    // Keeps where a disk came from, and watches its image, which is checked once its watch settles, as the file may
    // have changed between being read and being watched; a check that cannot read it is tried again.
    // The lock the disk loads with from there is the one it loaded with, or, when a save or a recovery gives it the
    // image, the one it would (LoadsLockedFrom), else the lock the image keeps, else unlocked.
    private static void Keep(IMedium medium, DiskSource source, bool? loaded = null)
    {
        s_sources.AddOrUpdate(medium, source);
        bool defaultLock = loaded ?? (LoadsLockedFrom(source.Path) || (source.Codec?.KeepsLock == true && medium.IsWriteProtected));
        s_defaultLocks.AddOrUpdate(medium, new StrongBox<bool>(defaultLock));

        // A lock the image keeps is the medium's to save, so changing it is a change; one the image cannot keep is not.
        if (medium is IImageLock image)
        {
            image.LockInImage = source.Codec?.KeepsLock == true;
        }

        ImageWatcher.Watch(source.Path, path => s_sources.Any(pair => SameFile(path, pair.Value.Path)), Recheck);
    }

    /// <summary>
    ///  Gets where a disk came from, or null for one no image gave, as a disk a launch built.
    /// </summary>
    /// <param name="medium">The disk.</param>
    /// <returns>Its source, or null.</returns>
    internal static DiskSource? Source(IMedium medium) => s_sources.TryGetValue(medium, out DiskSource? source) ? source : null;

    /// <summary>
    ///  Gets whether a device holds a medium with changes not saved to its image, which leaving the drive would lose.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <returns>True when it does.</returns>
    internal static bool HasUnsaved(IDevice device) =>
        device.Media is { Changed: true } && device.Info.Operations.HasFlag(MediaOperations.Save);

    /// <summary>
    ///  Acts on a device's media where the host has a part: saves a disk, answers <c>changed</c> before a changed disk
    ///  is ejected or another inserted over it, asks before a recording replaces an occupied destination, reverts a
    ///  disk to its image, puts back what a revert or discard dropped, and saves, puts back or lets go of a disk the
    ///  machine ejected. A printer's or serial port's output it sends to the file <c>record</c> names, replacing it,
    ///  until <c>eject</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A changed disk let go of, by an eject or an insert over it, and one a revert replaces, are kept for
    ///   <c>undo</c>, which names the kept disk by the id the device list gives as its <c>undo</c>. A disk the machine
    ///   ejected is named by <c>ejected</c>, its id among the drive's <c>ejected</c> disks, with <c>save</c>,
    ///   <c>insertAgain</c> or <c>discard</c>.
    ///  </para>
    /// </remarks>
    /// <param name="device">The device.</param>
    /// <param name="action">
    ///  The action, such as <c>save</c>, <c>eject</c>, <c>revert</c>, <c>undo</c>, <c>insertAgain</c> or <c>discard</c>.
    /// </param>
    /// <param name="args">
    ///  Its arguments: <c>generation</c>, the mount an answer was about; <c>discards</c> or <c>discard</c>, which let
    ///  changed disks go; <c>medium</c>, the kept disk <c>undo</c> puts back; <c>ejected</c>, an ejected disk; and
    ///  <c>overwrite</c>'s <c>sha256</c>, the revision of a selected recording destination the person agreed to replace.
    /// </param>
    /// <param name="machine">The machine's own action on the device, as a revert's insert of the image.</param>
    /// <param name="devices">The machine's devices, so output paths are owned by only one output device.</param>
    /// <returns>The answer when the host acted or the machine must not, or null for the machine to act.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The drive holds another disk than the <c>generation</c> answered about, or the disk undone or ejected is no
    ///  longer kept.
    /// </exception>
    internal static JsonObject? Device(
        IDevice device,
        string action,
        JsonObject args,
        Action<string, JsonObject>? machine = null,
        IReadOnlyList<IDevice>? devices = null)
    {
        // Nothing at all is written into a read-only library, nor by a machine into an archive, a recording or a
        // printer's output among it, or what a drive writes into a folder it serves.
        if (action == "record" && args.String("path") is { } recording)
        {
            MediaLibraries.RefuseNew(recording, "record somewhere else");
        }

        if (action == "insert" && args.String("path") is { } served && Directory.Exists(served))
        {
            MediaLibraries.RefuseServed(served);
        }

        if (device is OutputDevice output) { return Output(output, action, args, devices); }
        if (device is ICartridgeSlot cartridge) { return Cartridge(device, cartridge, action, args, machine); }
        if (args.Int("mountGeneration") is { } mountGeneration
            && device is IMediumSlot mounted
            && mounted.MountGeneration != mountGeneration)
        {
            throw new InvalidOperationException(
                $"The drive in {device.Info.Name} changed since you chose a new image, so nothing was done.");
        }

        if (args.Int("generation") is { } generation && device is IMediumSlot slot && slot.MountGeneration != generation)
        {
            throw new InvalidOperationException(
                $"Another {Medium(device)} went in {device.Info.Name} since you were asked about it, so nothing was done.");
        }

        if (args.String("ejected") is { } ejected)
        {
            return Kept(device, ejected, action, args);
        }

        if (action == "record"
            && args.String("path") is { } recordingPath
            && RecordsANewTape(device)
            && RecordingConflict(device, recordingPath, args) is { } conflict)
        {
            return conflict;
        }

        if (action is "restoreVersion" or "saveVersion" or "pinVersion" or "deleteVersion" or "history" or "clearHistory")
        {
            return HistoryAction(device, action, args);
        }

        switch (action)
        {
            case "createBlank":
                return CreateBlank(device, args, machine);
            case "save" when device.Info.Operations.HasFlag(MediaOperations.Save) && device is IMediumSlot:
                return Save(device, args);
            case "revert":
                return Revert(device, machine ?? throw new InvalidOperationException("This host cannot revert a disk."));
            case "undo":
                return Undo(device, args);
            case "differences":
                JsonObject differences = Answer(device, "differences", (device as IMediumSlot)?.Medium is { } disk ? Source(disk) : null);
                differences["differences"] = Differences(device);
                return differences;
            case "eject":
            case "insert" when device.Media is not null:

            // RECORD to a file puts a new tape in, so the one there leaves: the BBC's and the Atari's, and every
            // recorder without keys, the TRS-80's, the Color Computer's, the Apple-1's, the Altair's, the Model 100's,
            // the TI-99/4A's, the MSX's, the Spectrum's, the CPC's and the IBM PC's. The PET's, and the BBC's and Atari's with no
            // file, record onto the tape in place, when it is not write-protected.
            case "record" when device.Media is not null && args.String("path") is not null && RecordsANewTape(device):
                JsonObject? held = Detach([device], args);
                return held ?? Discard(device, action, args, machine);
            default:
                return null;
        }
    }

    // Writes a new image of a blank medium the drive makes (DeviceInfo.Blanks) and follows its creation strategy.
    // Inserted images are checked to hold the blank whole before a changed disk is answered; that disk is kept for Undo
    // only after the machine's insert succeeds, and a file already at the path is never written over. A recording blank
    // uses the machine's RECORD action to create the file and start recording.
    private static JsonObject CreateBlank(IDevice device, JsonObject args, Action<string, JsonObject>? machine)
    {
        string name = device.Info.Name;
        string kind = args.String("blank") ?? throw new ArgumentException("blank is required.");
        if (device.Info.Blanks.FirstOrDefault(candidate => candidate.Id == kind) is not { } blank)
        {
            throw new ArgumentException($"{name} makes no {kind} blank.");
        }

        bool records = blank.Creation == BlankCreation.Record;
        if (!records && device is not IBlankMediumSource)
        {
            throw new ArgumentException($"{name} cannot make a blank {blank.Label}.");
        }

        if (machine is null) { throw new InvalidOperationException("This host cannot create a blank image."); }
        if (args.Int("mountGeneration") is null) { throw new ArgumentException("mountGeneration is required."); }
        string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
        string file = Path.GetFileName(path);
        string extension = Path.GetExtension(path).TrimStart('.');
        IReadOnlyList<string> formats = blank.Formats.Count > 0 ? blank.Formats : device.Info.SaveFormats;
        if (!formats.Contains(extension, StringComparer.OrdinalIgnoreCase))
        {
            throw new ArgumentException(
                $"{file} is not an image a blank {blank.Label} is made as; make it as {string.Join(", ", formats.Select(format => "." + format))}.");
        }

        MediaLibraries.RefuseNew(path, "make it somewhere else");

        if (records)
        {
            if (args.Int("size") is not null)
            {
                throw new ArgumentException("A blank tape has one size.");
            }

            if (File.Exists(path))
            {
                throw new IOException($"{file} already exists; the blank image was not written.");
            }

            if (Detach([device], args) is { } holding) { return holding; }

            // A copy that was at the path before is no more.
            HomeOf(device)?.Add(path, original: null, sha256: null);
            JsonObject record = new() { ["path"] = path, ["new"] = true };
            if (Discard(device, "record", record, machine) is { } replaced) { return replaced; }
            machine("record", record);
            return Answer(device, "inserted", (device as IMediumSlot)?.Medium is { } recording ? Source(recording) : null);
        }

        if (File.Exists(path))
        {
            throw new IOException($"{file} already exists; the blank image was not written.");
        }

        if (Detach([device], args) is { } held)
        {
            return held;
        }

        IMedium medium = ((IBlankMediumSource)device).CreateBlank(kind, args.Int("size"));
        // The drive's own formats can be those of the disk in it, where the blank is of another kind.
        IImageCodec codec = CodecFor(device, medium, extension, formats)
            ?? throw new ArgumentException($"{file} is not an image {name} saves.");

        EncodedImage encoded = codec.Encode(medium.Snapshot());
        if (!encoded.IsLossless)
        {
            throw new ArgumentException($"{codec.Format} cannot hold a blank {blank.Label} whole: {string.Join(" ", encoded.Losses)}");
        }

        ImageWrite written = ImageWriter.Write(path, encoded.Bytes, expected: null);
        switch (written.Outcome)
        {
            case "conflict":
                throw new IOException($"{file} already exists; the blank image was not written.");
            case not "written":
                throw new UnauthorizedAccessException($"{file} could not be written: {written.Reason}.");
        }

        // A copy that was at the path before is no more.
        HomeOf(device)?.Add(path, original: null, sha256: null);
        JsonObject insert = new() { ["path"] = path };
        try
        {
            if (Discard(device, "insert", insert, machine) is { } discarded) { return discarded; }
            machine("insert", insert);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            // A different writer can already own the path, even with byte-identical contents.
            throw new IOException($"The blank image at {path} was created but not attached: {exception.Message}", exception);
        }

        return Answer(device, "inserted", (device as IMediumSlot)?.Medium is { } inserted ? Source(inserted) : null);
    }

    /// <summary>
    ///  Answers <c>changed</c> before a card with a changed disk in one of its drives comes out.
    /// </summary>
    /// <param name="ids">The ids of the devices on the card's row, or null for a row with none.</param>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="action">The action, such as <c>removeCard</c>.</param>
    /// <param name="args">Its arguments: <c>discards</c> or <c>discard</c> lets the changed disks go.</param>
    /// <returns>The answer when the card must not come out yet, or null for the machine to act.</returns>
    /// <remarks>
    ///  <para>
    ///   A changed disk the machine ejected from one of the card's drives goes with it, so it is asked about too, as
    ///   <c>changed</c> with its <c>ejected</c> id: saved with that id, or let go by listing
    ///   <c>{ device, ejected }</c> in <c>discards</c>.
    ///  </para>
    /// </remarks>
    internal static JsonObject? Hardware(IReadOnlyCollection<string>? ids, IEnumerable<IDevice> devices, string action, JsonObject args)
    {
        if (action != "removeCard" || ids is null) { return null; }
        List<IDevice> card = [.. devices.Where(device => ids.Contains(device.Id))];

        return Detach(card, args) ?? HoldEjected(card, args);
    }

    /// <summary>
    ///  Gets what keeps in the history the changed disks a card's removal lets go, which nothing puts back, and closes
    ///  the files the card's printer or serial port sends to: run once the machine has removed the card, so a removal
    ///  that fails keeps no version of disks still in their drives and leaves the files open.
    /// </summary>
    /// <param name="ids">The ids of the devices on the card's row, or null for a row with none.</param>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="action">The action, such as <c>removeCard</c>.</param>
    /// <param name="say">Tells the person what <see cref="CloseOutput"/> has to say of the card's output.</param>
    /// <returns>What to run after the removal, or null when there is nothing to keep or close.</returns>
    internal static Action? Removed(IReadOnlyCollection<string>? ids, IEnumerable<IDevice> devices, string action, Action<string> say)
    {
        if (action != "removeCard" || ids is null) { return null; }
        List<IDevice> card = [.. devices.Where(device => ids.Contains(device.Id))];
        List<OutputDevice> outputs = [.. card.OfType<OutputDevice>()];
        List<(HistoryKeeper Keeper, IDevice Device, IMedium Disk, string Label)> leaving = [];
        foreach (IDevice device in card)
        {
            if (KeeperOf(device) is not { } keeper) { continue; }
            if (device is IMediumSlot { Medium: { IsDirty: true } disk } && device.Media is { } media)
            {
                leaving.Add((keeper, device, disk, media.Label));
            }

            foreach (KeptDisk kept in Ejected(device).Where(kept => kept.Medium.IsDirty))
            {
                leaving.Add((keeper, device, kept.Medium, kept.Label));
            }
        }

        if (leaving.Count == 0 && outputs.Count == 0) { return null; }
        return () =>
        {
            foreach (string said in CloseOutput(outputs)) { say(said); }
            foreach ((HistoryKeeper keeper, IDevice device, IMedium disk, string label) in leaving)
            {
                keeper.Dropping(device, disk, label, "discarded");
            }
        };
    }

    /// <summary>
    ///  Prepares devices' media to leave their drives: an unchanged disk goes, and a changed one answers
    ///  <c>changed</c> until it is saved or let go.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A changed disk is let go when <c>discards</c> lists its drive and mount, <c>{ device, generation }</c>, as a
    ///   client does for each disk the person chose to discard, so each is asked about in turn and a disk that went in
    ///   since is asked about again. <c>discard: true</c> lets every changed disk go.
    ///  </para>
    /// </remarks>
    /// <param name="devices">The devices whose media would leave.</param>
    /// <param name="args">The request's arguments: <c>discards</c> or <c>discard</c>.</param>
    /// <returns>The answer for the first changed disk not let go, or null when every disk can go.</returns>
    internal static JsonObject? Detach(IEnumerable<IDevice> devices, JsonObject args)
    {
        if (args.Bool("discard") == true) { return null; }
        JsonArray discards = args.Array("discards") ?? [];
        bool Discarded(IDevice candidate) => candidate is IMediumSlot slot
            && discards.Any(entry => entry.String("device") == candidate.Id && entry.Int("generation") == slot.MountGeneration);

        IDevice? device = devices.FirstOrDefault(candidate => HasUnsaved(candidate) && !Discarded(candidate));
        if (device is null) { return null; }
        JsonObject answer = new() { ["outcome"] = "changed", ["device"] = device.Id, ["label"] = device.Media?.Label };
        if (device is IMediumSlot { Medium: { } medium } slot)
        {
            answer["medium"] = Source(medium)?.MediumId;
            answer["generation"] = slot.MountGeneration;
        }

        return answer;
    }

    /// <summary>
    ///  Saves a drive's medium, such as a Disk II disk or a ProFile's image: to its own image, in the format (and for a
    ///  sector image, the order) it was read in, or to <c>path</c> as its extension says, taking the save step by step.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The disk is snapshotted, the snapshot encoded, and the encoding written only over the revision of the image
    ///   the disk matches, or the one <c>overwrite</c> names; the save completes only if the drive still holds the
    ///   disk it snapshotted. An unchanged disk saved to its own unchanged image writes nothing, so the file stays
    ///   byte for byte the one it read.
    ///  </para>
    /// </remarks>
    /// <param name="device">The drive, an <see cref="IMediumSlot"/>.</param>
    /// <param name="args">
    ///  <c>path</c>, <c>acceptLosses</c> to save though the format cannot hold all of the disk, and <c>overwrite</c>'s
    ///  <c>sha256</c>, the revision of the file there the user agreed to replace (null for none). Save As to a file
    ///  that is there needs it, as the file the person chose; without it, Save As writes only where there is no file.
    ///  <c>makeWritable</c> makes a read-only file writable to save over it, once the revision checks pass.
    /// </param>
    /// <returns>The answer: <c>saved</c>, <c>losses</c>, <c>conflict</c> or <c>readOnly</c>.</returns>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    /// <exception cref="ArgumentException">The path's format cannot hold the drive's medium.</exception>
    internal static JsonObject Save(IDevice device, JsonObject args)
    {
        IMediumSlot drive = device as IMediumSlot ?? throw new ArgumentException($"{device.Info.Name} holds no medium to save.");
        IMedium disk = drive.Medium ?? throw new InvalidOperationException($"{device.Info.Name} is empty.");
        int generation = drive.MountGeneration;
        return Save(device, disk, args, () => ReferenceEquals(drive.Medium, disk) && drive.MountGeneration == generation, drive.Saved);
    }

    // Saves a disk, in its drive or out of it, completing only while still says the disk is where it was, and then
    // telling saved what it now comes from. With a version, it writes that version rather than the disk: to the disk's
    // image (Restore to Image), after which the disk is changed against the image it now comes from, or to another.
    private static JsonObject Save(
        IDevice device,
        IMedium disk,
        JsonObject args,
        Func<bool> still,
        Action<string, string, bool> saved,
        MediumSnapshot? version = null)
    {
        DiskSource? source = Source(disk);
        if ((args.String("path") ?? source?.Path) is not { } asked) { return ReadOnly(device, "noImage"); }

        string path = Path.GetFullPath(asked);
        DiskSource? mine = source is not null && SameFile(path, source.Path) ? source : null;
        IImageCodec? codec = mine is not null ? mine.Codec : CodecFor(device, disk, Path.GetExtension(path));
        if (codec is null)
        {
            string formats = string.Join(", ", device.Info.SaveFormats.Select(format => "." + format));
            return mine is not null
                ? ReadOnly(device, "format")
                : throw new ArgumentException($"{Path.GetFileName(path)} is not an image {device.Info.Name} saves; save it as {formats}.");
        }

        // An unchanged disk saved to its own image as it was read writes nothing.
        if (version is null && mine is not null && !disk.IsDirty && mine.Baseline.SameAs(FileRevision.Read(path)))
        {
            return Answer(device, "saved", mine);
        }

        // An image under the cache is the SDK's, which a save writes over only as another file; nothing at all is written
        // into a read-only library.
        if (mine is not null && IsCached(path)) { return ReadOnly(device, "cache"); }

        // A machine writes nothing into an archive: its disk's own image is saved as a copy in the machine's folder, where
        // it has one, and an older version of the disk as another file the person chooses.
        MediaLibrary? archive = MediaLibraries.ArchiveOf(path);
        bool copies = archive is not null && mine is not null && version is null && HomeOf(device) is not null;
        if (archive is not null && !copies)
        {
            mine?.Archive = archive.Name;
            return ReadOnly(device, "archive");
        }

        if (archive is null && MediaLibraries.WritesIntoReadOnly(path))
        {
            // A library marked read-only since the disk was read: its drive says so from now on.
            mine?.InReadOnlyLibrary = true;
            return ReadOnly(device, "library");
        }

        // 1. The snapshot, under the machine's lock, which the caller holds; 2. its encoding.
        MediumSnapshot snapshot = version ?? disk.Snapshot();
        EncodedImage encoded = codec.Encode(snapshot);
        if (!encoded.IsLossless && args.Bool("acceptLosses") != true)
        {
            JsonObject losses = Answer(device, "losses", source);
            losses["format"] = codec.Format;
            losses["losses"] = encoded.Losses.ToJsonArray();
            return losses;
        }

        // 3. The commit, over the revision the disk matches (for a new image, no file at all) or the one the user agreed
        // to replace. The machine's own copy is always a new file.
        Overwrite? authorized = copies ? null : Authorized(args);
        FileRevision? expected = copies ? null : mine?.Baseline;
        if (copies && HomeOf(device) is { } own)
        {
            path = own.NewPath(path, device.Kind == DeviceKind.TapeDrive);
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? own.Folder);
        }

        ImageWrite written = ImageWriter.Write(path, encoded.Bytes, expected, authorized, args.Bool("makeWritable") == true);
        switch (written.Outcome)
        {
            case "conflict":
                JsonObject conflict = Answer(device, "conflict", source);
                conflict["path"] = path;
                conflict["baseline"] = expected?.ToJson();
                conflict["current"] = written.Revision?.ToJson();
                return conflict;
            case "readOnly":
                return ReadOnly(device, written.Reason ?? "file");
        }

        // 4. Complete, only for the disk the snapshot was taken of: it now comes from the image just written, which a
        // lossy save leaves it changed against.
        DiskSource now = new(source?.Id ?? Guid.NewGuid(), path, codec, written.Revision ?? FileRevision.Of(path, encoded.Bytes));
        if (version is not null)
        {
            // A version written over the disk's own image: the disk now comes from the file as written, which it is
            // not. One written elsewhere leaves the disk as it was.
            if (mine is not null && still())
            {
                Keep(disk, now);
                disk.MarkChanged();
                KeeperOf(device)?.Restored(device, disk, device.Media?.Label ?? Path.GetFileName(path), version, encoded.IsLossless ? now : null);
            }

            // The drive's disk does not follow it, so it is no copy to put in for an archive's image.
            if (mine is null) { HomeOf(device)?.Add(path, original: null, sha256: null); }
        }
        else if (still())
        {
            // The machine remembers which image its copy is of, so the image put in again is the copy.
            if (mine is null || copies) { HomeOf(device)?.Add(path, source?.Path, source?.Baseline.Sha256); }

            // Save As, and a machine's own copy, start a new history for the disk, which now follows the image just written.
            if (mine is null || copies) { s_histories.AddOrUpdate(disk, new StrongBox<Guid>(Guid.NewGuid())); }
            Keep(disk, now);
            saved(path, codec.Format, encoded.IsLossless);
            // A lossy save's version is the whole disk, not the file it wrote; a disk the machine ejected is labelled by
            // its own image, not the drive's disk.
            string label = ReferenceEquals((device as IMediumSlot)?.Medium, disk) && device.Media is { } media ? media.Label : Path.GetFileName(path);
            KeeperOf(device)?.Saved(device, disk, label, snapshot, encoded.IsLossless ? now : null);
        }

        // A save changes the image's hash, which its library's item for it keeps.
        List<string> notes = [.. encoded.Notes];
        if (MediaLibraries.Saved(path, expected?.Sha256, now.Baseline.Sha256) is { } kept) { notes.Add(kept); }
        if (copies)
        {
            notes.Insert(0, $"{Path.GetFileName(path)} is this machine's own copy. The original in {archive?.Name} stays as it is.");
        }

        JsonObject answer = Answer(device, "saved", now);
        if (copies) { answer["copy"] = path; }
        if (notes.Count != 0) { answer["notes"] = notes.ToJsonArray(); }
        if (!encoded.IsLossless) { answer["losses"] = encoded.Losses.ToJsonArray(); }
        if (written.Backup is not null) { answer["backup"] = written.Backup; }
        return answer;
    }

    // What a drive holds, as a message names it: a tape or a disk.
    private static string Medium(IDevice device) => device.Kind == DeviceKind.TapeDrive ? "tape" : "disk";

    // Whether a drive's RECORD to a file takes the tape in it out, as its blank-media creation strategy declares.
    private static bool RecordsANewTape(IDevice device) =>
        device.Info.Blanks.Any(blank => blank.Creation == BlankCreation.Record);

    // Checks a selected recording path before a changed tape can be detached. The write checks the same accepted hash
    // under the image lock, so a file that appears or changes before the actual write is never silently authorized.
    private static JsonObject? RecordingConflict(IDevice device, string path, JsonObject args)
    {
        string full = Path.GetFullPath(path);
        if (args.Bool("new") == true)
        {
            if (File.Exists(full))
            {
                throw new IOException($"{Path.GetFileName(full)} already exists; the blank image was not written.");
            }

            return null;
        }

        FileRevision? current = File.Exists(full) ? FileRevision.Read(full) : null;
        Overwrite? authorized = Authorized(args);
        bool accepted = current is null ? authorized?.Sha256 is null : authorized?.Sha256 == current.Sha256;
        if (accepted) { return null; }

        DiskSource? source = device is IMediumSlot { Medium: { } medium } ? Source(medium) : null;
        JsonObject conflict = Answer(device, "conflict", source);
        conflict["path"] = full;
        conflict["baseline"] = null;
        conflict["current"] = current?.ToJson();
        return conflict;
    }

    /// <summary>
    ///  Gets the exact revision the person agreed to replace, or null until one was explicitly accepted.
    /// </summary>
    /// <param name="args">The media action's arguments.</param>
    /// <returns>The accepted revision, or null.</returns>
    internal static Overwrite? Authorized(JsonObject args)
    {
        return args.Object("overwrite") is { } overwrite ? new(overwrite.String("sha256")) : null;
    }

    // The codec that writes a drive's medium as an extension says, among the formats the drive saves: a Disk II disk
    // as WOZ or sectors, a TRS-80, Color Computer, Kaypro or Adam floppy as JV1, JV3, JVC, VDK, DMK, IMD or a raw Kaypro or Adam image, a
    // Commodore tape as TAP or WAV, a block device as bare blocks or 2MG, a Commodore disk as G64, G71, D64, D67 or D71, an Atari
    // disk as ATR or XFD and its tape as CAS or WAV, a Portable Disk Drive's disk as the .pdd1 or .pdd2 its model takes, a TRS-80 tape as CAS, a Color Computer tape or recording as CAS or WAV,
    // a North Star disk as NSI, an Altair tape as TAP, an Apple-1 tape as WAV, a Model 100 tape as WAV or as the .BA,
    // .DO or .CO file on it, a tape that is a recording as the WAV file it is, a Lisa floppy as DiskCopy (.image or
    // .dc42), and a Lisa ProFile as raw blocks (.image) or DiskCopy (.dc42, keeping the name its image had).
    private static IImageCodec? CodecFor(
        IDevice device,
        IMedium medium,
        string extension,
        IReadOnlyList<string>? formats = null)
    {
        bool saves = (formats ?? device.Info.SaveFormats).Contains(extension.TrimStart('.'), StringComparer.OrdinalIgnoreCase);
        if (!saves) { return null; }
        return medium switch
        {
            WozDisk => DiskIIImage.CodecFor(extension),
            AcornTape => new AcornTapeCodec(),
            FloppyDisk when extension.TrimStart('.').ToUpperInvariant() is "SSD" or "DSD" =>
                new AcornDiskCodec(extension.TrimStart('.').ToUpperInvariant()),
            FloppyDisk when device is ImsaiFloppyDrive =>
                FloppyImageCodec.For(extension, device.Info.SaveFormats, ImsaiFloppyDrive.DskFormat),
            FloppyDisk => FloppyImageCodec.For(extension, device.Info.SaveFormats, (device as FloppyDrive)?.DskFormat),
            CommodoreTape when device is CommodoreDatasette deck =>
                new CommodoreTapeCodec(extension.TrimStart('.').ToUpperInvariant(), deck.TapMachine, deck.TapVideo),
            CommodoreTape => new CommodoreTapeCodec(extension.TrimStart('.').ToUpperInvariant()),
            CommodoreDisk => new CommodoreDiskCodec(extension.TrimStart('.').ToUpperInvariant()),
            AltairDisk => new AltairDiskCodec(),
            NorthStarDisk => new NorthStarDiskCodec(),
            DiabloPack => new DiabloPackCodec(),
            TridentPack => new TridentPackCodec(),
            AtariDisk => AtariDiskCodec.For(extension),
            TpddDisk tpdd when TpddDiskCodec.For(extension) is { } codec && codec.Format == Trs80Model100DiskDrive.Format(tpdd) => codec,
            TpddDisk => null,
            AtariTape => new AtariTapeCodec(extension.TrimStart('.').ToUpperInvariant()),
            CassetteImage or WaveTape when device is CocoCassetteDrive => new CocoTapeCodec(extension),
            CassetteImage => new CassetteCodec(),
            AltairTape => new AltairTapeCodec(),
            SpectrumTape => SpectrumTapeCodec.For(extension),
            Apple1Tape => new Apple1TapeCodec(),
            LevelTape => new LevelTapeCodec(),
            AdamDataPack => new AdamDataPackCodec(),
            Trs80Model100Tape when Trs80Model100FileTapeCodec.IsFileFormat(extension) => new Trs80Model100FileTapeCodec(extension),
            Trs80Model100Tape => new Trs80Model100TapeCodec(),
            WaveTape when extension.TrimStart('.').Equals(WaveTapeCodec.Name, StringComparison.OrdinalIgnoreCase) => new WaveTapeCodec(),
            WaveTape => null,
            RecordedDisk35 recorded when RecordedDisk35Codec.For(extension, recorded.Format) is { } codec => codec,
            RecordedDisk35 => device is MacFloppyDrive ? DiskCopyCodec.For(extension) : BlockImageCodec.For(extension),
            DiskCopyImage sectors when RecordedDisk35Codec.For(
                extension,
                sectors.Sides == 1 ? Disk35Format.Gcr400 : Disk35Format.Gcr800) is { } codec => codec,
            Disk35Disk blocks when RecordedDisk35Codec.For(extension, blocks.Format) is { } codec => codec,
            // The Lisa's software needs the tags, which only a DiskCopy image keeps.
            DiskCopyImage => DiskCopyCodec.For(extension) is { } codec && (!codec.IsRaw || device is MacFloppyDrive)
                ? codec
                : null,
            Disk35Disk when device is MacFloppyDrive => DiskCopyCodec.For(extension) is { } codec
                ? new DiskCopyCodec(codec.Format) { Name = (Source(medium)?.Codec as DiskCopyCodec)?.Name ?? "" }
                : null,
            TaggedBlockDevice => ProFileImageCodec.For(extension, (Source(medium)?.Codec as ProFileImageCodec)?.Name),
            _ => BlockImageCodec.For(extension),
        };
    }

    // An answer about a drive's disk, and the mount it is about.
    private static JsonObject Answer(IDevice device, string outcome, DiskSource? source) => new()
    {
        ["outcome"] = outcome,
        ["device"] = device.Id,
        ["medium"] = source?.MediumId,
        ["generation"] = (device as IMediumSlot)?.MountGeneration,
    };

    // The disk cannot be saved where it is asked to be: noImage (a disk no image gave), format (an image that can only
    // be read), cache (its own image under RETROCORE_CACHE), library (in a read-only library), archive (in an archive,
    // by a machine with no folder of its own), file (a read-only file) or access (where it cannot be written). Save as can, to somewhere else.
    private static JsonObject ReadOnly(IDevice device, string reason)
    {
        JsonObject answer = Answer(device, "readOnly", (device as IMediumSlot)?.Medium is { } disk ? Source(disk) : null);
        answer["reason"] = reason;
        return answer;
    }

    // Whether a path names a disk's own image: compared without case where the file system ignores it, as Windows'
    // and macOS's do by default, and with it elsewhere.
    private static bool SameFile(string path, string own) =>
        string.Equals(path, Path.GetFullPath(own), OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
            ? StringComparison.OrdinalIgnoreCase
            : StringComparison.Ordinal);

    /// <summary>
    ///  Puts media's answer, if there is one, beside the devices: <c>{ "outcome": "changed", "device": ..., "devices": ... }</c>.
    /// </summary>
    /// <param name="body">The devices' body.</param>
    /// <param name="answer">Media's answer, or null; its fields move into the body.</param>
    /// <returns>The body.</returns>
    internal static JsonObject WithAnswer(JsonObject body, JsonObject? answer)
    {
        if (answer is null) { return body; }
        foreach ((string key, JsonNode? value) in answer.ToList())
        {
            answer.Remove(key);
            body[key] = value;
        }

        return body;
    }
}
