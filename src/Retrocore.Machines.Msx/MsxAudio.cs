// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's sound: the AY-3-8910 at half the Z80's clock, the 8255's software sound bit, which the BIOS clicks for a
///  key, and a cartridge's sound chip; mono, at 48 kHz.
/// </summary>
/// <remarks>
///  <para>
///   On the SVI-728 the sound chip reaches the mixer through 4.7K and the sound bit through 56K (STM-728-004), so the
///   bit is taken as a twelfth of the chip's full output, as if both swung as far. Each sample is the output averaged
///   over the sample's time.
///  </para>
///  <para>
///   A cartridge's sound joins through 56K. How far a cartridge swings isn't in the manual, so a channel of the SCC
///   at its loudest is taken to be as loud as one of the AY-3-8910's.
///  </para>
///  <para>
///   The FS-A1WX's YM2413 swings about an eighteenth of 2 volts a channel (its application manual's DC characteristics, a channel
///   driving the output for one of a sample's 18 slots), which the schematic's op amps, IC6, amplify 330K / 51.7K times and
///   then mix through 47K where the sound chip has 56K: 0.7 volts. The sound chip's own swing there isn't in the
///   documents, so a channel of each at its loudest is taken to be as loud, and the rest is the SVI-728's. The FS-A1ST's
///   levels are taken from it, with its PCM sound's by the parts around IC2, IC3 and IC8 on its schematic (its technical
///   guide, page 21, with their values on page 38).
///  </para>
///  <para>
///   The CX5M's FM unit has a stereo output of its own, and mixes both sides into the computer's (its schematic, and the
///   computer's service manual, page 29), which is what is heard here. How far the chips swing isn't in the documents.
///  </para>
/// </remarks>
public sealed class MsxAudio
{
    // 4.7K / 56K.
    private const float ClickLevel = 4.7f / 56;

    // A channel of the SCC swings two fifths of the chip's output, which this makes the third that one of the
    // AY-3-8910's three does.
    private const float CartridgeLevel = 5f / 6;

    // A channel of the YM2413 swings two ninths of the chip's output, which this makes that third too.
    private const float MusicLevel = 3f / 2;

    // The FS-A1ST's converter swings 5 volts and joins through 150K: 33 µA. A channel of its YM2413 swings a ninth of a
    // volt, amplified 56K / 9.4K times, and joins through 39K: 17 µA. That channel being a third of the chip's output,
    // the converter is about two thirds of it.
    private const float PcmLevel = 2f / 3;

    // At its loudest, a side of the CX5M's YM2151 is taken to swing 1.25 volts to both sides of its middle, which the
    // unit amplifies 22K / 9.4K times. Both sides join through 1K each and the computer's 4.7K, and the amplifier behind
    // that has 4.7K too: 2.65 volts. A channel of the YM2149 is taken to swing 1 volt in all, of which 1K, 470 and 1.2K leave
    // that amplifier's 1 volt, and all three together 3.
    private const float FmLevel = 0.9f;

    private readonly PcmIntegrator _pcm;
    private bool _half;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is above the Z80's clock.</exception>
    public MsxAudio(int sampleRate = 48000) =>
        _pcm = new(sampleRate, ClockRate.FromHertz(MsxTiming.ClockHertz));

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public Ay38910 Chip { get; } = new();

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's YM2413, or null for another model.
    /// </summary>
    public Ym2413? Music { get; internal set; }

    /// <summary>
    ///  Gets the YM2151 of the CX5M's FM unit, which runs it, or null for none.
    /// </summary>
    internal Ym2151? FmUnit { get; set; }

    /// <summary>
    ///  Gets the FS-A1ST's system IC, for its PCM sound and its mute, or null for another model.
    /// </summary>
    internal MsxS1990? System { get; set; }

    /// <summary>
    ///  Gets the sample rate in hertz.
    /// </summary>
    public int SampleRate => _pcm.SampleRate;

    /// <summary>
    ///  Gets or sets where samples go; null turns sound off.
    /// </summary>
    public IAudioSink? Sink
    {
        get => _pcm.Sink;
        set => _pcm.Sink = value;
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush() => _pcm.Flush();

    /// <summary>
    ///  Runs one Z80 clock.
    /// </summary>
    /// <param name="soundBit">The 8255's software sound bit.</param>
    /// <param name="cartridge">The cartridge's sound chip, or null for none.</param>
    /// <param name="second">The second cartridge's, or null for none.</param>
    internal void Tick(bool soundBit, K051649? cartridge, K051649? second)
    {
        _half = !_half;
        if (_half) { Chip.Tick(); }
        cartridge?.Tick();
        second?.Tick();
        Music?.Tick();
        _pcm.Tick(_pcm.Listening && System?.IsAudible != false
            ? Chip.Output
                + (soundBit ? ClickLevel : 0)
                + (((cartridge?.Output ?? 0) + (second?.Output ?? 0)) * CartridgeLevel)
                + ((Music?.Output ?? 0) * MusicLevel)
                + (FmUnit is { } fm ? (fm.Left + fm.Right) / 2 * FmLevel : 0)
                + ((System?.SoundLevel ?? 0) * PcmLevel)
            : 0);
    }
}
