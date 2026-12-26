// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A cassette recorder that a <see cref="SpectrumTapeDrive"/> puts tapes in.
/// </summary>
public interface ISpectrumTapeRecorder
{
    /// <summary>
    ///  Gets whether the tape plays, records or is stopped.
    /// </summary>
    TapeMode Mode { get; }

    /// <summary>
    ///  Gets whether the tape moves.
    /// </summary>
    bool IsMoving { get; }

    /// <summary>
    ///  Gets the bytes of the blocks played or recorded so far, or the samples of a recording played so far.
    /// </summary>
    long Position { get; }

    /// <summary>
    ///  Gets the bytes of the blocks on the tape, or the samples of a recording.
    /// </summary>
    long Length { get; }

    /// <summary>
    ///  Puts a tape in to play from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidDataException">It has a block that can't be played.</exception>
    void Play(SpectrumTape tape);

    /// <summary>
    ///  Puts a recording in to play from its start.
    /// </summary>
    /// <param name="recording">The recording.</param>
    void Play(WaveTape recording);

    /// <summary>
    ///  Puts a tape in to record onto the end of.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    void Record(SpectrumTape tape);

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    void Stop();
}
