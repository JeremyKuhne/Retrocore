// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  Reads and writes a Spectrum's or an Amstrad CPC's tape as a TAP, TZX or CDT image.
/// </summary>
public sealed class SpectrumTapeCodec : IImageCodec
{
    /// <summary>
    ///  The name of the TAP format.
    /// </summary>
    public const string Tap = "TAP";

    /// <summary>
    ///  The name of the TZX format.
    /// </summary>
    public const string Tzx = "TZX";

    /// <summary>
    ///  The name of the TZX format for an Amstrad CPC's tapes.
    /// </summary>
    public const string Cdt = "CDT";

    /// <summary>
    ///  Creates a codec.
    /// </summary>
    /// <param name="format"><see cref="Tap"/>, <see cref="Tzx"/> or <see cref="Cdt"/>.</param>
    /// <exception cref="ArgumentException">It is none of them.</exception>
    public SpectrumTapeCodec(string format = Tzx) => Format = format is Tap or Tzx or Cdt
        ? format
        : throw new ArgumentException("A Spectrum tape is written as TAP or TZX, and a CPC's as CDT.", nameof(format));

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Gets the codec for a file's extension or a format's name.
    /// </summary>
    /// <param name="format">The extension, with or without its dot, or the name.</param>
    /// <returns>The codec, TZX's for one it doesn't know.</returns>
    public static SpectrumTapeCodec For(string format) => new(format.TrimStart('.').ToUpperInvariant() switch
    {
        Tap => Tap,
        Cdt => Cdt,
        _ => Tzx
    });

    /// <summary>
    ///  Reads a tape image, TZX by its signature or else TAP.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The tape, and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The file is neither.</exception>
    public static (SpectrumTape Tape, SpectrumTapeCodec Codec) Load(ReadOnlySpan<byte> image) => TzxFormat.IsTzx(image)
        ? (SpectrumTape.FromTzx(image), new(Tzx))
        : (SpectrumTape.FromTap(image), new(Tap));

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != SpectrumTape.SnapshotKind)
        {
            throw new ArgumentException($"A {Format} image holds a Spectrum's or CPC's tape, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        if (Format != Tap) { return new(snapshot.Image.ToArray(), []); }

        using MemoryStream image = new();
        Span<byte> length = stackalloc byte[2];
        int others = 0;
        int pauses = 0;
        foreach (ReadOnlyMemory<byte> block in SpectrumTape.FromTzx(snapshot.Image.Span).Blocks)
        {
            ReadOnlySpan<byte> data = SpectrumTape.StandardData(block.Span);
            if (data.IsEmpty)
            {
                others++;
                continue;
            }

            if (BinaryPrimitives.ReadUInt16LittleEndian(block.Span[1..]) != SpectrumTape.StandardPause) { pauses++; }
            BinaryPrimitives.WriteUInt16LittleEndian(length, (ushort)data.Length);
            image.Write(length);
            image.Write(data);
        }

        List<string> losses = [];
        if (others > 0)
        {
            losses.Add($"{others} block{(others == 1 ? "" : "s")} that the ROM's SAVE doesn't make, left out.");
        }

        if (pauses > 0)
        {
            losses.Add($"The length of {pauses} pause{(pauses == 1 ? "" : "s")} between blocks.");
        }

        return new(image.ToArray(), losses);
    }
}
