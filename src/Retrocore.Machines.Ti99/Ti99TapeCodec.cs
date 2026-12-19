// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Writes a TI-99/4A tape (<see cref="Ti99Tape"/>) as a <c>.wav</c> file (<see cref="Ti99Tape.ToWave"/>).
/// </summary>
public sealed class Ti99TapeCodec : IImageCodec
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
    ///   A tape read from a recording (not <see cref="Ti99Tape.IsExact"/>) writes back as the levels the console reads
    ///   from it, a square wave at its sample rate, not the recording's own samples: a loss, to be accepted.
    ///  </para>
    /// </remarks>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != Ti99Tape.SnapshotKind)
        {
            throw new ArgumentException(
                $"A {Name} file holds a TI-99/4A tape here, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
        }

        Ti99Tape tape = Ti99Tape.FromSnapshot(snapshot.Image.Span);
        return new(
            tape.ToWave(),
            tape.IsExact ? [] : ["The recording's own sound: it is written as the levels the console reads from it."]);
    }
}
