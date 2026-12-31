// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;

namespace Retrocore.Machines.Sol;

/// <summary>
///  Phase-continuous CUTS FSK waveform encoder writing 8N2 frames into packed 64-sample level words at
///  <see cref="SolTextTape.CutsSampleRate"/> Hz (two samples per 4,800 Hz sub-slot).
/// </summary>
internal sealed class SolCutsWriter
{
    private readonly List<ulong> _words = [];
    private long _frames;
    private bool _output;

    /// <summary>
    ///  Appends silence (constant low level) for the given number of samples (rounded down to an even count).
    /// </summary>
    /// <param name="samples">Total duration in samples.</param>
    public void WriteSilence(int samples)
    {
        int pairs = samples / 2;
        if (pairs <= 0)
        {
            return;
        }

        _output = false;
        long totalFrames = _frames + (pairs * 2L);
        int requiredWords = (int)((totalFrames + 63) >> 6);
        while (_words.Count < requiredWords)
        {
            _words.Add(0);
        }

        _frames = totalFrames;
    }

    /// <summary>
    ///  Appends continuous mark carrier (<c>1</c> bits) for the given number of samples.
    /// </summary>
    /// <param name="samples">Total duration in samples (rounded down to whole bits).</param>
    /// <param name="slow">
    ///  <see langword="true"/> for 300-baud Kansas City mode; <see langword="false"/> for 1200 baud.
    /// </param>
    public void WriteMarkCarrier(int samples, bool slow)
    {
        int samplesPerBit = slow ? 32 : 8;
        int bits = samples / samplesPerBit;
        for (int index = 0; index < bits; index++)
        {
            WriteBit(bit: true, slow);
        }
    }

    /// <summary>
    ///  Appends one byte framed as <c>8N2</c> (start bit <c>0</c>, 8 LSB-first data bits, two stop bits <c>1</c>).
    /// </summary>
    /// <param name="value">The byte to encode.</param>
    /// <param name="slow">
    ///  <see langword="true"/> for 300-baud Kansas City mode; <see langword="false"/> for 1200 baud.
    /// </param>
    public void WriteByte(byte value, bool slow)
    {
        WriteBit(bit: false, slow);
        for (int bit = 0; bit < 8; bit++)
        {
            WriteBit(((value >> bit) & 1) != 0, slow);
        }

        WriteBit(bit: true, slow);
        WriteBit(bit: true, slow);
    }

    /// <summary>
    ///  Materializes the written samples as a clean (<see cref="LevelTape.IsDirty"/> = <see langword="false"/>)
    ///  <see cref="LevelTape"/>.
    /// </summary>
    /// <returns>The synthesized tape.</returns>
    public LevelTape ToLevelTape()
    {
        byte[] snapshot = new byte[16 + (_words.Count * 8)];
        BinaryPrimitives.WriteInt32LittleEndian(snapshot, SolTextTape.CutsSampleRate);
        BinaryPrimitives.WriteInt64LittleEndian(snapshot.AsSpan(4), _frames);
        BinaryPrimitives.WriteInt32LittleEndian(snapshot.AsSpan(12), 1);
        for (int index = 0; index < _words.Count; index++)
        {
            BinaryPrimitives.WriteUInt64LittleEndian(snapshot.AsSpan(16 + (index * 8)), _words[index]);
        }

        return LevelTape.FromSnapshot(snapshot);
    }

    private void WriteBit(bool bit, bool slow)
    {
        if (slow)
        {
            // 300 baud: 16 sub-slots/bit (2 samples/sub-slot). 1 toggles every slot; 0 toggles even slots.
            for (int slot = 0; slot < 16; slot++)
            {
                if (bit || (slot & 1) == 0)
                {
                    _output = !_output;
                }

                AppendTwoSamples(_output);
            }
        }
        else
        {
            // 1200 baud: 4 sub-slots/bit (2 samples/sub-slot). Toggle at 0; toggle at 2 when bit is 1.
            for (int slot = 0; slot < 4; slot++)
            {
                if (slot == 0 || (slot == 2 && bit))
                {
                    _output = !_output;
                }

                AppendTwoSamples(_output);
            }
        }
    }

    private void AppendTwoSamples(bool high)
    {
        // _frames is always even here because every sub-slot writes 2 samples.
        int wordIndex = (int)(_frames >> 6);
        int bitOffset = (int)(_frames & 63);
        if (wordIndex == _words.Count)
        {
            _words.Add(0);
        }

        if (high)
        {
            _words[wordIndex] |= 3UL << bitOffset;
        }

        _frames += 2;
    }
}
