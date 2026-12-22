// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;

namespace Retrocore.Media.Atari;

/// <summary>
///  A block of a turbo tape, as a <c>.cas</c> file's <c>pwm</c> chunk holds it: pulses, each a rising and a falling half,
///  whose lengths carry the data in place of the 410's two tones.
/// </summary>
/// <remarks>
///  <para>
///   The layout is A8CAS's description of the <c>.cas</c> format's (https://a8cas.sourceforge.net/format-cas.html). Lengths
///   count a base rate the last <c>pwms</c> chunk sets, which also says which half of a pulse comes first and the
///   order of a byte's bits. A turbo recorder puts a rising signal on the serial bus's DATA IN line as a 1 and a
///   falling one as a 0.
///  </para>
/// </remarks>
public sealed class AtariTurboSignal
{
    private readonly byte[] _data;

    // Where each element ends, in half samples from the block's data: a signal's pulses, a byte's or one state.
    private long[]? _ends;

    /// <summary>
    ///  Constructs a block.
    /// </summary>
    /// <param name="kind">What the data is.</param>
    /// <param name="settings">The settings of the last <c>pwms</c> chunk.</param>
    /// <param name="data">The chunk's data.</param>
    /// <param name="zeroLength">A 0 bit's pulse's length, for bytes.</param>
    /// <param name="oneLength">A 1 bit's pulse's length, for bytes.</param>
    /// <exception cref="InvalidDataException">The data is not a whole number of elements.</exception>
    public AtariTurboSignal(
        AtariTurboKind kind,
        AtariTurboSettings settings,
        byte[] data,
        byte zeroLength = 0,
        byte oneLength = 0)
    {
        ArgumentNullException.ThrowIfNull(data);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(settings.Rate, nameof(settings));
        ElementSize = kind switch
        {
            AtariTurboKind.Signals => 3,
            AtariTurboKind.Bytes => 1,
            _ => 2
        };

        if (data.Length % ElementSize != 0)
        {
            throw new InvalidDataException($"A turbo block of {kind} holds {ElementSize} bytes to each, not {data.Length} in all.");
        }

        Kind = kind;
        Settings = settings;
        ZeroLength = zeroLength;
        OneLength = oneLength;
        _data = data;
    }

    /// <summary>
    ///  Gets what the data is.
    /// </summary>
    public AtariTurboKind Kind { get; }

    /// <summary>
    ///  Gets the settings the lengths and bits follow.
    /// </summary>
    public AtariTurboSettings Settings { get; }

    /// <summary>
    ///  Gets the chunk's data.
    /// </summary>
    public ReadOnlySpan<byte> Data => _data;

    /// <summary>
    ///  Gets a 0 bit's pulse's length, for bytes.
    /// </summary>
    public byte ZeroLength { get; }

    /// <summary>
    ///  Gets a 1 bit's pulse's length, for bytes.
    /// </summary>
    public byte OneLength { get; }

    /// <summary>
    ///  Gets the block's length in seconds, without the silence before it.
    /// </summary>
    public double Duration => Ends() is [.., long last] ? last / HalfRate : 0;

    // The bytes of data to each element.
    private int ElementSize { get; }

    private double HalfRate => Settings.Rate * 2.0;

    /// <summary>
    ///  Gets the level at a time into the block, and when it next changes.
    /// </summary>
    /// <param name="seconds">The time since the block's data began.</param>
    /// <param name="until">The time up to which the level holds; infinite past the block's end.</param>
    /// <returns>The level: 1 while the signal rises, and past the block's end.</returns>
    public bool LevelAt(double seconds, out double until)
    {
        until = double.PositiveInfinity;
        long[] ends = Ends();
        double time = seconds * HalfRate;
        int element = Array.BinarySearch(ends, (long)Math.Floor(time));

        // An element ends where the next begins; those with no length are passed over.
        if (element < 0) { element = ~element; }
        while (element < ends.Length && ends[element] <= time) { element++; }
        if (element >= ends.Length) { return true; }

        long start = element == 0 ? 0 : ends[element - 1];
        bool falling;
        long end;
        switch (Kind)
        {
            case AtariTurboKind.States:
                falling = Settings.FallsFirst == ((element & 1) == 0);
                end = ends[element];
                break;
            case AtariTurboKind.Signals:
                // Half a pulse of n samples is n half samples.
                int length = _data[element * 3];
                long half = (long)((time - start) / length);
                falling = Settings.FallsFirst == ((half & 1) == 0);
                end = start + ((half + 1) * length);
                break;
            default:
                byte value = _data[element];
                end = start;
                falling = false;
                for (int bit = 0; bit < 8 && end <= time; bit++)
                {
                    int shift = Settings.HighBitFirst ? 7 - bit : bit;
                    int pulse = ((value >> shift) & 1) == 0 ? ZeroLength : OneLength;
                    falling = Settings.FallsFirst == (time < end + pulse);
                    end += time < end + pulse ? pulse : pulse * 2;
                }

                break;
        }

        until = end / HalfRate;
        return !falling;
    }

    // Works out where the elements end, once.
    private long[] Ends()
    {
        if (_ends is not null) { return _ends; }
        long[] ends = new long[_data.Length / ElementSize];
        long total = 0;
        for (int element = 0; element < ends.Length; element++)
        {
            ReadOnlySpan<byte> data = _data.AsSpan(element * ElementSize, ElementSize);
            switch (Kind)
            {
                case AtariTurboKind.Signals:
                    total += data[0] * 2L * BinaryPrimitives.ReadUInt16LittleEndian(data[1..]);
                    break;
                case AtariTurboKind.States:
                    total += BinaryPrimitives.ReadUInt16LittleEndian(data) * 2L;
                    break;
                default:
                    int ones = BitOperations.PopCount(data[0]);
                    total += 2L * ((ones * OneLength) + ((8 - ones) * ZeroLength));
                    break;
            }

            ends[element] = total;
        }

        _ends = ends;
        return ends;
    }
}
