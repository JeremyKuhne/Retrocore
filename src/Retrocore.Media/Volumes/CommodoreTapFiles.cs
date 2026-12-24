// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a TAP image of a Commodore's tape, which can be changed.
/// </summary>
internal sealed class CommodoreTapFiles : CommodoreTapeFiles
{
    private readonly byte[] _image;
    private readonly int _length;
    private double[]? _seconds;

    private CommodoreTapFiles(byte[] image, byte[] data, CommodoreTapeContents found)
        : base(data, found)
    {
        _image = image;
        _length = data.Length;
        if (BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(16)) > (uint)data.Length)
        {
            Report("The image is cut short: its header says that it has more.");
        }
    }

    /// <summary>
    ///  Opens an image.
    /// </summary>
    /// <param name="image">The TAP image.</param>
    /// <returns>The volume, which can have no files.</returns>
    /// <exception cref="InvalidDataException">It is of a version that is not read, or ends inside a pulse.</exception>
    internal static CommodoreTapFiles Open(byte[] image)
    {
        if (!TapFormat.IsTap(image) || image.Length < TapFormat.HeaderLength || image[12] > 1)
        {
            throw new InvalidDataException("The file is no TAP image of version 0 or 1.");
        }

        int length = (int)Math.Min(BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(16)), (uint)(image.Length - TapFormat.HeaderLength));
        byte[] data = image[TapFormat.HeaderLength..(TapFormat.HeaderLength + length)];
        return new(image, data, Find(image, data));
    }

    private static CommodoreTapeContents Find(byte[] image, byte[] data)
    {
        (List<int> pulses, List<int> places) = TapFormat.Pulses(data, image[12], TapFormat.Clock(image[13], image[14]));
        return Find([.. pulses], places, data.Length);
    }

    /// <inheritdoc/>
    protected override CommodoreTapeContents Find(byte[] tape) => Find(_image, tape);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <inheritdoc/>
    protected override bool HasFixedPrograms => _image[13] != TapFormat.PetMachine;

    /// <summary>
    ///  Gets the bytes that play in a second, which is no one number: <see cref="SecondsAt"/> adds up the pulses.
    /// </summary>
    protected override double BytesPerSecond => throw new NotSupportedException();

    /// <inheritdoc/>
    protected override double SecondsAt(int at)
    {
        if (_seconds is null)
        {
            (List<int> pulses, List<int> places) = TapFormat.Pulses(Image, _image[12], TapFormat.Clock(_image[13], _image[14]));
            _seconds = new double[_length + 1];
            double time = 0;
            for (int pulse = 0; pulse < pulses.Count; pulse++)
            {
                _seconds[places[pulse]] = time;
                time += pulses[pulse] / 1e6;
            }

            _seconds[_length] = time;
        }

        return _seconds[at];
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each pulse is a byte, in units of 8 of the machine's cycles, as both versions of the format have them.
    ///  </para>
    /// </remarks>
    protected override byte[] Encode(List<int> pulses)
    {
        double units = TapFormat.Clock(_image[13], _image[14]) / 8e6;
        return [.. pulses.Select(pulse => (byte)Math.Clamp((int)Math.Round(pulse * units), 1, 255))];
    }

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape)
    {
        // What is after the pulses is none of the format's, and stays.
        byte[] image = [.. _image.AsSpan(0, TapFormat.HeaderLength), .. tape, .. _image.AsSpan(TapFormat.HeaderLength + _length)];
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(16), (uint)tape.Length);
        return image;
    }
}
