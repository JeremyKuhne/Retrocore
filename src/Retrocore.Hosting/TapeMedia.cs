// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The tapes of the drives that record to a file named first, the TRS-80's, the Color Computer's, the Apple-1's,
///  the Altair's and the Model 100's: read from their images, and recordings started.
/// </summary>
/// <remarks>
///  <para>
///   A recording is a changed tape. Its file is written blank when the recording starts, so it is the tape's image:
///   saving the recording replaces it, as a disk's save replaces its image, and a file written there meanwhile is a
///   conflict. The file the blank replaces is kept as the image's one backup, as a save keeps it.
///  </para>
/// </remarks>
internal static class TapeMedia
{
    /// <summary>
    ///  Writes a blank tape's image at a path and registers the tape as coming from it.
    /// </summary>
    /// <param name="path">The recording's file, as the request names it.</param>
    /// <param name="tape">The blank tape.</param>
    /// <param name="codec">The codec that writes it.</param>
    /// <param name="args">
    ///  The request, whose overwrite names exactly the revision it may replace; <c>new</c> requires an absent file.
    /// </param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="ArgumentException">There is no path, its folder does not exist, or it is a folder.</exception>
    /// <exception cref="IOException">The file could not be written.</exception>
    internal static string Record(string? path, IMedium tape, IImageCodec codec, JsonObject? args = null)
    {
        string full = Destination(path);
        byte[] blank = codec.Encode(tape.Snapshot()).Bytes;
        if (args?.Bool("new") == true)
        {
            Write(full, blank, isNew: true);
        }
        else
        {
            ImageWrite written = ImageWriter.Write(full, blank, expected: null, Authorized(args), args?.Bool("makeWritable") == true, exactOverwrite: true);
            if (written.Outcome != "written") { throw new TapeDestinationException(full, written); }
        }

        MediaActions.Register(tape, full, codec, blank);
        return full;
    }

    /// <summary>
    ///  Writes a recording blank, optionally only where no file is.
    /// </summary>
    /// <param name="path">The recording's file.</param>
    /// <param name="tape">The blank tape.</param>
    /// <param name="codec">The codec that writes it.</param>
    /// <param name="isNew">Whether the file must be new.</param>
    /// <returns>The file's full path.</returns>
    internal static string Record(string? path, IMedium tape, IImageCodec codec, bool isNew) =>
        Record(path, tape, codec, isNew ? new JsonObject { ["new"] = true } : null);

    /// <summary>
    ///  Gets the full path of a recording destination and checks that it names a file in an existing folder.
    /// </summary>
    /// <param name="path">The request's path.</param>
    /// <returns>The full path.</returns>
    internal static string Destination(string? path)
    {
        string full = Path.GetFullPath(path ?? throw new ArgumentException("path is required, for saving the recording."));
        if (Directory.Exists(full) || Path.GetFileName(full).Length == 0)
        {
            throw new ArgumentException($"{full} is a folder; a recording needs a file name.");
        }

        if (!Directory.Exists(Path.GetDirectoryName(full)))
        {
            throw new ArgumentException($"The folder for {full} does not exist.");
        }

        return full;
    }

    /// <summary>
    ///  Writes a blank tape's image only where no file is.
    /// </summary>
    /// <param name="full">The file's full path.</param>
    /// <param name="blank">The image.</param>
    /// <param name="isNew">Whether to say the blank image was not written when a file is there.</param>
    /// <exception cref="IOException">The file could not be written, or is there and must be new.</exception>
    internal static void Write(string full, byte[] blank, bool isNew)
    {
        ImageWrite written = ImageWriter.Write(full, blank, expected: null, exactOverwrite: true);
        if (isNew)
        {
            RequireNew(full, written);
        }
        else if (written.Outcome != "written")
        {
            throw new IOException($"{full} could not be written: {written.Reason ?? written.Outcome}.");
        }
    }

    /// <summary>
    ///  Refuses a new-only recording destination unless no file is there, without asking about the mounted tape.
    /// </summary>
    /// <param name="full">The file's full path.</param>
    /// <param name="written">What checking or writing it came to.</param>
    /// <exception cref="IOException">The file is there or could not be written.</exception>
    internal static void RequireNew(string full, ImageWrite written)
    {
        if (written.Outcome == "conflict")
        {
            throw new IOException($"{Path.GetFileName(full)} already exists; the blank image was not written.");
        }

        if (written.Outcome != "written")
        {
            throw new IOException($"{full} could not be written: {written.Reason ?? written.Outcome}.");
        }
    }

    /// <summary>
    ///  Gets the revision a recording or output request explicitly authorized.
    /// </summary>
    /// <param name="args">The request.</param>
    /// <returns>The revision, or null when none was authorized.</returns>
    internal static Overwrite? Authorized(JsonObject? args) =>
        args?.Object("overwrite") is { } overwrite ? new(overwrite.String("sha256")) : null;

    /// <summary>
    ///  Reads a TRS-80 or Color Computer CAS image and registers the tape as coming from it.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The tape and the image's full path.</returns>
    /// <exception cref="IOException">The file could not be read.</exception>
    internal static (CassetteImage Tape, string Path) ReadCassette(string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        CassetteImage tape = new(bytes);
        MediaActions.Register(tape, full, new CassetteCodec(), bytes);
        return (tape, full);
    }

}
