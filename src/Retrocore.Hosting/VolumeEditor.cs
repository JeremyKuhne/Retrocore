// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Makes several changes to a volume of an image as one: each sees the volume as the ones before left it, and the image
///  has none of them until <see cref="Commit"/>.
/// </summary>
internal sealed class VolumeEditor
{
    private readonly ImageEdit _edit;
    private readonly int _number;
    private readonly byte[] _from;
    private byte[] _image;

    /// <summary>
    ///  Starts from the image as it is.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <param name="number">The volume's number, from 1, over all the ways the image reads.</param>
    /// <exception cref="InvalidDataException">The image has no such volume.</exception>
    /// <exception cref="IOException">The image is read-only.</exception>
    /// <exception cref="NotSupportedException">Retrocore does not change the volume.</exception>
    internal VolumeEditor(ImageEdit edit, int number)
    {
        edit.CheckWritable();
        _edit = edit;
        _number = number;
        _from = _image = edit.Bytes;
        Volume = Read();
    }

    /// <summary>
    ///  Gets the volume with the changes so far.
    /// </summary>
    internal IEditableVolume Volume { get; private set; }

    /// <summary>
    ///  Makes a change. One that fails leaves the volume as it was.
    /// </summary>
    /// <param name="change">Gives the image with the change.</param>
    internal void Change(Func<IEditableVolume, byte[]> change)
    {
        byte[] changed = change(Volume);
        if (changed.AsSpan().SequenceEqual(_image)) { return; }
        byte[] before = _image;
        try
        {
            _image = changed;
            Volume = Read();
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException)
        {
            _image = before;
            throw;
        }
    }

    /// <summary>
    ///  Deletes files of a directory, and directories with all in them.
    /// </summary>
    /// <param name="files">The files, as the volume lists them.</param>
    /// <param name="directory">The directory they are in, or an empty string for the root.</param>
    internal void Delete(IEnumerable<MediaFile> files, string directory)
    {
        // The volume's last first, as deleting one of several files with one name renames those after it.
        HashSet<string> paths = [.. files.Select(file => file.Path)];
        IEnumerable<MediaFile> listed = Volume.List(directory).Where(file => paths.Contains(file.Path));
        foreach (MediaFile file in listed.Reverse()) { Delete(file); }
    }

    /// <summary>
    ///  Deletes a file, or a directory with all in it.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(MediaFile file)
    {
        if (file.IsDirectory) { Delete(Volume.List(file.Path), file.Path); }

        Change(volume => volume.Delete(file.Path));
    }

    /// <summary>
    ///  Gives the image the changes, as one.
    /// </summary>
    /// <param name="name">What they do, such as <c>Copy 3 Files</c>.</param>
    /// <param name="images">The images that are changed as one with this one, which joins them, or null.</param>
    /// <returns>Whether they change anything.</returns>
    /// <exception cref="IOException">The image was changed by something else since these began.</exception>
    internal bool Commit(string name, List<ImageEdit>? images = null) => ReferenceEquals(_edit.Bytes, _from)
        ? _edit.Apply(name, _image, images)
        : throw new IOException($"{_edit.Name} changed meanwhile, so it is left as it is.");

    private IEditableVolume Read()
    {
        IMediaVolume[] volumes = [.. MediaRecognizer.Read(_image, System.IO.Path.GetExtension(_edit.Path)).SelectMany(reading => reading.Volumes)];
        if (_number > volumes.Length) { throw new InvalidDataException($"{_edit.Name} has no volume {_number}."); }
        return volumes[_number - 1] as IEditableVolume
            ?? throw new NotSupportedException($"Retrocore does not change {volumes[_number - 1].FileSystem} files in this kind of image yet.");
    }
}
