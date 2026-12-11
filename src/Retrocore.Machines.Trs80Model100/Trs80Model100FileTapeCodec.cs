// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  Writes a Model 100 tape as the <c>.BA</c>, <c>.DO</c> or <c>.CO</c> file on it, as the Model 100's RAM holds it
///  (<see cref="Trs80Model100TapeFiles"/>).
/// </summary>
/// <remarks>
///  <para>
///   The file is the tape's first of the kind. The tape's other files, and its sound, are not kept: each other file is a
///   loss the save asks about, and the sound a note.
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

        IReadOnlyList<Trs80Model100TapeFile> files = Trs80Model100TapeFiles.FromTape(Trs80Model100Tape.FromSnapshot(snapshot.Image.Span));
        Trs80Model100TapeFile file = files.FirstOrDefault(file => file.Extension == Format)
            ?? throw new ArgumentException(
                files.Count == 0
                    ? $"The tape holds no file the Model 100 can read, so there is no .{Format} file to save."
                    : $"The tape holds no .{Format} file, only {string.Join(", ", files.Select(Describe))}.",
                nameof(snapshot));

        List<string> losses = [];
        foreach (Trs80Model100TapeFile other in files)
        {
            if (!ReferenceEquals(other, file))
            {
                losses.Add($"The tape's {Describe(other)} is not kept: a .{Format} file holds only {Describe(file)}.");
            }
        }

        return new(file.Bytes, losses)
        {
            Notes = [$"The .{Format} file is {Describe(file)}, without the tape's sound; inserted again, it plays as CSAVE writes it."]
        };
    }

    private static string Describe(Trs80Model100TapeFile file) => $"{file.Name}.{file.Extension}";
}
