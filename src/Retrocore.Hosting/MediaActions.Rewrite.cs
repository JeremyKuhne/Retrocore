// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal static partial class MediaActions
{
    /// <summary>
    ///  Gets why a drive's disk cannot be rewritten (<see cref="Rewrite"/>), or null when it can.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>The reason, a sentence, or null.</returns>
    internal static string? WhyNotRewritten(IDevice device)
    {
        string name = device.Info.Name;
        if (device is not IMediumSlot { Medium: { } disk }) { return $"{name} is empty."; }
        if (!device.Info.Operations.HasFlag(MediaOperations.Insert))
        {
            return $"The {Medium(device)} in {name} goes in only as the machine starts, so it cannot be changed now.";
        }

        return disk.IsWriteProtected
            ? $"The {Medium(device)} in {name} is locked. Unlock it in the Drives section first."
            : null;
    }

    /// <summary>
    ///  Puts a changed disk in a drive in place of the one there, as if the machine had written it: it is still the disk
    ///  of its own image, changed against it. The one it replaces is kept for Undo when it had changes.
    /// </summary>
    /// <param name="device">The drive. The machine must not run while this is called.</param>
    /// <param name="image">The changed disk as an image, in a format that the drive reads.</param>
    /// <param name="extension">The image's extension, without the dot.</param>
    /// <param name="expected">The disk that the image was made from, or null to replace any.</param>
    /// <param name="machine">The machine's own action on the device, which reads the image by its insert.</param>
    /// <returns>
    ///  An answer with the outcome <c>rewritten</c>; or <c>conflict</c>, with nothing done, when the drive has another
    ///  disk than the one expected or the machine wrote to it since.
    /// </returns>
    /// <exception cref="InvalidOperationException">
    ///  The disk cannot be changed (<see cref="WhyNotRewritten"/>).
    /// </exception>
    /// <exception cref="ArgumentException">The drive does not take the image.</exception>
    /// <exception cref="InvalidDataException">
    ///  The image does not read as the kind of disk that the drive has.
    /// </exception>
    /// <exception cref="IOException">The image could not be written for the drive to read.</exception>
    /// <exception cref="UnauthorizedAccessException">The image could not be written for the drive to read.</exception>
    internal static JsonObject Rewrite(
        IDevice device,
        byte[] image,
        string extension,
        DiskStamp? expected,
        Action<string, JsonObject> machine)
    {
        if (WhyNotRewritten(device) is { } reason) { throw new InvalidOperationException(reason); }
        if (device is not IMediumSlot { Medium: { } disk } drive || device.Media is not { } media)
        {
            throw new InvalidOperationException($"{device.Info.Name} is empty.");
        }

        DiskSource? source = Source(disk);
        if (expected is { } stamp && stamp != new DiskStamp(drive.MountGeneration, disk.Version))
        {
            return Answer(device, "conflict", source);
        }

        Guid history = HistoryId(disk, device, MachineIdOf(device));
        KeptDisk? outgoing = Outgoing(device);
        IMedium changed = Read(drive, disk, media, image, extension, machine);
        HistoryKeeper? keeper = KeeperOf(device);
        keeper?.Dropping(device, disk, media.Label, "rewritten");
        drive.Unmount();
        drive.Mount(changed, media.Label, media.Format);
        s_histories.AddOrUpdate(changed, new(history));

        // A new medium id, so the journal keeps the changed disk afresh rather than take it for the one it replaced.
        if (source is not null)
        {
            Keep(changed, new(Guid.NewGuid(), source.Path, source.Codec, source.Baseline) { Check = source.Check });
        }
        else
        {
            s_sources.Remove(changed);
            s_defaultLocks.Remove(changed);
        }

        changed.IsWriteProtected = disk.IsWriteProtected;
        changed.MarkChanged();
        if (outgoing is not null) { s_undo.AddOrUpdate(device, outgoing); }
        JsonObject answer = Answer(device, "rewritten", Source(changed));
        answer["undo"] = outgoing?.Id;
        return answer;
    }

    // Reads an image as the drive's insert does, by way of a file, and leaves the drive with the disk it had when that
    // does not give another of its kind.
    private static IMedium Read(
        IMediumSlot drive,
        IMedium disk,
        MediaState media,
        byte[] image,
        string extension,
        Action<string, JsonObject> machine)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-disk-").FullName;
        IMedium? read = null;
        try
        {
            string path = Path.Join(folder, $"disk.{extension}");
            File.WriteAllBytes(path, image);
            machine("insert", new JsonObject { ["path"] = path });
            read = drive.Medium;
            return read is not null && read != disk && read.GetType() == disk.GetType()
                ? read
                : throw new InvalidDataException("The changed image is another kind of disk than the one in the drive.");
        }
        finally
        {
            if (drive.Medium != disk && drive.Medium?.GetType() != disk.GetType())
            {
                drive.Unmount();
                drive.Mount(disk, media.Label, media.Format);
            }

            Directory.Delete(folder, recursive: true);
        }
    }
}
