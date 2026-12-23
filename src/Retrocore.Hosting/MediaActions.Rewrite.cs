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

        if (device is ITapeDrive { Transport.Mode: TapeMode.Recording })
        {
            return $"The tape in {name} is being recorded. Save it and insert it to change it.";
        }

        return disk.IsWriteProtected
            ? $"The {Medium(device)} in {name} is locked. Unlock it in the Drives section first."
            : null;
    }

    /// <summary>
    ///  Puts a changed disk in a drive in place of the one there, as if the machine had written it: it is still the disk
    ///  of its own image, changed against it. The one it replaces is kept for Undo when it had
    ///  changes. A tape is at its start then, and also when the changed one does not go in.
    /// </summary>
    /// <param name="device">The drive. The machine must not run while this is called.</param>
    /// <param name="image">The changed disk as an image, in a format that the drive reads.</param>
    /// <param name="extension">The image's extension, without the dot.</param>
    /// <param name="expected">The disk to replace, as it was then.</param>
    /// <param name="label">That disk's label, so that a disk of another image is never replaced.</param>
    /// <param name="machine">The machine's own action on the device, which reads the image by its insert.</param>
    /// <returns>
    ///  An answer with the outcome <c>rewritten</c>; or <c>conflict</c>, with nothing done, when the machine wrote to the
    ///  disk since, or its image was put in the drive again.
    /// </returns>
    /// <exception cref="ArgumentException">The drive does not take the image.</exception>
    /// <exception cref="InvalidDataException">
    ///  The image does not read as the kind of disk that the drive has.
    /// </exception>
    /// <exception cref="IOException">
    ///  The disk cannot be changed (<see cref="WhyNotRewritten"/>), or is a tape that the machine is playing, or is
    ///  another image's, or the image could not be written for the drive to read.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The image could not be written for the drive to read.</exception>
    internal static JsonObject Rewrite(
        IDevice device,
        byte[] image,
        string extension,
        DiskStamp expected,
        string label,
        Action<string, JsonObject> machine)
    {
        if (WhyNotRewritten(device) is { } reason) { throw new IOException(reason); }
        if (device is not IMediumSlot { Medium: { } disk } drive || device.Media is not { } media)
        {
            throw new IOException($"{device.Info.Name} is empty.");
        }

        if (device is ITapeDrive tape && IsPlaying(tape.Transport))
        {
            throw new IOException($"The machine is playing the tape in {device.Info.Name}. Save once it has stopped.");
        }

        DiskSource? source = Source(disk);
        DiskStamp now = DiskStamp.Of(disk);
        if (now.Disk != expected.Disk && media.Label != label)
        {
            string wanted = Path.GetFileName(label);
            throw new IOException(
                $"{device.Info.Name} has {Path.GetFileName(media.Label)} now. Put {wanted} back in it to save the changes to {wanted}.");
        }

        if (now != expected) { return Answer(device, "conflict", source); }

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

    // Reads an image as the drive's insert does, by way of a file, which leaves the changed disk in the drive; or, when
    // that fails or does not give another disk of its kind, the one it had.
    private static IMedium Read(
        IMediumSlot drive,
        IMedium disk,
        MediaState media,
        byte[] image,
        string extension,
        Action<string, JsonObject> machine)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-disk-").FullName;
        try
        {
            string path = Path.Join(folder, $"disk.{extension}");
            File.WriteAllBytes(path, image);
            machine("insert", new JsonObject { ["path"] = path });
            IMedium? read = drive.Medium;
            return read is not null && read != disk && read.GetType() == disk.GetType()
                ? read
                : throw new InvalidDataException("The changed image is of another kind than what is in the drive.");
        }
        catch
        {
            if (drive.Medium != disk)
            {
                drive.Unmount();
                drive.Mount(disk, media.Label, media.Format);
            }

            throw;
        }
        finally
        {
            try
            {
                Directory.Delete(folder, recursive: true);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // Something else is looking at the file. The system clears its temporary folder.
            }
        }
    }

    // Whether the machine is reading a tape. One that has come to its end has nothing more to give, and one still at its
    // start is where the changed one goes in: a Color Computer's motor relay is closed until its ROM opens it.
    private static bool IsPlaying(TapeTransport tape) =>
        tape.Motor && tape.Mode == TapeMode.Playing && tape.Position > 0 && tape.Position < tape.Length;
}
