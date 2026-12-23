// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto's music hardware: the digital-to-analog converter, as 48 kHz samples, and the organ keyboard, with no key
///  held.
/// </summary>
/// <remarks>
///  <para>
///   The <i>Alto Hardware Manual</i>'s list of I/O addresses has the converter at 177776B and the organ keyboard at
///   177140B-177157B, and <i>Reserved Alto Memory Locations</i> (January 1975) gives both to Kaehler, but no known
///   document describes the boards. (The manual's list also gives 177776B and 177777B to a converter with a joystick,
///   which isn't here.) What is here is what the Smalltalk-72 music system, their one known program, does
///   with them: its microcode in the memory refresh task stores a sample every second scan line, about 13,000 a second,
///   of 16 bits around 100000B. The converter holds each until the next. Its output's polarity and filter aren't known.
///  </para>
///  <para>
///   The organ keyboard has 16 words. That a key is one of a word's upper six bits and reads 0 while held, and that the
///   bits below read 0, is from ContrAlto 2's <c>OrganKeyboard.cs</c> (BSD 3-Clause, Living Computers: Museum+Labs and
///   Josh Dersch), which has no keys either. The music system reads the keyboard as it plays, and is silent if there is
///   none, as it takes an Alto I's 0 for keys held.
///  </para>
/// </remarks>
public sealed class AltoAudio
{
    /// <summary>
    ///  The converter's address, 177776B, which takes stores.
    /// </summary>
    public const ushort ConverterAddress = 0xFFFE;

    /// <summary>
    ///  The organ keyboard's first address, 177140B.
    /// </summary>
    public const ushort OrganAddress = 0xFE60;

    /// <summary>
    ///  The organ keyboard's words.
    /// </summary>
    public const int OrganWords = 16;

    /// <summary>
    ///  What an organ keyboard word reads with none of its keys held.
    /// </summary>
    public const ushort NoOrganKeys = 0xFC00;

    // The value in the middle of the converter's range.
    private const int Middle = 0x8000;

    private readonly PcmIntegrator _pcm;
    private ulong _cycle;
    private float _level;

    /// <summary>
    ///  Creates the hardware.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    internal AltoAudio(int sampleRate = 48000) =>
        _pcm = new(sampleRate, new ClockRate(1_000_000_000, AltoDiskController.NanosecondsPerCycle));

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets the last word stored in the converter.
    /// </summary>
    public ushort Value { get; private set; } = Middle;

    /// <summary>
    ///  Stores a word in the converter.
    /// </summary>
    /// <param name="cycle">The processor's cycle.</param>
    /// <param name="value">The word.</param>
    internal void Store(ulong cycle, ushort value)
    {
        Advance(cycle);
        Value = value;
        _level = (value - Middle) / (float)Middle;
    }

    /// <summary>
    ///  Sends the samples to a sink from here on, or to none.
    /// </summary>
    /// <param name="cycle">The processor's cycle.</param>
    /// <param name="sink">The sink, or null.</param>
    internal void Attach(ulong cycle, IAudioSink? sink)
    {
        Advance(cycle);
        _pcm.Sink = sink;
    }

    /// <summary>
    ///  Sends the sink the samples made up to a cycle.
    /// </summary>
    /// <param name="cycle">The processor's cycle.</param>
    internal void Flush(ulong cycle)
    {
        Advance(cycle);
        _pcm.Flush();
    }

    // Holds the converter's level up to a cycle.
    private void Advance(ulong cycle)
    {
        ulong ticks = cycle - _cycle;
        _cycle = cycle;
        while (ticks > 0)
        {
            int run = (int)Math.Min(ticks, int.MaxValue);
            _pcm.Advance(run, _level);
            ticks -= (ulong)run;
        }
    }
}
