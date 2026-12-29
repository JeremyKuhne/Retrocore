// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The tapes of the drives that record to a file named first, the TRS-80's, the Color Computer's, the Apple-1's,
///  the Altair's, the Model 100's, the TI-99/4A's, the IBM PC's, the MSX's, the Spectrum's, the ZX81's, the
///  Jupiter Ace's and the CPC's: read from their images, and recordings started.
/// </summary>
/// <remarks>
///  <para>
///   A recording is a changed tape. Its file is written blank when the recording starts, so it is the tape's image:
///   saving the recording replaces it, as a disk's save replaces its image, and a file written there meanwhile is a
///   conflict unless the person explicitly accepts its current revision. The file the blank replaces is kept as the
///   image's one backup, as a save keeps it.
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
    /// <param name="isNew">
    ///  Whether the file must be new, as a blank image's is: one there is a conflict rather than replaced.
    /// </param>
    /// <param name="authorized">The revision the person explicitly agreed to replace, or null.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="ArgumentException">There is no path, its folder does not exist, or it is a folder.</exception>
    /// <exception cref="IOException">
    ///  The file could not be written, or is there without explicit replacement consent.
    /// </exception>
    internal static string Record(string? path, IMedium tape, IImageCodec codec, bool isNew = false, Overwrite? authorized = null)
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

        byte[] blank = codec.Encode(tape.Snapshot()).Bytes;
        Write(full, blank, isNew, authorized);
        MediaActions.Register(tape, full, codec, blank);
        return full;
    }

    /// <summary>
    ///  Writes a blank tape's image where none is there or over the exact revision the person agreed to replace; a
    ///  blank image is written only as a new file.
    /// </summary>
    /// <param name="full">The file's full path.</param>
    /// <param name="blank">The image.</param>
    /// <param name="isNew">Whether the file must be new.</param>
    /// <param name="authorized">The revision the person explicitly agreed to replace, or null.</param>
    /// <exception cref="IOException">
    ///  The file could not be written, is there and must be new, or lacks replacement consent.
    /// </exception>
    internal static void Write(string full, byte[] blank, bool isNew, Overwrite? authorized = null)
    {
        ImageWrite written = ImageWriter.Write(full, blank, expected: null, authorized: isNew ? null : authorized);
        if (written.Outcome == "conflict" && isNew)
        {
            throw new IOException($"{Path.GetFileName(full)} already exists; the blank image was not written.");
        }

        if (written.Outcome == "conflict")
        {
            throw new IOException($"{Path.GetFileName(full)} already exists or changed; the recording was not written.");
        }

        if (written.Outcome != "written")
        {
            throw new IOException($"{full} could not be written: {written.Reason ?? written.Outcome}.");
        }
    }

    /// <summary>
    ///  Reads a <c>.wav</c> recording as a tape of levels and registers the tape as coming from it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read before the tape in the recorder comes out, a file that cannot be read leaves that one in.
    ///  </para>
    /// </remarks>
    /// <param name="path">The file, as the request names it.</param>
    /// <returns>The tape and the file's full path.</returns>
    /// <exception cref="ArgumentException">There is no path, or the file is not a <c>.wav</c> recording.</exception>
    internal static (LevelTape Tape, string Path) ReadLevels(string? path)
    {
        string full = Path.GetFullPath(path ?? throw new ArgumentException("path is required."));
        byte[] bytes = File.ReadAllBytes(full);
        if (!WaveFile.IsWave(bytes))
        {
            throw new ArgumentException($"The tape {full} is not a .wav recording, the only tapes read so far.");
        }

        LevelTape tape = LevelTape.FromWave(bytes);
        MediaActions.Register(tape, full, new LevelTapeCodec(), bytes);
        return (tape, full);
    }

    /// <summary>
    ///  Reads a launch's <c>.wav</c> recording, as <see cref="ReadLevels"/> does.
    /// </summary>
    /// <param name="path">The file, as the launch names it.</param>
    /// <returns>The tape and the file's full path.</returns>
    /// <exception cref="ArgumentException">The file is missing, cannot be read or is not a recording.</exception>
    internal static (LevelTape Tape, string Path) LoadLevels(string path)
    {
        if (!File.Exists(path)) { throw new ArgumentException($"The tape {path} doesn't exist."); }
        try
        {
            return ReadLevels(path);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The tape {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Starts a recording of levels: writes its <c>.wav</c> file blank, so a bad path leaves the tape in the recorder.
    /// </summary>
    /// <param name="device">The recorder.</param>
    /// <param name="args">The request, with the recording's <c>path</c>.</param>
    /// <returns>The blank tape and its file's full path.</returns>
    /// <exception cref="ArgumentException">There is no path, or it is not a <c>.wav</c> file's.</exception>
    /// <exception cref="IOException">
    ///  The file could not be written, or is there without consent to replace it.
    /// </exception>
    internal static (LevelTape Tape, string Path) RecordLevels(IDevice device, JsonObject args)
    {
        string? path = args.String("path");
        if (path is not null && !string.Equals(Path.GetExtension(path), ".wav", StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"{device.Info.Name} records to a .wav file, not {path}.");
        }

        LevelTape blank = new();
        LevelTapeCodec codec = new();
        return (blank, Record(path, blank, codec, args.Bool("new") == true, MediaActions.Authorized(args)));
    }

    /// <summary>
    ///  Reads a TRS-80, Color Computer or MSX CAS image and registers the tape as coming from it.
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
