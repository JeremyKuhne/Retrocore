// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Writes a Commodore's tape in the other formats that hold one, for <see cref="ImageConverter"/>.
/// </summary>
internal static class CommodoreTapeConverter
{
    // A tape is at most 45 minutes a side.
    private const long LongestWave = 45 * 60 * 1_000_000L;

    /// <summary>
    ///  Gets the formats that a tape can be written in.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="image">Its image.</param>
    /// <returns>The formats.</returns>
    internal static IReadOnlyList<ConversionTarget> Targets(TapeFiles tape, byte[] image) =>
    [
        new("TAP", "tap", () => Tap(tape, image)),
        new("WAV", "wav", () => Wave(tape, image)),
        .. tape is CommodoreTapeFiles recorded ? (ConversionTarget[])[new("T64", "t64", () => T64(recorded))] : []
    ];

    // An image of programs alone plays as SAVE records them.
    private static IReadOnlyList<int> Pulses(TapeFiles tape, byte[] image) =>
        tape is CommodoreTapeFiles recorded
            ? recorded.Pulses
            : tape.List().Count == 0 ? [] : T64Format.Read(image).Pulses;

    private static EncodedImage Tap(TapeFiles tape, byte[] image)
    {
        CommodoreTape pulses = new(Pulses(tape, image));
        EncodedImage encoded = new CommodoreTapeCodec("TAP", TapFormat.C64Machine).Encode(pulses.Snapshot());
        const string Machine = "The TAP says that it is a PAL Commodore 64's, as nothing in the image says which machine's it is.";
        return encoded with { Notes = [.. encoded.Notes, Machine] };
    }

    private static EncodedImage Wave(TapeFiles tape, byte[] image)
    {
        CommodoreTape pulses = new(Pulses(tape, image));
        if (pulses.Duration > LongestWave)
        {
            throw new InvalidDataException("The tape plays for more than 45 minutes.");
        }

        // Every machine reads its pulses to the nearest sample, as from a recording.
        EncodedImage encoded = new CommodoreTapeCodec("WAV").Encode(pulses.Snapshot());
        return new(encoded.Bytes, []) { Notes = [.. encoded.Losses] };
    }

    private static EncodedImage T64(CommodoreTapeFiles tape)
    {
        List<T64Program> programs = [];
        List<string> lost = [];
        foreach ((MediaFile file, CommodoreTapeEntry entry) in tape.List().Zip(tape.Entries))
        {
            if (file is not { Type: "PRG", Problem: null })
            {
                lost.Add(file.Problem is null ? $"'{file.Path}' is a data file." : $"'{file.Path}' did not read whole.");
                continue;
            }

            byte[] contents = tape.Read(file.Path);
            byte[] name = entry.Header[CommodoreTapeReader.NameAt..(CommodoreTapeReader.NameAt + CommodoreTapeNames.Length)];
            programs.Add(new(name, CommodoreTapeNames.Address(contents), contents[2..]));
        }

        return new(T64Format.Write(programs, []), ["The recording itself: only the programs that read from it are kept.", .. lost]);
    }
}
