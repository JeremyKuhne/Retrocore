// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug.Language;

// What is done with a whole disk: its map, faults, deleted files and sectors, formatting it, and other formats of it.
internal sealed partial class MediaImages
{
    // What a request shows of a disk's sector, whose address is in place of a file's path.
    private const string Sector = "sector";

    /// <summary>
    ///  Tells of a volume or disk in text, as the command line does: <c>retrocore/media/report</c>, with the image's
    ///  <c>path</c>, the <c>volume</c>'s number, and as <c>report</c> its <c>map</c>, with a <c>file</c>'s path or not,
    ///  its <c>sectors</c>, or to <c>compare</c> it with the <c>volume</c> of the image at <c>path</c> in <c>other</c>.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The <c>text</c>.</returns>
    /// <exception cref="ArgumentException">There is no such volume or report.</exception>
    /// <exception cref="NotSupportedException">There is no map of the volume.</exception>
    internal JsonObject Report(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        using StringWriter text = new() { NewLine = "\n" };
        switch (parameters.String("report"))
        {
            case "map":
                _ = MediaCommand.Map(Source(image, parameters), parameters.String("file"), text);
                break;
            case "sectors":
                _ = MediaSectorCommands.List(Disk(image, parameters), text);
                break;
            case "compare" when parameters["other"] is JsonObject two:
                OpenMediaImage other = Image(two);
                _ = MediaCommand.Compare((image.Path, Volume(image, parameters)), (other.Path, Volume(other, two)), text);
                break;
            default:
                throw new ArgumentException("There is no such report.");
        }

        return new() { ["text"] = text.ToString() };
    }

    /// <summary>
    ///  Lists what is wrong with a volume: <c>retrocore/media/faults</c>, with the image's <c>path</c> and the
    ///  <c>volume</c>'s number.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The <c>faults</c>, each with its <c>text</c>, and as <c>repair</c> what would mend it, if anything.
    /// </returns>
    /// <exception cref="ArgumentException">There is no such volume.</exception>
    internal JsonObject Faults(JsonObject parameters)
    {
        JsonArray faults = [];
        foreach (VolumeFault fault in VolumeCheck.Check(Volume(Image(parameters), parameters)))
        {
            JsonObject each = new() { ["text"] = fault.Text };
            if (fault.Repair is { } repair) { each["repair"] = repair.Name; }
            faults.Add((JsonNode)each);
        }

        return new() { ["faults"] = faults };
    }

    /// <summary>
    ///  Lists the deleted files that can be recovered: <c>retrocore/media/deleted</c>, with the image's <c>path</c> and the
    ///  <c>volume</c>'s number.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The <c>files</c>, each with its <c>path</c>, <c>name</c> to be, <c>type</c>, <c>length</c> if known, <c>place</c>
    ///  in the directory, and the <c>doubt</c> there is of its contents.
    /// </returns>
    /// <exception cref="ArgumentException">There is no such volume.</exception>
    /// <exception cref="NotSupportedException">The volume's deleted files are not found.</exception>
    internal JsonObject Deleted(JsonObject parameters)
    {
        JsonArray files = [];
        foreach (DeletedFile file in MediaCommand.Recoverable(Volume(Image(parameters), parameters)).Deleted())
        {
            JsonObject each = new()
            {
                ["path"] = file.Path,
                ["name"] = file.Name,
                ["type"] = file.Type,
                ["place"] = file.Place,
                ["sectors"] = file.Sectors
            };

            if (file.Length is { } length) { each["length"] = length; }
            if (file.Doubt is { } doubt) { each["doubt"] = doubt; }
            files.Add((JsonNode)each);
        }

        return new() { ["files"] = files };
    }

    /// <summary>
    ///  Lists the formats an image can be converted to: <c>retrocore/media/formats</c>, with its <c>path</c> and the
    ///  <c>volume</c>'s number.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The <c>formats</c>, each with its <c>name</c> and <c>extension</c>, the <c>losses</c> of the disk's that it does not
    ///  hold, and <c>notes</c>.
    /// </returns>
    /// <exception cref="ArgumentException">There is no such volume.</exception>
    internal JsonObject Formats(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        JsonArray formats = [];
        MediaReading reading = Reading(image, parameters);
        foreach (ConvertedImage made in ImageConverter.All(image.Bytes, Path.GetExtension(image.Path), reading))
        {
            formats.Add((JsonNode)new JsonObject
            {
                ["name"] = made.Format,
                ["extension"] = $".{made.Extension.TrimStart('.')}",
                ["losses"] = MediaCommand.Strings(made.Image.Losses),
                ["notes"] = MediaCommand.Strings(made.Image.Notes)
            });
        }

        return new() { ["formats"] = formats };
    }

    /// <summary>
    ///  Writes an image, with its changes, as another in another format: <c>retrocore/media/convert</c>, with its
    ///  <c>path</c>, the <c>volume</c>'s number, the <c>format</c>'s name, or extension, and the <c>target</c>, which is
    ///  replaced, as the person chose its name.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The <c>losses</c>, which the person agreed to.</returns>
    /// <exception cref="ArgumentException">There is no such volume or format, or no target.</exception>
    /// <exception cref="IOException">
    ///  The target could not be written, or is an image with changes that are not saved.
    /// </exception>
    internal JsonObject ConvertTo(JsonObject parameters)
    {
        string target = parameters.FullPath("target") ?? throw new ArgumentException("No file is given to convert to.");
        string format = parameters.String("format") ?? throw new ArgumentException("No format is given.");
        OpenMediaImage image = Image(parameters);
        if (string.Equals(image.Path, target, LaunchMedia.PathComparison))
        {
            throw new IOException("An image is converted to another file than its own.");
        }

        MediaReading reading = Reading(image, parameters);
        ConvertedImage made = ImageConverter.Convert(image.Bytes, Path.GetExtension(image.Path), reading, format);
        lock (_lock)
        {
            Replaced(target);
            NewImageFile.Save(target, () => made.Image.Bytes, overwrite: true);
            Forget(target);
        }

        return new() { ["losses"] = MediaCommand.Strings(made.Image.Losses) };
    }

    /// <summary>
    ///  Lists the kinds of disk that an image can be formatted as: <c>retrocore/media/formatKinds</c>, with its
    ///  <c>path</c>.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The <c>kinds</c>, as <see cref="Kinds"/> gives them.</returns>
    internal JsonObject FormatKinds(JsonObject parameters)
    {
        OpenMediaImage image = Image(parameters);
        return new()
        {
            ["kinds"] = new JsonArray([.. ImageFormatter.Kinds(image.Bytes, Path.GetExtension(image.Path)).Select(Json)])
        };
    }

    /// <summary>
    ///  Changes a disk with what is not a file's: <c>retrocore/media/tool</c>, with the image's <c>path</c>, the
    ///  <c>volume</c>'s number and the <c>action</c>: <c>repair</c> a <c>fault</c> by the text and <c>repair</c> that
    ///  <see cref="Faults"/> gave; <c>recover</c> <c>files</c>, each by the <c>place</c> and path that
    ///  <see cref="Deleted"/> gave; put the <c>file</c> in a <c>directory</c> <c>earlier</c> or <c>later</c> on a tape, by one place; or
    ///  <c>format</c> the disk as a <c>kind</c>, with a <c>name</c> for its volume or none.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>The images <c>changed</c>, and a <c>note</c> on the files that were not recovered, and why.</returns>
    /// <exception cref="ArgumentException">There is no such volume, action, fault or kind.</exception>
    /// <exception cref="NotSupportedException">
    ///  The image is only read, or the volume's deleted files are not found.
    /// </exception>
    internal JsonObject Tool(JsonObject parameters)
    {
        lock (_lock)
        {
            ImageEdit edit = Edit(PathOf(parameters));
            int number = parameters.Int("volume") ?? 1;
            switch (parameters.String("action"))
            {
                case "repair":
                    VolumeEditor repaired = new(edit, number);
                    (string? text, string? mend) = (parameters.String("fault"), parameters.String("repair"));
                    VolumeRepair? repair = VolumeCheck.Check(repaired.Volume)
                        .FirstOrDefault(fault => fault.Text == text && fault.Repair?.Name == mend)?.Repair;

                    if (repair is null) { throw new ArgumentException("The disk has no such fault now."); }
                    repaired.Change(repair.Apply);
                    return Commit(repaired, repair.Name);
                case "recover":
                    return RecoverFiles(new(edit, number), parameters.Array("files") ?? []);
                case "earlier" or "later":
                    return MoveOnTape(new(edit, number), parameters);
                case "format":
                    edit.CheckWritable();
                    string id = parameters.String("kind") ?? "";
                    NewImageKind kind = ImageFormatter.Kinds(edit.Bytes, edit.Extension).FirstOrDefault(kind => kind.Id == id)
                        ?? throw new ArgumentException($"The disk cannot be formatted as {id}.");

                    string? name = parameters.String("name") is { Length: > 0 } given ? given : null;
                    byte[] formatted = MacScsiDriver.Complete(ImageFormatter.Format(edit.Bytes, edit.Extension, kind, name), edit.Extension);
                    List<ImageEdit> changed = [];
                    edit.Apply("Format", formatted, changed);
                    return Changed(changed);
                default:
                    throw new ArgumentException("There is no such change.");
            }
        }
    }

    // Recovers files one after the other, those that can still be when the others are. One can have had the same sectors as
    // another, and a Macintosh's catalog is written anew for each, without what was left of others in it.
    private JsonObject RecoverFiles(VolumeEditor editor, JsonArray files)
    {
        List<string> lost = [];
        int recovered = 0;
        foreach (JsonNode? wanted in files)
        {
            IRecoverableVolume volume = MediaCommand.Recoverable(editor.Volume);
            if (volume.Deleted().FirstOrDefault(each => each.Place == wanted.Int("place") && each.Path == wanted.String("file")) is not { } file)
            {
                lost.Add($"{wanted.String("file")}: Recovering the others left it no longer whole. Undo lists it again, to recover it first.");
                continue;
            }

            try
            {
                editor.Change(_ => volume.Recover(file));
                recovered++;
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
            {
                lost.Add($"{file.Path}: {exception.Message}");
            }
        }

        JsonObject done = Commit(editor, $"Recover {(recovered == 1 ? "1 File" : $"{recovered:N0} Files")}");
        if (lost.Count != 0) { done["note"] = string.Join(' ', lost); }
        return done;
    }

    private JsonObject MoveOnTape(VolumeEditor editor, JsonObject parameters)
    {
        if (editor.Volume is not ITapeVolume tape)
        {
            throw new NotSupportedException("Files are put in order only on a tape.");
        }

        MediaFile file = Find(tape, parameters);
        bool later = parameters.String("action") == "later";
        int place = tape.Parts.ToList().FindIndex(part => part.Path == file.Path) + (later ? 1 : -1);
        if (place < 0 || place >= tape.Parts.Count) { return Changed([]); }
        editor.Change(_ => tape.Move(file.Path, place));
        return Commit(editor, $"Move {file.Name} {(later ? "Later" : "Earlier")}");
    }

    private static JsonObject ViewSector(OpenMediaImage image, JsonObject parameters)
    {
        (RawDisk disk, string format) = SectorDisk(image, parameters);
        int index = MediaSectorCommands.Find(disk, parameters.String("file") ?? "");
        JsonObject view = new()
        {
            ["format"] = format,
            ["data"] = Convert.ToBase64String(disk.ReadSector(index)),
            ["editable"] = disk.CanWrite && WhyReadOnly(image) is null,
            ["address"] = 0,
            ["bigEndian"] = false
        };

        if (disk.Sectors[index].Problem is { } problem) { view["problem"] = problem; }
        return view;
    }

    private JsonObject WriteSector(ImageEdit edit, JsonObject parameters)
    {
        (RawDisk disk, _) = SectorDisk(Image(edit.Path), parameters);
        int index = MediaSectorCommands.Find(disk, parameters.String("file") ?? "");
        string data = parameters.String("data") ?? throw new ArgumentException("No data is given.");
        edit.CheckWritable();
        List<ImageEdit> changed = [];
        edit.Apply($"Edit {disk.NameOf(index)}", disk.WriteSector(index, Convert.FromBase64String(data)), changed);
        return Changed(changed);
    }

    // A disk in the format it was first read in: a sector written over can leave one that would be taken for another, whose
    // sectors are elsewhere.
    private static (RawDisk Disk, string Format) SectorDisk(OpenMediaImage image, JsonObject parameters)
    {
        MediaReading reading = Reading(image, parameters);
        if (parameters.String("directory") is { Length: > 0 } format) { reading = reading with { Format = format }; }
        return (RawDisk.Open(image.Bytes, Path.GetExtension(image.Path), reading), reading.Format);
    }

    private static RawDisk Disk(OpenMediaImage image, JsonObject parameters) =>
        RawDisk.Open(image.Bytes, Path.GetExtension(image.Path), Reading(image, parameters));

    private static (IMediaVolume Volume, MediaReading Reading) Source(OpenMediaImage image, JsonObject parameters) =>
        (Volume(image, parameters), Reading(image, parameters));

    // The reading of an image that has a volume, or its first when none has files that read.
    private static MediaReading Reading(OpenMediaImage image, JsonObject parameters)
    {
        int left = parameters.Int("volume") ?? 1;
        foreach (MediaReading reading in image.Readings)
        {
            if (left <= reading.Volumes.Count) { return reading; }
            left -= reading.Volumes.Count;
        }

        return image.Readings.FirstOrDefault(reading => reading.Volumes.Count == 0)
            ?? throw new ArgumentException($"{Path.GetFileName(image.Path)} has no such volume.");
    }

    // Refuses to write a new image over one with changes that are not saved.
    private void Replaced(string path)
    {
        if (!_open.ContainsKey(path)) { Recover(path); }
        if (_edits.TryGetValue(path, out ImageEdit? edit) && edit.IsChanged)
        {
            throw new IOException($"{edit.Name} has changes that are not saved. Open it, and save or discard them first.");
        }
    }

    // Lets go of an image that a new one was written over. What other windows left of the disk before is not this one's.
    private void Forget(string path)
    {
        _open.Remove(path);
        _edits.Remove(path);
        _discarded.Add(path);
    }
}
