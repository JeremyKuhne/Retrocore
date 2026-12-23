// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  Writes a Model 100 tape as the <c>.BA</c>, <c>.DO</c> or <c>.CO</c> file on it, as the Model 100's RAM holds it
///  (<see cref="Trs80Model100TapeFiles"/>).
/// </summary>
/// <remarks>
///  <para>
///   The file is the tape's last of the kind, a recording's newest. A tape that is that file alone, as a file's tape
///   is, is kept whole; of any other, such as a recording, only the file is kept, and the rest is a loss the save
///   asks about.
///  </para>
/// </remarks>
public sealed class Trs80Model100FileTapeCodec : IImageCodec
{
    /// <summary>
    ///  Builds the codec for a kind of file.
    /// </summary>
    /// <param name="extension">The file's kind: <c>BA</c>, <c>DO</c> or <c>CO</c>, with or without its dot.</param>
    /// <exception cref="ArgumentException">The kind is not a Model 100 file's.</exception>
    public Trs80Model100FileTapeCodec(string extension)
    {
        ArgumentNullException.ThrowIfNull(extension);
        Format = extension.TrimStart('.').ToUpperInvariant();
        if (!IsFileFormat(Format))
        {
            throw new ArgumentException($"{extension} is not a Model 100 file's kind: BA, DO or CO.", nameof(extension));
        }
    }

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Gets whether an extension is a Model 100 file's: <c>BA</c>, <c>DO</c> or <c>CO</c>, with or without its dot,
    ///  whatever its case.
    /// </summary>
    /// <param name="extension">The extension.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsFileFormat(string extension) =>
        extension.TrimStart('.').ToUpperInvariant() is "BA" or "DO" or "CO";

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The tape holds no file of the kind.</exception>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != Trs80Model100Tape.SnapshotKind)
        {
            throw new ArgumentException($"A .{Format} file holds a Model 100 tape's file, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        Trs80Model100Tape tape = Trs80Model100Tape.FromSnapshot(snapshot.Image.Span);
        IReadOnlyList<Trs80Model100TapeFile> files = Trs80Model100TapeFiles.FromTape(tape);
        Trs80Model100TapeFile file = files.LastOrDefault(file => file.Extension == Format)
            ?? throw new ArgumentException(
                files.Count == 0
                    ? $"The tape holds no file the Model 100 can read, so there is no .{Format} file to save."
                    : $"The tape holds no .{Format} file, only {string.Join(", ", files.Select(Describe))}.",
                nameof(snapshot));

        // The file keeps all of a tape that is only the file, as a file's tape is; of any other, such as a recording,
        // it keeps only the file.
        List<string> losses = [];
        if (!IsOnly(file, tape))
        {
            losses.Add($"The tape is not kept, only its {Describe(file)}.");
            foreach (Trs80Model100TapeFile other in files)
            {
                if (!ReferenceEquals(other, file)) { losses.Add($"The tape's {Describe(other)} is not kept."); }
            }
        }

        return new(file.Bytes, losses);
    }

    // Whether a tape is a file's alone, as its tape writes it; a file a tape cannot be made of, such as one whose name
    // CSAVE gave a space, is not.
    private static bool IsOnly(Trs80Model100TapeFile file, Trs80Model100Tape tape)
    {
        try
        {
            // A text of whole blocks is the file's alone with or without the block of $1A the ROM leaves out.
            return Trs80Model100TapeFiles.ToTape([file], endWholeText: true).HalfCycles.SequenceEqual(tape.HalfCycles)
                || Trs80Model100TapeFiles.ToTape([file], endWholeText: false).HalfCycles.SequenceEqual(tape.HalfCycles);
        }
        catch (ArgumentException)
        {
            return false;
        }
    }

    private static string Describe(Trs80Model100TapeFile file) => $"{file.Name}.{file.Extension}";
}
