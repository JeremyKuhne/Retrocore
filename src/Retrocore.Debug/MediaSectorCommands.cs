// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  The commands of <c>retrocore media</c> for a disk's sectors, whatever file system it has, and for formatting it.
/// </summary>
internal static class MediaSectorCommands
{
    /// <summary>
    ///  Lists a disk's sectors by track, tracks that are alike on one line, and what is wrong with any.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume whose reading of the image is meant, or null for the first.</param>
    /// <param name="output">Where the list goes.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The exit code.</returns>
    internal static int List(string image, int? number, TextWriter output, TextWriter error)
    {
        return List(Open(image, number, error), output);
    }

    /// <summary>
    ///  Lists a disk's sectors, as the other does.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="output">Where the list goes.</param>
    /// <returns>The exit code.</returns>
    internal static int List(RawDisk disk, TextWriter output)
    {
        string only = disk.CanWrite ? "" : ", only read";
        output.WriteLine($"{disk.Format}, {disk.Sectors.Count:N0} {disk.Unit}s, {disk.Capacity:N0} bytes{only}");
        if (disk.Sectors.Count == 0)
        {
            output.WriteLine(RawDisk.NotFormatted);
            return 0;
        }

        if (disk.Sectors[0].Track is null)
        {
            foreach (IGrouping<int, RawSector> same in disk.Sectors.GroupBy(sector => sector.Size))
            {
                output.WriteLine($"{Capital(disk.Unit)}s {Numbers(same)}: {same.Key} bytes each");
            }
        }
        else
        {
            Tracks(disk, output);
        }

        foreach (RawSector sector in disk.Sectors.Where(sector => sector.Problem is not null))
        {
            output.WriteLine($"{sector.Address}: {sector.Problem}");
        }

        return 0;
    }

    /// <summary>
    ///  Shows a sector in hex, or copies it to a file.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume whose reading of the image is meant, or null for the first.</param>
    /// <param name="sector">The sector's address.</param>
    /// <param name="target">The file, or null to show it.</param>
    /// <param name="overwrite">Whether the file may be there already.</param>
    /// <param name="output">Where the bytes go.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The exit code.</returns>
    internal static int Read(string image, int? number, string sector, string? target, bool overwrite, TextWriter output, TextWriter error)
    {
        RawDisk disk = Open(image, number, error);
        int index = Find(disk, sector);
        byte[] bytes = disk.ReadSector(index);
        string? problem = disk.Sectors[index].Problem;
        if (problem is not null) { error.WriteLine($"{Capital(disk.NameOf(index))}: {problem}"); }
        if (target is null)
        {
            string shown = FilePreview.Bytes("", new MediaFile("", "", ""), bytes).Text;
            output.WriteLine(shown.TrimEnd('\n'));
            return 0;
        }

        if (!overwrite && File.Exists(target))
        {
            throw new IOException($"{target} already exists. Use --overwrite to replace it.");
        }

        File.WriteAllBytes(target, bytes);
        output.WriteLine($"Copied {disk.NameOf(index)}, {bytes.Length} bytes, to {target}.");
        return 0;
    }

    /// <summary>
    ///  Writes a file's bytes in a sector.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume whose reading of the image is meant, or null for the first.</param>
    /// <param name="sector">The sector's address.</param>
    /// <param name="file">The file, as long as the sector.</param>
    /// <param name="output">Where the result goes.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The exit code.</returns>
    internal static int Write(string image, int? number, string sector, string file, TextWriter output, TextWriter error)
    {
        ImageEdit edit = MediaCommand.Edit(image);
        RawDisk disk = Open(image, edit.Bytes, edit.Extension, number, error);
        int index = Find(disk, sector);
        byte[] contents = File.ReadAllBytes(file);
        MediaCommand.Save(edit, disk.WriteSector(index, contents), error);
        output.WriteLine($"Wrote {file}, {contents.Length} bytes, to {disk.NameOf(index)}.");
        return 0;
    }

    /// <summary>
    ///  Formats the disk in an image.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="id">What the kind of disk is called, or null for the kind that it is.</param>
    /// <param name="name">The volume's name, or null for the one it has or a plain one.</param>
    /// <param name="system">The image of a disk whose system it takes, or null for none.</param>
    /// <param name="output">Where the result goes.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The exit code.</returns>
    internal static int Format(string image, string? id, string? name, string? system, TextWriter output, TextWriter error)
    {
        NewImageKind? kind = id is null ? null : MediaCommand.Kind(id);
        ImageEdit edit = MediaCommand.Edit(image);
        byte[] made;
        try
        {
            made = MacScsiDriver.Complete(
                ImageFormatter.Format(edit.Bytes, edit.Extension, kind, name, system is null ? null : NewImageFile.System(system)),
                edit.Extension);
        }
        catch (ArgumentException exception)
        {
            string kinds = string.Join(", ", ImageFormatter.Kinds(edit.Bytes, edit.Extension).Select(fits => fits.Id));
            throw new ArgumentException($"{MediaCommand.Message(exception)}{(kinds.Length == 0 ? "" : $" The kinds that fit it are {kinds}.")}", exception);
        }

        output.WriteLine(MediaCommand.Save(edit, made, error)
            ? $"Formatted {image}. The image it was is kept as its backup."
            : $"{image} is such an empty disk already, so it is left as it is.");

        return MediaCommand.Info(image, json: false, output);
    }

    private static RawDisk Open(string image, int? number, TextWriter error)
    {
        (byte[] bytes, string extension) = PackedImage.ReadFile(image);
        return Open(image, bytes, extension, number, error);
    }

    private static RawDisk Open(string image, byte[] bytes, string extension, int? number, TextWriter error)
    {
        return RawDisk.Open(bytes, extension, MediaCommand.Reading(image, MediaRecognizer.Read(bytes, extension), number, error));
    }

    /// <summary>
    ///  Finds a sector by its address, as the commands take it.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="sector">The address.</param>
    /// <returns>The sector's index.</returns>
    /// <exception cref="ArgumentException">The disk has no such sector.</exception>
    /// <exception cref="InvalidDataException">The disk is not formatted.</exception>
    internal static int Find(RawDisk disk, string sector)
    {
        int index = disk.Find(sector);
        if (index >= 0) { return index; }
        if (disk.Sectors.Count == 0) { throw new InvalidDataException(RawDisk.NotFormatted); }
        RawSector first = disk.Sectors[0];
        string way = first.Side is not null ? "track/side/sector" : first.Track is not null ? "track/sector" : $"the {disk.Unit}'s number";
        throw new ArgumentException($"The disk has no {disk.Unit} '{sector}'. It is given as {way}, from {first.Address} to {disk.Sectors[^1].Address}.");
    }

    private static void Tracks(RawDisk disk, TextWriter output)
    {
        (int First, int Last, string Text)? run = null;
        foreach (IGrouping<int?, RawSector> track in disk.Sectors.GroupBy(sector => sector.Track))
        {
            int at = track.Key ?? 0;
            string text = string.Join("; ", track.GroupBy(sector => sector.Side).Select(Side));
            if (run is { } same && same.Text == text && same.Last == at - 1)
            {
                run = same with { Last = at };
                continue;
            }

            Finish();
            run = (at, at, text);
        }

        Finish();

        void Finish()
        {
            if (run is not { } done) { return; }
            string tracks = done.First == done.Last ? $"Track {done.First}" : $"Tracks {done.First} to {done.Last}";
            output.WriteLine($"{tracks}: {done.Text}");
        }

        static string Side(IGrouping<int?, RawSector> side)
        {
            string sizes = string.Join(", ", side.GroupBy(sector => sector.Size).Select(same => $"sectors {Numbers(same)} of {same.Key} bytes"));
            return side.Key is { } face ? $"side {face}, {sizes}" : sizes;
        }
    }

    // The numbers of sectors, those that follow one another as a range.
    private static string Numbers(IEnumerable<RawSector> sectors)
    {
        List<string> ranges = [];
        (int First, int Last)? run = null;
        foreach (int number in sectors.Select(sector => sector.Number))
        {
            if (run is { } range && number == range.Last + 1)
            {
                run = range with { Last = number };
                continue;
            }

            Finish();
            run = (number, number);
        }

        Finish();
        return string.Join(", ", ranges);

        void Finish()
        {
            if (run is not { } done) { return; }
            string first = done.First.ToString(CultureInfo.InvariantCulture);
            ranges.Add(done.First == done.Last ? first : $"{first} to {done.Last}");
        }
    }

    private static string Capital(string text) => $"{char.ToUpperInvariant(text[0])}{text[1..]}";
}
