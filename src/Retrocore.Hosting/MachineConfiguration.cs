// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The part of a machine a launch can restore: the cards in its slots and the media in its drives. The editor
///  keeps the last one it saw for each launch configuration and gives it back at the next launch.
/// </summary>
/// <remarks>
///  <para>
///   The configuration is <c>{ "cards": { "4": "mockingboard", "5": "diskII16", ... }, "media": { "disk1":
///   { "path": "...", "lock": false }, "disk2": null } }</c>. A drive given as null is empty. <c>lock</c> is the
///   drive's choice, there only when it differs from the lock the disk loads with (<see cref="MediaActions.Register"/>);
///   a configuration from before the default lock gives <c>writeProtected</c>, the lock the drive had, which is a
///   choice except for a Disk II disk's lock, which every one loaded with. Media the
///   host cannot insert again, such as a disk a DOS launch built, is left out, so the launch's own stays; a tape being
///   recorded is its file, which goes back in to play. Slot 7's image is kept as any drive's; a launch also builds the
///   machine with it in place of its own <c>diskImage</c> (<see cref="LaunchMedia"/>). Slot 7's disk loaded locked
///   before it took the default lock, so a configuration from then with no <c>lock</c> for it, which cannot be told
///   from one now, restores with the default lock, unlocked for an image that keeps none.
///  </para>
///  <para>
///   Hardware with switches adds <c>"settings": { "slot4": { "translation": true, "refresh": false } }</c>, by
///   row, restored after the cards.
///  </para>
///  <para>
///   A machine with a folder of its own adds <c>copies</c>, its copies of libraries' images (<see cref="MachineHome"/>).
///  </para>
/// </remarks>
internal static class MachineConfiguration
{
    /// <summary>
    ///  Gets a machine's configuration.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <returns>Its cards, when it has slots, and the media in the drives that take media.</returns>
    internal static JsonObject Capture(IDebugTarget target)
    {
        JsonObject media = [];
        foreach (IDevice device in target.Devices.Installed)
        {
            if (!device.Info.Operations.HasFlag(MediaOperations.Insert)) { continue; }
            if (device.Media is not { } state)
            {
                media[device.Id] = null;
            }
            else if (Reinsertable(state))
            {
                JsonObject saved = new() { ["path"] = state.Label };
                if (device is not ICartridgeSlot)
                {
                    bool? loaded = device is IMediumSlot
                    {
                        Medium: { } medium
                    } ? MediaActions.DefaultLock(medium) : null;

                    if (loaded != state.WriteProtected) { saved["lock"] = state.WriteProtected; }
                }

                if (device is ICartridgeSlot<CocoCartridge> { Cartridge: { } pack })
                {
                    saved["autostart"] = pack.Autostart;
                }

                if (device is ICartridgeSlot { SourceHash: { } hash }) { saved["sha256"] = hash; }
                media[device.Id] = saved;
            }
        }

        JsonObject configuration = [];
        if (target.Devices.Cards() is { } cards) { configuration["cards"] = cards; }
        configuration["media"] = media;
        JsonObject settings = [];
        foreach (HardwareRow row in target.Devices.Hardware())
        {
            if (row.Settings is not { Length: > 0 } switches) { continue; }
            JsonObject values = [];
            foreach (HardwareSetting setting in switches) { values[setting.Id] = setting.Value; }
            settings[row.Id] = values;
        }

        if (settings.Count != 0) { configuration["settings"] = settings; }
        MachineHome? home = target.Devices.Installed.Select(MediaActions.HomeOf).FirstOrDefault(known => known is not null);
        if (home?.Copies is { } copies) { configuration[MachineHome.Key] = copies; }
        return configuration;
    }

    /// <summary>
    ///  Puts a saved configuration's cards and media into a machine, as far as it can.
    /// </summary>
    /// <param name="target">The machine, as the launch built it.</param>
    /// <param name="saved">The configuration.</param>
    /// <returns>What could not be restored, one message each.</returns>
    internal static List<string> Restore(IDebugTarget target, JsonObject saved)
    {
        List<string> problems = [];
        if (saved["cards"] is JsonObject cards) { problems.AddRange(target.Devices.RestoreCards(cards)); }
        if (saved["settings"] is JsonObject settings) { RestoreSettings(target, settings, problems); }
        if (saved["media"] is not JsonObject media) { return problems; }
        foreach ((string id, JsonNode? node) in media)
        {
            if (target.Devices.Installed.FirstOrDefault(device => device.Id == id) is not { } device)
            {
                problems.Add($"There is no {id} for its saved media.");
                continue;
            }

            try
            {
                Restore(target, device, node as JsonObject);
            }
            catch (Exception error) when (error is ArgumentException or IOException or InvalidDataException or InvalidOperationException)
            {
                problems.Add($"{device.Info.Name}: {error.Message}");
            }
        }

        return problems;
    }

    // Each row's switches, as saved, through setSetting.
    private static void RestoreSettings(IDebugTarget target, JsonObject settings, List<string> problems)
    {
        foreach ((string id, JsonNode? node) in settings)
        {
            if (node is not JsonObject values) { continue; }
            foreach ((string setting, JsonNode? value) in values)
            {
                if (value?.GetValueKind() is not (System.Text.Json.JsonValueKind.True or System.Text.Json.JsonValueKind.False))
                {
                    problems.Add($"The saved {id} setting '{setting}' is not on or off.");
                    continue;
                }

                try
                {
                    JsonObject args = new()
                    {
                        ["setting"] = setting,
                        ["value"] = value.GetValue<bool>()
                    };

                    target.Devices.HardwareAction(id, "setSetting", args);
                }
                catch (ArgumentException error)
                {
                    problems.Add(error.Message);
                }
            }
        }
    }

    private static void Restore(IDebugTarget target, IDevice device, JsonObject? saved)
    {
        if (device is ICartridgeSlot { Capabilities: var capabilities }
            && capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly))
        {
            return;
        }

        string? path = saved?.String("path");
        if (path is null)
        {
            if (device.Media is not null && device.Info.Operations.HasFlag(MediaOperations.Eject))
            {
                target.Devices.DeviceAction(device, "eject", []);
            }

            return;
        }

        bool folder = Directory.Exists(path);
        if (folder && !device.Info.Operations.HasFlag(MediaOperations.Folder))
        {
            throw new IOException($"{path} is a folder, which {device.Info.Name} does not take.");
        }

        if (!folder && !File.Exists(path)) { throw new IOException($"{path} no longer exists."); }
        bool same = string.Equals(device.Media?.Label, path, LaunchMedia.PathComparison);
        bool autostart = device is ICartridgeSlot<CocoCartridge> { Cartridge: { } pack }
            && saved?.Bool("autostart") is { } chosen
            && chosen != pack.Autostart;

        if (same && device is ICartridgeSlot && saved?.String("sha256") is { } expected)
        {
            _ = MediaActions.CartridgeImage(path, expected);
        }

        if (!same || autostart)
        {
            JsonObject args = new() { ["path"] = path };
            if (saved?.Bool("autostart") is { } start) { args["autostart"] = start; }
            if (device is ICartridgeSlot && saved?.String("sha256") is { } hash) { args["sha256"] = hash; }
            // LaunchMedia fits saved cartridges before boot; a restore that still inserts is a runtime change.
            target.Devices.DeviceAction(device, "insert", args);
        }

        // The drive's choice wins over the disk's default lock; with none, the disk keeps the lock it loaded with.
        if (Lock(device, saved) is not { } writeProtected) { return; }
        if (device.Info.Operations.HasFlag(MediaOperations.WriteProtect) && device.Media?.WriteProtected != writeProtected)
        {
            JsonObject lockArgs = new() { ["writeProtected"] = writeProtected };

            // The drive's choice is the machine's state, not a change to the disk, though its image keeps a lock.
            IImageLock? image = (device as IMediumSlot)?.Medium as IImageLock;
            bool inImage = image?.LockInImage == true;
            image?.LockInImage = false;
            try
            {
                target.Devices.DeviceAction(device, "writeProtect", lockArgs);
            }
            finally
            {
                image?.LockInImage = inImage;
            }
        }
    }

    /// <summary>
    ///  Gets a saved drive's choice of lock: its <c>lock</c>, or, from before the default lock, its
    ///  <c>writeProtected</c>, which for a Disk II's locked disk is only the lock every disk loaded with then.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <param name="saved">What the configuration saved for it.</param>
    /// <returns>The lock chosen, or null for none, so the disk keeps the lock it loaded with.</returns>
    internal static bool? Lock(IDevice device, JsonObject? saved)
    {
        if (saved?.Bool("lock") is { } chosen) { return chosen; }
        bool? before = saved?.Bool("writeProtected");
        return before == true && device is Apple2FloppyDrive ? null : before;
    }

    // An image the host inserted from a file that is still there, or a folder a drive serves (the Model 100's disk
    // drive) that is still there. A tape's file is its image too, while it records: a recording's file is written blank
    // as it starts and saved like a disk's, so the tape goes back in to play, and the recovery journal puts back what
    // was not saved.
    private static bool Reinsertable(MediaState media) => Path.IsPathFullyQualified(media.Label)
        && (File.Exists(media.Label) || (media.Format == "Folder" && Directory.Exists(media.Label)));
}
