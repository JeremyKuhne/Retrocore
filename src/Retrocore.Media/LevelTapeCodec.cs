// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Writes a tape of levels (<see cref="LevelTape"/>) as a <c>.wav</c> file (<see cref="LevelTape.ToWave"/>).
/// </summary>
public sealed class LevelTapeCodec : IImageCodec
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "WAV";

    /// <inheritdoc/>
    public string Format => Name;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A tape read from a recording (not <see cref="LevelTape.IsExact"/>) writes back as the levels the machine reads
    ///   from it, a square wave at its sample rate, not the recording's own samples: a loss, to be accepted.
    ///  </para>
    /// </remarks>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != LevelTape.SnapshotKind)
        {
            throw new ArgumentException(
                $"A {Name} file holds a tape of levels here, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
        }

        LevelTape tape = LevelTape.FromSnapshot(snapshot.Image.Span);
        return new(
            tape.ToWave(),
            tape.IsExact ? [] : ["The recording's own sound: it is written as the levels the machine reads from it."]);
    }
}
