// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;
using System.Runtime.CompilerServices;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The disks and tapes of a save state.
internal static partial class MediaActions
{
    /// <summary>
    ///  Takes what is in a drive for a save state.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>The disk or tape as it is, or null for an empty drive.</returns>
    internal static SavedMedium? SaveMedium(IDevice device)
    {
        if (device is not IMediumSlot { Medium: { } medium } || device.Media is not { } media) { return null; }
        MediumSnapshot snapshot = medium.Snapshot();
        Guid history = HistoryId(medium, device, MachineIdOf(device));
        JsonObject json = new()
        {
            ["drive"] = device.Id,
            ["type"] = medium.GetType().Name,
            ["kind"] = snapshot.Kind,
            ["label"] = media.Label,
            ["format"] = media.Format,
            ["writeProtected"] = snapshot.WriteProtected,
            ["changed"] = medium.IsDirty,
            ["history"] = $"{history:N}",
        };

        if (Source(medium) is { } source)
        {
            json["source"] = new JsonObject
            {
                ["path"] = source.Path,
                ["baseline"] = source.Baseline.ToJson(),
                ["codec"] = CodecJson(source.Codec),
            };
        }

        return new(json, snapshot, history, InHistory: false);
    }

    /// <summary>
    ///  Puts a save state's disk or tape in a drive, as an unsaved change unless the drive has it already.
    /// </summary>
    /// <param name="device">The drive, which is an <see cref="IMediumSlot"/>.</param>
    /// <param name="saved">The disk or tape, or null to empty the drive.</param>
    /// <param name="isPlace">
    ///  Whether the state is where the machine was as it was closed: its drives must have the same disks and tapes now,
    ///  as what was changed, ejected or let go since is newer.
    /// </param>
    /// <exception cref="SaveStateException">It cannot go in the drive.</exception>
    internal static void LoadMedium(IDevice device, SavedMedium? saved, bool isPlace)
    {
        IMediumSlot drive = (IMediumSlot)device;
        if (saved is null)
        {
            if (drive.Medium is null) { return; }
            if (isPlace) { throw new SaveStateException($"{device.Info.Name} was empty as the machine was closed."); }
            drive.Unmount();
            return;
        }

        string label = saved.Json.String("label") ?? "";
        string name = Path.GetFileName(label);
        if (drive.Medium is { } there
            && there.GetType().Name == saved.Json.String("type")
            && device.Media?.Label == label)
        {
            MediumSnapshot now = there.Snapshot();
            if (now.Kind == saved.Snapshot.Kind
                && Convert.ToHexStringLower(SHA256.HashData(now.Image.Span)) == saved.Json.String("sha256"))
            {
                there.IsWriteProtected = saved.Snapshot.WriteProtected;
                return;
            }
        }

        // A disk saved as its sectors is read from its image again with other gaps and sync, or none of a program's own. It
        // is the same disk while nothing changed it or its image, so the state's copy goes in, unchanged too.
        bool isSaved = saved.Json.Bool("changed") == false
            && drive.Medium is { IsDirty: false } read
            && Source(read) is { } image
            && image.Path == saved.Json.Object("source")?.String("path")
            && saved.Json.Object("source")?.Object("baseline") is { } baseline
            && image.Baseline.SameAs(FileRevision.FromJson(baseline))
            && !saved.Snapshot.Image.IsEmpty;

        if (isPlace && !isSaved)
        {
            throw new SaveStateException($"{name} has changed since the machine was closed.");
        }

        try
        {
            IMedium medium = Load(saved.Json.String("type"), saved.Snapshot.Kind, saved.Snapshot.Image.ToArray(), saved.Snapshot.WriteProtected);
            if (drive.Medium is not null) { drive.Unmount(); }
            if (!isSaved) { medium.MarkChanged(); }
            drive.Mount(medium, label, saved.Json.String("format") ?? "");
            s_histories.AddOrUpdate(medium, new StrongBox<Guid>(saved.History));
            if (saved.Json.Object("source") is { } source)
            {
                DiskSource from = new(
                    Guid.NewGuid(),
                    source.String("path") ?? throw new InvalidDataException("It names no image."),
                    CodecOf(source.Object("codec")),
                    FileRevision.FromJson(source.Object("baseline") ?? throw new InvalidDataException("It has no baseline.")));

                if (!File.Exists(from.Path)) { from.Check = new ImageCheck(Current: null, ReadOnly: false); }
                Keep(medium, from);
            }
        }
        catch (Exception exception) when (exception is InvalidDataException
            or InvalidOperationException
            or FormatException
            or ArgumentException
            or NotSupportedException)
        {
            throw new SaveStateException($"The state's {name} could not go back in {device.Info.Name}: {exception.Message}");
        }
    }
}
