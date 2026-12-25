// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Partitions;
using Retrocore.Media.Ti99;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  Shows what a disk image holds, lists its files, copies them out and changes them, whatever computer the image is of.
/// </summary>
/// <remarks>
///  <para>
///   <c>retrocore media info image</c> says how the image reads: its format, its file systems and their room, and what of
///   it did not read. The volumes are numbered, over every way the image reads; <c>--volume</c> takes one of the numbers
///   where a command works on one, and the first is the default.
///  </para>
///  <para>
///   <c>ls image [directory]</c> lists a directory's files, and <c>get image name [output]</c> copies one out. The output
///   is a folder, the current one by default, or a new file's path. In a folder, the copy's name keeps the file's type
///   and address (<see cref="HostFile"/>). <c>get image --all folder</c> copies every file, its directories as folders;
///   a file that does not read is reported, the rest are copied, and the exit code is 1. A file that reads though
///   something is wrong with it is copied, with a warning. What is wrong with the volume, such as a directory that breaks
///   off, is reported too, and also makes the exit code 1, since files may be missing; so are sectors that the image
///   marks bad or that do not decode from its tracks, which do not.
///  </para>
///  <para>
///   <c>view image name</c> shows a file as a BASIC listing, text or hex, as its type says (<see cref="FilePreview"/>);
///   <c>--hex</c>, <c>--text</c> or <c>--code</c> shows it as that. <c>find text</c> lists the files, on images and on the images in
///   folders, whose names have the text or fit it with a <c>*</c> or <c>?</c>, and with <c>--contents</c> those that hold
///   it too (<see cref="MediaSearch"/>); the exit code is 1 when there are none.
///  </para>
///  <para>
///   <c>check image</c> lists what is wrong with a volume (<see cref="VolumeCheck"/>), with an exit code of 1 when
///   something is, and <c>repair image number</c> repairs one of those, where there is a repair, as another change.
///   <c>deleted image</c> lists the deleted files that are still whole, and <c>recover image number [name]</c> puts one of
///   them back.
///  </para>
///  <para>
///   <c>put image file [name]</c> copies a file onto the image, <c>rm</c> deletes one, <c>mv</c> renames one, and
///   <c>lock</c> and <c>unlock</c> do so, where the volume is an <see cref="IEditableVolume"/>. A file named as
///   <c>get</c> names an Apple II's copies gets back its name, type and address; <c>--type</c> and <c>--address</c> say
///   them instead. The image is written whole, once the change is made, and the one
///   it replaces is kept as its backup (<see cref="ImageWriter"/>).
///  </para>
///  <para>
///   <c>sectors image</c> lists the sectors that a disk has, whatever is on it (<see cref="RawDisk"/>), <c>read</c> shows
///   one in hex or copies it to a file, and <c>write</c> puts a file's bytes in one. A sector is <c>17/0</c>, a track and a
///   number, or <c>1/0/5</c> with the side between them, or a block's number alone. <c>format image [kind]</c> gives the
///   disk an empty file system (<see cref="ImageFormatter"/>), as another change.
///  </para>
///  <para>
///   <c>partitions image</c> lists a hard disk's partitions, and <c>partition</c>, whose usage lists its commands, edits
///   them (<see cref="MediaPartitionCommands"/>).
///  </para>
///  <para>
///   <c>--text</c> makes <c>get</c>'s copies of text and BASIC programs ones to read here, and has <c>put</c> convert such
///   a file to the image's system (<see cref="TextConversion"/>).
///  </para>
/// </remarks>
internal static class MediaCommand
{
    // The losses a format's line in the list of formats has; a conversion says them all.
    private const int MostLosses = 8;

    private const string TableRepair = "write the partition table anew";

    private const string OverwriteHint = "Use --overwrite to replace it.";

    private const string Usage = """
        Usage: retrocore media info <image> [--json]
               retrocore media ls <image> [directory] [--volume <number>] [--json]
               retrocore media get <image> <name> [output] [--text] [--volume <number>] [--overwrite]
               retrocore media get <image> --all <folder> [--text] [--volume <number>] [--overwrite]
               retrocore media view <image> <name> [--hex | --text | --code] [--volume <number>]
               retrocore media map <image> [name] [--volume <number>]
               retrocore media check <image> [--volume <number>]
               retrocore media repair <image> <number> [--volume <number>]
               retrocore media deleted <image> [--volume <number>]
               retrocore media recover <image> <number> [name] [--volume <number>]
               retrocore media compare <image> <other image> [--volume <number>]
               retrocore media find <text> <image or folder>... [--contents] [--json]
               retrocore media put <image> <file> [name] [--text] [--type <type>] [--address <address>] [--volume <number>] [--overwrite]
               retrocore media rm <image> <name> [--volume <number>]
               retrocore media mv <image> <name> <new name> [--volume <number>]
               retrocore media order <tape> <name> <place> [--volume <number>]
               retrocore media lock|unlock <image> <name> [--volume <number>]
               retrocore media mkdir <image> <directory> [--volume <number>]
               retrocore media new <image> <kind> [name] [--size <K>] [--partitions <sizes>] [--system <disk>] [--overwrite]
               retrocore media new
               retrocore media format <image> [kind] [name] [--system <disk>]
               retrocore media sectors <image> [--volume <number>]
               retrocore media read <image> <sector> [output] [--volume <number>] [--overwrite]
               retrocore media write <image> <sector> <file> [--volume <number>]
               retrocore media partitions <image> [--json]
               retrocore media partition
               retrocore media convert <image> [new image] [--format <format>] [--lossy] [--volume <number>] [--overwrite]
        """;

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>media</c>.</param>
    /// <param name="output">Where the results go.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The process exit code: 0, 1 when something failed, or 2 for arguments it does not take.</returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        try
        {
            return args is ["partitions" or "partition", ..]
                ? MediaPartitionCommands.Run(args, output, error)
                : RunFiles(args, output, error);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or NotSupportedException or UnauthorizedAccessException or ArgumentException)
        {
            error.WriteLine(Message(exception));
            return 1;
        }
    }

    private static int RunFiles(string[] args, TextWriter output, TextWriter error)
    {
        List<string> names = [];
        bool json = false;
        bool all = false;
        bool overwrite = false;
        bool hex = false;
        bool code = false;
        bool text = false;
        bool contents = false;
        int? number = null;
        string? type = null;
        long? address = null;
        int? size = null;
        string? system = null;
        string? partitions = null;
        string? format = null;
        bool lossy = false;
        for (int index = 0; index < args.Length; index++)
        {
            switch (args[index])
            {
                case "--json":
                    json = true;
                    break;
                case "--all":
                    all = true;
                    break;
                case "--overwrite":
                    overwrite = true;
                    break;
                case "--hex":
                    hex = true;
                    break;
                case "--code":
                    code = true;
                    break;
                case "--text":
                    text = true;
                    break;
                case "--contents":
                    contents = true;
                    break;
                case "--volume" when index + 1 < args.Length
                    && int.TryParse(args[index + 1], NumberStyles.None, CultureInfo.InvariantCulture, out int value):
                    number = value;
                    index++;
                    break;
                case "--type" when index + 1 < args.Length:
                    type = args[++index];
                    break;
                case "--address" when index + 1 < args.Length && Address(args[index + 1]) is { } at:
                    address = at;
                    index++;
                    break;
                case "--size" when index + 1 < args.Length
                    && int.TryParse(args[index + 1].TrimEnd('K', 'k'), NumberStyles.None, CultureInfo.InvariantCulture, out int kilobytes):
                    size = kilobytes;
                    index++;
                    break;
                case "--partitions" when index + 1 < args.Length:
                    partitions = args[++index];
                    break;
                case "--system" when index + 1 < args.Length:
                    system = args[++index];
                    break;
                case "--format" when index + 1 < args.Length:
                    format = args[++index];
                    break;
                case "--lossy":
                    lossy = true;
                    break;
                case string option when option.StartsWith("--", StringComparison.Ordinal):
                    error.WriteLine(Usage);
                    return 2;
                default:
                    names.Add(args[index]);
                    break;
            }
        }

        // Only view takes --hex and --code, only it and the copies --text, only find --contents, only put --type and --address, only new --size, only it
        // and format --system, and only convert the others.
        bool viewing = names is ["view", ..];
        if ((size is not null && names is not ["new", _, _, ..]) || (system is not null && names is not (["new", _, _, ..] or ["format", _, ..])))
        {
            error.WriteLine(Usage);
            return 2;
        }

        if (partitions is not null && names is not ["new", _, _, ..])
        {
            error.WriteLine(Usage);
            return 2;
        }

        if ((lossy || format is not null) && names is not ["convert", _, _])
        {
            error.WriteLine(Usage);
            return 2;
        }

        if ((hex && text) || (code && (hex || text)) || ((hex || code) && !viewing) || (text && names is not ["view" or "get" or "put", ..]) || (contents && names is not ["find", ..]) || ((type ?? (object?)address) is not null && names is not ["put", ..]))
        {
            error.WriteLine(Usage);
            return 2;
        }

        switch (names)
        {
            case ["view", string image, string name] when !all && !overwrite && !json:
                return View(Open(image, number), name, hex, text, code, output, error);
            case ["find", { Length: > 0 } sought, _, ..] when !all && !overwrite && number is null:
                return Search(sought, names[2..], contents, json, output);
            case ["map", string image] when !all && !overwrite && !json:
                return Map(Open(image, number), name: null, output);
            case ["map", string image, string name] when !all && !overwrite && !json:
                return Map(Open(image, number), name, output);
            case ["check", string image] when !all && !overwrite && !json:
                return Check(image, number, output);
            case ["repair", string image, string fault] when !all && !overwrite && !json:
                return Repair(image, fault, number, output, error);
            case ["deleted", string image] when !all && !overwrite && !json:
                return Deleted(Open(image, number), output);
            case ["recover", string image, string file] when !all && !overwrite && !json:
                return Recover(image, file, name: null, number, output, error);
            case ["recover", string image, string file, string name] when !all && !overwrite && !json:
                return Recover(image, file, name, number, output, error);
            case ["compare", string image, string other] when !all && !overwrite && !json:
                return Compare(image, other, number, output);
            case ["info", string image] when !all && !overwrite && number is null:
                return Info(image, json, output);
            case ["ls", string image] when !all && !overwrite:
                return List(Open(image, number), "", json, output, error);
            case ["ls", string image, string directory] when !all && !overwrite:
                return List(Open(image, number), directory, json, output, error);
            case ["get", string image, string folder] when all && !json:
                return GetAll(Open(image, number), folder, text, overwrite, output, error);
            case ["get", string image, string name] when !all && !json:
                return Get(Open(image, number), name, ".", text, overwrite, output, error);
            case ["get", string image, string name, string target] when !all && !json:
                return Get(Open(image, number), name, target, text, overwrite, output, error);
            case ["put", string image, string file] when !all && !json:
                return Put(image, number, file, name: null, new(type, address), text, overwrite, output, error);
            case ["put", string image, string file, string name] when !all && !json:
                return Put(image, number, file, name, new(type, address), text, overwrite, output, error);
            case ["rm", string image, string name] when !all && !overwrite && !json:
                Change(image, number, error, volume => volume.Delete(name = Find(volume, name).Path));
                output.WriteLine($"Deleted {Printable(name)}.");
                return 0;
            case ["mv", string image, string name, string renamed] when !all && !overwrite && !json:
                Change(image, number, error, volume => volume.Rename(name = Find(volume, name).Path, renamed = renamed.TrimEnd(' ')));
                output.WriteLine($"Renamed {Printable(name)} to {Printable(renamed)}.");
                return 0;
            case ["order", string image, string name, string place] when !all && !overwrite && !json:
                Change(image, number, error, volume => Order(volume, name = Find(volume, name).Path, place));
                output.WriteLine($"{Printable(name)} is now file {place}.");
                return 0;
            case ["mkdir", string image, string directory] when !all && !overwrite && !json:
                Change(image, number, error, volume => volume is IDirectoryVolume tree
                    ? tree.MakeDirectory(directory)
                    : throw new NotSupportedException($"A {volume.FileSystem} volume has no directories."));

                output.WriteLine($"Made the directory {Printable(directory)}.");
                return 0;
            case [("lock" or "unlock") and string action, string image, string name] when !all && !overwrite && !json:
                Change(image, number, error, volume => volume.SetLocked(name = Find(volume, name).Path, action == "lock"));
                output.WriteLine($"{(action == "lock" ? "Locked" : "Unlocked")} {Printable(name)}.");
                return 0;
            case ["new"] when !all && !overwrite && !json && number is null:
                ListKinds(output);
                return 0;
            case ["new", string image, string kind] when !all && !json && number is null:
                return New(image, kind, name: null, size, system, partitions, overwrite, output);
            case ["new", string image, string kind, string name] when !all && !json && number is null:
                return New(image, kind, name, size, system, partitions, overwrite, output);
            case ["format", string image] when !all && !overwrite && !json && number is null:
                return MediaSectorCommands.Format(image, id: null, name: null, system, output, error);
            case ["format", string image, string kind] when !all && !overwrite && !json && number is null:
                return MediaSectorCommands.Format(image, kind, name: null, system, output, error);
            case ["format", string image, string kind, string name] when !all && !overwrite && !json && number is null:
                return MediaSectorCommands.Format(image, kind, name, system, output, error);
            case ["sectors", string image] when !all && !overwrite && !json:
                return MediaSectorCommands.List(image, number, output, error);
            case ["read", string image, string sector] when !all && !overwrite && !json:
                return MediaSectorCommands.Read(image, number, sector, target: null, overwrite, output, error);
            case ["read", string image, string sector, string target] when !all && !json:
                return MediaSectorCommands.Read(image, number, sector, target, overwrite, output, error);
            case ["write", string image, string sector, string file] when !all && !overwrite && !json:
                return MediaSectorCommands.Write(image, number, sector, file, output, error);
            case ["convert", string image] when !all && !overwrite && !json:
                return ListFormats(image, number, output, error);
            case ["convert", string image, string converted] when !all && !json:
                return Convert(image, converted, format, number, lossy, overwrite, output, error);
            default:
                error.WriteLine(Usage);
                return 2;
        }
    }

    /// <summary>
    ///  Gets what a problem says, without the name of the parameter that .NET adds to an argument's.
    /// </summary>
    /// <param name="exception">The problem.</param>
    /// <returns>What it says.</returns>
    internal static string Message(Exception exception) => exception is ArgumentException { ParamName: { } parameter }
        ? exception.Message.Replace($" (Parameter '{parameter}')", "", StringComparison.Ordinal)
        : exception.Message;

    /// <summary>
    ///  Finds a kind of disk or tape by what the command line calls it.
    /// </summary>
    /// <param name="id">Its <see cref="NewImageKind.Id"/>, in any case.</param>
    /// <returns>The kind.</returns>
    /// <exception cref="ArgumentException">There is none.</exception>
    internal static NewImageKind Kind(string id)
    {
        IReadOnlyList<NewImageKind> kinds = NewImage.All;
        return kinds.FirstOrDefault(kind => string.Equals(kind.Id, id, StringComparison.OrdinalIgnoreCase))
            ?? throw new ArgumentException($"'{id}' is no kind of disk or tape. The kinds are {string.Join(", ", kinds.Select(kind => kind.Id))}.");
    }

    // The disks and tapes that new makes, with the formats of each and what else it takes.
    private static void ListKinds(TextWriter output)
    {
        int ids = NewImage.All.Max(kind => kind.Id.Length) + 2;
        int systems = NewImage.All.Max(kind => kind.System.Length) + 2;
        foreach (NewImageKind kind in NewImage.All)
        {
            string sizes = kind.Kilobytes is { } range ? $", {range.Least}K to {range.Most}K" : "";
            string takes = $"{(kind.LongestName == 0 ? "" : ", a name")}{(kind.Boots ? ", --system" : "")}";
            output.WriteLine($"{kind.Id.PadRight(ids)}{kind.System.PadRight(systems)}{string.Join(' ', kind.Extensions)}{sizes}{takes}");
        }
    }

    private static int New(
        string image,
        string id,
        string? name,
        int? size,
        string? system,
        string? partitions,
        bool overwrite,
        TextWriter output)
    {
        NewImageKind kind = Kind(id);
        if (!overwrite && File.Exists(image)) { throw new IOException($"{image} already exists. {OverwriteHint}"); }
        IReadOnlyList<int?>? sizes = partitions is null ? null : PartitionSize.ReadAll(partitions);
        NewImageFile.Write(image, kind, name, size, system, overwrite, sizes);
        bool isBlank = NewImage.Unformatted.Contains(kind);
        output.WriteLine(isBlank
            ? $"Made {image}: {kind.System}."
            : $"Made {image}, a {(system is null ? "new" : "startable")} {kind.Title}.");

        return 0;
    }

    /// <summary>
    ///  Gets how an image reads: as the volume asked for, or first, though no file system does.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="readings">The ways it reads.</param>
    /// <param name="number">The volume's number, or null.</param>
    /// <param name="error">Where what of it did not read goes.</param>
    /// <returns>The reading.</returns>
    internal static MediaReading Reading(string image, IReadOnlyList<MediaReading> readings, int? number, TextWriter error)
    {
        MediaReading reading = number is null ? readings[0] : Open(image, readings, number).Reading;
        foreach (string note in reading.Notes)
        {
            error.WriteLine($"Note: {note}");
        }

        return reading;
    }

    // The formats an image can be converted to, each with what it would lose.
    private static int ListFormats(string image, int? number, TextWriter output, TextWriter error)
    {
        byte[] bytes = KryoFluxImage.ReadFile(image);
        string extension = Path.GetExtension(image);
        MediaReading reading = Reading(image, MediaRecognizer.Read(bytes, extension), number, error);
        IReadOnlyList<ConvertedImage> images = ImageConverter.All(bytes, extension, reading);
        if (images.Count == 0) { output.WriteLine("No other format holds this image."); }
        foreach (ConvertedImage converted in images)
        {
            output.WriteLine($"{converted.Format + " ",-5}.{converted.Extension + " ",-5}{(converted.Image.IsLossless ? "keeps all the data" : "loses:")}");
            IEnumerable<string> lines = [.. converted.Image.Losses, .. converted.Image.Notes.Select(note => $"Note: {note}")];
            foreach (string line in lines.Take(MostLosses))
            {
                output.WriteLine($"             {line}");
            }

            if (lines.Skip(MostLosses).Count() is > 0 and int more)
            {
                output.WriteLine($"             and {more} more.");
            }
        }

        return 0;
    }

    private static int Convert(
        string image,
        string converted,
        string? format,
        int? number,
        bool lossy,
        bool overwrite,
        TextWriter output,
        TextWriter error)
    {
        if (!overwrite && File.Exists(converted))
        {
            throw new IOException($"{converted} already exists. {OverwriteHint}");
        }

        byte[] bytes = KryoFluxImage.ReadFile(image);
        string extension = Path.GetExtension(image);
        format ??= Path.GetExtension(converted) is { Length: > 1 } named
            ? named
            : throw new ArgumentException($"{converted} has no extension to say its format. Use --format.");

        MediaReading reading = Reading(image, MediaRecognizer.Read(bytes, extension), number, error);
        ConvertedImage made = ImageConverter.Convert(bytes, extension, reading, format);
        if (!made.Image.IsLossless)
        {
            error.WriteLine($"{made.Format} does not hold all of {image}. It loses:");
            foreach (string loss in made.Image.Losses)
            {
                error.WriteLine($"  {loss}");
            }

            if (!lossy)
            {
                error.WriteLine("Nothing is written. Use --lossy to write it anyway.");
                return 1;
            }
        }

        foreach (string note in made.Image.Notes)
        {
            error.WriteLine($"Note: {note}");
        }

        NewImageFile.Save(converted, () => made.Image.Bytes, overwrite);

        // The formats' names are said letter by letter: an MSA image, a DMK image.
        string article = "AEFHILMNORSX".Contains(made.Format[0]) ? "an" : "a";
        output.WriteLine($"Wrote {converted}, {article} {made.Format} image.");
        return 0;
    }

    // An address in decimal, or in hex after a $ or 0x.
    private static long? Address(string text)
    {
        bool hex = text.StartsWith('$') || text.StartsWith("0x", StringComparison.OrdinalIgnoreCase);
        string digits = !hex ? text : text[(text[0] == '$' ? 1 : 2)..];
        NumberStyles style = hex ? NumberStyles.AllowHexSpecifier : NumberStyles.None;
        return uint.TryParse(digits, style, CultureInfo.InvariantCulture, out uint value) ? value : null;
    }

    // A TI's name or an ADFS's for a local file, with a slash or a colon for its period. One that is too long is refused as it is, as shortened it
    // could be another file's.
    private static string ShortName(IEditableVolume volume, string name) => name.Length <= 10 ? volume.FitName(name) : name;

    // Copies a file onto a volume, by the name, type and address given, or else by those in the file's name.
    private static int Put(
        string image,
        int? number,
        string file,
        string? name,
        MediaFileOptions options,
        bool text,
        bool overwrite,
        TextWriter output,
        TextWriter error)
    {
        (string own, string? type, int? address) = HostFile.ParseName(Path.GetFileName(file));
        bool given = name is not null;
        name = (name ?? own).TrimEnd(' ');
        byte[] contents = File.ReadAllBytes(file);
        string? problem = null;
        Change(image, number, error, volume =>
        {
            if (!text && FilePreview.IsCommodore(volume.FileSystem))
            {
                (own, string? kind) = HostFile.ParseCommodoreName(Path.GetFileName(file));
                if (!given) { name = own; }
                options = options with { Type = options.Type ?? kind };
            }

            if (!text && FilePreview.IsAdam(volume.FileSystem))
            {
                (own, string? kind) = HostFile.ParseAdamName(Path.GetFileName(file));
                if (!given) { name = own; }
                options = options with { Type = options.Type ?? kind };
            }

            if (!text && FilePreview.IsTi99(volume.FileSystem))
            {
                TiFilesFile kept = TiFilesFile.FromLocal(Path.GetFileName(file), contents);
                own = ShortName(volume, kept.Name);
                if (!given) { name = own; }
                contents = kept.Contents;
                options = new(options.Type ?? kept.Type, options.Address, Locked: options.Locked || kept.IsLocked);
            }

            if (!text && (FilePreview.IsMacintosh(volume.FileSystem) || (type is null && MacBinaryFile.Read(contents)?.IsFor(volume) == true)))
            {
                MacBinaryFile kept = MacBinaryFile.FromLocal(Path.GetFileName(file), contents);
                own = kept.Name;
                if (!given) { name = own; }
                contents = kept.Contents;
                MediaFileOptions known = VolumeImport.MacintoshOptions(kept);
                options = options with
                {
                    Locked = options.Locked || known.Locked,
                    Macintosh = known.Macintosh
                };
            }

            if (!text && FilePreview.IsAcorn(volume.FileSystem) && VolumeImport.Description(file) is { } description)
            {
                (own, MediaFileOptions described) = HostFile.ParseInf(description);
                if (!given) { name = own; }
                options = new(options.Type, options.Address ?? described.Address, described.ExecutionAddress, described.Locked);
            }

            if (text)
            {
                ConvertedFile converted = TextConversion.FromLocal(volume.FileSystem, own, contents)
                    ?? throw new NotSupportedException(
                        $"{file} does not convert: it is not UTF-8 text, or has a zero or a $1A in it, or Retrocore does not convert {volume.FileSystem} text. Leave out --text.");

                own = volume.KeepsCase ? converted.Name : converted.Name.ToUpperInvariant();
                (contents, problem) = (converted.Contents, converted.Problem);
                if (FilePreview.IsTi99(volume.FileSystem)) { own = ShortName(volume, own); }
                if (!given) { name = own; }

                (type, address) = (null, null);
                options = new(options.Type ?? converted.Type, options.Address ?? converted.Address);
            }

            // A DFS file's name or a local one as the ADFS takes it, where a period would divide directories.
            if (volume.FileSystem == "Acorn ADFS")
            {
                own = ShortName(volume, own.StartsWith("$.", StringComparison.Ordinal) ? own[2..] : own).Replace('.', ':');
                if (!given) { name = own; }
            }

            // Into a directory that was named, under the file's own name. A file replaced keeps its name, whatever the case given.
            if (given && volume is IDirectoryVolume)
            {
                name = volume.Listed(name);
                if (name.TrimEnd('/').Equals($"/{volume.Name}", StringComparison.OrdinalIgnoreCase))
                {
                    name = own;
                }
                else if (Seek(volume, name.TrimEnd('/')) is { IsDirectory: true } directory)
                {
                    name = $"{directory.Path}/{own}";
                }
                else if (name.EndsWith('/'))
                {
                    name += own;
                }
            }

            MediaFile? there = Seek(volume, name);
            if (volume.HasAppleTypes)
            {
                options = options with { Type = options.Type ?? type, Address = options.Address ?? address };
            }

            if (FilePreview.IsLevel1Tape(volume.FileSystem))
            {
                options = options with { Address = options.Address ?? address };
            }

            byte[] changed = volume.Write(name, contents, options, overwrite);
            problem ??= TapeListing.LeavesOut(volume, contents);
            name = there?.Path ?? (volume is ITapeVolume ? Last(changed) : volume.Listed(name));
            return changed;
        });

        output.WriteLine($"Copied {file}, {contents.Length} bytes, to {Printable(name)}.");
        if (problem is not null) { error.WriteLine($"{file}: {problem}"); }
        return 0;

        // A tape can keep less of a new file's name, which is its last.
        string Last(byte[] tape) => MediaRecognizer.Read(tape, Path.GetExtension(image))
            .SelectMany(reading => reading.Volumes).OfType<ITapeVolume>().First().Parts[^1].Path;
    }

    /// <summary>
    ///  Changes a volume, and writes the image it gives as a save does: over the image as it was read, through a link,
    ///  and keeping the one it replaces as its backup. An image the machines would not write is left alone.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume's number, or null for the first.</param>
    /// <param name="error">Where what the save has to say goes.</param>
    /// <param name="change">Gives the image with the change.</param>
    internal static void Change(string image, int? number, TextWriter error, Func<IEditableVolume, byte[]> change)
    {
        ImageEdit edit = Edit(image);
        (IMediaVolume volume, MediaReading reading) = Open(image, MediaRecognizer.Read(edit.Bytes, Path.GetExtension(image)), number);
        if (volume is not IEditableVolume editable)
        {
            throw new NotSupportedException($"Retrocore does not change {volume.FileSystem} files in this kind of image yet ({reading.Format}).");
        }

        Save(edit, change(editable), error);
    }

    /// <summary>
    ///  Reads an image to change it.
    /// </summary>
    /// <param name="image">Its path.</param>
    /// <returns>The image.</returns>
    /// <exception cref="IOException">It may not be written.</exception>
    internal static ImageEdit Edit(string image)
    {
        ImageEdit edit = new(image, KryoFluxImage.ReadFile(image));
        edit.CheckWritable();
        return edit;
    }

    /// <summary>
    ///  Writes an image that was changed, as <see cref="Change"/> does.
    /// </summary>
    /// <param name="edit">The image as it was read.</param>
    /// <param name="changed">The image with the change.</param>
    /// <param name="error">Where what the save has to say goes.</param>
    /// <returns>Whether the change was one: an image that is as it was is not written.</returns>
    /// <exception cref="IOException">It cannot be written.</exception>
    internal static bool Save(ImageEdit edit, byte[] changed, TextWriter error)
    {
        // As when an unchanged disk is saved, nothing is written, so the backup still has the image before the last change.
        if (!edit.Apply("Change", changed)) { return false; }
        (ImageWrite written, string? note) = edit.Save();
        if (written.Outcome != "written")
        {
            throw new IOException(written.Outcome == "conflict"
                ? $"{edit.Name} changed on disk meanwhile, so it is left as it is."
                : $"{edit.Name} could not be written: it or its folder is read-only.");
        }

        if (note is not null) { error.WriteLine(note); }
        return true;
    }

    /// <summary>
    ///  Reads an image, in every way it reads.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <returns>The readings.</returns>
    internal static IReadOnlyList<MediaReading> Read(string image) =>
        MediaRecognizer.Read(KryoFluxImage.ReadFile(image), Path.GetExtension(image));

    /// <summary>
    ///  Opens a volume of an image.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume's number, or null for the first.</param>
    /// <returns>The volume, and the reading it is in.</returns>
    internal static (IMediaVolume Volume, MediaReading Reading) Open(string image, int? number) =>
        Open(image, Read(image), number);

    private static (IMediaVolume Volume, MediaReading Reading) Open(string image, IReadOnlyList<MediaReading> readings, int? number)
    {
        (IMediaVolume, MediaReading)[] volumes = [.. readings.SelectMany(reading => reading.Volumes.Select(volume => (volume, reading)))];
        if (volumes.Length == 0)
        {
            string notes = string.Concat(readings.SelectMany(reading => reading.Notes).Select(note => $" {note}"));
            throw new InvalidDataException($"{Path.GetFileName(image)} holds no file system that Retrocore reads.{notes}");
        }

        return number is null or >= 1 && (number ?? 1) <= volumes.Length
            ? volumes[(number ?? 1) - 1]
            : throw new InvalidDataException($"{Path.GetFileName(image)} has volumes 1 to {volumes.Length}, not {number}.");
    }

    /// <summary>
    ///  Describes an image: its format, and its volumes.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="json">Whether to do so as JSON.</param>
    /// <param name="output">Where the description goes.</param>
    /// <returns>The exit code.</returns>
    internal static int Info(string image, bool json, TextWriter output)
    {
        IReadOnlyList<MediaReading> readings = Read(image);
        int number = 0;
        JsonArray entries = [];
        for (int index = 0; index < readings.Count; index++)
        {
            MediaReading reading = readings[index];
            JsonArray volumes = [];
            if (!json) { output.WriteLine($"{(index == 0 ? "" : "Or ")}{reading.Format}"); }
            foreach (IMediaVolume volume in reading.Volumes)
            {
                number++;
                if (json)
                {
                    volumes.Add((JsonNode)Json(volume, number));
                    continue;
                }

                output.WriteLine($"  Volume {number}: {Describe(volume)}");
                foreach (string problem in volume.Problems) { output.WriteLine($"    {problem}"); }
            }

            if (json)
            {
                entries.Add((JsonNode)new JsonObject
                {
                    ["format"] = reading.Format,
                    ["volumes"] = volumes,
                    ["notes"] = Strings(reading.Notes)
                });

                continue;
            }

            if (reading.Volumes.Count == 0) { output.WriteLine("  No file system that Retrocore reads."); }
            foreach (string note in reading.Notes) { output.WriteLine($"  {note}"); }
        }

        if (json) { output.WriteLine(entries.ToJsonString()); }
        return 0;
    }

    // What is wrong with the volume, or did not read in its image, which a file's own problem does not say.
    private static void Warn(IMediaVolume volume, MediaReading reading, TextWriter writer)
    {
        foreach (string problem in volume.Problems.Concat(reading.Notes)) { writer.WriteLine(problem); }
    }

    private static int List(
        (IMediaVolume Volume, MediaReading Reading) source,
        string directory,
        bool json,
        TextWriter output,
        TextWriter error)
    {
        (IMediaVolume volume, MediaReading reading) = source;
        IReadOnlyList<MediaFile> files = volume.List(directory);
        if (json)
        {
            output.WriteLine(new JsonArray([.. files.Select(file => (JsonNode)Json(file))]).ToJsonString());
            Warn(volume, reading, error);
            return 0;
        }

        output.WriteLine(Describe(volume));
        string unit = volume.Space?.Unit ?? "units";
        int type = Math.Max(4, files.Select(file => file.Type.Length).DefaultIfEmpty().Max());

        // A Macintosh file has no address, and a second fork, as some of GS/OS's have too.
        bool forks = volume.FileSystem is "MFS" or "HFS";
        output.WriteLine($"  {"type".PadRight(type)}  {unit,8}  {"bytes",9}  {(forks ? "resources" : "address"),9}  name");
        foreach (MediaFile file in files)
        {
            // An Acorn address has a processor's bits past the first 16; the Apple's and Commodore's have none.
            string address = file.Address is not { } at ? "" : at > 0xFFFF ? $"${at:X8}" : $"${at:X4}";
            string second = forks ? $"{file.ResourceLength}" : address;
            string locked = file.Locked ? "*" : " ";
            string problem = file.Problem is null ? "" : $"  ({file.Problem})";
            string hidden = file.Hidden ? "  (hidden)" : "";
            if (!forks && file.ResourceLength is not null)
            {
                hidden = $"  (and a resource fork of {file.ResourceLength} bytes){hidden}";
            }

            output.WriteLine($"{locked} {file.Type.PadRight(type)}  {file.Sectors,8}  {file.Length,9}  {second,9}  {Printable(file.Path)}{hidden}{problem}");
        }

        Warn(volume, reading, output);
        return 0;
    }

    private static int Get(
        (IMediaVolume Volume, MediaReading Reading) source,
        string name,
        string target,
        bool text,
        bool overwrite,
        TextWriter output,
        TextWriter error)
    {
        (IMediaVolume volume, MediaReading reading) = source;
        HostFile file = text ? TextConversion.Readable(volume, Find(volume, name)) : volume.Export(name);
        string path = Directory.Exists(target) || Path.EndsInDirectorySeparator(target) ? Path.Join(target, file.Name) : target;
        if (!overwrite && VolumeCopy.Taken(path, file) is { } there)
        {
            throw new IOException($"{there} already exists.{(File.Exists(there) ? $" {OverwriteHint}" : "")}");
        }

        VolumeCopy.Write(file, path, overwrite);
        output.WriteLine($"Copied {Printable(name)}, {file.Contents.Length} bytes, to {path}.");
        if (file.Problem is not null) { error.WriteLine($"{Printable(name)}: {file.Problem}"); }
        Warn(volume, reading, error);
        return 0;
    }

    private static int GetAll(
        (IMediaVolume Volume, MediaReading Reading) source,
        string folder,
        bool text,
        bool overwrite,
        TextWriter output,
        TextWriter error)
    {
        (IMediaVolume volume, MediaReading reading) = source;
        VolumeCopy copy = new(volume, overwrite ? NameTaken.Replace : NameTaken.Refuse) { Readable = text };
        copy.Directory("", folder);
        foreach (VolumeCopyProblem problem in copy.Problems)
        {
            string what = problem.Copied ? "copied, but something is wrong with it. " : "";
            string hint = problem.Taken ? $" {OverwriteHint}" : "";
            error.WriteLine($"{Printable(problem.Path)}: {what}{problem.Problem}{hint}");
        }

        int copied = copy.Copies.Count;
        int failed = copy.Problems.Count(problem => !problem.Copied);
        output.WriteLine($"Copied {copied} files to {folder}{(failed == 0 ? "." : $"; {failed} failed.")}");
        Warn(volume, reading, error);
        return failed == 0 && volume.Problems.Count == 0 ? 0 : 1;
    }

    // Shows a file: as what its type says, or as its bytes, text or instructions when asked.
    private static int View(
        (IMediaVolume Volume, MediaReading Reading) source,
        string name,
        bool hex,
        bool text,
        bool code,
        TextWriter output,
        TextWriter error)
    {
        (IMediaVolume volume, MediaReading reading) = source;
        MediaFile file = Find(volume, name);
        byte[] contents = volume.Read(file.Path);
        string shown = (hex, text, code) switch
        {
            (true, _, _) => FilePreview.Bytes(volume.FileSystem, file, contents).Text,
            (_, _, true) => CodeListing.Of(volume.FileSystem, file, contents).Text,
            (_, true, _) => FilePreview.AsText(volume.FileSystem, file, contents),
            _ => FilePreview.Of(volume.FileSystem, file, contents).Text
        };

        output.Write(Terminated(shown));
        if (file.Problem is not null) { error.WriteLine($"{Printable(name)}: {file.Problem}"); }
        Warn(volume, reading, error);
        return 0;
    }

    // Puts a tape's file in a place, counted from 1.
    private static byte[] Order(IMediaVolume volume, string path, string place)
    {
        if (volume is not ITapeVolume tape)
        {
            throw new NotSupportedException($"A {volume.FileSystem} volume's files have no order to change.");
        }

        int most = tape.Parts.Count;
        return int.TryParse(place, NumberStyles.None, CultureInfo.InvariantCulture, out int to) && to >= 1 && to <= most
            ? tape.Move(path, to - 1)
            : throw new ArgumentException($"'{place}' is no place on the tape, which has files 1 to {most}.");
    }

    // Lists what is wrong with a volume, numbered for the repair of each.
    private static int Check(string image, int? number, TextWriter output)
    {
        IReadOnlyList<MediaReading> readings = Read(image);
        (IMediaVolume? volume, MediaReading reading) = OfTable(readings, number) is { } table ? (null, table) : Open(image, readings, number);
        output.WriteLine(volume is null ? $"{reading.Format}, no volume" : Describe(volume));

        // The disk's partition table has faults too, which are numbered after the volume's.
        List<VolumeFault> faults = volume is null ? [] : [.. VolumeCheck.Check(volume)];
        int own = faults.Count;
        faults.AddRange((reading.Partitions?.Damage ?? []).Select(text => new VolumeFault(text)));
        faults.AddRange((reading.Partitions?.Faults ?? []).Select(text => new VolumeFault(text)));
        for (int index = 0; index < faults.Count; index++)
        {
            output.WriteLine($"{index + 1}. {Printable(faults[index].Text)}");
            if (faults[index].Repair is { } repair)
            {
                output.WriteLine($"   Repair {index + 1}: {Printable(repair.Name)}");
            }
            else if (index >= own && reading.Partitions is { EditProblem: null })
            {
                output.WriteLine($"   Repair {index + 1}: {TableRepair}");
            }
        }

        foreach (string note in reading.Notes.Except(reading.Partitions?.Damage ?? [])) { output.WriteLine(note); }
        if (faults.Count == 0)
        {
            output.WriteLine(volume switch
            {
                null => "The partition table has no fault.",
                ISectorVolume => "Every file reads, and each sector has one use.",
                _ => $"Every file reads. Retrocore has no map of this {volume.FileSystem} volume, so its sectors are not checked."
            });
        }

        return faults.Count == 0 ? 0 : 1;
    }

    private static int Compare(string image, string other, int? number, TextWriter output)
    {
        (IMediaVolume first, _) = Open(image, number);
        (IMediaVolume second, _) = Open(other, number);
        return Compare((image, first), (other, second), output);
    }

    /// <summary>
    ///  Lists what differs between two volumes.
    /// </summary>
    /// <param name="one">The first's image and volume.</param>
    /// <param name="two">The second's.</param>
    /// <param name="output">Where the list goes.</param>
    /// <returns>The exit code, 1 when anything differs.</returns>
    internal static int Compare((string Image, IMediaVolume Volume) one, (string Image, IMediaVolume Volume) two, TextWriter output)
    {
        (IMediaVolume first, IMediaVolume second) = (one.Volume, two.Volume);
        (string from, string to) = (Path.GetFileName(one.Image), Path.GetFileName(two.Image));
        if (from == to) { (from, to) = (one.Image, two.Image); }
        output.WriteLine($"First:  {from}, {Describe(first)}");
        output.WriteLine($"Second: {to}, {Describe(second)}");
        VolumeComparison comparison = VolumeComparison.Compare(first, second);
        foreach (FileDifference file in comparison.Files)
        {
            string kind = file.Kind switch
            {
                FileDifferenceKind.OnlyFirst => "only first",
                FileDifferenceKind.OnlySecond => "only second",
                FileDifferenceKind.Renamed => "renamed",
                _ => "changed"
            };

            output.WriteLine($"{kind,-13}{Printable(file.Path)}  {Printable(file.Text)}");
        }

        foreach (string text in comparison.Rest) { output.WriteLine(Printable(text)); }
        output.WriteLine(Printable(comparison.Summary));
        return comparison.IsSame ? 0 : 1;
    }

    // The reading of a disk that has a partition table and no volume, when none is asked for.
    private static MediaReading? OfTable(IReadOnlyList<MediaReading> readings, int? number) =>
        number is null && readings.All(reading => reading.Volumes.Count == 0)
            ? readings.FirstOrDefault(reading => reading.Partitions is not null)
            : null;

    // Repairs what check numbered, and checks again, as what is left has other numbers.
    private static int Repair(string image, string fault, int? number, TextWriter output, TextWriter error)
    {
        string name = "";
        IReadOnlyList<MediaReading> readings = Read(image);
        if (OfTable(readings, number)?.Partitions is { } table)
        {
            int count = table.Damage.Count + table.Faults.Count;
            CheckFault(fault, count);
            Save(Edit(image), table.Repair(), error);
            output.WriteLine($"Repaired: {TableRepair}.");
            return Repaired();
        }

        PartitionedDisk? disk = Open(image, readings, number).Reading.Partitions;
        Change(image, number, error, volume =>
        {
            IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(volume);
            int all = faults.Count + (disk is null ? 0 : disk.Damage.Count + disk.Faults.Count);
            int which = CheckFault(fault, all);

            // The partition table's are after the volume's.
            if (which > faults.Count && disk is not null)
            {
                name = TableRepair;
                return disk.Repair();
            }

            VolumeRepair repair = faults[which - 1].Repair ?? throw new NotSupportedException($"Retrocore has no repair for this. {faults[which - 1].Text}");
            name = repair.Name;
            return repair.Apply(volume);
        });

        output.WriteLine($"Repaired: {Printable(name)}.");
        return Repaired();

        int Repaired()
        {
            _ = Check(image, number, output);
            return 0;
        }
    }

    private static int CheckFault(string fault, int all) =>
        int.TryParse(fault, NumberStyles.None, CultureInfo.InvariantCulture, out int which) && which >= 1 && which <= all
            ? which
            : throw new ArgumentException($"'{fault}' is none of the {all} faults that check lists.");

    // Lists the deleted files that can be recovered, numbered for that.
    private static int Deleted((IMediaVolume Volume, MediaReading Reading) source, TextWriter output)
    {
        IReadOnlyList<DeletedFile> files = Recoverable(source.Volume).Deleted();
        output.WriteLine(Describe(source.Volume));
        for (int index = 0; index < files.Count; index++)
        {
            DeletedFile file = files[index];
            string length = file.Length is { } bytes ? $", {bytes:N0} bytes" : "";
            output.WriteLine($"{index + 1}. {Printable(file.Path)}  {(file.Type.Length == 0 ? "" : $"{Printable(file.Type)}, ")}{file.Sectors:N0} {((ISectorVolume)source.Volume).Map().Unit}{(file.Sectors == 1 ? "" : "s")}{length}");
            if (file.Doubt is { } doubt) { output.WriteLine($"   {doubt}"); }
        }

        if (files.Count == 0) { output.WriteLine("No deleted file is still whole."); }
        foreach (string note in source.Reading.Notes) { output.WriteLine(note); }
        return 0;
    }

    // Puts back a file that deleted numbered.
    private static int Recover(string image, string file, string? name, int? number, TextWriter output, TextWriter error)
    {
        string recovered = "";
        string? doubt = null;
        Change(image, number, error, volume =>
        {
            IRecoverableVolume recoverable = Recoverable(volume);
            IReadOnlyList<DeletedFile> files = recoverable.Deleted();
            if (!int.TryParse(file, NumberStyles.None, CultureInfo.InvariantCulture, out int which) || which < 1 || which > files.Count)
            {
                throw new ArgumentException($"'{file}' is none of the {files.Count} files that deleted lists.");
            }

            DeletedFile found = files[which - 1];
            doubt = found.Doubt;
            string directory = volume is IDirectoryVolume ? found.Path[..(found.Path.LastIndexOf('/') + 1)] : "";
            recovered = $"{directory}{name ?? found.Name}";
            return recoverable.Recover(found, name);
        });

        output.WriteLine($"Recovered: {Printable(recovered)}.");
        if (doubt is not null) { output.WriteLine(doubt); }
        return 0;
    }

    /// <summary>
    ///  Gets a volume that its deleted files can be found on.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>The same volume.</returns>
    /// <exception cref="NotSupportedException">It is not one.</exception>
    internal static IRecoverableVolume Recoverable(IMediaVolume volume) => volume as IRecoverableVolume
        ?? throw new NotSupportedException($"Retrocore does not find the deleted files of this {volume.FileSystem} volume.");

    /// <summary>
    ///  Shows a volume's sectors, a letter for each, and what is wrong with them.
    /// </summary>
    /// <param name="source">The volume, and the reading of the image that has it.</param>
    /// <param name="name">A file whose sectors are to have a letter of their own, or null.</param>
    /// <param name="output">Where the map goes.</param>
    /// <returns>The exit code.</returns>
    /// <exception cref="NotSupportedException">There is no map of the volume.</exception>
    internal static int Map((IMediaVolume Volume, MediaReading Reading) source, string? name, TextWriter output)
    {
        (IMediaVolume volume, MediaReading reading) = source;
        if (volume is ITapeVolume tape)
        {
            if (name is not null)
            {
                throw new NotSupportedException("A tape's map has all of its files.");
            }

            output.WriteLine(Describe(volume));
            foreach (string line in TapeListing.Lines(tape)) { output.WriteLine(line); }
            Warn(volume, reading, output);
            return 0;
        }

        if (volume is not ISectorVolume sectors)
        {
            throw new NotSupportedException($"Retrocore has no map of this {volume.FileSystem} volume yet.");
        }

        string? path = name is null ? null : Find(volume, name).Path;
        SectorMap map = sectors.Map();

        // Find lists a directory by the name typed, so a file's path can have it in another case than the map does.
        bool exact = path is not null && map.Sectors.Any(use => use.Files.Contains(path));
        StringComparison comparison = exact ? StringComparison.Ordinal : StringComparison.OrdinalIgnoreCase;
        output.WriteLine(Describe(volume));
        output.WriteLine($"Each letter is a {map.Unit}: # a file's or subdirectory's, . free, D the directory's, S the system's, ? in use by no file, - outside the volume, ! a problem{(path is null ? "" : $", and @ {Printable(path)}'s")}");
        int digits = $"{map.Sectors.Count}".Length;
        for (int track = 0; track < map.Tracks; track++)
        {
            output.Write($"{(map.HasTracks ? track + map.FirstTrack : map.IndexOf(track, 0) + map.First)}  ".PadLeft(digits + 2));
            for (int place = 0; map.IndexOf(track, place) is >= 0 and int index; place++)
            {
                output.Write(Letter(map.Sectors[index]));
            }

            output.WriteLine();
        }

        for (int index = 0; index < map.Sectors.Count; index++)
        {
            if (map.Sectors[index] is { Problem: { } problem } use)
            {
                string files = string.Join(", ", use.Files.Select(Printable));
                output.WriteLine($"{map.NameOf(index)}: {problem} ({files})");
            }
        }

        Warn(volume, reading, output);
        return 0;

        char Letter(SectorUse use)
        {
            if (use.Problem is not null) { return '!'; }
            if (use.Files.Count != 0) { return use.Files[0].Equals(path, comparison) ? '@' : '#'; }
            return use.Kind switch
            {
                SectorKind.Free => '.',
                SectorKind.Used => '?',
                SectorKind.Directory => 'D',
                SectorKind.System => 'S',
                _ => '-'
            };
        }
    }

    private static string Terminated(string text) => text.Length == 0 || text[^1] == '\n' ? text : $"{text}\n";

    /// <summary>
    ///  Finds a file, in any case when none has the name as it is.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="path">The file's path.</param>
    /// <returns>The file.</returns>
    internal static MediaFile Find(IMediaVolume volume, string path) => Seek(volume, path)
        ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);

    /// <summary>
    ///  Finds a file as <see cref="Find"/> does, or none.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="path">The file's path.</param>
    /// <returns>The file, or null when there is none.</returns>
    internal static MediaFile? Seek(IMediaVolume volume, string path)
    {
        // A ProDOS path can start with the volume's name, which alone is the volume directory and no file.
        if (volume.FileSystem is "ProDOS" or "SOS" && path is ['/', ..])
        {
            string root = $"/{volume.Name}/";
            if ($"{path}/".Equals(root, StringComparison.OrdinalIgnoreCase)) { return null; }
            path = path.StartsWith(root, StringComparison.OrdinalIgnoreCase) ? path[root.Length..] : path[1..];
        }

        int slash = path.LastIndexOf('/');
        MediaFile? InDirectory(string directory)
        {
            IReadOnlyList<MediaFile> files;
            try
            {
                files = volume.List(directory);
            }
            catch (FileNotFoundException)
            {
                return null;
            }

            return files.FirstOrDefault(file => file.Path == path)
                ?? files.FirstOrDefault(file => string.Equals(file.Path, path, StringComparison.OrdinalIgnoreCase));
        }

        // A slash can be in a name, as in LDOS's BASIC/CMD, as well as between directories.
        return InDirectory("")
            ?? (slash > 0 ? InDirectory(path[..slash]) : null)
            ?? (volume.Listed(path) is { } listed && listed != path ? Seek(volume, listed) : null);
    }

    private static int Search(string text, IReadOnlyList<string> places, bool contents, bool json, TextWriter output)
    {
        foreach (string place in places)
        {
            if (!Path.Exists(place)) { throw new FileNotFoundException($"{place} is not there.", place); }
        }

        JsonArray entries = [];
        int found = 0;
        foreach (MediaMatch match in MediaSearch.Find(text, places, contents))
        {
            found++;
            if (json)
            {
                JsonObject entry = Json(match.File);
                entry["image"] = match.Image;
                entry["volume"] = match.Volume;
                entry["fileSystem"] = match.FileSystem;
                if (match.Line is not null) { entry["line"] = match.Line; }
                entries.Add((JsonNode)entry);
                continue;
            }

            string volume = match.Volume == 1 ? "" : $" volume {match.Volume}";
            string line = match.Line is null ? "" : $"  {Printable(match.Line.Trim())}";
            output.WriteLine($"{match.Image}{volume}: {Printable(match.File.Path)}{line}");
        }

        if (json) { output.WriteLine(entries.ToJsonString()); }
        return found == 0 ? 1 : 0;
    }

    /// <summary>
    ///  Describes a volume in a line.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>Its file system, name and room.</returns>
    internal static string Describe(IMediaVolume volume)
    {
        string name = volume.Name.Length == 0 ? "" : $" \"{Printable(volume.Name)}\"";
        string space = volume.Space is { } room ? $", {room.Free} of {room.Total} {room.Unit} free" : "";
        return $"{volume.FileSystem}{name}{space}";
    }

    /// <summary>
    ///  Makes a name one with nothing in it that would move the terminal's cursor.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name, a period for each control character.</returns>
    internal static string Printable(string name) => string.Concat(name.Select(character => char.IsControl(character) ? '.' : character));

    /// <summary>
    ///  Gives a volume as JSON, for the command and the editor.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="number">Its number in the image, from 1.</param>
    /// <returns>Its number, file system, name, problems and room.</returns>
    internal static JsonObject Json(IMediaVolume volume, int number)
    {
        JsonObject entry = new()
        {
            ["number"] = number,
            ["fileSystem"] = volume.FileSystem,
            ["name"] = volume.Name,
            ["problems"] = Strings(volume.Problems)
        };

        if (volume.Space is { } space)
        {
            entry["free"] = space.Free;
            entry["total"] = space.Total;
            entry["unit"] = space.Unit;
            entry["unitBytes"] = space.UnitBytes;
        }

        return entry;
    }

    /// <summary>
    ///  Gives a file as JSON, for the command and the editor.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Its name, path, type and flags, and what else its file system keeps of it.</returns>
    internal static JsonObject Json(MediaFile file)
    {
        JsonObject entry = new()
        {
            ["name"] = file.Name,
            ["path"] = file.Path,
            ["type"] = file.Type,
            ["directory"] = file.IsDirectory,
            ["locked"] = file.Locked,
            ["hidden"] = file.Hidden
        };

        if (file.TypeCode is { } code) { entry["typeCode"] = code; }
        if (file.Length is { } length) { entry["length"] = length; }
        if (file.Sectors is { } sectors) { entry["sectors"] = sectors; }
        if (file.ResourceLength is { } resources) { entry["resourceLength"] = resources; }
        if (file.Address is { } address) { entry["address"] = address; }
        if (file.ExecutionAddress is { } execution) { entry["executionAddress"] = execution; }
        if (file.Modified is { } modified)
        {
            entry["modified"] = modified.ToString("s", CultureInfo.InvariantCulture);
        }

        if (file.Problem is { } problem) { entry["problem"] = problem; }
        return entry;
    }

    /// <summary>
    ///  Gives strings as a JSON array.
    /// </summary>
    /// <param name="values">The strings.</param>
    /// <returns>The array.</returns>
    internal static JsonArray Strings(IReadOnlyList<string> values) => [.. values.Select(value => (JsonNode)JsonValue.Create(value))];
}
