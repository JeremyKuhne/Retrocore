// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file as it is found on a tape.
/// </summary>
/// <param name="Start">Where its leader starts in the image.</param>
/// <param name="End">Where the next file's starts, or the image ends.</param>
/// <param name="NameAt">
///  Where its name, or on a recording of sound the block with it, is, or null when it has none.
/// </param>
/// <param name="File">The file.</param>
/// <param name="Contents">Its contents, or null when they did not read.</param>
/// <param name="HostName">An exact copy's name.</param>
internal sealed record TapeRecording(int Start, int End, int? NameAt, MediaFile File, byte[]? Contents, string HostName)
{
    /// <summary>
    ///  Gets how many bytes of its part are neither the file's nor a leader's.
    /// </summary>
    internal int Loose { get; init; }

    /// <summary>
    ///  Gets where the block with its name ends, on a recording of sound.
    /// </summary>
    internal int HeaderEnd { get; init; }

    /// <summary>
    ///  Gets whether its part has other sound that could be a file's, on a recording of sound.
    /// </summary>
    internal bool HasOthers { get; init; }

    /// <summary>
    ///  Gets the description that a copy of an Acorn's file has beside it, or null.
    /// </summary>
    internal string? Inf { get; init; }

    /// <summary>
    ///  Counts the bytes of a stretch of tape that a leader does not have.
    /// </summary>
    /// <param name="tape">The stretch.</param>
    /// <returns>The count.</returns>
    internal static int CountLoose(ReadOnlySpan<byte> tape)
    {
        int count = 0;
        foreach (byte value in tape)
        {
            if (value is not (0 or 0x55)) { count++; }
        }

        return count;
    }
}
