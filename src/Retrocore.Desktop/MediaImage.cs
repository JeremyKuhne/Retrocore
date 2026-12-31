// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;
using Touki.Text;

namespace Retrocore.Desktop;

/// <summary>
///  An image the image explorer has open, read once: its volumes, over every way it reads, numbered as
///  <c>retrocore media</c> numbers them.
/// </summary>
internal sealed class MediaImage
{
    /// <summary>
    ///  The most bytes in an image that opens here. The largest that are made are an Alto's T-300 pack, of 276 MB, and
    ///  blank disks of 256 MB.
    /// </summary>
    internal const long Longest = 288 * 1024 * 1024;

    private static readonly HashSet<string> s_extensions =
    [
        with(StringComparer.OrdinalIgnoreCase),
        ".dsk80", ".dsk300",
        ".2mg", ".a2r", ".adf", ".adl", ".atr", ".atx", ".bxy", ".cas", ".chd", ".d13", ".d64", ".d67", ".d71", ".d80", ".d81", ".d82", ".dc42", ".ddp", ".dmk", ".do", ".dsd", ".dsk",
        ".dsk44", ".g64", ".g71", ".hda", ".hdv", ".hfe", ".ima", ".image", ".imd", ".img", ".ipf", ".jv1", ".jv3", ".jvc", ".moof", ".msa", ".nbz", ".nib", ".os9", ".pdd1", ".pdd2", ".po", ".scp", ".sdk", ".shk", ".ssd", ".st", ".stx", ".t64",
        ".tap", ".td0", ".uef", ".vdk", ".wav", ".woz", ".xfd"
    ];

    private readonly Func<MediaImage> _again;
    private bool? _isRecording;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="name">What it is called.</param>
    /// <param name="path">Its local path, or null for one that is no file.</param>
    /// <param name="bytes">Its bytes.</param>
    /// <param name="extension">Its extension.</param>
    /// <param name="again">Reads it as it is now.</param>
    internal MediaImage(string name, string? path, byte[] bytes, string extension, Func<MediaImage> again)
    {
        Name = name;
        Path = path;
        Bytes = bytes;
        Extension = extension;
        Readings = MediaRecognizer.Read(bytes, extension);
        Volumes = [.. Readings.SelectMany(reading => reading.Volumes)];
        _again = again;
    }

    /// <summary>
    ///  Reads the disk in a machine's drive.
    /// </summary>
    /// <param name="name">What it is called.</param>
    /// <param name="drive">The disk.</param>
    /// <param name="bytes">Its image.</param>
    /// <param name="again">Reads it as it is now.</param>
    internal MediaImage(string name, DriveDisk drive, byte[] bytes, Func<MediaImage> again)
        : this(name, path: null, Changed(drive)?.Bytes ?? bytes, drive.Extension, again) => Drive = Changed(drive)?.Drive ?? drive;

    /// <summary>
    ///  Reads the sectors of its disk, whatever file system it has, or none.
    /// </summary>
    /// <param name="volume">The volume, from 1, whose reading of the image is meant, or null for the likeliest.</param>
    /// <returns>The disk, which has no sectors when it is not formatted.</returns>
    /// <exception cref="InvalidDataException">It is a tape, or does not read.</exception>
    internal RawDisk Sectors(int? volume) =>
        RawDisk.Open(Bytes, Extension, volume is { } number && number <= Volumes.Count ? ReadingOf(number) : Readings[0]);

    /// <summary>
    ///  Gets whether it is a recording of sound.
    /// </summary>
    internal bool IsRecording => _isRecording ??= WaveSignal.Read(Bytes, parts: 1) is not null;

    /// <summary>
    ///  Gets the disk when it is one in a machine's drive, or null for a file.
    /// </summary>
    internal DriveDisk? Drive { get; }

    /// <summary>
    ///  Gets what its changes are kept by: its path, or its drive's key; or null for an image that is neither.
    /// </summary>
    internal string? Key => Path ?? Drive?.Key;

    /// <summary>
    ///  Gets its extension, which its name may not have.
    /// </summary>
    internal string Extension { get; }

    /// <summary>
    ///  Gets what it is called: its file's name, or its drive's.
    /// </summary>
    internal string Name { get; }

    /// <summary>
    ///  Gets its local path, or null for the disk in a machine's drive.
    /// </summary>
    internal string? Path { get; }

    /// <summary>
    ///  Gets its bytes.
    /// </summary>
    internal byte[] Bytes { get; }

    /// <summary>
    ///  Gets the ways it reads, the likeliest first.
    /// </summary>
    internal IReadOnlyList<MediaReading> Readings { get; }

    /// <summary>
    ///  Gets the volumes of every reading.
    /// </summary>
    internal IReadOnlyList<IMediaVolume> Volumes { get; }

    /// <summary>
    ///  Gets its format and volumes, a line each, with what of it did not read.
    /// </summary>
    internal string Description
    {
        get
        {
            using ValueStringBuilder text = new(stackalloc char[256]);
            int number = 0;
            foreach (MediaReading reading in Readings)
            {
                text.Append($"{reading.Format}\n");
                if (reading.Volumes.Count == 0) { text.Append("  No file system that Retrocore reads.\n"); }
                foreach (IMediaVolume volume in reading.Volumes)
                {
                    text.Append($"  Volume {++number}: {Describe(volume)}\n");
                    foreach (string problem in volume.Problems) { text.Append($"    {problem}\n"); }
                }

                foreach (string note in reading.Notes) { text.Append($"  {note}\n"); }
            }

            return text.ToString();
        }
    }

    /// <summary>
    ///  Whether a file's name has the extension of an image. Any file can still be opened as one.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether it has.</returns>
    internal static bool IsImageName(string name) => s_extensions.Contains(System.IO.Path.GetExtension(PackedImage.IsGzip(name) ? System.IO.Path.GetFileNameWithoutExtension(name) : name));

    // A drive's disk with the changes that the window has made to it, which are not in the drive yet.
    private static ImageEdit? Changed(DriveDisk drive) =>
        ImageEdits.Find(drive.Key) is { IsChanged: true } edit ? edit : null;

    /// <summary>
    ///  Opens an image file, with the changes the window has made to it. It is read whole, and not held open.
    /// </summary>
    /// <param name="path">Its full path.</param>
    /// <returns>The image.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is too large to be an image.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal static MediaImage Open(string path)
    {
        FileInfo file = new(path);
        if (ImageEdits.Find(path) is { IsChanged: true } changed) { return Of(changed.Bytes, changed.Extension); }
        if (file.Length > Longest)
        {
            throw new InvalidDataException($"{file.Name} is larger than the 288 MB opened here.");
        }

        (byte[] read, string kind) = PackedImage.ReadFile(path);
        return Of(read, kind);

        MediaImage Of(byte[] bytes, string extension) => new(file.Name, path, bytes, extension, () => Open(path));
    }

    /// <summary>
    ///  Reads the image as it is now.
    /// </summary>
    /// <returns>The image, read again.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="InvalidDataException">It is no longer there, or not an image.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal MediaImage Again() =>
        Drive is { } drive && Changed(drive) is { } edit ? new(Name, drive, edit.Bytes, _again) : _again();

    /// <summary>
    ///  Gets the reading a volume is in.
    /// </summary>
    /// <param name="volume">The volume's number, from 1.</param>
    /// <returns>The reading.</returns>
    internal MediaReading ReadingOf(int volume) => Readings.First(reading => reading.Volumes.Contains(Volumes[volume - 1]));

    /// <summary>
    ///  Describes a volume: its file system, name and room.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>The description.</returns>
    internal static string Describe(IMediaVolume volume)
    {
        string name = volume.Name.Length == 0 ? "" : $" \"{volume.Name}\"";
        string room = volume.Space is { } space ? $", {space.Free:N0} of {space.Total:N0} {space.Unit} free" : "";
        return $"{volume.FileSystemVersion}{name}{room}";
    }
}
