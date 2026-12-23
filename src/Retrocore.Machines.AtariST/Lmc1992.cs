// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The STE's LMC1992, a volume and tone control for its two sound channels, which takes its settings on a serial line.
/// </summary>
/// <remarks>
///  <para>
///   National's data sheet isn't among the documents, so this is what Atari's says of the chip [1]: a command is the
///   chip's address, <c>10</c>, and 9 bits, three for the setting and up to six for its value. The volumes and the tone
///   controls go in steps of 2 dB, and a value above the highest is the highest. A command to another address does
///   nothing.
///  </para>
///  <para>
///   The document doesn't give the settings at power-up, which are taken as no attenuation, flat, and the sound chip
///   mixed in. The bass and the treble are kept and not heard: the document gives their gain at 50 Hz and 15 kHz, and
///   not their curves.
///  </para>
///  <para>
///   Reference: [1] <em>STE Developer Addendum</em> (Atari, 25 May 1989), "Volume and Tone Control".
///  </para>
/// </remarks>
public sealed class Lmc1992
{
    private const int Address = 2;
    private const int AddressBits = 2;
    private const int DataBits = 9;
    private const int LoudestMaster = 40;
    private const int LoudestChannel = 20;
    private const int MostTone = 12;
    private const int FlatTone = 6;
    private const int DecibelsPerStep = 2;

    private int _master = LoudestMaster;
    private int _left = LoudestChannel;
    private int _right = LoudestChannel;
    private int _treble = FlatTone;
    private int _bass = FlatTone;

    /// <summary>
    ///  Creates the chip at power-up.
    /// </summary>
    internal Lmc1992() => SetGains();

    /// <summary>
    ///  Gets the master volume in decibels, from -80 to 0.
    /// </summary>
    public int MasterVolume => (_master - LoudestMaster) * DecibelsPerStep;

    /// <summary>
    ///  Gets the left channel's volume in decibels, from -40 to 0, below the master's.
    /// </summary>
    public int LeftVolume => (_left - LoudestChannel) * DecibelsPerStep;

    /// <summary>
    ///  Gets the right channel's volume in decibels, from -40 to 0, below the master's.
    /// </summary>
    public int RightVolume => (_right - LoudestChannel) * DecibelsPerStep;

    /// <summary>
    ///  Gets the treble in decibels, from -12 to 12.
    /// </summary>
    public int Treble => (_treble - FlatTone) * DecibelsPerStep;

    /// <summary>
    ///  Gets the bass in decibels, from -12 to 12.
    /// </summary>
    public int Bass => (_bass - FlatTone) * DecibelsPerStep;

    /// <summary>
    ///  Gets how the sound chip is mixed in: 0 is at -12 dB, 1 is whole and 2 is not. Atari reserves 3, which mixes
    ///  nothing here.
    /// </summary>
    public int Mix { get; private set; } = 1;

    /// <summary>
    ///  Gets what the left channel's level is multiplied by.
    /// </summary>
    internal float LeftGain { get; private set; }

    /// <summary>
    ///  Gets what the right channel's level is multiplied by.
    /// </summary>
    internal float RightGain { get; private set; }

    /// <summary>
    ///  Gets what the sound chip's level is multiplied by before the volumes.
    /// </summary>
    internal float MixGain { get; private set; }

    /// <summary>
    ///  Takes a command.
    /// </summary>
    /// <param name="bits">The bits that were sent, the first the highest.</param>
    /// <param name="count">
    ///  How many there were. The first two are the address and the last nine the data; those between, if any, count for
    ///  nothing, and fewer than eleven are no command.
    /// </param>
    internal void Receive(int bits, int count)
    {
        if (count < AddressBits + DataBits || bits >> (count - AddressBits) != Address) { return; }
        int value = bits & 0x3F;
        switch ((bits >> 6) & 7)
        {
            case 0:
                Mix = value & 3;
                break;
            case 1:
                _bass = Math.Min(value & 0xF, MostTone);
                break;
            case 2:
                _treble = Math.Min(value & 0xF, MostTone);
                break;
            case 3:
                _master = Math.Min(value, LoudestMaster);
                break;
            case 4:
                _right = Math.Min(value & 0x1F, LoudestChannel);
                break;
            case 5:
                _left = Math.Min(value & 0x1F, LoudestChannel);
                break;
        }

        SetGains();
    }

    private void SetGains()
    {
        LeftGain = Gain(MasterVolume + LeftVolume);
        RightGain = Gain(MasterVolume + RightVolume);
        MixGain = Mix switch
        {
            0 => Gain(-12),
            1 => 1,
            _ => 0
        };
    }

    private static float Gain(int decibels) => MathF.Pow(10, decibels / 20f);
}
