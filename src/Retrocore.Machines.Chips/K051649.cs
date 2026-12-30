// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Konami's 051649, the sound half of the chip its MSX cartridges call the SCC: five channels that each play 32 signed
///  samples from a RAM in a loop.
/// </summary>
/// <remarks>
///  <para>
///   A channel's period register holds 12 bits, and it takes the next of its 32 samples every period + 1 clocks, so it
///   sounds at clock / (32 x (period + 1)). Its volume is 0 to 15, in equal steps, and one register turns the channels
///   on and off. The fourth and fifth channels play the same samples.
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$00</c>-<c>$7F</c> are the four lists of samples, read and written.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$80</c>-<c>$89</c> are the channels' periods, two bytes each from the low one, written only.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$8A</c>-<c>$8E</c> are the channels' volumes, written only.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$8F</c>'s bits 0 to 4 turn the channels on, written only.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$90</c>-<c>$9F</c> are <c>$80</c>-<c>$8F</c> again.
///    </description>
///   </item>
///  </list>
///  <para>
///   The test register at <c>$E0</c>-<c>$FF</c>, which games leave alone, isn't modeled. A new period counts from the
///   next sample on, and a channel that is off keeps its place. MAME stops a channel whose period is under 9; here it
///   plays on, above 12 kHz.
///  </para>
/// </remarks>
public sealed class K051649
{
    /// <summary>
    ///  The channels.
    /// </summary>
    public const int Channels = 5;

    private const int Samples = 32;

    private readonly sbyte[] _samples = new sbyte[4 * Samples];
    private readonly int[] _periods = new int[Channels];
    private readonly int[] _volumes = new int[Channels];
    private readonly int[] _clocks = new int[Channels];
    private readonly int[] _positions = new int[Channels];
    private int _sum;
    private byte _on;

    /// <summary>
    ///  Gets or sets what is called before a write or a reset, for a mixer that runs the chip later to catch it up.
    /// </summary>
    internal Action? Changing { get; set; }

    /// <summary>
    ///  Gets the clocks before the next that can change <see cref="Output"/>, or <see cref="int.MaxValue"/> while every
    ///  channel is off and only a write can.
    /// </summary>
    internal int QuietClocks
    {
        get
        {
            int quiet = int.MaxValue;
            for (int channel = 0; channel < Channels; channel++)
            {
                if ((_on & (1 << channel)) != 0) { quiet = Math.Min(quiet, _clocks[channel]); }
            }

            return quiet;
        }
    }

    /// <summary>
    ///  Gets the channels' sum, -1 to 1 if all five play their loudest.
    /// </summary>
    public float Output => _sum / (float)(Channels * 128 * 15);

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="offset">The register, whose low 8 bits count.</param>
    /// <returns>A sample, or <c>$FF</c> from the other registers.</returns>
    public byte Read(int offset)
    {
        int register = offset & 0xFF;
        return register < _samples.Length ? (byte)_samples[register] : (byte)0xFF;
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="offset">The register, whose low 8 bits count.</param>
    /// <param name="value">The value.</param>
    public void Write(int offset, byte value)
    {
        Changing?.Invoke();
        int register = offset & 0xFF;
        if (register < _samples.Length)
        {
            _samples[register] = (sbyte)value;
        }
        else if (register < 0xA0)
        {
            register &= 0x0F;
            switch (register)
            {
                case < 2 * Channels when (register & 1) == 0:
                    _periods[register >> 1] = (_periods[register >> 1] & 0xF00) | value;
                    return;
                case < 2 * Channels:
                    _periods[register >> 1] = (_periods[register >> 1] & 0x0FF) | ((value & 0x0F) << 8);
                    return;
                case < 3 * Channels:
                    _volumes[register - (2 * Channels)] = value & 0x0F;
                    break;
                default:
                    _on = (byte)(value & 0x1F);
                    break;
            }
        }
        else
        {
            return;
        }

        Mix();
    }

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void Tick()
    {
        bool moved = false;
        for (int channel = 0; channel < Channels; channel++)
        {
            if ((_on & (1 << channel)) == 0 || --_clocks[channel] >= 0) { continue; }
            _clocks[channel] = _periods[channel];
            _positions[channel] = (_positions[channel] + 1) % Samples;
            moved = true;
        }

        if (moved) { Mix(); }
    }

    /// <summary>
    ///  Runs some clocks, as that many calls to <see cref="Tick"/> would.
    /// </summary>
    /// <param name="clocks">The clocks, zero or more.</param>
    internal void Advance(int clocks)
    {
        bool moved = false;
        for (int channel = 0; channel < Channels; channel++)
        {
            if ((_on & (1 << channel)) == 0) { continue; }
            if (clocks <= _clocks[channel])
            {
                _clocks[channel] -= clocks;
                continue;
            }

            // The first step, and then one each period and a clock.
            int after = clocks - _clocks[channel] - 1;
            int turn = _periods[channel] + 1;
            _clocks[channel] = _periods[channel] - (after % turn);
            _positions[channel] = (_positions[channel] + 1 + (after / turn)) % Samples;
            moved = true;
        }

        if (moved) { Mix(); }
    }

    /// <summary>
    ///  Silences the chip: its registers become 0, and its samples stay.
    /// </summary>
    public void Reset()
    {
        Changing?.Invoke();
        Array.Clear(_periods);
        Array.Clear(_volumes);
        Array.Clear(_clocks);
        Array.Clear(_positions);
        _on = 0;
        Mix();
    }

    private void Mix()
    {
        int sum = 0;
        for (int channel = 0; channel < Channels; channel++)
        {
            if ((_on & (1 << channel)) == 0) { continue; }
            sum += _samples[(Math.Min(channel, 3) * Samples) + _positions[channel]] * _volumes[channel];
        }

        _sum = sum;
    }
}
