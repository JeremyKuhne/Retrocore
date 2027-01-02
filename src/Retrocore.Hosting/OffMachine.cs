// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Altair;
using Retrocore.Media.NorthStar;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine the editor sets up while it is off: built as a launch builds it, with the cards and media saved for it,
///  and never run. The language server answers <c>retrocore/machine/describe</c> and <c>retrocore/machine/change</c>
///  with it, so the Machine and Drives views can show and change a machine with no debug session.
/// </summary>
/// <remarks>
///  <para>
///   Both requests take <c>{ "configuration": { launch arguments }, "machineState": { saved machine } }</c>, the
///   saved machine being what <see cref="MachineConfiguration"/> captures and a launch's <c>machineState</c>
///   restores. <c>change</c> also takes <c>"request": "hardware"</c> or <c>"device"</c> and <c>"arguments"</c>, as
///   <c>retro/hardware</c> and <c>retro/device</c> take them, such as <c>{ "id": "slot5", "action": "addDiskII",
///   "sectors": 16 }</c>. Both answer as <c>retro/devices</c> does (<c>devices</c>, <c>hardware</c>, and the new saved
///   machine as <c>configuration</c>), with <c>problems</c>: what of the saved machine could not be restored.
///  </para>
///  <para>
///   A configuration that gives <c>machineFile</c> launches a machine file (<see cref="MachineFileStart"/>): the file
///   gives the machine, its cards and its media, so the request gives no <c>machineState</c>, and a change is written
///   back into the file, or <c>problems</c> says why it is not.
///  </para>
///  <para>
///   Nothing is kept between requests: each builds the machine afresh and disposes it, so the saved machine the
///   editor holds, or the machine file, is the whole of an off machine's state. A drive's <c>generation</c> names what it holds, the same
///   for each request while it holds the same image, and an answer about another is refused as a running machine's is. ROM dumps are used when the launch names them; without
///   them each machine's ROMs are assembled from the SDK's sources, as a launch does.
///  </para>
/// </remarks>
internal static class OffMachine
{
    // Requests run on their own threads; one machine is built at a time.
    private static readonly Lock s_gate = new();

    // Files' paths as the system tells them apart: in any case on Windows and macOS.
    private static readonly StringComparer s_files = OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
        ? StringComparer.OrdinalIgnoreCase
        : StringComparer.Ordinal;

    // The snapshot each drive's kept disk came back from, by drive, for the request being answered under the gate:
    // its file, named afresh each time a run keeps the disk again.
    private static Dictionary<string, string> s_snapshots = [];

    /// <summary>
    ///  Describes a machine with its saved cards and media.
    /// </summary>
    /// <param name="parameters">The launch configuration and the saved machine.</param>
    /// <returns>Its devices, hardware rows, saved machine and restore problems.</returns>
    /// <exception cref="ArgumentException">The configuration is missing or invalid.</exception>
    internal static JsonObject Describe(JsonObject parameters) => With(parameters, _ => null, changes: false);

    /// <summary>
    ///  Retires the replaced medium after the editor has saved the new attachment.
    /// </summary>
    /// <param name="parameters">The journal id, drive, and exact snapshot that was replaced.</param>
    /// <returns>Problems encountered opening the journal.</returns>
    internal static JsonObject BlankKept(JsonObject parameters)
    {
        string id = parameters.String("recoveryId") ?? throw new ArgumentException("recoveryId is required.");
        string drive = parameters.String("drive") ?? throw new ArgumentException("drive is required.");
        string snapshot = parameters.String("snapshot") ?? throw new ArgumentException("snapshot is required.");
        lock (s_gate)
        {
            List<string> problems = [];
            RecoveryJournal journal = RecoveryJournal.Open(id, problems, claim: false)
                ?? throw new IOException("The previous medium could not be retired because the recovery journal is in use.");

            try
            {
                journal.RetireBlankReplacements(new JsonObject { [drive] = snapshot });
            }
            finally
            {
                journal.Release();
            }

            return new JsonObject { ["problems"] = problems.ToJsonArray() };
        }
    }

    /// <summary>
    ///  Changes a machine's hardware or a device's media, as <c>retro/hardware</c> or <c>retro/device</c> does.
    /// </summary>
    /// <param name="parameters">The launch configuration, the saved machine, the request and its arguments.</param>
    /// <returns>The changed machine's devices, hardware rows, saved machine and restore problems.</returns>
    /// <exception cref="ArgumentException">The configuration, request or arguments are missing or invalid.</exception>
    internal static JsonObject Change(JsonObject parameters)
    {
        JsonObject arguments = parameters["arguments"] as JsonObject ?? throw new ArgumentException("arguments is required.");
        string id = arguments.String("id") ?? throw new ArgumentException("id is required.");
        string action = arguments.String("action") ?? throw new ArgumentException("action is required.");
        string request = parameters.String("request") ?? throw new ArgumentException("request is required: hardware or device.");
        if (request is not ("hardware" or "device"))
        {
            throw new ArgumentException("request must be hardware or device.");
        }

        // Through media's steps, as the running machine's requests are: a changed disk is asked about before it goes,
        // and a save answers what it found.
        return With(parameters, target =>
        {
            ToMounts(arguments, target.Devices.Installed);
            if (request == "hardware")
            {
                string[]? ids = target.Devices.Hardware().FirstOrDefault(row => row.Id == id)?.Devices;
                if (MediaActions.Hardware(ids, target.Devices.Installed, action, arguments) is { } held)
                {
                    return held;
                }

                target.Devices.HardwareAction(id, action, arguments);
                return null;
            }

            IDevice device = target.Devices.Installed.FirstOrDefault(device => device.Id == id) ?? throw new ArgumentException($"There is no device '{id}'.");
            if (action == "createBlank"
                && arguments.String("blank") is { } blankId
                && device.Info.Blanks.FirstOrDefault(blank => blank.Id == blankId)?.Creation == BlankCreation.Record)
            {
                throw new InvalidOperationException($"A blank {device.Info.Name} tape can only be created while the machine runs.");
            }

            // The machine is built for each request, so a file it sent to would be left open, what is sent into a
            // serial port would go nowhere, and a terminal would show nothing.
            if (device is IOutputDevice)
            {
                throw new ArgumentException(action switch
                {
                    "send" or "stopSending" => $"{device.Info.Name} takes what is sent only while the machine runs.",
                    "watch" => $"{device.Info.Name} shows what it sends only while the machine runs.",
                    _ => $"{device.Info.Name} sends to a file only while the machine runs."
                });
            }

            MediaActions.UseCopy(device, action, arguments);
            JsonObject? answer = MediaActions.Device(device, action, arguments, (what, with) => target.Devices.DeviceAction(device, what, with));
            if (answer is null) { target.Devices.DeviceAction(device, action, arguments); }
            MediaActions.ForgetCopy(device, action, arguments, answer);

            // The machine is built for each request, so nothing it let go of can be put back with Undo.
            answer?.Remove("undo");
            return answer;
        }, changes: true);
    }

    /// <summary>
    ///  Answers <c>retro/mediaHistory</c> for a machine while it is off: a drive's disk's versions or a comparison, by
    ///  the drive's <c>id</c> in <c>arguments</c>; and <c>clearAll</c>. The history's settings are read from
    ///  <c>settings.json</c>. The off machine reads the history and never adds to it.
    /// </summary>
    /// <param name="parameters">
    ///  The launch configuration and the saved machine, as <see cref="Describe"/> takes them, and <c>arguments</c>;
    ///  without a configuration, only clearAll, and the answer gives the whole history's size.
    /// </param>
    /// <returns>The answer.</returns>
    /// <exception cref="ArgumentException">The configuration or the drive is not one.</exception>
    internal static JsonObject History(JsonObject parameters)
    {
        JsonObject arguments = parameters["arguments"] as JsonObject ?? [];
        if (parameters["configuration"] is null || arguments.String("id") is null)
        {
            return MediaActions.HistoryRequest([], arguments);
        }

        JsonObject? listed = null;
        With(parameters, target =>
        {
            listed = MediaActions.HistoryRequest(target.Devices.Installed, arguments);
            return null;
        }, changes: false);

        return listed ?? [];
    }

    // Builds the machine with its saved cards and media, and the disks its recovery journal kept from its last run,
    // acts on it, and describes it, with media's answer. A change commits the journal, so a disk saved or let go
    // leaves it; describing only looks, except that a machine file's library image found by its hash is written into
    // the file.
    private static JsonObject With(JsonObject parameters, Func<IDebugTarget, JsonObject?> act, bool changes)
    {
        JsonObject configuration = parameters["configuration"] as JsonObject ?? throw new ArgumentException("configuration is required: the machine's launch arguments.");

        lock (s_gate)
        {
            // Read the machine file under the same gate as the token check and update.
            MachineFileStart? start = null;
            JsonNode? savedState = parameters["machineState"];
            if (configuration.ContainsKey("machineFile"))
            {
                if (savedState is not null)
                {
                    throw new ArgumentException("A machine file keeps its own cards and media, so give no machineState with it.");
                }

                start = MachineFileStart.From(configuration, PlaceFolders.System, project: configuration.ContainsKey("project"));
                configuration = (JsonObject)start.Arguments.DeepClone();
                savedState = configuration["machineState"]?.DeepClone();
                configuration.Remove("machineState");
            }

            JsonObject actionArguments = parameters["arguments"] as JsonObject ?? [];
            bool createBlank = changes
                && parameters.String("request") == "device"
                && actionArguments.String("action") == "createBlank";

            List<string> problems = [.. start?.Problems ?? []];

            // Why the file is not written, said once: with a change, as it is not kept; else here.
            if (!changes && start?.NotWritten() is { } notWritten) { problems.Add(notWritten); }
            if (createBlank && start?.NotWritten() is { } cannotKeep)
            {
                throw new IOException($"The blank image was not created because {cannotKeep}");
            }

            // A journal a running session has is its own; the off machine shows the disks only once it stops.
            RecoveryJournal? journal = configuration.String("recoveryId") is { } id ? RecoveryJournal.Open(id, problems, claim: false) : null;
            if (createBlank && journal is null && configuration.String("recoveryId") is not null)
            {
                throw new IOException("The blank image was not created because the machine's recovery journal is unavailable.");
            }

            IDebugTarget? target = null;
            JsonObject result;
            try
            {
                if (savedState is JsonObject durable && RecoveryJournal.BlankReplacements(durable) is { } replacements)
                {
                    if (journal is null)
                    {
                        throw new IOException("The recovery journal is unavailable to retire media replaced by a blank image.");
                    }

                    journal.RetireBlankReplacements(replacements, durable);
                }

                // Slot 7's card comes from the launch, with its image or empty: an image the saved machine moved
                // builds it, while the launch stays its own. A launch image that is gone, of a disk the journal kept,
                // leaves its drive for the kept disk; for slot 7's, the card goes in empty.
                JsonObject launch = LaunchMedia.WithSaved(LaunchMedia.Unpacked(configuration), savedState);
                launch = journal is null ? launch : WithoutGoneImages(launch, journal, problems);
                target = Build(LaunchMedia.WithBlockController(launch, savedState));
                if (savedState is JsonObject saved)
                {
                    problems.AddRange(MachineConfiguration.Restore(target, saved));
                }

                MediaActions.MachineOf(target.Devices.Installed, configuration.String("recoveryId"));
                MediaActions.HomeOf(target.Devices.Installed, start?.Home);
                if (journal is not null)
                {
                    s_snapshots = Snapshots(journal);
                    problems.AddRange(MediaActions.Recover(target.Devices.Installed, journal));
                }

                string? blankDrive = createBlank ? actionArguments.String("id") : null;
                IDevice? drive = blankDrive is null ? null : target.Devices.Installed.FirstOrDefault(device => device.Id == blankDrive);
                DiskSource? outgoing = drive is IMediumSlot { Medium: { } medium } ? MediaActions.Source(medium) : null;
                JsonObject? answer = act(target);
                JsonObject body = DeviceJson.Write(target.Devices.Installed);
                body["hardware"] = HardwareRow.Json(Off(target.Devices.Hardware(), configuration));
                JsonObject captured = MachineConfiguration.Capture(target);
                body["configuration"] = captured;
                bool changed = changes && answer?.String("outcome") != "changed";
                bool deferBlank = false;
                if (journal is not null && outgoing is not null && blankDrive is not null && answer?.String("outcome") == "discarded")
                {
                    journal.NoteBlankReplacement(captured, blankDrive, outgoing.Id);
                    if (start is null && RecoveryJournal.BlankReplacements(captured)?.String(blankDrive) is { } snapshot)
                    {
                        deferBlank = true;
                        body["blankRecovery"] = new JsonObject { ["drive"] = blankDrive, ["snapshot"] = snapshot };
                    }
                }

                bool keptInFile = true;
                if (changed && start is not null)
                {
                    if (KeepInFile(start, (JsonObject)captured.DeepClone(), requireSameState: createBlank) is { } failure)
                    {
                        keptInFile = false;
                        if (createBlank)
                        {
                            string path = actionArguments.String("path") ?? "the selected path";
                            throw new IOException($"The blank image at {path} was created but not attached because {failure}");
                        }

                        problems.Add(failure);
                    }
                }

                if (changed && journal is not null && keptInFile && !deferBlank)
                {
                    // The machine file is durable before its recovery journal drops media the new state no longer names.
                    try
                    {
                        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal), close: true);
                        s_snapshots = Snapshots(journal);
                    }
                    catch (Exception exception) when (RecoveryJournal.BlankReplacements(captured) is not null
                        && exception is (IOException or UnauthorizedAccessException))
                    {
                        problems.Add($"The blank image was attached, but the recovery journal could not be updated: {exception.Message}");
                    }
                }

                // A card that goes in or comes out changes its slot's setting, which the Apple IIgs's battery RAM keeps.
                if (changed && keptInFile && parameters.String("request") == "hardware" && target is Apple2gsDebugTarget iigs)
                {
                    try
                    {
                        iigs.SaveSlotSettings();
                    }
                    catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                    {
                        problems.Add($"The battery RAM file could not be written: {exception.Message}");
                    }
                }

                ToTokens(body, answer, target.Devices.Installed);
                body["problems"] = problems.ToJsonArray();
                result = MediaActions.WithAnswer(body, answer);
            }
            finally
            {
                s_snapshots = [];
                journal?.Release();
                (target as IDisposable)?.Dispose();
            }

            return result;
        }
    }

    // Keeps a change in the machine's file, or says why it is not kept.
    private static string? KeepInFile(MachineFileStart start, JsonObject captured, bool requireSameState)
    {
        if (start.NotWritten() is { } why)
        {
            return why;
        }

        try
        {
            start.Keep(captured, PlaceFolders.System, requireSameState);
            return null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return $"The change is not kept in {Path.GetFileName(start.Path)}: {exception.Message}";
        }
    }

    /// <summary>
    ///  Gets a launch configuration without the images it names that are gone, of disks the recovery journal its
    ///  <c>recoveryId</c> names keeps, as a launch builds its machine. A configuration with a file that is gone or
    ///  media replaced by a saved blank image opens the journal and gives it back still held, for the session to
    ///  claim once the machine is built (<see cref="RecoveryJournal.Claim"/>).
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="problems">Where to say which images are gone, and what was wrong with the journal.</param>
    /// <param name="journal">The journal, held, not claimed, for the caller to claim or release; or null.</param>
    /// <returns>
    ///  The configuration, or a copy without them. If a journal is not available, no gone image is left out.
    /// </returns>
    /// <exception cref="ArgumentException">The recovery id is not one.</exception>
    /// <exception cref="IOException">The journal could not be updated for a saved blank image.</exception>
    internal static JsonObject WithoutGoneImages(JsonObject configuration, List<string> problems, out RecoveryJournal? journal)
    {
        journal = null;
        JsonObject? replacements = RecoveryJournal.BlankReplacements(configuration["machineState"]);
        if (configuration.String("recoveryId") is not { } id)
        {
            if (replacements is not null)
            {
                throw new IOException("The recovery journal id for the replaced media is missing.");
            }

            return configuration;
        }

        if (replacements is null && !NamesGoneFile(configuration)) { return configuration; }
        try
        {
            journal = RecoveryJournal.Open(id, problems, claim: false);
        }
        catch (Exception exception) when (replacements is null && exception is (IOException or UnauthorizedAccessException))
        {
            problems.Add($"The recovery journal cannot be opened, so a gone image is not left out for a disk it kept: {exception.Message}");
            return configuration;
        }

        if (journal is null)
        {
            if (replacements is not null)
            {
                throw new IOException("The recovery journal is in use; a replaced medium could not be retired.");
            }

            return configuration;
        }

        try
        {
            if (replacements is not null)
            {
                journal.RetireBlankReplacements(replacements, configuration.Object("machineState"));
            }

            return WithoutGoneImages(configuration, journal, problems);
        }
        catch
        {
            journal.Release();
            journal = null;
            throw;
        }
    }

    // Whether a launch names a file, by its full path, alone or in a list, that is not there.
    private static bool NamesGoneFile(JsonObject configuration)
    {
        foreach ((_, JsonNode? node) in configuration)
        {
            if (node is JsonArray list ? list.Any(Gone) : Gone(node)) { return true; }
        }

        return false;

        // A folder that is there, such as a romDirectory, is not a file that is gone; a path that is not there at all
        // may be either, and only costs a look at the journal.
        static bool Gone(JsonNode? value) => value is JsonValue text && text.TryGetValue(out string? path) && Path.IsPathFullyQualified(path) && !File.Exists(path) && !Directory.Exists(path);
    }

    /// <summary>
    ///  Gets a launch configuration without the images it names that are gone, where the recovery journal keeps a disk
    ///  read from that image, so the machine is built with the drive empty for the kept disk to go back in.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="journal">The machine's journal.</param>
    /// <param name="problems">Where to say which images are gone.</param>
    /// <returns>
    ///  The configuration, or a copy without them
    ///  (<see cref="WithoutGoneImages(JsonObject, IEnumerable{string}, List{string})"/>).
    /// </returns>
    internal static JsonObject WithoutGoneImages(JsonObject configuration, RecoveryJournal journal, List<string> problems)
    {
        List<string> kept = [];
        foreach (JsonObject entry in journal.Named)
        {
            if (entry.Object("source")?.String("path") is { } path) { kept.Add(path); }
        }

        JsonObject without = WithoutGoneImages(configuration, kept, problems);

        // The size of an Altair's disks chose its controller, unless they are North Star's. The journal has that of an image that is gone.
        if (!JsonNode.DeepEquals(without, configuration)
            && DebugMachines.Require(configuration.String("machine")) == DebugMachines.Altair
            && configuration["diskController"] is null
            && configuration["disks"] is JsonArray disks
            && AltairDebugTarget.ImpliedController(disks)?.ToJsonString() != $"\"{AltairDebugTarget.NorthStar}\""
            && disks.Select(disk => Layout(disk, journal)).FirstOrDefault(layout => layout is not null) is { } layout)
        {
            without["diskController"] = AltairDebugTarget.ControllerFor(layout);
        }

        // A Sol-20's disk size chooses between MDS-A and MDS-A-D when diskController is omitted; check the journal for
        // any gone image whose baseline was 179,200 bytes so off-machine recovery mounts it on MDS-A-D.
        if (!JsonNode.DeepEquals(without, configuration)
            && DebugMachines.Require(configuration.String("machine")) == DebugMachines.Sol
            && configuration["diskController"] is null
            && configuration["disks"] is JsonArray solDisks
            && solDisks.Any(disk => DiskLength(disk, journal) == NorthStarDisk.DoubleDensityImageBytes))
        {
            without["diskController"] = SolDebugTarget.NorthStarDoubleDensity;
        }

        return without;
    }

    // A disk image's byte length, from disk if present or from its recovery journal baseline if gone.
    private static long? DiskLength(JsonNode? disk, RecoveryJournal journal)
    {
        if (disk is not JsonValue value || !value.TryGetValue(out string? path)) { return null; }
        if (File.Exists(path)) { return PackedImage.LengthOf(path); }
        path = Path.GetFullPath(path);
        JsonObject? source = journal.Named
            .Select(entry => entry.Object("source"))
            .FirstOrDefault(source =>
                source?.String("path") is { } kept && (s_files.Equals(kept, path) || IsCopyOf(kept, path)));

        return source?.Object("baseline")?["length"]?.GetValue<long>();
    }

    // Whether a kept disk was read from the copy of a .gz image that is gone, by the image's name: the copy is still there, and
    // the launch names the image without its .gz.
    private static bool IsCopyOf(string kept, string gone) =>
        ArchivedImages.IsCopy(kept) && s_files.Equals(Path.GetFileName(kept), ArchivedImages.Safe(Path.GetFileName(gone)));

    // An Altair's disk's layout, by its image's size, or by the size the journal has for one that is gone.
    private static AltairDiskLayout? Layout(JsonNode? disk, RecoveryJournal journal)
    {
        if (disk is not JsonValue value || !value.TryGetValue(out string? path)) { return null; }
        if (File.Exists(path)) { return AltairDiskLayout.Find(new FileInfo(path).Length); }
        path = Path.GetFullPath(path);
        JsonObject? source = journal.Named
            .Select(entry => entry.Object("source"))
            .FirstOrDefault(source => source?.String("path") is { } kept && (s_files.Equals(kept, path) || IsCopyOf(kept, path)));

        return source?.Object("baseline")?["length"]?.GetValue<long>() is { } length ? AltairDiskLayout.Find(length) : null;
    }

    /// <summary>
    ///  Gets a launch configuration without the images it names that are gone, of the images kept disks were read from.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="kept">The images the kept disks were read from, by their full paths.</param>
    /// <param name="problems">Where to say which images are gone.</param>
    /// <returns>
    ///  The configuration, or a copy with each such image left out: as null in a list of images (an empty drive), or
    ///  with the property gone. An Apple II's <c>diskImage</c> also installs its card, which the copy then asks for
    ///  with <c>diskController</c>: the Disk II for a floppy, and a <c>.d13</c> its 13-sector card, with
    ///  <c>diskSectors</c> (a <c>.woz</c> or <c>.nib</c> that is gone can't say that it needs it); the Retrocore Block Controller, empty, for a block image, unless the launch names the Disk
    ///  II, or gives its ROM dumps with no controller named. An Apple IIgs's <c>diskImage</c> that may be a hard disk
    ///  leaves an empty Retrocore Block Controller, as the size that would say which drive it was in is gone with it.
    ///  An Apple IIc's or IIc Plus's drives are on its port, and an Altair keeps the disk controller that its disks brought.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   Only an image a kept disk came from is left out, and only where leaving it out empties a drive: any other
    ///   file a launch needs that is gone, such as a ROM, still fails it, as do an Atari's <c>executable</c>, which
    ///   makes its drive, and a ProFile's <c>image</c>, as the machine would not be the one that ran.
    ///  </para>
    /// </remarks>
    internal static JsonObject WithoutGoneImages(JsonObject configuration, IEnumerable<string> kept, List<string> problems)
    {
        List<string> missing = [];
        foreach (string path in kept)
        {
            if (Path.IsPathFullyQualified(path) && !File.Exists(path)) { missing.Add(Path.GetFullPath(path)); }
        }

        HashSet<string> gone = new(missing, s_files);

        string[] copies = [.. kept.Where(ArchivedImages.IsCopy)];
        if (gone.Count == 0 && copies.Length == 0) { return configuration; }

        bool Gone(JsonNode? node, out string path)
        {
            path = node is JsonValue value && value.TryGetValue(out string? text) && text.Length != 0 ? text : "";
            if (path.Length == 0) { return false; }
            try
            {
                string asked = path;
                return gone.Contains(Path.GetFullPath(path)) || (!File.Exists(path) && copies.Any(copy => IsCopyOf(copy, asked)));
            }
            catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
            {
                return false;
            }
        }

        string? machine;
        try
        {
            machine = DebugMachines.Require(configuration.String("machine"));
        }
        catch (ArgumentException)
        {
            // A machine that is none is the build's to refuse.
            return configuration;
        }

        bool slotted = machine == DebugMachines.Apple2 && configuration.String("model") is not ("iic" or "iic-plus");
        JsonObject without = (JsonObject)configuration.DeepClone();
        foreach ((string name, JsonNode? node) in configuration)
        {
            if (node is JsonArray list)
            {
                JsonArray copy = without[name] as JsonArray ?? [];
                for (int index = 0; index < list.Count; index++)
                {
                    // An Atari's executable boots from drive 1, which the launch refuses to share with disks.
                    if (index == 0 && name == "disks" && configuration["executable"] is not null) { continue; }
                    if (!Gone(list[index], out string path)) { continue; }
                    copy[index] = null;
                    problems.Add(GoneProblem(path));

                    // The controller that the disks brought stays, also when the one that said which is gone.
                    if (machine == DebugMachines.Altair && name == "disks" && configuration["diskController"] is null)
                    {
                        without["diskController"] = AltairDebugTarget.ImpliedController(list) ?? true;
                    }
                    else if (machine == DebugMachines.Sol && name == "disks" && configuration["diskController"] is null)
                    {
                        without["diskController"] = SolDebugTarget.ImpliedController(list) ?? AltairDebugTarget.NorthStar;
                    }
                }

                continue;
            }

            if (name == "executable" || !Gone(node, out string gonePath)) { continue; }
            bool block = ProFileMedia.IsBlockImage(gonePath);
            if (slotted && name == "diskImage")
            {
                // The image's card stays, empty: the Retrocore Block Controller for a block image, the Disk II for a
                // floppy or with the launch's ROM dumps. A controller the launch names is its own, so slot 7 with a
                // floppy, or a controller that is neither, is still the build's to refuse.
                string? controller = configuration.String("diskController");
                bool blockController = controller == "blockController" || (controller is null && block && configuration["diskBootRom"] is null);
                if (controller is not (null or "diskII" or "blockController") || (blockController && !block))
                {
                    continue;
                }

                without["diskController"] = blockController ? "blockController" : "diskII";
                if (!blockController
                    && Path.GetExtension(gonePath).Equals(".d13", StringComparison.OrdinalIgnoreCase)
                    && configuration["diskSectors"] is null)
                {
                    without["diskSectors"] = 13;
                }
            }

            if (machine == DebugMachines.Apple2gs && name == "diskImage" && Apple2gsDebugTarget.MayBeHardDisk(gonePath))
            {
                without["diskController"] ??= "blockController";
            }

            without.Remove(name);
            problems.Add(GoneProblem(gonePath));
        }

        return without;
    }

    private static string GoneProblem(string path) =>
        $"{path} is gone, so the machine is built without it, for the disk kept from it in the last run.";

    // The snapshot of the kept disk in each drive, as the journal names it now.
    // An entry whose fields are not what they should be names nothing here, rather than failing the request.
    private static Dictionary<string, string> Snapshots(RecoveryJournal journal) => journal.Named
        .Where(entry => entry["ejected"] is null && RecoveryJournal.Text(entry, "drive") is not null)
        .GroupBy(entry => RecoveryJournal.Text(entry, "drive") ?? "")
        .ToDictionary(group => group.Key, group => RecoveryJournal.Text(group.First(), "file") ?? "");

    // A machine built for each request mounts its disks afresh each time, with new generations, so the editor is told
    // of a mount by a token of what its drive holds, which stays while the drive holds the same image. An answer back
    // names a mount by its token, which becomes that mount's generation again, or one no mount has when the drive holds
    // another image now, so a question left open while another disk went in is still refused or asked again.
    private static int Token(IDevice device, bool withRevision = false)
    {
        if (device is ICartridgeSlot cartridge)
        {
            string cartridgeKey = $"{device.Id}|{cartridge.Source}|{cartridge.SourceHash}|{device.Media?.Label}|{cartridge.Board}|{device.Media is null}";
            if (device is ICartridgeSlot<CocoCartridge> { Cartridge: { } pack })
            {
                cartridgeKey += $"|autostart:{pack.Autostart}";
            }

            return Token(cartridgeKey);
        }

        if (device is not IMediumSlot { Medium: { } medium })
        {
            return 0;
        }

        // An image's path as files are told apart where it is: in any case on Windows and macOS, as it is elsewhere.
        DiskSource? source = MediaActions.Source(medium);
        string? path = source?.Path;
        if (OperatingSystem.IsWindows() || OperatingSystem.IsMacOS())
        {
            path = path?.ToUpperInvariant();
        }

        // A kept disk is told apart from the image's own, and from another run's kept disk of the same image.
        string snapshot = MediaActions.IsKept(medium) && s_snapshots.TryGetValue(device.Id, out string? kept) ? kept : "";
        string held = $"{device.Id}|{path ?? device.Media?.Label}|{snapshot}";
        if (withRevision)
        {
            // A file can change without changing its path; a built-in blank disk can change size.
            held += $"|{source?.Baseline.Sha256}|{(medium as IBlockDevice)?.BlockCount}";
        }

        return Token(held);
    }

    private static int Token(string held)
    {
        uint hash = 2166136261;
        foreach (char character in held)
        {
            hash = (hash ^ character) * 16777619;
        }

        return (int)(hash & 0x7FFFFFFF);
    }

    // The tokens in a change's arguments and its discards, as the mounts they name now.
    private static void ToMounts(JsonObject arguments, IReadOnlyList<IDevice> devices)
    {
        int Mount(string? id, int token, bool withRevision = false) =>
            devices.FirstOrDefault(device => device.Id == id) is { } device && Token(device, withRevision) == token
                ? device switch
                {
                    IMediumSlot medium => medium.MountGeneration,
                    ICartridgeSlot cartridge => cartridge.MountGeneration,
                    _ => -1
                }

                : -1;

        if (arguments.Int("mountGeneration") is { } mount)
        {
            arguments["mountGeneration"] = Mount(arguments.String("id"), mount, withRevision: true);
        }

        if (arguments.Int("generation") is { } generation)
        {
            arguments["generation"] = Mount(arguments.String("id"), generation);
        }

        foreach (JsonObject entry in (arguments.Array("discards") ?? []).OfType<JsonObject>())
        {
            if (entry.Int("generation") is { } token)
            {
                entry["generation"] = Mount(entry.String("device"), token);
            }
        }
    }

    // The mounts' generations in the devices and media's answer, as their tokens.
    private static void ToTokens(JsonObject body, JsonObject? answer, IReadOnlyList<IDevice> devices)
    {
        foreach (JsonObject written in (body["devices"] as JsonArray ?? []).OfType<JsonObject>())
        {
            IDevice? device = devices.FirstOrDefault(candidate => candidate.Id == written.String("id"));
            if (device is null) { continue; }
            if (written["mountGeneration"] is not null)
            {
                written["mountGeneration"] = Token(device, withRevision: true);
            }

            if (written["media"] is JsonObject media && media["generation"] is not null)
            {
                media["generation"] = Token(device);
            }
        }

        if (answer is not null && answer["generation"] is not null)
        {
            answer["generation"] = devices.FirstOrDefault(device => device.Id == answer.String("device")) is { } device
                ? Token(device)
                : null;
        }

        if (answer is not null && answer["mountGeneration"] is not null)
        {
            answer["mountGeneration"] = devices.FirstOrDefault(device => device.Id == answer.String("device")) is { } device
                ? Token(device, withRevision: true)
                : null;
        }
    }

    /// <summary>
    ///  Builds the machine a launch configuration describes, as a launch does, without booting or running it,
    ///  except that a ZX81 or a Jupiter Ace with an <c>executable</c> runs its ROM until it can take the program.
    /// </summary>
    /// <param name="configuration">The launch arguments.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    internal static IDebugTarget Build(JsonObject configuration)
    {
        using SdkRomImageScope images = new(SdkRomCache.Current);
        // Game controllers are read only while a machine runs; an off machine does not open them.
        JsonObject args = (JsonObject)configuration.DeepClone();
        args["controllers"] = false;
        // Each machine by name, as DebugSession's launch builds it, so a machine added there and not here fails rather
        // than being built as another.
        string machine = DebugMachines.Require(args.String("machine"));
        return machine switch
        {
            DebugMachines.Apple2 => Apple2DebugTarget.Launch(args),
            DebugMachines.Apple2gs => Apple2gsDebugTarget.Launch(args),
            DebugMachines.Trs80Model1 => Trs80DebugTarget.Launch(args),
            DebugMachines.Trs80Model3 => Trs80Model3DebugTarget.Launch(args),
            DebugMachines.Trs80Model2 => Trs80Model2DebugTarget.Launch(args),
            DebugMachines.Apple3 => Apple3DebugTarget.Launch(args),
            DebugMachines.Apple1 => Apple1DebugTarget.Launch(args),
            DebugMachines.Coco or DebugMachines.Dragon => CocoDebugTarget.Launch(args),
            DebugMachines.Pet => PetDebugTarget.Launch(args),
            DebugMachines.Vic20 => Vic20DebugTarget.Launch(args),
            DebugMachines.C64 => C64DebugTarget.Launch(args),
            DebugMachines.C128 => C128DebugTarget.Launch(args),
            DebugMachines.Altair => AltairDebugTarget.Launch(
                args,
                loads: args.String("source") is not null || args.String("program") is not null || args.String("project") is not null),
            DebugMachines.Imsai => ImsaiDebugTarget.Launch(args),
            DebugMachines.Sol => SolDebugTarget.Launch(args),
            DebugMachines.Osi400 => Osi400Launch.Launch(args),
            DebugMachines.Bbc => BbcDebugTarget.Launch(args),
            DebugMachines.Atari => AtariDebugTarget.Launch(args),
            DebugMachines.AtariSt => StDebugTarget.Launch(args),
            DebugMachines.Kaypro2 => KayproDebugTarget.Launch(args),
            DebugMachines.Trs80Model100 => Trs80Model100DebugTarget.Launch(args),
            DebugMachines.Lisa => LisaDebugTarget.Launch(args, writesMedia: false),
            DebugMachines.Mac128K
                or DebugMachines.Mac512K
                or DebugMachines.MacPlus
                or DebugMachines.MacSE => MacDebugTarget.Launch(args, connects: false),
            DebugMachines.ColecoVision => ColecoDebugTarget.Launch(args),
            DebugMachines.Adam => AdamDebugTarget.Launch(args),
            DebugMachines.Alto => AltoDebugTarget.Launch(args, connects: false),
            DebugMachines.Ti99 => Ti99DebugTarget.Launch(args),
            DebugMachines.Msx => MsxDebugTarget.Launch(args),
            DebugMachines.Spectrum => SpectrumDebugTarget.Launch(args),
            DebugMachines.Zx81 => Zx81DebugTarget.Launch(args),
            DebugMachines.JupiterAce => JupiterAceDebugTarget.Launch(args),
            DebugMachines.Cpc => CpcDebugTarget.Launch(args),
            DebugMachines.IbmPc when AtDebugTarget.IsAskedFor(args) => AtDebugTarget.Launch(args),
            DebugMachines.IbmPc => PcDebugTarget.Launch(args),
            DebugMachines.Pcjr => PcjrDebugTarget.Launch(args),
            DebugMachines.Tandy1000 => Tandy1000DebugTarget.Launch(args),
            _ => throw new ArgumentException($"A machine that is off cannot yet be a {machine}.")
        };
    }

    /// <summary>
    ///  Gets an off machine's hardware rows as the machine will have them when it runs: the game port, or the Apple
    ///  III's, the 64's, the ColecoVision's, the TI-99/4A's, the MSX's, the Spectrum's, the CPC's, the IBM PCs', the
    ///  Tandy 1000's or the Atari ST's joysticks, read controllers then, unless the launch turns them off, and an Alto's
    ///  Ethernet without a <c>hostAddress</c> takes a random one each time.
    /// </summary>
    /// <param name="rows">The rows of the machine built off.</param>
    /// <param name="configuration">The launch arguments.</param>
    /// <returns>The rows.</returns>
    internal static IEnumerable<HardwareRow> Off(IEnumerable<HardwareRow> rows, JsonObject configuration) =>
        rows.Select(row => row.Id switch
        {
            // The KoalaPad has the whole game port, and one of the 64's two.
            "gamePort" when row.Value == KoalaPad.Name => row,

            // As the IIc's mouse has its connector.
            "gamePort" when row.Value == Apple2DebugTarget.PortMouse => row,

            // A Spectrum's joysticks need an interface, which the row names first.
            "joysticks" when row.Value == SpectrumDebugTarget.NoInterface => row,
            "joysticks" when configuration.String("machine") == DebugMachines.Spectrum && (configuration.Bool("controllers") ?? true) =>
                row with { Value = row.Value[..row.Value.IndexOf(';')] + "; controllers, read while it runs" },
            "gamePort" or "joysticks" when configuration.Bool("controllers") ?? true =>
                row with { Value = AtariControllerInput.OffText(row.Value) ?? "Controllers, read while it runs" },
            "ethernet" when row.Value != "None" && configuration.Int("hostAddress") is null =>
                row with { Value = "A random host address, picked as it starts" },
            _ => row
        });
}
