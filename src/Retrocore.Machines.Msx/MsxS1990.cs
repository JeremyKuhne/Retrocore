// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The turbo R's system IC, ASCII's S1990, as programs see it: the register that chooses between the Z80 and the R800,
///  the system timer, the PCM sound's converter and the PAUSE key.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>MSX-Datapack</i> volume 3 (the modes, section 3.1; the timer, 7.1; PCM, 7.2), the <i>MSX
///   turbo R Technical Handbook</i>, chapter 1, the pins and schematic in Panasonic's <i>FS-A1ST Technical Guide</i>
///   (pages 19 to 21, 34 and 35) and the use the FS-A1ST's own ROM makes of the ports that they don't describe:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$A4</c>. Written: the converter's level. Read: in bits 0 and 1, a count that goes up every 63.5 µs.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$A5</c>. Bit 0 holds what is written at <c>$A4</c> until the count goes up, and lets the write clear the
///     count; bit 1 lets the whole machine be heard; bit 2 connects the filter to the sample and hold circuit, not
///     ground; bit 3 gives the filter the microphone, not the converter; bit 4 holds the sample. They read back, and
///     bit 7 is 1 while the converter's level is below the sample's. Equal ones count as that here, so silence is
///     recorded as silence.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$A7</c>. Read: bit 0 is 1 while the PAUSE key has the machine paused. Written: bit 0 is the pause light, bit 7
///     the turbo light, and bit 1 lets the key stop the Z80. The BIOS sets it in the Z80's mode only, and in the others
///     its interrupt routine waits for the key itself.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$E4</c> selects a register of <c>$E5</c>. In 5, bit 6 is the front switch, 1 for the built-in programs. In
///     6, bit 5 is 1 for the Z80 and 0 for the R800, and bit 6 is 0 to put the RAM's last 64K in place of the ROMs.
///     The others read 0 here; the handbook takes these ports for the factory's tests.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$E6</c> and <c>$E7</c>, the low and high byte of a count that goes up every 3.911 µs, 14 of the Z80's clocks.
///     A write at <c>$E6</c> clears it. That its divider runs on through that, as the PCM count's
///     does, is a choice.
///    </description>
///   </item>
///  </list>
///  <para>
///   No microphone is connected, so its level is the silent one, <c>$80</c>. The filters aren't modeled.
///  </para>
/// </remarks>
public sealed class MsxS1990
{
    /// <summary>
    ///  The converter's level for silence.
    /// </summary>
    public const byte Silence = 0x80;

    // The timer's and the PCM count's periods in the Z80's clocks: 3.911 µs, and 63.4 for the documents' 63.5.
    private const int TimerPeriod = 14;
    private const int SamplePeriod = 227;

    // Register 6.
    private const byte ModeRegister = 6;
    private const byte Z80Selected = 0x20;
    private const byte RomSelected = 0x40;

    // Port $A5.
    private const byte DoubleBuffer = 0x01;
    private const byte Audible = 0x02;
    private const byte FilterSampled = 0x04;
    private const byte MicrophoneFiltered = 0x08;
    private const byte HoldSample = 0x10;
    private const byte LevelBelowSample = 0x80;

    private byte _register;
    private byte _mode;
    private byte _pause;
    private byte _sound;
    private byte _written;
    private byte _held;
    private long _timerZero;
    private long _sampleZero;

    /// <summary>
    ///  Creates the chip, reset.
    /// </summary>
    internal MsxS1990() => Reset();

    /// <summary>
    ///  Gets whether the R800 runs, and not the Z80.
    /// </summary>
    public bool IsR800Selected => (_mode & Z80Selected) == 0;

    /// <summary>
    ///  Gets whether the RAM's last 64K stands in for the ROMs of BASIC and its extensions, and takes no write.
    /// </summary>
    public bool IsRomInRam => (_mode & RomSelected) == 0;

    /// <summary>
    ///  Gets or sets whether the front switch is on, so that a start goes to the built-in programs and not to BASIC.
    /// </summary>
    public bool ProgramSwitch { get; set; }

    /// <summary>
    ///  Gets or sets whether the PAUSE key has the machine paused: pressing it once pauses, and again goes on.
    /// </summary>
    public bool IsPaused { get; set; }

    /// <summary>
    ///  Gets whether the PAUSE key holds the Z80, which it can only while that is the processor that runs.
    /// </summary>
    public bool HoldsZ80 => IsPaused && (_pause & 0x02) != 0 && !IsR800Selected;

    /// <summary>
    ///  Gets whether the pause light is on. That it is while the key holds the Z80, whose program can't turn it on
    ///  then, is a choice: the documents don't say.
    /// </summary>
    public bool PauseLight => HoldsZ80 || (_pause & 0x01) != 0;

    /// <summary>
    ///  Gets whether the turbo light is on, which programs turn on with the R800.
    /// </summary>
    public bool TurboLight => (_pause & 0x80) != 0;

    /// <summary>
    ///  Gets whether the machine's sound is heard. While PAUSE holds the Z80 it isn't, which is taken from the chip's
    ///  diagram, where MUTING comes from the pause control.
    /// </summary>
    public bool IsAudible => (_sound & Audible) != 0 && !HoldsZ80;

    /// <summary>
    ///  Gets the level the converter puts out.
    /// </summary>
    public byte Level { get; private set; }

    /// <summary>
    ///  Gets what the converter adds to the sound, 1 for its whole swing: nothing while the microphone has the filter
    ///  between them.
    /// </summary>
    internal float SoundLevel => (_sound & MicrophoneFiltered) != 0 ? 0 : (Level - Silence) / 255f;

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="clock">The most recent board clock.</param>
    /// <returns>The byte, or null for a port that isn't this chip's to read.</returns>
    internal byte? Read(int port, long clock) => port switch
    {
        0xA4 => (byte)((clock / SamplePeriod - _sampleZero) & 3),
        0xA5 => (byte)(_sound | (Level <= Sample ? LevelBelowSample : 0)),
        0xA7 => (byte)(IsPaused ? 1 : 0),
        0xE5 => ReadRegister(),
        0xE6 => (byte)(clock / TimerPeriod - _timerZero),
        0xE7 => (byte)((clock / TimerPeriod - _timerZero) >> 8),
        _ => null
    };

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    /// <param name="clock">The most recent board clock.</param>
    /// <returns>Whether the port is this chip's to write.</returns>
    internal bool Write(int port, byte value, long clock)
    {
        switch (port)
        {
            case 0xA4:
                WriteLevel(value, clock);
                return true;
            case 0xA5:
                WriteSound(value);
                return true;
            case 0xA7:
                _pause = value;
                return true;
            case 0xE4:
                _register = value;
                return true;
            case 0xE5:
                if (_register == ModeRegister) { _mode = (byte)(value & (Z80Selected | RomSelected)); }
                return true;
            case 0xE6:
                _timerZero = clock / TimerPeriod;
                return true;
            default:
                return false;
        }
    }

    /// <summary>
    ///  Gets when a buffered write reaches the converter.
    /// </summary>
    /// <param name="clock">The most recent board clock.</param>
    /// <returns>The board clock, or <see cref="long.MaxValue"/> when nothing is buffered.</returns>
    internal long NextSample(long clock) =>
        _written == Level ? long.MaxValue : ((clock / SamplePeriod) + 1) * SamplePeriod;

    /// <summary>
    ///  Transfers the buffered level to the converter on its sample clock.
    /// </summary>
    internal void LatchSample() => Level = _written;

    /// <summary>
    ///  Takes the reset line: the Z80 runs, from the ROMs, and nothing is heard.
    /// </summary>
    internal void Reset()
    {
        _register = 0;
        _mode = Z80Selected | RomSelected;
        _pause = 0;
        _sound = 0;
        _written = Silence;
        Level = Silence;
        _held = Silence;
    }

    // The level at the comparator: the circuit's input while it samples, or what it holds.
    private byte Sample => (_sound & HoldSample) != 0 ? _held : Sampled;

    private byte Sampled => (_sound & (FilterSampled | MicrophoneFiltered)) == FilterSampled ? Level : Silence;

    private byte ReadRegister() => _register switch
    {
        5 => (byte)(ProgramSwitch ? 0x40 : 0),
        ModeRegister => _mode,
        _ => 0
    };

    private void WriteLevel(byte value, long clock)
    {
        _written = value;
        if ((_sound & DoubleBuffer) != 0)
        {
            _sampleZero = clock / SamplePeriod;
        }
        else
        {
            Level = value;
        }
    }

    private void WriteSound(byte value)
    {
        if ((value & HoldSample) != 0) { _held = Sample; }
        _sound = (byte)(value & 0x1F);
    }
}
