// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug.Language;

// A hard disk's partitions, and the changes to them.
internal sealed partial class MediaImages
{
    /// <summary>
    ///  Lists a hard disk's partitions: <c>retrocore/media/partitions</c>, with the image's <c>path</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Places and lengths are in blocks of 512 bytes.
    ///  </para>
    /// </remarks>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  <para>
    ///   Of a blank disk, the <c>machines</c> that it can have a table for, each with its <c>id</c>, <c>name</c> and
    ///   <c>table</c>.
    ///  </para>
    ///  <para>
    ///   Of another, the <c>table</c>'s name and whether it <c>names</c> partitions and takes a <c>driver</c>, the
    ///   disk's <c>blocks</c> and whether it <c>resizes</c>, the <c>problems</c> in the table and whether it can be
    ///   <c>repaired</c>, the <c>advice</c> on the disk, why it is <c>readOnly</c>, the <c>kinds</c> of volume, and
    ///   the <c>rows</c> in the order of their places. Each has its <c>start</c> and <c>blocks</c>. One of free
    ///   space has the <c>most</c> blocks that each kind can have there, and a partition its <c>number</c>,
    ///   <c>name</c>, name in the map as <c>label</c>, <c>type</c>, <c>role</c>, what it <c>holds</c>, whether it
    ///   <c>starts</c> the machine, its <c>least</c> and <c>most</c> blocks and the <c>places</c> to move it to.
    ///  </para>
    /// </returns>
    /// <exception cref="InvalidDataException">The disk has no table, and is not blank.</exception>
    internal JsonObject Partitions(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        string extension = Path.GetExtension(image.Path);
        if (PartitionTables.Find(image.Readings) is { } disk) { return Json(disk, WhyReadOnly(image)); }
        if (!PartitionTables.Takes(image.Bytes, extension, image.Readings)) { throw NoPartitions(image.Path); }
        JsonArray machines = [];
        foreach (PartitionMachine machine in PartitionTables.Machines(extension))
        {
            (string name, string table) = PartitionTables.Describe(machine);
            machines.Add((JsonNode)new JsonObject
            {
                ["id"] = machine.ToString(),
                ["name"] = name,
                ["table"] = table
            });
        }

        return new() { ["machines"] = machines };
    }

    /// <summary>
    ///  Changes a hard disk's partitions: <c>retrocore/media/partition</c>, with the image's <c>path</c> and the
    ///  <c>action</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   What is done to a partition takes its <c>number</c> and its <c>start</c>, which has to be the one it has
    ///   now: <c>delete</c>, <c>startFrom</c>, <c>format</c> with a <c>kind</c> and a <c>name</c> or none,
    ///   <c>resize</c> to <c>blocks</c>, <c>move</c> to a <c>block</c>, <c>rename</c> to a <c>name</c>,
    ///   <c>setType</c> to a <c>type</c>, and <c>copyIn</c> of the image in a <c>file</c>, with its changes.
    ///   <c>add</c> takes the <c>start</c> of free space, a <c>kind</c>, a <c>name</c> or none, and the
    ///   <c>blocks</c>, or none for the most. The others are of the disk: <c>create</c> a table for a
    ///   <c>machine</c>, <c>driver</c>, <c>resizeDisk</c> to <c>blocks</c>, and <c>repair</c>.
    ///  </para>
    /// </remarks>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>.</returns>
    /// <exception cref="ArgumentException">There is no such action, or it does not take what is given.</exception>
    /// <exception cref="InvalidDataException">
    ///  The disk has no table, or a damaged one, or other partitions now.
    /// </exception>
    /// <exception cref="IOException">There is no room, or the image or a file cannot be read or written.</exception>
    /// <exception cref="NotSupportedException">The image is only read, or Retrocore resizes no such volume.</exception>
    internal JsonObject Partition(JsonObject parameters)
    {
        lock (_lock)
        {
            ImageEdit edit = Edit(PathOf(parameters));
            edit.CheckWritable();

            // The readings are of the bytes that the edit has: reading the file again could find another one.
            (string name, byte[] made) = parameters.String("action") == "create"
                ? ("Make Partition Table", PartitionTables.Make(edit.Bytes, edit.Extension, Machine(parameters)))
                : Changed(PartitionTables.Find(_open[edit.Path].Readings) ?? throw NoPartitions(edit.Path), parameters);

            List<ImageEdit> changed = [];
            edit.Apply(name, made, changed);
            return Changed(changed);
        }
    }

    /// <summary>
    ///  Writes a partition as an image of its own: <c>retrocore/media/partitionOut</c>, with the image's
    ///  <c>path</c>, the partition's <c>number</c> and <c>start</c>, and the <c>target</c>, which is replaced, as
    ///  the person chose its name.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>Nothing to tell.</returns>
    /// <exception cref="ArgumentException">No target is given.</exception>
    /// <exception cref="InvalidDataException">The disk has no table, or other partitions now.</exception>
    /// <exception cref="IOException">
    ///  The target could not be written, or is the disk's image, or one with changes that are not saved.
    /// </exception>
    internal JsonObject PartitionOut(JsonObject parameters)
    {
        string target = parameters.FullPath("target") ?? throw new ArgumentException("No file is given to copy to.");
        OpenMediaImage image = Image(parameters);
        if (string.Equals(image.Path, target, LaunchMedia.PathComparison))
        {
            throw new IOException("The disk is not replaced with one of its own partitions.");
        }

        PartitionedDisk disk = PartitionTables.Find(image.Readings) ?? throw NoPartitions(image.Path);
        int number = Number(disk, parameters);
        lock (_lock)
        {
            Replaced(target);
            NewImageFile.Save(target, () => disk.Get(number), overwrite: true);
            Forget(target);
        }

        return [];
    }

    // Does what is asked to a disk with a table, and names it as the media window does.
    private (string Name, byte[] Made) Changed(PartitionedDisk disk, JsonObject parameters)
    {
        string? name = parameters.String("name") is { Length: > 0 } given ? given : null;
        return parameters.String("action") switch
        {
            "add" => ("Add Partition", Add(disk, name, parameters)),
            "delete" => ("Delete Partition", disk.Delete(Number(disk, parameters))),
            "format" => ("Format Partition", disk.Format(Number(disk, parameters), parameters.String("kind"), name)),
            "resize" => ("Resize Partition", disk.Resize(Number(disk, parameters), Needed("blocks"))),
            "move" => ("Move Partition", disk.Move(Number(disk, parameters), Needed("block"))),
            "rename" => ("Rename Partition", disk.Rename(Number(disk, parameters), name ?? "")),
            "setType" => ("Change Partition's Type", disk.SetType(Number(disk, parameters), parameters.String("type") ?? "")),
            "startFrom" => ("Start From Partition", disk.StartFrom(Number(disk, parameters))),
            "copyIn" => ("Copy Into Partition", disk.Put(Number(disk, parameters), Image(File(parameters)).Bytes)),
            "driver" => ("Put Driver on Disk", disk.SetDriver(MacScsiDriver.Assemble())),
            "resizeDisk" => ("Change Disk's Size", disk.SetSize(Needed("blocks"))),
            "repair" => ("Repair Partition Table", disk.Repair()),
            _ => throw new ArgumentException("There is no such change.")
        };

        int Needed(string what) => parameters.Int(what) ?? throw new ArgumentException($"No {what} is given.");

        static string File(JsonObject parameters) =>
            parameters.FullPath("file") ?? throw new ArgumentException("No image is given to copy in.");
    }

    private static byte[] Add(PartitionedDisk disk, string? name, JsonObject parameters)
    {
        int? start = parameters.Int("start");
        return disk.Free.Where(run => run.Start == start).ToArray() is [BlockRun free]
            ? disk.Add(parameters.Int("blocks"), parameters.String("kind"), name, within: free)
            : throw OtherPartitions();
    }

    // A partition's number, when it is still where it was shown: another can have the number after a change.
    private static int Number(PartitionedDisk disk, JsonObject parameters)
    {
        (int? number, int? start) = (parameters.Int("number"), parameters.Int("start"));
        return disk.Partitions.FirstOrDefault(partition => partition.Number == number && partition.Blocks.Start == start)?.Number
            ?? throw OtherPartitions();
    }

    private static PartitionMachine Machine(JsonObject parameters) =>
        Enum.TryParse(parameters.String("machine"), out PartitionMachine machine) && Enum.IsDefined(machine)
            ? machine
            : throw new ArgumentException("There is no table for such a machine.");

    private static InvalidDataException NoPartitions(string path) =>
        new($"{Path.GetFileName(path)} has no partition table that Retrocore reads.");

    private static InvalidDataException OtherPartitions() => new("The disk's partitions have changed meanwhile. Look at them again.");

    private static JsonObject Json(PartitionedDisk disk, string? readOnly)
    {
        string? problem = disk.EditProblem ?? readOnly;
        List<(int Start, JsonObject Row)> rows =
        [
            .. disk.Partitions.Select(partition => (partition.Blocks.Start, Json(disk, partition, problem is null))),
            .. disk.Free.Select(run => (run.Start, Json(disk, run, problem is null)))
        ];

        JsonObject shown = new()
        {
            ["table"] = PartitionTables.NameOf(disk.Scheme),
            ["names"] = disk.Scheme != PartitionScheme.Atari,
            ["driver"] = disk.Scheme == PartitionScheme.Apple,
            ["blocks"] = disk.Blocks,
            ["resizes"] = disk.CanSetSize,
            ["problems"] = MediaCommand.Strings([.. disk.Damage, .. disk.Faults]),
            ["repaired"] = disk.Faults.Count != 0,
            ["advice"] = MediaCommand.Strings(disk.Advice),
            ["kinds"] = new JsonArray([.. disk.Kinds.Select(Kind)]),
            ["rows"] = new JsonArray([.. rows.OrderBy(row => row.Start).Select(row => row.Row)])
        };

        if (problem is not null) { shown["readOnly"] = problem; }
        return shown;

        static JsonNode Kind(string id)
        {
            NewImageKind kind = PartitionTables.KindOf(id);
            return new JsonObject
            {
                ["id"] = id,
                ["system"] = kind.System,
                ["longestName"] = kind.LongestName
            };
        }
    }

    private static JsonObject Json(PartitionedDisk disk, BlockRun free, bool canEdit)
    {
        JsonObject most = [];
        foreach (string kind in canEdit ? disk.Kinds : [])
        {
            try
            {
                most[kind] = disk.MostIn(kind, free);
            }
            catch (IOException)
            {
                // The table has no place for one more, or the free space no room for the kind.
            }
        }

        return new()
        {
            ["start"] = free.Start,
            ["blocks"] = free.Length,
            ["most"] = most
        };
    }

    private static JsonObject Json(PartitionedDisk disk, Partition partition, bool canEdit)
    {
        (int least, int most) = (partition.Blocks.Length, partition.Blocks.Length);
        JsonArray places = [];
        if (canEdit && partition.Role == PartitionRole.Volume)
        {
            try
            {
                (least, most) = disk.Lengths(partition.Number);
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException)
            {
                // A damaged or locked volume keeps its size.
            }

            foreach ((int first, int last) in PartitionTables.Moves(disk, partition))
            {
                places.Add((JsonNode)new JsonObject
                {
                    ["first"] = first,
                    ["last"] = last
                });
            }
        }

        string space = partition.Volume?.Space is { } room ? $", {room.Free} of {room.Total} {room.Unit} free" : "";
        return new()
        {
            ["number"] = partition.Number,
            ["name"] = MediaCommand.Printable(PartitionTables.NameOf(partition)),
            ["label"] = partition.Name,
            ["type"] = partition.Type,
            ["role"] = partition.Role.ToString().ToLowerInvariant(),
            ["start"] = partition.Blocks.Start,
            ["blocks"] = partition.Blocks.Length,
            ["holds"] = partition switch
            {
                { Volume: { } volume } => $"{volume.FileSystem}{space}",
                { Role: PartitionRole.Table } => "The partition table",
                { Role: PartitionRole.Driver } => "The disk's driver",
                _ => "No volume that Retrocore reads"
            },
            ["starts"] = partition.Starts,
            ["least"] = least,
            ["most"] = most,
            ["places"] = places
        };
    }
}
