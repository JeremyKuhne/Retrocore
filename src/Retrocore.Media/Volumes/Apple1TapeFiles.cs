// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The recordings on an Apple-1's tape, in a WAV file, as the Apple Cassette Interface makes them.
/// </summary>
/// <remarks>
///  <para>
///   The tape has only a recording's bytes: no name, no address and no check, so nothing says that a byte is wrong.
///  </para>
/// </remarks>
internal sealed class Apple1TapeFiles : SoundTapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "Apple-1 tape";

    private static readonly NameRule s_names = NameRule.Whole(8, char.IsAsciiLetterOrDigit, fromLetter: true);

    private Apple1TapeFiles(byte[] wave, List<TapeRecording> recordings)
        : base(Tape, wave, recordings)
    {
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>
    ///  The volume, or null when it has no recording of an Apple-1's and does not say that it is for one.
    /// </returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static Apple1TapeFiles? Open(byte[] wave)
    {
        List<TapeRecording> recordings = Recorded(wave);
        return recordings.Count == 0 && !TapeMark.Is(wave, Tape) ? null : new(wave, recordings);
    }

    private static List<TapeRecording> Recorded(byte[] wave) => Find(
        wave,
        Apple1TapeSound.Read,
        sound => (new("DATA", "DATA", "", sound.Contents.Length, Problem: sound.Problem), sound.Contents, "DATA.BIN"));

    /// <inheritdoc/>
    protected override List<TapeRecording> Find(byte[] wave) => Recorded(wave);

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("An Apple-1 tape's recording has no type and no address. The address is given to the command that reads it.", nameof(options));
        }

        if (contents.Length is 0 or > 0x10000)
        {
            throw new ArgumentException("An Apple-1 tape's recording has from 1 byte to 64K.", nameof(contents));
        }

        byte[] bytes = [.. contents];
        return Sound(Apple1TapeSound.Write(bytes), bytes);
    }
}
