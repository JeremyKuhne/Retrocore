// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

// A game that a launcher, such as ES-DE, starts: it goes back to its own machine, with as few questions as can be.
internal sealed partial class MachinePane
{
    /// <summary>
    ///  Starts a game in the machine it was started in before, or a new one kept for it.
    /// </summary>
    /// <param name="image">The full path of its disk, tape, cartridge or program, or of a list of its disks.</param>
    /// <param name="models">The machines it may start in, or null for the one it is most likely for.</param>
    /// <returns>Whether it started.</returns>
    internal async Task<bool> Launch(string image, IReadOnlyList<CatalogMachine>? models)
    {
        List<string>? disks = null;
        if (DiskList.IsList(image))
        {
            try
            {
                // One in an archive is taken out of it, so an archive in a list has only the one.
                disks = await Task.Run(() => DiskList.Read(image).Select(disk => ArchivedImages.TakeOnly(disk) ?? disk).ToList());
            }
            catch (Exception exception) when (exception is ArgumentException
                or InvalidDataException
                or IOException
                or UnauthorizedAccessException)
            {
                _window.Notify($"Could not start {Path.GetFileName(image)}: {exception.Message}");
                return false;
            }
        }

        if (await ReadFile(disks?[0] ?? image, models) is not { } file) { return false; }
        if (file.Refusal is not null)
        {
            _window.Notify(file.Refusal);
            return false;
        }

        if ((file.Best ?? await PickMachine(file.Path)) is not { } choice) { return false; }
        LaunchedMachines launched = _session.Launched;
        string id = choice.Machine.Id;
        try
        {
            (string Path, bool Changed)? found = await Task.Run(() => launched.Find(image, id, file.Part));
            if (found is { } unfinished && LaunchedMachines.IsOutdated(unfinished.Path, disks))
            {
                LaunchedMachines.Retire(unfinished.Path);
                found = null;
            }

            if (found is { Changed: true } changed && await StartsFresh(image) is { } fresh)
            {
                if (fresh)
                {
                    LaunchedMachines.Retire(changed.Path);
                    found = null;
                }
                else
                {
                    LaunchedMachines.KeepPlaying(changed.Path, image);
                }
            }

            string machine = found?.Path ?? launched.Create(image, id, StartFile.Configuration(choice, file.Path), file.Part, disks);
            foreach (string note in _session.ShowLaunched(machine))
            {
                _window.Notify(note, "info", brief: true);
            }

            _session.Start();
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidDataException
            or InvalidOperationException
            or IOException
            or UnauthorizedAccessException)
        {
            _window.Notify($"Could not start {Path.GetFileName(image)}: {exception.Message}");
            return false;
        }

        // A machine given a startup script of its own types that instead.
        StartupScript? command = null;
        if (_session.Configuration[StartupScript.Option] is null)
        {
            // The machine's own copy says what to type, as the game's file may be a newer one that is not played.
            Try(() => command = LoadScript.For(choice.Machine, choice.Kind, _session.LaunchedImage ?? file.Path));
        }

        _opened = (_session.Id, DiskOf(_session.Host, file.Path) ?? file.Path, command);
        if (command is not null) { _loading = (_session.Host, new StartupRun(command)); }
        _window.UseJoystick();
        _window.ShowScreen();
        return true;
    }

    /// <summary>
    ///  Puts the next disk of a launcher's game in its drive, and says which it is or why it could not.
    /// </summary>
    /// <returns>False when the game has no more disks.</returns>
    internal bool NextDisk()
    {
        try
        {
            if (_session.NextDisk() is not { } said) { return false; }
            _window.NotifyDisk(said, "info");
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidDataException
            or InvalidOperationException
            or IOException
            or UnauthorizedAccessException)
        {
            _window.NotifyDisk($"Could not change the disk: {exception.Message}", "error");
        }

        return true;
    }

    // Whether a game whose file has other contents than before starts over, or null without an answer: it goes on as it
    // was, and is asked about again the next time.
    private async Task<bool?> StartsFresh(string image)
    {
        string name = Path.GetFileName(image);
        QuickPickItem<bool>? picked = await _window.Pick<bool>(
            [
                new()
                {
                    Label = "Keep Playing",
                    Detail = $"With the disks and saved games from before, not the new {name}",
                    Value = false,
                },
                new()
                {
                    Label = "Start Fresh",
                    Detail = $"With the new {name}. The machine from before stays in the Machine Library",
                    Value = true,
                },
            ],
            $"{name} has changed",
            DiskList.IsList(image)
                ? "Its disks aren't the same as when it was last started"
                : "It isn't the same file as when it was last started");

        return picked?.Value;
    }

    // What the machine of a launched game can do besides what a saved one can.
    private TreeAction LaunchedAction(string path, bool retired, bool shown) => new(
        Icon: null,
        retired ? "Use for This Game Again" : "Start Fresh Next Time",
        () =>
        {
            Try(() =>
            {
                if (retired) { _session.Launched.Restore(path); }
                else { LaunchedMachines.Retire(path); }
            });

            RefreshMachines();
        })
    {
        Blocked = shown && _session.Running ? "Stop it first" : null
    };
}
