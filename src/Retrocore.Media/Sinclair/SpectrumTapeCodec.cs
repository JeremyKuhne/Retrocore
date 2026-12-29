// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  Reads and writes a Spectrum's, a Jupiter Ace's or an Amstrad CPC's tape as a TAP, TZX or CDT image, and a ZX80's or
///  ZX81's as a TZX one or a program's file.
/// </summary>
public sealed class SpectrumTapeCodec : IImageCodec
{
    /// <summary>
    ///  The name of the TAP format.
    /// </summary>
    public const string Tap = "TAP";

    /// <summary>
    ///  The name of the TAP format for a Jupiter Ace's tapes (<see cref="SpectrumTape.FromAceTap"/>).
    /// </summary>
    public const string AceTap = "ACE TAP";

    /// <summary>
    ///  The name of the TZX format.
    /// </summary>
    public const string Tzx = "TZX";

    /// <summary>
    ///  The name of the TZX format for an Amstrad CPC's tapes.
    /// </summary>
    public const string Cdt = "CDT";

    /// <summary>
    ///  The name of the format of a ZX81's program.
    /// </summary>
    public const string P = "P";

    /// <summary>
    ///  The name of the format of a ZX81's program with its name.
    /// </summary>
    public const string P81 = "P81";

    /// <summary>
    ///  The name of the format of a ZX80's program.
    /// </summary>
    public const string O = "O";

    /// <summary>
    ///  Creates a codec.
    /// </summary>
    /// <param name="format">One of the formats' names here.</param>
    /// <exception cref="ArgumentException">It is none of them.</exception>
    public SpectrumTapeCodec(string format = Tzx) => Format = format is Tap or AceTap or Tzx or Cdt or P or P81 or O
        ? format
        : throw new ArgumentException(
            "A Spectrum tape is written as TAP or TZX, a Jupiter Ace's as ACE TAP or TZX, a CPC's as CDT, and a ZX80's or ZX81's as TZX, P, P81 or O.",
            nameof(format));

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
        AceTap => AceTap,
        Cdt => Cdt,
        P => P,
        P81 => P81,
        O => O,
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

    /// <summary>
    ///  Reads a Jupiter Ace's tape image, TZX by its signature or else TAP.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The tape, and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The file is neither.</exception>
    public static (SpectrumTape Tape, SpectrumTapeCodec Codec) LoadAce(ReadOnlySpan<byte> image) => TzxFormat.IsTzx(image)
        ? (SpectrumTape.FromTzx(image), new(Tzx))
        : (SpectrumTape.FromAceTap(image), new(AceTap));

    /// <summary>
    ///  Reads a ZX80's or ZX81's tape: a TZX image by its signature, or else a program's file.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="path">The file, whose extension is <c>.p</c>, <c>.p81</c> or <c>.o</c>, or its name.</param>
    /// <returns>The tape, and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The file is none of them.</exception>
    public static (SpectrumTape Tape, SpectrumTapeCodec Codec) LoadZx81(ReadOnlySpan<byte> image, string path)
    {
        if (TzxFormat.IsTzx(image)) { return (SpectrumTape.FromTzx(image), new(Tzx)); }
        SpectrumTapeCodec codec = For(Path.GetExtension(path));
        return codec.Format is P or P81 or O
            ? (Zx81Tape.FromFile(image, codec.Format, Path.GetFileNameWithoutExtension(path)), codec)
            : throw new InvalidDataException("A ZX80's or ZX81's tape is a .tzx, .p, .p81, .o or .wav file.");
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != SpectrumTape.SnapshotKind)
        {
            throw new ArgumentException($"A {Format} image holds a Sinclair computer's or CPC's tape, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        if (Format is P or P81 or O) { return Zx81Tape.Encode(SpectrumTape.FromTzx(snapshot.Image.Span), Format); }
        if (Format is not (Tap or AceTap)) { return new(snapshot.Image.ToArray(), []); }

        using MemoryStream image = new();
        Span<byte> length = stackalloc byte[2];
        int others = 0;
        int pauses = 0;
        foreach (ReadOnlyMemory<byte> block in SpectrumTape.FromTzx(snapshot.Image.Span).Blocks)
        {
            ReadOnlySpan<byte> data = SpectrumTape.StandardData(block.Span);
            if (data.IsEmpty || (Format == AceTap && data.Length < 2))
            {
                others++;
                continue;
            }

            if (BinaryPrimitives.ReadUInt16LittleEndian(block.Span[1..]) != SpectrumTape.StandardPause) { pauses++; }
            if (Format == AceTap) { data = data[1..]; }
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
