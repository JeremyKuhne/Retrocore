// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;
using Retrocore.Media.Floppy;

namespace Retrocore.Desktop;

// A file on its own, dropped on the window or named on the command line, starts in the machine it is for, with the
// command that loads it typed; or, when a machine that may be meant to take it is there, goes in one of its drives.
internal sealed partial class MachinePane
{
    // The most machines a file can be for that are listed without groups.
    private const int MostUngrouped = 8;

    // The load command being typed into a machine, until it is done, the person types or the machine is replaced.
    private (MachineHost Host, StartupRun Typing)? _loading;

    // The file last opened, and the id of the machine it opened in, or null for one kept in no file, so a restart can load it again.
    private (string? Machine, string Path, StartupScript? Command)? _opened;

    /// <summary>
    ///  Opens a file: a machine file is shown, and a disk, tape, cartridge or program starts in the machine it is most
    ///  likely for, which is asked when it could as well be another's.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="ask">
    ///  Whether to ask first what to do with it: put it in a drive of the machine on show, or start a machine with it
    ///  in that one's place.
    /// </param>
    /// <param name="models">
    ///  The machines that may start with a file that is not a machine file, or null for the one it is most likely for.
    /// </param>
    /// <returns>A task that completes once it is done or refused.</returns>
    internal async Task OpenFile(string path, bool ask, IReadOnlyList<CatalogMachine>? models = null)
    {
        if (path.EndsWith(MachineFile.Extension, StringComparison.OrdinalIgnoreCase))
        {
            await ShowFromLibrary(path);
            return;
        }

        if (await ReadFile(path, models) is not { } file) { return; }
        path = file.Path;
        string? refusal = file.Refusal;
        StartFileChoice? choice = file.Best;

        // A drive can take a file that no machine starts with.
        IReadOnlyList<QuickPickItem<OpenChoice>> items = ask ? OpenItems(_session.Host, _session.Name, choice, path) : [];
        if (refusal is not null && items.Count == 0)
        {
            _window.Notify(refusal);
            return;
        }

        if (items.Count > 0)
        {
            MachineHost host = _session.Host;
            string now = _session.Running ? $"{_session.Name} is running" : $"{_session.Name} is here, off";
            if ((await _window.Pick(items, $"Open {Path.GetFileName(path)}", $"{now}. Select what to do with the file"))?.Value is not { } what)
            {
                return;
            }

            if (what.Drive is { } drive)
            {
                await InsertFile(host, drive, path);
                return;
            }

            choice = what.Start;
        }

        bool chosen = items.Count > 0 || choice is null || models is not null;
        choice ??= await PickMachine(path);

        // Choosing to start a machine in a running one's place has said so; choosing only the file has not.
        if (choice is null || (items.Count == 0 && !await LeavesProgram(choice.Machine.Label))) { return; }
        await OpenIn(choice, path, chosen);
    }

    // The image a file is, or is in, and the machine it is for, or why it is for none; Best is null too when several
    // could take it. Part is the image's name in an archive with several. Null when the file cannot be read, which is
    // said, or the person picked nothing in an archive.
    private async Task<(string Path, string? Refusal, StartFileChoice? Best, string? Part)?> ReadFile(
        string path,
        IReadOnlyList<CatalogMachine>? models)
    {
        if (Directory.Exists(path))
        {
            _window.Notify($"{Path.GetFileName(path)} is a folder. Open a disk, tape or cartridge image in it.");
            return null;
        }

        if (!File.Exists(path))
        {
            _window.Notify($"There is no file {path}.");
            return null;
        }

        string? part = null;
        if (ArchivedImages.IsArchive(path))
        {
            if (await TakenOut(path) is not { } taken) { return null; }
            (path, part) = taken;
        }

        string? refusal = StartFile.Refusal(path);
        StartFileChoice? choice = null;
        try
        {
            choice = refusal is not null ? null : models is null ? StartFile.Best(path) : StartFile.On(path, models);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _window.Notify($"Cannot open {Path.GetFileName(path)}: {exception.Message}");
            return null;
        }

        if (refusal is null && choice is null && models is not null)
        {
            string names = string.Join(" or ", models.Select(model => model.Label));
            refusal = $"{names} does not start with a .{StartFile.Extension(path)} file, so {Path.GetFileName(path)} cannot be opened on it.";
        }

        return (path, refusal, choice, part);
    }

    // A copy of the image in a .zip or gzip file or a ShrinkIt archive, asking which when it has several, and then
    // its name in there too; or null when there is none to open.
    private async Task<(string Path, string? Part)?> TakenOut(string path)
    {
        string archive = Path.GetFileName(path);
        try
        {
            List<(string Name, string Why)> left = [];
            IReadOnlyList<string> images = await Task.Run(() => ArchivedImages.List(path, left));
            if (images.Count == 0)
            {
                _window.Notify(left is [var (part, why), ..]
                    ? $"Cannot open {(part.Length == 0 ? archive : part)}: {why}"
                    : $"{archive} has no disk, tape, cartridge or program in it that a machine here takes.");

                return null;
            }

            if (left is [var (item, reason), ..])
            {
                _window.Notify($"Part of {(item.Length == 0 ? archive : item)} cannot be opened: {reason}");
            }

            string? image = images.Count == 1
                ? images[0]
                : (await _window.Pick(
                    [.. images.Select(name => new QuickPickItem<string>
                    {
                        Label = ArchivedImages.FileName(name),
                        Description = name[..^ArchivedImages.FileName(name).Length].TrimEnd('/'),
                        Value = name,
                    })],
                    $"Open {archive}",
                    "Which file in it?"))?.Value;

            if (image is null) { return null; }
            string copy = await Task.Run(() => ArchivedImages.Extract(path, image, _session.UnzippedFolder));
            return (copy, images.Count > 1 ? image : null);
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException or NotSupportedException)
        {
            _window.Notify($"Cannot open {archive}: {exception.Message}");
            return null;
        }
    }

    /// <summary>
    ///  Gets what can be done with a file while a machine is on show: its drives that take the file, first, as that
    ///  loses nothing, then the machine the file is most likely for, then another.
    /// </summary>
    /// <param name="host">The machine on show.</param>
    /// <param name="name">Its name, the saved machine's when it is one.</param>
    /// <param name="best">The machine the file is most likely for, or null when it could as well be another's.</param>
    /// <param name="path">The file.</param>
    /// <returns>The items; none when no drive takes it and no machine is the likeliest.</returns>
    internal static IReadOnlyList<QuickPickItem<OpenChoice>> OpenItems(
        MachineHost host,
        string name,
        StartFileChoice? best,
        string path)
    {
        string format = PackedImage.KindOf(path).TrimStart('.');
        List<QuickPickItem<OpenChoice>> items =
        [
            .. host.DeviceStates()
                .Where(drive => drive.Can(MediaOperations.Insert) && InsertFormats(drive).Contains(format, StringComparer.OrdinalIgnoreCase))
                .Select(drive => new QuickPickItem<OpenChoice>
                {
                    Label = $"Insert in {drive.Info.Name}",
                    Description = drive.Media is { } medium ? $"replaces {Path.GetFileName(medium.Label)}" : "empty",
                    Detail = drive.Kind switch
                    {
                        DeviceKind.Cartridge or DeviceKind.BlockStorage when host.Running => $"Stop {name} first",
                        DeviceKind.Cartridge => null,
                        _ => $"Stays in {name}; nothing is started or reset",
                    },
                    Value = new(drive, Start: null),
                })
        ];

        if (best is not null)
        {
            items.Add(new()
            {
                Label = $"Start {best.Machine.Label} with It",
                Detail = $"Takes the place of {name}",
                Value = new(Drive: null, best),
            });
        }

        if (items.Count != 0 && StartFile.Choices(path).Count > (best is null ? 0 : 1))
        {
            items.Add(new()
            {
                Label = best is null ? "Start a Machine with It..." : "Start Another Machine with It...",
                Detail = $"Takes the place of {name}",
                Value = new(Drive: null, Start: null),
            });
        }

        return items;
    }

    // Asks which of the machines that take a file it is for.
    private async Task<StartFileChoice?> PickMachine(string path)
    {
        QuickPickItem<StartFileChoice>? picked = await _window.Pick(
            MachineItems(StartFile.Choices(path), RecentMachines(), StartFile.Extension(path)),
            $"Open {Path.GetFileName(path)}",
            "Which machine is it for?");

        return picked?.Value;
    }

    /// <summary>
    ///  Gets the machines a file can be for as the list that asks shows them: those used lately, then the others, a
    ///  family with several in one group when there are many.
    /// </summary>
    /// <param name="choices">The machines, and what the file is to each.</param>
    /// <param name="recent">The machines used lately, the latest first.</param>
    /// <param name="extension">The file's extension, such as <c>rom</c>.</param>
    /// <returns>The items.</returns>
    internal static IReadOnlyList<QuickPickItem<StartFileChoice>> MachineItems(
        IReadOnlyList<StartFileChoice> choices,
        IReadOnlyList<CatalogMachine> recent,
        string extension)
    {
        StartFileChoice[] lately = [.. recent.Distinct().SelectMany(machine => choices.Where(choice => choice.Machine == machine))];
        StartFileChoice[] others = [.. choices.Except(lately)];
        List<QuickPickItem<StartFileChoice>> items = [];
        if (lately.Length != 0)
        {
            items.Add(new() { Label = "used lately", Separator = true });
            items.AddRange(lately.Select(choice => Item(choice, group: null)));
            if (others.Length != 0) { items.Add(new() { Label = $"others that take .{extension}", Separator = true }); }
        }

        // A few are quicker to read than to open groups of.
        bool grouped = others.Length > MostUngrouped;
        foreach (IGrouping<string, StartFileChoice> family in others.GroupBy(choice => MachineDirectory.Family(choice.Machine)))
        {
            items.AddRange(family.Select(choice => Item(choice, grouped && family.Count() > 1 ? family.Key : null)));
        }

        return items;

        QuickPickItem<StartFileChoice> Item(StartFileChoice choice, string? group) => new()
        {
            Label = choice.Machine.Label,
            Description = choice.Kind switch
            {
                StartKind.Disk when MachineCatalog.Media(choice.Machine).DiskOption == "microdrives" => "as a cartridge",
                StartKind.Disk => "as a disk",
                StartKind.HardDisk => "as a hard disk",
                StartKind.Tape => "as a tape",
                StartKind.Cartridge => "as a cartridge",
                _ => choice.Machine.Configuration["machine"] is "spectrum" or "jupiterace" ? "as a snapshot" : "as a program",
            },
            Detail = choice.Machine.Detail,
            Group = group,
            Value = choice,
        };
    }

    // Starts a machine with a file. One the person did not choose is named, with a way to choose another.
    private async Task OpenIn(StartFileChoice choice, string path, bool chosen)
    {
        if (!await SavedForMachine(path)) { return; }
        JsonObject? configuration = null;
        Try(() => configuration = StartFile.Configuration(choice, path));
        if (configuration is null) { return; }
        bool started = false;
        await Release("starting another machine", () =>
        {
            _session.Switch(configuration);
            _session.Start();
            started = true;
        }, keeping: _session.KeepsMachines);

        if (!started) { return; }
        MachineHost host = _session.Host;
        LoadScript? command = null;
        Try(() => command = LoadScript.For(choice.Machine, choice.Kind, path));
        _opened = (_session.Id, path, command);
        if (command is not null) { _loading = (host, new StartupRun(command)); }
        int port = _window.UseJoystick();
        _window.ShowScreen();

        List<string> said = chosen ? [] : [$"Opened {Path.GetFileName(path)} in {choice.Machine.Label}."];
        if (command is not null && !chosen)
        {
            said.Add($"Typing {command.Command} for you; typing yourself stops it.");
        }

        if (port != 0)
        {
            said.Add($"The arrow keys and Ctrl are the joystick{(host.JoystickPorts > 1 ? $" in port {port}" : "")}; Joystick in the status bar changes that.");
        }

        List<(string, Action)> actions = [];
        if (!chosen && StartFile.Choices(path).Count > 1)
        {
            actions.Add(("Use Another Machine...", () => _ = OpenInAnother(path)));
        }

        if (said.Count != 0) { _window.Notify(string.Join(" ", said), "info", actions, brief: true); }
    }

    /// <summary>
    ///  Starts a title of a library in a new machine of its name, with its images in and what it needs typed.
    /// </summary>
    /// <param name="start">How it starts.</param>
    /// <param name="title">The title's name.</param>
    /// <param name="checkOut">
    ///  The images to copy into the machine's folder and use from there, or null for none.
    /// </param>
    /// <returns>Whether it was started.</returns>
    internal async Task<bool> StartTitle(LibraryStart start, string title, IReadOnlyList<string>? checkOut = null)
    {
        string name = $"{title} on {start.Machine.Label}";
        if (!await LeavesProgram(start.Machine.Label)) { return false; }
        foreach (string file in start.Files.Union(checkOut ?? [], DesktopMachines.PathComparer))
        {
            if (!await SavedForMachine(file)) { return false; }
        }

        JsonObject configuration = (JsonObject)start.Configuration.DeepClone();
        configuration["name"] = name;
        bool started = false;
        await Release("starting another machine", () =>
        {
            _session.Switch(configuration, start.Title);
            if (checkOut is not null) { CheckOutAll(checkOut); }
            _session.Start();
            started = true;
        }, keeping: _session.KeepsMachines);

        if (!started) { return false; }

        // The machine has the title's own script, and types it each time it starts. Without one, what loads the image is
        // typed from here.
        StartupScript? command = configuration[StartupScript.Option] is null ? start.Script : null;
        _opened = (_session.Id, DiskOf(_session.Host, start.Files[0]) ?? start.Files[0], command);
        if (command is not null) { _loading = (_session.Host, new StartupRun(command)); }

        _window.UseJoystick();
        _window.ShowScreen();
        return true;
    }

    // Copies images into the machine just made, before it starts: those in its drives, which it then uses the copies
    // of, and the others, such as a second disk.
    private void CheckOutAll(IReadOnlyList<string> images)
    {
        HashSet<string> used = [with(DesktopMachines.PathComparer), .. _session.OutsideMedia()];
        try
        {
            _session.BringMedia();
            _session.CheckOut([.. KryoFluxImage.OnePerDisk(used.Concat(images.Select(Path.GetFullPath))).Where(file => !used.Contains(file))]);
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidDataException
            or InvalidOperationException
            or IOException
            or UnauthorizedAccessException)
        {
            // The machine stays, off, so its drives are to be known for what they have.
            throw new IOException(
                $"{_session.Name} was not started, as not all of its images could be copied. Its drives can still have the library's own. {exception.Message}",
                exception);
        }
    }

    /// <summary>
    ///  Goes back to a machine started from a title before: shows it and starts it when it is off, with what loads its
    ///  image typed again.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="machine">The machine.</param>
    /// <returns>A task that completes once it is done or refused.</returns>
    internal async Task ContinueTitle(TitleEntry title, StartedMachine machine)
    {
        // What to type is worked out first, so that it never comes after what the user types.
        LibraryStart? start = null;
        StartedMachine? found = await Task.Run(Found);
        try
        {
            start = await Task.Run(() => title.ReleaseOf(machine.Title.Release)?.Starting(machine.Title.Start));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            // The machine has its disks, and only what to type is not known.
        }

        if (found is null)
        {
            _window.Notify($"{machine.Name} is no longer there.", "info");
            _window.TitlesStarted();
            return;
        }

        if (!await OpenMachine(found.Path, start: true)) { return; }
        _window.UseJoystick();

        // A machine with a script of its own types it each time it starts.
        if (_session.Configuration[StartupScript.Option] is not null
            || start?.Script is not { } command
            || DiskOf(_session.Host, start.Files[0]) is not { } disk)
        {
            return;
        }

        _opened = (_session.Id, disk, command);
        _loading = (_session.Host, new StartupRun(command));

        // Saving or renaming it moved its file.
        StartedMachine? Found() => File.Exists(machine.Path)
            ? machine
            : StartedMachine.Find()[machine.Title.Id].FirstOrDefault(other => other.Id == machine.Id);
    }

    private async Task OpenInAnother(string path)
    {
        if (await PickMachine(path) is { } choice) { await OpenIn(choice, path, chosen: true); }
    }

    /// <summary>
    ///  Types the load command of a file opened, or the machine's startup script, when the machine is ready for it.
    /// </summary>
    internal void TypeLoad()
    {
        if (_session.TakeStartup() is { } startup) { _loading = (_session.Host, startup); }
        if (_loading is not { } loading) { return; }
        if (!ReferenceEquals(loading.Host, _session.Host) || !loading.Host.Running || loading.Host.Stopped is not null)
        {
            _loading = null;
            return;
        }

        loading.Host.Type(loading.Typing);
        if (!loading.Typing.Done) { return; }
        _loading = null;
        if (loading.Typing.Failure is { } failure) { _window.Notify(failure, "warning"); }
    }

    /// <summary>
    ///  Stops typing a load command or a startup script, as the person types.
    /// </summary>
    internal void StopTyping() => _loading = null;

    /// <summary>
    ///  Gets the other video standard the machine shown can have.
    /// </summary>
    /// <returns>The setting, its value now and the other one; or null for a machine with one standard.</returns>
    internal (MachineChoice Choice, ChoiceValue Now, ChoiceValue Other)? OtherVideo()
    {
        if (_session.CatalogMachine?.Choices.FirstOrDefault(choice => choice.Option == "video") is not { } video)
        {
            return null;
        }

        object now = MachineCatalog.Value(video, _session.Configuration);
        return video.Values.FirstOrDefault(value => Equals(value.Value, now)) is { } current
            && video.Values.FirstOrDefault(value => !Equals(value.Value, now)) is { } other
                ? (video, current, other)
                : null;
    }

    /// <summary>
    ///  Restarts the machine with its other video standard, and loads the file it was opened with again when its disk is
    ///  still in the drive.
    /// </summary>
    /// <returns>A task that completes once it is done or refused.</returns>
    internal async Task RestartWithOtherVideo()
    {
        if (OtherVideo() is not { } video) { return; }
        bool started = false;
        await Release("restarting", () =>
        {
            _session.Stop();
            _session.SetSetting(video.Choice, video.Other.Value);
            _session.Start();
            started = true;
        }, keeping: true);

        if (!started) { return; }
        MachineHost host = _session.Host;
        _window.ShowScreen();
        if (_opened is not { Command: { } command } opened
            || _session.Id != opened.Machine)
        {
            return;
        }

        if (DiskOf(host, opened.Path) is not null)
        {
            _loading = (host, new StartupRun(command));
        }
        else
        {
            _window.Notify(
                $"Restarted as {video.Other.Label}. {Path.GetFileName(opened.Path)}, which it started with, is not in the drive now.",
                "info",
                [("Start From It", () => _ = PutBack(host, opened.Path, command))]);
        }
    }

    // Whether a drive has an image, or the machine's own copy of it.
    private static bool HasDisk(MachineHost host, string path) =>
        DrivesWith(host, ArchivedImages.InDrive(path)).Any() || (host.OwnCopyOf(path) is { } copy && DrivesWith(host, copy).Any());

    // The image to put in a title's machine to have its disk again: the library's, whose copy a drive takes in its place
    // when it is an archive's; or the copy checked out of a shared library, which is known only by its name. Null when
    // no drive has either.
    private string? DiskOf(MachineHost host, string path)
    {
        if (HasDisk(host, path)) { return path; }
        if (Path.GetDirectoryName(_session.MachineFile) is not { } folder) { return null; }
        return host.DeviceStates().Select(drive => drive.Media?.Label).FirstOrDefault(label => label is not null
            && Path.IsPathFullyQualified(label)
            && MediaLibrary.Inside(folder, label) is not null
            && DesktopMachines.PathComparer.Equals(Path.GetFileName(label), Path.GetFileName(PackedImage.PlainPath(path))));
    }

    // Puts the file a machine was opened with back in the drive that has another of its disks, and loads it.
    private async Task PutBack(MachineHost host, string path, StartupScript command)
    {
        string format = PackedImage.KindOf(path).TrimStart('.');
        if (!ReferenceEquals(host, _session.Host)
            || host.DeviceStates().FirstOrDefault(drive => drive.Kind != DeviceKind.Cartridge
                && drive.Can(MediaOperations.Insert)
                && InsertFormats(drive).Contains(format, StringComparer.OrdinalIgnoreCase)) is not { } drive)
        {
            _window.Notify($"The machine changed since, so {Path.GetFileName(path)} was not put in.", "info");
            return;
        }

        if (!await SavedForMachine(path)) { return; }
        if (!ReferenceEquals(host, _session.Host))
        {
            _window.Notify($"The machine changed while you were asked, so {Path.GetFileName(path)} was not put in.", "warning");
            return;
        }

        await Send(args => _session.Device(drive.Id, "insert", args), new JsonObject { ["path"] = path });
        if (ReferenceEquals(host, _session.Host) && HasDisk(host, path))
        {
            _loading = (host, new StartupRun(command));
            _window.ShowScreen();
        }
    }
}
