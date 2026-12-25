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
///   the other changes do, and lists the partitions again, as their numbers and an Atari's drive letters can change.
///  </para>
///  <para>
///   A size is in K, or in MB with an <c>M</c> after it, or in blocks of 512 bytes with a <c>B</c>, or <c>rest</c> for all
///   of the longest free run. A place is a block's number.
///  </para>
/// </remarks>
internal static class MediaPartitionCommands
{
    private const string Rest = "rest";

    private const string Usage = """
        Usage: retrocore media partitions <image> [--json]
               retrocore media partition create <image> apple|atari [--overwrite]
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
            case ["partition", "create", string image, ("apple" or "atari") and string scheme]:
                Create(image, scheme == "apple" ? PartitionScheme.Apple : PartitionScheme.Atari, overwrite, output, error);
                return 0;
            case ["partition", "add", string image, string size]:
                return Edit(image, disk => disk.Add(Size(size), start: at, formatted: !unformatted), output, error);
            case ["partition", "add", string image, string size, string kind]:
                return Edit(image, disk => disk.Add(Size(size), kind, start: at, formatted: !unformatted), output, error);
            case ["partition", "add", string image, string size, string kind, string name]:
                return Edit(image, disk => disk.Add(Size(size), kind, name, at, !unformatted), output, error);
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
                return Edit(image, disk => disk.Put(Number(number), File.ReadAllBytes(file)), output, error);
            case ["partition", "disk-size", string image, string size]:
                return Edit(image, disk => disk.SetSize(Size(size) ?? disk.Blocks), output, error);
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

        string table = disk.Scheme switch
        {
            PartitionScheme.Apple => "Apple partition map",
            PartitionScheme.AppleOld => "Apple partition map, older form",
            _ => "Atari hard disk"
        };

        output.WriteLine($"{table}, {disk.Blocks:N0} blocks, {Text(disk.Blocks)}");
        int type = Math.Max(4, disk.Partitions.Select(partition => partition.Type.Length).DefaultIfEmpty().Max());
        output.WriteLine($"  {"#",3}  {"type".PadRight(type)}  {"start",10}  {"blocks",10}  {"size",10}  contents");
        IEnumerable<(BlockRun Blocks, Partition? Partition)> rows =
        [
            .. disk.Partitions.Select(partition => (partition.Blocks, (Partition?)partition)),
            .. disk.Free.Select(run => (run, (Partition?)null))
        ];

        foreach ((BlockRun blocks, Partition? partition) in rows.OrderBy(row => row.Blocks.Start))
        {
            string row = $"{blocks.Start,10}  {blocks.Length,10}  {Text(blocks.Length),10}";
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
    private static void Create(string image, PartitionScheme scheme, bool overwrite, TextWriter output, TextWriter error)
    {
        ImageEdit edit = MediaCommand.Edit(image);
        IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(edit.Bytes, edit.Extension);
        if (!overwrite && readings.Any(reading => reading.Volumes.Count != 0 || reading.Partitions is not null))
        {
            throw new IOException($"{Path.GetFileName(image)} has a volume or a partition table already. Use --overwrite to replace it.");
        }

        byte[] made = PartitionedDisk.CreateOn(edit.Bytes, edit.Extension, scheme, overwrite);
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
        output.WriteLine($"Copied partition {number}, {Text(contents.Length / PartitionedDisk.BlockSize)}, to {file}.");
    }

    private static PartitionedDisk Open(string image, IReadOnlyList<MediaReading> readings) =>
        readings.Select(reading => reading.Partitions).FirstOrDefault(disk => disk is not null)
            ?? throw new InvalidDataException($"{Path.GetFileName(image)} has no partition table that Retrocore reads.");

    // The length that a size gives a partition, which for the rest is as much as it can have.
    private static int Resized(PartitionedDisk disk, int number, string size) => Size(size) ?? disk.Lengths(number).Most;

    // A size in blocks, or null for the rest.
    private static int? Size(string size)
    {
        if (size.Equals(Rest, StringComparison.OrdinalIgnoreCase)) { return null; }
        (string digits, long unit) = char.ToUpperInvariant(size.LastOrDefault()) switch
        {
            'M' => (size[..^1], 2048),
            'K' => (size[..^1], 2),
            'B' => (size[..^1], 1),
            _ => (size, 2)
        };

        return int.TryParse(digits, NumberStyles.None, CultureInfo.InvariantCulture, out int value) && value > 0 && value * unit <= int.MaxValue
            ? (int)(value * unit)
            : throw new ArgumentException($"'{size}' is no size: it is a number of K, or of MB with an M after it, or of blocks with a B, or {Rest}.", nameof(size));
    }

    private static int Number(string text, string what = "partition") =>
        int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int number)
            ? number
            : throw new ArgumentException($"'{text}' is no {what}'s number.", nameof(text));

    private static string Text(int blocks) => blocks % 2048 == 0
        ? $"{blocks / 2048:N0} MB"
        : blocks % 2 == 0 ? $"{blocks / 2:N0}K" : $"{blocks / 2:N0}.5K";
}
