// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  The commands of <c>retrocore media</c> for a hard disk's partitions (<see cref="PartitionedDisk"/>).
/// </summary>
/// <remarks>
///  <para>
///   <c>partitions image</c> lists them in the order of their places, with the free space between them. The numbers are
///   what <c>partition</c>'s commands take, and a volume's is what <c>--volume</c> takes. Each edit writes the image as
///   the other changes do, and lists the partitions again, as their numbers and an Atari's or an IBM PC's drive letters can change.
///  </para>
///  <para>
///   A size is in K, or in MB with an <c>M</c> after it, or in blocks of 512 bytes with a <c>B</c>, or <c>rest</c> for all
///   of the longest free run. A place is a block's number.
///  </para>
/// </remarks>
internal static class MediaPartitionCommands
{
    private const string Usage = """
        Usage: retrocore media partitions <image> [--json]
               retrocore media partition create <image> apple|atari|pc|pc-xt|clone286|tandy1000 [--overwrite]
               retrocore media partition add <image> <size> [kind] [name] [--at <block>] [--unformatted]
               retrocore media partition rm <image> <number>
               retrocore media partition format <image> <number> [kind] [name]
               retrocore media partition resize <image> <number> <size>
               retrocore media partition move <image> <number> <block>
               retrocore media partition rename <image> <number> <name>
               retrocore media partition type <image> <number> <type>
               retrocore media partition start <image> <number>
               retrocore media partition get <image> <number> <file> [--overwrite]
               retrocore media partition put <image> <number> <file>
               retrocore media partition disk-size <image> <size>
               retrocore media partition driver <image>
        """;

    /// <summary>
    ///  Runs a command.
    /// </summary>
    /// <param name="args">The arguments, <c>partitions</c> or <c>partition</c> first.</param>
    /// <param name="output">Where the results go.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The process exit code: 0, or 2 for arguments it does not take.</returns>
    /// <exception cref="ArgumentException">The partition, size or kind is none that the disk has or takes.</exception>
    /// <exception cref="InvalidDataException">The image has no partition table, or a damaged one.</exception>
    /// <exception cref="IOException">There is no room, or a file cannot be read or written.</exception>
    /// <exception cref="NotSupportedException">Retrocore does not do this with such a disk or volume.</exception>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        List<string> names = [];
        bool json = false;
        bool overwrite = false;
        bool unformatted = false;
        int? at = null;
        for (int index = 0; index < args.Length; index++)
        {
            switch (args[index])
            {
                case "--json":
                    json = true;
                    break;
                case "--overwrite":
                    overwrite = true;
                    break;
                case "--unformatted":
                    unformatted = true;
                    break;
                case "--at" when index + 1 < args.Length:
                    at = Number(args[++index], "block");
                    break;
                case string option when option.StartsWith("--", StringComparison.Ordinal):
                    error.WriteLine(Usage);
                    return 2;
                default:
                    names.Add(args[index]);
                    break;
            }
        }

        bool isAdd = names is ["partition", "add", ..];
        bool replaces = names is ["partition", "create" or "get", ..];
        if ((json && names is not ["partitions", ..]) || (overwrite && !replaces) || ((unformatted || at is not null) && !isAdd))
        {
            error.WriteLine(Usage);
            return 2;
        }

        switch (names)
        {
            case ["partitions", string image]:
                List(image, json, output);
                return 0;
            case ["partition", "create", string image, ("apple" or "atari" or "pc" or "pc-xt" or "clone286" or "tandy1000") and string scheme]:
                PartitionScheme made = scheme switch
                {
                    "apple" => PartitionScheme.Apple,
                    "atari" => PartitionScheme.Atari,
                    _ => PartitionScheme.Pc
                };

                PcDriveTable drives = scheme switch
                {
                    "pc-xt" => PcDriveTable.Xt,
                    "clone286" => PcDriveTable.Any,
                    "tandy1000" => PcDriveTable.Tandy1000,
                    _ => PcDriveTable.At
                };

                Create(image, made, drives, overwrite, output, error);
                return 0;
            case ["partition", "add", string image, string size]:
                return Edit(image, disk => disk.Add(PartitionSize.Read(size), start: at, formatted: !unformatted), output, error);
            case ["partition", "add", string image, string size, string kind]:
                return Edit(image, disk => disk.Add(PartitionSize.Read(size), kind, start: at, formatted: !unformatted), output, error);
            case ["partition", "add", string image, string size, string kind, string name]:
                return Edit(image, disk => disk.Add(PartitionSize.Read(size), kind, name, at, !unformatted), output, error);
            case ["partition", "rm", string image, string number]:
                return Edit(image, disk => disk.Delete(Number(number)), output, error);
            case ["partition", "format", string image, string number]:
                return Edit(image, disk => disk.Format(Number(number)), output, error);
            case ["partition", "format", string image, string number, string kind]:
                return Edit(image, disk => disk.Format(Number(number), kind), output, error);
            case ["partition", "format", string image, string number, string kind, string name]:
                return Edit(image, disk => disk.Format(Number(number), kind, name), output, error);
            case ["partition", "resize", string image, string number, string size]:
                return Edit(image, disk => disk.Resize(Number(number), Resized(disk, Number(number), size)), output, error);
            case ["partition", "move", string image, string number, string block]:
                return Edit(image, disk => disk.Move(Number(number), Number(block, "block")), output, error);
            case ["partition", "rename", string image, string number, string name]:
                return Edit(image, disk => disk.Rename(Number(number), name), output, error);
            case ["partition", "type", string image, string number, string type]:
                return Edit(image, disk => disk.SetType(Number(number), type), output, error);
            case ["partition", "start", string image, string number]:
                return Edit(image, disk => disk.StartFrom(Number(number)), output, error);
            case ["partition", "get", string image, string number, string file]:
                Get(image, Number(number), file, overwrite, output);
                return 0;
            case ["partition", "put", string image, string number, string file]:
                return Edit(image, disk => disk.Put(Number(number), PackedImage.ReadFile(file).Bytes), output, error);
            case ["partition", "disk-size", string image, string size]:
                return Edit(image, disk => disk.SetSize(PartitionSize.Read(size) ?? disk.Blocks), output, error);
            case ["partition", "driver", string image]:
                return Edit(image, disk => disk.SetDriver(MacScsiDriver.Assemble()), output, error);
            default:
                error.WriteLine(Usage);
                return 2;
        }
    }

    private static void List(string image, bool json, TextWriter output)
    {
        IReadOnlyList<MediaReading> readings = MediaCommand.Read(image);
        PartitionedDisk disk = Open(image, readings);
        IMediaVolume[] volumes = [.. readings.SelectMany(reading => reading.Volumes)];
        if (json)
        {
            output.WriteLine(Json(disk, volumes).ToJsonString());
            return;
        }

        output.WriteLine($"{PartitionTables.NameOf(disk.Scheme)}, {disk.Blocks:N0} blocks, {PartitionSize.Text(disk.Blocks)}");
        int type = Math.Max(4, disk.Partitions.Select(partition => partition.Type.Length).DefaultIfEmpty().Max());
        output.WriteLine($"  {"#",3}  {"type".PadRight(type)}  {"start",10}  {"blocks",10}  {"size",10}  contents");
        IEnumerable<(BlockRun Blocks, Partition? Partition)> rows =
        [
            .. disk.Partitions.Select(partition => (partition.Blocks, (Partition?)partition)),
            .. disk.Free.Select(run => (run, (Partition?)null))
        ];

        foreach ((BlockRun blocks, Partition? partition) in rows.OrderBy(row => row.Blocks.Start))
        {
            string row = $"{blocks.Start,10}  {blocks.Length,10}  {PartitionSize.Text(blocks.Length),10}";
            output.WriteLine(partition is null
                ? $"  {"",3}  {"free".PadRight(type)}  {row}"
                : $"  {partition.Number,3}  {MediaCommand.Printable(partition.Type).PadRight(type)}  {row}  {Contents(partition, volumes)}".TrimEnd());
        }

        foreach (string line in disk.Damage.Concat(disk.Faults).Concat(disk.Advice)) { output.WriteLine(line); }
        if (disk.EditProblem is { } problem && disk.Damage.Count == 0) { output.WriteLine(problem); }
    }

    private static string Contents(Partition partition, IMediaVolume[] volumes)
    {
        List<string> parts = [];
        if (partition.Drive is { } drive) { parts.Add($"{drive}:"); }
        if (partition.Name.Length != 0) { parts.Add($"\"{MediaCommand.Printable(partition.Name)}\""); }
        if (partition.Volume is { } volume)
        {
            parts.Add($"volume {Array.IndexOf(volumes, volume) + 1}, {MediaCommand.Describe(volume)}");
        }

        if (partition.Starts) { parts.Add("(starts the machine)"); }
        return string.Join("  ", parts);
    }

    private static JsonObject Json(PartitionedDisk disk, IMediaVolume[] volumes)
    {
        JsonArray partitions = [];
        foreach (Partition partition in disk.Partitions)
        {
            partitions.Add((JsonNode)new JsonObject
            {
                ["number"] = partition.Number,
                ["name"] = partition.Name,
                ["type"] = partition.Type,
                ["role"] = partition.Role.ToString().ToLowerInvariant(),
                ["start"] = partition.Blocks.Start,
                ["blocks"] = partition.Blocks.Length,
                ["starts"] = partition.Starts,
                ["drive"] = partition.Drive,
                ["volume"] = partition.Volume is { } volume ? Array.IndexOf(volumes, volume) + 1 : null
            });
        }

        JsonArray free = [];
        foreach (BlockRun run in disk.Free)
        {
            free.Add((JsonNode)new JsonObject
            {
                ["start"] = run.Start,
                ["blocks"] = run.Length
            });
        }

        return new()
        {
            ["scheme"] = disk.Scheme.ToString(),
            ["blocks"] = disk.Blocks,
            ["partitions"] = partitions,
            ["free"] = free,
            ["damage"] = MediaCommand.Strings(disk.Damage),
            ["faults"] = MediaCommand.Strings(disk.Faults),
            ["advice"] = MediaCommand.Strings(disk.Advice),
            ["editProblem"] = disk.EditProblem
        };
    }

    // Puts an empty table on a disk that has nothing, unless told to replace what it has.
    private static void Create(string image, PartitionScheme scheme, PcDriveTable drives, bool overwrite, TextWriter output, TextWriter error)
    {
        ImageEdit edit = MediaCommand.Edit(image);
        IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(edit.Bytes, edit.Extension);
        if (!overwrite && readings.Any(reading => reading.Volumes.Count != 0 || reading.Partitions is not null))
        {
            throw new IOException($"{Path.GetFileName(image)} has a volume or a partition table already. Use --overwrite to replace it.");
        }

        byte[] made = PartitionedDisk.CreateOn(edit.Bytes, edit.Extension, scheme, overwrite, drives);
        MediaCommand.Save(edit, made, error);
        List(image, json: false, output);
    }

    private static int Edit(string image, Func<PartitionedDisk, byte[]> change, TextWriter output, TextWriter error)
    {
        ImageEdit edit = MediaCommand.Edit(image);
        PartitionedDisk disk = Open(image, MediaRecognizer.Read(edit.Bytes, edit.Extension));
        MediaCommand.Save(edit, change(disk), error);
        List(image, json: false, output);
        return 0;
    }

    private static void Get(string image, int number, string file, bool overwrite, TextWriter output)
    {
        byte[] contents = Open(image, MediaCommand.Read(image)).Get(number);
        if (!overwrite && File.Exists(file))
        {
            throw new IOException($"{file} already exists. Use --overwrite to replace it.");
        }

        File.WriteAllBytes(file, contents);
        output.WriteLine($"Copied partition {number}, {PartitionSize.Text(contents.Length / PartitionedDisk.BlockSize)}, to {file}.");
    }

    private static PartitionedDisk Open(string image, IReadOnlyList<MediaReading> readings) =>
        PartitionTables.Find(readings)
            ?? throw new InvalidDataException($"{Path.GetFileName(image)} has no partition table that Retrocore reads.");

    // The length that a size gives a partition, which for the rest is as much as it can have.
    private static int Resized(PartitionedDisk disk, int number, string size) => PartitionSize.Read(size) ?? disk.Lengths(number).Most;

    private static int Number(string text, string what = "partition") =>
        int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int number)
            ? number
            : throw new ArgumentException($"'{text}' is no {what}'s number.", nameof(text));
}
