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
    // unit amplifies 22K / 9.4K times. Both sides join through 1K each and the computer's 4.7K, and the amplifier
    // behind that has 4.7K too: 2.65 volts. A channel of the YM2149 is taken to swing 1 volt in all, of which 1K, 470
    // and 1.2K leave that amplifier's 1 volt, and all three together 3.
    private const float FmLevel = 0.9f;

    // Bounds the work of the next observation.
    private const int MostOwed = 4096;

    // At 48 kHz a clock is 9,600 of a sample's 715,909 parts, so sums of the levels, which are floats, are exact in the
    // integrator's doubles but for their last bits, which a float sample drops. MsxAudioTraceTests compares the samples.
    private readonly PcmIntegrator _pcm;
    private readonly Ay38910 _chip = new();
    private Ym2413? _music;
    private K051649? _cartridge;
    private K051649? _second;
    private bool _half;

    // The clocks not run yet, and how many there can be.
    private int _owed;
    private int _due = MostOwed;

    // What the other sources gave in the clocks not run yet.
    private float _click;
    private float _fm;
    private float _converter;
    private bool _isMuted;

    /// <summary>
    ///  Creates the sound output.
    /// </summary>
    /// <param name="sampleRate">The sample rate in hertz.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate is above the Z80's clock.</exception>
    public MsxAudio(int sampleRate = 48000) =>
        _pcm = new(sampleRate, ClockRate.FromHertz(MsxTiming.ClockHertz));

    /// <summary>
    ///  Gets the sound chip as it is now. Get it again after the machine has run, rather than keep it.
    /// </summary>
    public Ay38910 Chip
    {
        get
        {
            CatchUp();
            return _chip;
        }
    }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's YM2413 as it is now, or null for another model. Get it again after the machine
    ///  has run, rather than keep it.
    /// </summary>
    public Ym2413? Music
    {
        get
        {
            CatchUp();
            return _music;
        }
        internal set
        {
            CatchUp();
            _music = value;
        }
    }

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
        set
        {
            CatchUp();
            _pcm.Sink = value;
            FindNextBlock();
        }
    }

    /// <summary>
    ///  Sends buffered samples to the sink.
    /// </summary>
    public void Flush()
    {
        CatchUp();
        _pcm.Flush();
        FindNextBlock();
    }

    /// <summary>
    ///  Runs one Z80 clock, now or when a block of samples is due or something looks.
    /// </summary>
    /// <param name="soundBit">The 8255's software sound bit.</param>
    /// <param name="cartridge">The cartridge's sound chip, or null for none.</param>
    /// <param name="second">The second cartridge's, or null for none.</param>
    internal void Tick(bool soundBit, K051649? cartridge, K051649? second)
    {
        float click = soundBit ? ClickLevel : 0;
        if (click != _click)
        {
            CatchUp();
            _click = click;
        }

        if (FmUnit is not null || System is not null) { FollowOthers(); }
        if (cartridge != _cartridge || second != _second) { ChangeCartridges(cartridge, second); }
        if (++_owed >= _due) { CatchUp(); }
    }

    private void ChangeCartridges(K051649? cartridge, K051649? second)
    {
        CatchUp();
        _cartridge?.Changing = null;
        _second?.Changing = null;
        _cartridge = cartridge;
        _second = second;
        _cartridge?.Changing = CatchUp;
        _second?.Changing = CatchUp;
    }

    // Takes the levels of the sources that others run, for the clocks from this one on.
    private void FollowOthers()
    {
        float fm = FmUnit is { } unit ? (unit.Left + unit.Right) / 2 * FmLevel : 0;
        float converter = (System?.SoundLevel ?? 0) * PcmLevel;
        bool isMuted = System?.IsAudible == false;
        if (fm == _fm && converter == _converter && isMuted == _isMuted) { return; }
        CatchUp();
        _fm = fm;
        _converter = converter;
        _isMuted = isMuted;
    }

    private void CatchUp()
    {
        if (_owed == 0) { return; }
        int clocks = _owed;
        _owed = 0;
        if (!_pcm.Listening || _isMuted)
        {
            PassHalves(clocks);
            AdvanceOthers(clocks);
            _pcm.Advance(clocks, 0);
        }
        else
        {
            while (clocks > 0)
            {
                int quiet = PassQuiet(clocks);
                if (quiet == 0)
                {
                    RunClock();
                    clocks--;
                    continue;
                }

                AdvanceOthers(quiet);
                _pcm.Advance(quiet, Level());
                clocks -= quiet;
            }
        }

        FindNextBlock();
    }

    // Runs the sound chip through some clocks, which has every other one.
    private void PassHalves(int clocks)
    {
        _chip.Advance((clocks + (_half ? 0 : 1)) / 2);
        _half ^= (clocks & 1) != 0;
    }

    // Runs the sound chip through the clocks before the next that can change what is heard, and gives how many.
    private int PassQuiet(int most)
    {
        int clocks = most;
        if (_music is not null) { clocks = Math.Min(clocks, _music.QuietClocks); }
        if (_cartridge is not null) { clocks = Math.Min(clocks, _cartridge.QuietClocks); }
        if (_second is not null) { clocks = Math.Min(clocks, _second.QuietClocks); }
        if (_chip.IsSteady)
        {
            PassHalves(clocks);
            return clocks;
        }

        int halves = (clocks + (_half ? 0 : 1)) / 2;
        int passed = _chip.PassQuiet(halves);
        if (passed < halves) { clocks = (2 * passed) + (_half ? 1 : 0); }
        _half ^= (clocks & 1) != 0;
        return clocks;
    }

    private void AdvanceOthers(int clocks)
    {
        _music?.Advance(clocks);
        _cartridge?.Advance(clocks);
        _second?.Advance(clocks);
    }

    private void RunClock()
    {
        _half = !_half;
        if (_half) { _chip.Tick(); }
        _music?.Tick();
        _cartridge?.Tick();
        _second?.Tick();
        _pcm.Tick(Level());
    }

    private float Level() => _chip.Output
        + _click
        + (((_cartridge?.Output ?? 0) + (_second?.Output ?? 0)) * CartridgeLevel)
        + ((_music?.Output ?? 0) * MusicLevel)
        + _fm
        + _converter;

    // A full block goes to the sink in the clock that fills it, which is the last one owed.
    private void FindNextBlock() => _due = (int)Math.Min(_pcm.TicksUntilFlush, MostOwed);
}
