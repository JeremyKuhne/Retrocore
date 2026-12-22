// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMS 5220 Voice Synthesis Processor: takes commands and speech data from a CPU, reads its
///  phrases from TMS 6100 speech ROMs, and speaks them by linear predictive coding, one 8-bit sample every 125 µs.
/// </summary>
/// <remarks>
///  <para>
///   The CPU interface is from the <i>TMS5220 Voice Synthesis Processor Data Manual</i> (1981), cited by section.
///   Commands (§6, Table 2), taken from bits 6-4 of a write in the usual weights (the manual numbers D0 as the most
///   significant bit): 0 and 2 do nothing, 1 Read Byte, 3 Read and Branch, 4 Load Address (the low four bits are the
///   nibble, D7 going to ADD1, §6.3), 5 Speak, 6 Speak External and 7 Reset. A load address passes a dummy read to
///   the speech ROMs before a following Read Byte, Speak or Reset (§6.3). Read Byte reads the next eight bits (§6.1)
///   and the next read gives them; every other read gives the status (§5): TS (Talk Status), BL (Buffer Low) and BE
///   (Buffer Empty) in D0-D2. Speak sets TS and speaks from the speech ROMs (§6.4). Speak External (§6.5) purges the
///   16-byte FIFO, setting BL and BE, and sends every later write to it; TS sets once nine bytes are in it, and a
///   Reset written meanwhile is speech data. BL is set while eight bytes or fewer are in the FIFO; BE sets as the last
///   bit of the last byte goes to the synthesizer, which clears TS and ends Speak External at once (§5.2, §5.4), and
///   clears as a byte goes in (the model's reading); the frame being read as BE sets is dropped.
///   Reset (§6.6) halts speech, purges the FIFO, sets the read path back to the status, and gives the speech ROMs a
///   load address and a dummy read. <see cref="Interrupt"/> (INT, §3.3) goes active as TS falls or BL or BE rises,
///   and inactive when the status is read or a Reset executes.
///  </para>
///  <para>
///   Time is counted in ticks of ROMCLK, 160 kHz at the 8 kHz sample rate: 20 ticks to a sample, 25 samples to an
///   interpolation period and eight periods to a 25 ms frame (§2, Table A-1). An access holds READY for its pulse
///   (18.75 µs for a write, Figure C-1's 18 µs minimum in whole ticks; 12.5 µs for a read, Figure C-3's
///   6-11 µs and the <i>Editor/Assembler</i> manual's 12 µs, §22.1.1) and, before that, for what is left of the last
///   command's execution time (Appendix C's twait: 42 µs for a load address or a Speak External, 287 µs for a Speak
///   after a load address and 56 µs without, 595 µs for a Read and Branch, 300 µs for a Reset, 80 µs for Read Byte's
///   bits (§6.1), 10 µs after a FIFO write and 12 µs after a read), each rounded up to whole ticks; a command's time
///   counts from its access's start, or from the end of the time its access waited out, and the times after a read
///   or a FIFO write from the access's end.
///   <see cref="TakeWaitTicks"/> gives the host the ticks of READY to add to the CPU's access.
///  </para>
///  <para>
///   The synthesis is from TI's patents, as the manual leaves it out: US 4,209,836 and 4,189,779 for the frame
///   decoding, the interpolation and the excitation, and US 4,209,844 for the lattice filter. A frame (§8.1, Table 3)
///   is energy 4 bits, repeat 1, pitch 6, K1 and K2 5 each, K3 to K7 4 each and K8 to K10 3 each, each field read most
///   significant bit first; energy 0 is a 4-bit silent frame, energy 15 the stop code, a repeat frame keeps K1-K10, and
///   pitch 0 (unvoiced) reads K1-K4 only and zeroes K5-K10. The codes decode through the manual's coding table (page
///   27), K in 512ths. New data is read at the start of interpolation count 0 (IC0) and becomes the target that IC1 to
///   IC7 step toward by an eighth, an eighth, an eighth, a quarter, a quarter, a half and a half of the distance left,
///   and IC0 reaches (patent 4,209,836 Table IV; 4,189,779 column 14). A frame that changes between voiced and
///   unvoiced, or that has energy after a silent frame, holds the old values through IC7 and jumps at IC0 (4,189,779
///   columns 19 and 23). The voiced excitation is the chirp (4,209,836 Table VIII) addressed by a counter that steps
///   each sample and starts over after the pitch period; the unvoiced excitation is plus or minus a half of full scale
///   with a random sign (4,209,836 column 25). The excitation, in a 14-bit word with the chirp in its top eight bits,
///   is scaled by the energy and goes through the ten-stage lattice of 4,209,844 Table I:
///   Yn = Yn+1 - Kn·bn and bn+1 = bn + Kn·Yn, with b1 = Y1 the output, which goes back to the multiplier as its top
///   ten bits (4,209,836's Y latch).
///   Products are truncated and their lowest bit forced to 1 (4,189,779 column 23). The output's top ten bits go to the
///   DAC, clipped to 8 bits (§8.2, Table 4); with no speech it rests at -1 (§8.3). A Speak starts speech at the next
///   frame boundary, and the frame after a stop code ends it there, when TS clears (§6.4).
///  </para>
///  <para>
///   Bits leave each FIFO byte least significant first (§5.2): the <i>Editor/Assembler</i> manual's HELLO (§22.2.2)
///   parses to its stop code only that way. A speech ROM's byte also comes least significant bit first, as the TMS
///   6100's manual says, and Read Byte packs the first bit as D0, its most significant, so a byte reads reversed: the
///   Speech Synthesizer's ROMs start with <c>&gt;55</c>, which programs look for as <c>&gt;AA</c>. The model's reading
///   of what the documents leave open: the unused status bits read 0; a write to a full
///   FIFO is lost; the energy scales the excitation as RMS / 32768 (TI's patent's energy values are the manual's
///   RMS over 64, in 512ths); data is 14-bit two's complement and wraps; the noise is a 13-bit maximal-length
///   shift register (x^13 + x^4 + x^3 + x + 1) stepped 20 times each unvoiced sample, as the patent's figure can't
///   be read for its taps; unvoiced frames zero the K5-K10 targets, which then interpolate as the others do; the
///   excitation is used in the sample it is made (the patent scales it a sample ahead); a speech ROM bit with no ROM
///   selected reads 0; the inhibited frame's pitch counter isn't held at zero (4,189,779's reset logic 412); Reset
///   and the end of speech clear the filter and the interpolated values; INT is inactive after power on.
///  </para>
/// </remarks>
public sealed partial class Tms5220
{
    /// <summary>
    ///  The ROMCLK ticks in one sample.
    /// </summary>
    public const int TicksPerSample = 20;

    /// <summary>
    ///  The samples in one interpolation period.
    /// </summary>
    public const int SamplesPerInterpolation = 25;

    /// <summary>
    ///  The interpolation periods in one frame.
    /// </summary>
    public const int InterpolationsPerFrame = 8;

    /// <summary>
    ///  The ROMCLK ticks in a second at the 8 kHz sample rate.
    /// </summary>
    public const int TicksPerSecond = 160_000;

    /// <summary>
    ///  The bytes the FIFO holds.
    /// </summary>
    public const int FifoSize = 16;

    /// <summary>
    ///  The status's Talk Status bit (D0).
    /// </summary>
    public const byte TalkStatus = 0x80;

    /// <summary>
    ///  The status's Buffer Low bit (D1).
    /// </summary>
    public const byte BufferLow = 0x40;

    /// <summary>
    ///  The status's Buffer Empty bit (D2).
    /// </summary>
    public const byte BufferEmpty = 0x20;

    /// <summary>
    ///  The value the DAC rests at with no speech.
    /// </summary>
    public const int RestingOutput = -1;

    private const int WritePulse = 3;
    private const int ReadPulse = 2;
    private const int AfterRead = 2;
    private const int AfterFifoWrite = 2;
    private const int LoadAddressTime = 7;
    private const int SpeakExternalTime = 7;
    private const int SpeakAfterLoadTime = 46;
    private const int SpeakTime = 9;
    private const int ReadAndBranchTime = 96;
    private const int ResetTime = 48;
    private const int ReadByteTime = 13;
    private const int Parameters = 12;
    private const int Energy = 0;
    private const int Pitch = 1;
    private const int FirstK = 2;
    private const int DataBits = 14;
    private const int StopCode = 15;

    private readonly Tms6100[] _memories;
    private readonly byte[] _fifo = new byte[FifoSize];
    private readonly int[] _present = new int[Parameters];
    private readonly int[] _target = new int[Parameters];
    private readonly int[] _backward = new int[10];

    private int _fifoHead;
    private int _fifoCount;
    private int _fifoBit;
    private bool _speakExternal;
    private bool _talk;
    private bool _bufferLow;
    private bool _bufferEmpty;
    private bool _interrupt;
    private bool _dataPending;
    private byte _data;
    private bool _dummyReadPending;
    private int _busy;
    private int _wait;

    private int _tick;
    private int _sample;
    private int _interpolation;
    private bool _speaking;
    private bool _stopping;
    private bool _inhibit;
    private bool _oldEnergyZero;
    private bool _oldPitchZero;
    private int _pitchCount;
    private int _noise;

    /// <summary>
    ///  Creates the chip and powers it on.
    /// </summary>
    /// <param name="memories">The speech ROMs on its bus, none to sixteen.</param>
    /// <exception cref="ArgumentException">There are more than sixteen.</exception>
    public Tms5220(IReadOnlyList<Tms6100> memories)
    {
        ArgumentNullException.ThrowIfNull(memories);
        if (memories.Count > 16)
        {
            throw new ArgumentException(
                $"A TMS 5220 reads up to 16 TMS 6100s, not {memories.Count}.",
                nameof(memories));
        }

        _memories = [.. memories];
        PowerOn();
    }

    /// <summary>
    ///  Gets whether INT is active.
    /// </summary>
    public bool Interrupt => _interrupt;

    /// <summary>
    ///  Gets the status as a read would give it, without the read's effects.
    /// </summary>
    public byte Status =>
        (byte)((_talk ? TalkStatus : 0) | (_bufferLow ? BufferLow : 0) | (_bufferEmpty ? BufferEmpty : 0));

    /// <summary>
    ///  Gets whether a Speak External is taking the writes into the FIFO.
    /// </summary>
    public bool IsSpeakingExternal => _speakExternal;

    /// <summary>
    ///  Gets the bytes in the FIFO.
    /// </summary>
    public int FifoCount => _fifoCount;

    /// <summary>
    ///  Gets the DAC's latest value, -128 to 127.
    /// </summary>
    public int Output { get; private set; } = RestingOutput;

    /// <summary>
    ///  Gets the interpolated energy, as the coding table's RMS.
    /// </summary>
    public int CurrentEnergy => _present[Energy];

    /// <summary>
    ///  Gets the interpolated pitch period in samples; 0 is unvoiced.
    /// </summary>
    public int CurrentPitch => _present[Pitch];

    /// <summary>
    ///  Gets an interpolated reflection coefficient in 512ths.
    /// </summary>
    /// <param name="k">The coefficient, 1 to 10.</param>
    /// <returns>Its value.</returns>
    public int GetCoefficient(int k)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(k, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(k, 10);
        return _present[FirstK + k - 1];
    }

    /// <summary>
    ///  Power-up clear (§7): as a Reset, with the timing counters cleared and INT inactive.
    /// </summary>
    public void PowerOn()
    {
        Halt();
        _speakExternal = false;
        _dataPending = false;
        PurgeFifo();
        _tick = 0;
        _sample = 0;
        _interpolation = 0;
        _busy = 0;
        _wait = 0;
        _noise = 1;
        LoadDummyAddress();
        _interrupt = false;
    }

    /// <summary>
    ///  Takes the ticks of READY that the accesses since the last call held the CPU for. The host runs the chip
    ///  through them (<see cref="Clock"/>), as the CPU's wait states pass in the chip's time too.
    /// </summary>
    /// <returns>The ticks.</returns>
    public int TakeWaitTicks()
    {
        int wait = _wait;
        _wait = 0;
        return wait;
    }

    /// <summary>
    ///  A write: a command, or speech data while a Speak External runs.
    /// </summary>
    /// <param name="value">The byte, in the usual weights (the manual's D7 is bit 0).</param>
    public void Write(byte value)
    {
        // The access waits out the command before it, so this one's time starts when that one ends.
        int before = _busy;
        _wait += before + WritePulse;
        if (_speakExternal)
        {
            WriteFifo(value);
            _busy = before + WritePulse + AfterFifoWrite;
            return;
        }

        _dataPending = false;
        _busy = before + (value >> 4 & 7) switch
        {
            1 => ReadByte(),
            3 => ReadAndBranch(),
            4 => LoadAddress(value & 0xF),
            5 => Speak(),
            6 => StartSpeakExternal(),
            7 => Reset(),
            _ => 0,
        };
    }

    /// <summary>
    ///  A read: the byte from a Read Byte just before, or else the status, which makes INT inactive.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte Read()
    {
        _wait += _busy + ReadPulse;
        _busy += ReadPulse + AfterRead;
        if (_dataPending)
        {
            _dataPending = false;
            return _data;
        }

        byte status = Status;
        _interrupt = false;
        return status;
    }

    /// <summary>
    ///  Runs the chip for some ROMCLK ticks.
    /// </summary>
    /// <param name="ticks">The ticks.</param>
    public void Clock(int ticks)
    {
        for (; ticks > 0; ticks--)
        {
            if (_busy > 0)
            {
                _busy--;
            }

            if (++_tick < TicksPerSample)
            {
                continue;
            }

            _tick = 0;
            if (_sample == 0)
            {
                StartInterpolation();
            }

            RunSample();
            if (++_sample == SamplesPerInterpolation)
            {
                _sample = 0;
                _interpolation = (_interpolation + 1) % InterpolationsPerFrame;
            }
        }
    }

    private int ReadByte()
    {
        DummyReadIfPending();
        int value = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            // The first bit is D0, the byte's most significant (§5.3).
            value = (value << 1) | ReadMemoryBit();
        }

        _data = (byte)value;
        _dataPending = true;
        return ReadByteTime;
    }

    private int ReadAndBranch()
    {
        foreach (Tms6100 memory in _memories)
        {
            memory.ReadAndBranch();
        }

        _dummyReadPending = false;
        return ReadAndBranchTime;
    }

    private int LoadAddress(int nibble)
    {
        foreach (Tms6100 memory in _memories)
        {
            memory.LoadAddress(nibble);
        }

        _dummyReadPending = true;
        return LoadAddressTime;
    }

    private int Speak()
    {
        bool afterLoad = _dummyReadPending;
        DummyReadIfPending();
        SetTalk(talk: true);
        return afterLoad ? SpeakAfterLoadTime : SpeakTime;
    }

    private int StartSpeakExternal()
    {
        PurgeFifo();
        _speakExternal = true;
        return SpeakExternalTime;
    }

    private int Reset()
    {
        DummyReadIfPending();
        Halt();
        PurgeFifo();
        LoadDummyAddress();
        _interrupt = false;
        return ResetTime;
    }

    private void LoadDummyAddress()
    {
        foreach (Tms6100 memory in _memories)
        {
            memory.LoadAddress(0);
        }

        _dummyReadPending = true;
        DummyReadIfPending();
    }

    private void DummyReadIfPending()
    {
        if (!_dummyReadPending)
        {
            return;
        }

        _dummyReadPending = false;
        foreach (Tms6100 memory in _memories)
        {
            memory.Read();
        }
    }

    private int ReadMemoryBit()
    {
        int bit = 0;
        foreach (Tms6100 memory in _memories)
        {
            if (memory.Read() is bool value)
            {
                bit = value ? 1 : 0;
            }
        }

        return bit;
    }

    private void WriteFifo(byte value)
    {
        if (_fifoCount == FifoSize)
        {
            return;
        }

        _fifo[(_fifoHead + _fifoCount) % FifoSize] = value;
        _fifoCount++;
        _bufferEmpty = false;
        if (_fifoCount > 8)
        {
            _bufferLow = false;
            if (!_talk && !_speaking)
            {
                SetTalk(talk: true);
            }
        }
    }

    private void PurgeFifo()
    {
        _fifoHead = 0;
        _fifoCount = 0;
        _fifoBit = 0;
        SetBufferLow(low: true);
        SetBufferEmpty(empty: true);
    }

    /// <summary>
    ///  Takes the next bit of speech data, or -1 when the FIFO has run out and ended the speech.
    /// </summary>
    private int ReadDataBit()
    {
        if (!_speakExternal)
        {
            return ReadMemoryBit();
        }

        if (_fifoCount == 0)
        {
            return -1;
        }

        int bit = _fifo[_fifoHead] >> _fifoBit & 1;
        if (++_fifoBit == 8)
        {
            _fifoBit = 0;
            _fifoHead = (_fifoHead + 1) % FifoSize;
            _fifoCount--;
            if (_fifoCount <= 8)
            {
                SetBufferLow(low: true);
            }

            if (_fifoCount == 0)
            {
                SetBufferEmpty(empty: true);
                EndSpeech();
                return -1;
            }
        }

        return bit;
    }

    private int ReadField(int bits)
    {
        int value = 0;
        for (int i = 0; i < bits; i++)
        {
            int bit = ReadDataBit();
            if (bit < 0)
            {
                return -1;
            }

            value = (value << 1) | bit;
        }

        return value;
    }

    private void SetTalk(bool talk)
    {
        if (_talk && !talk)
        {
            _interrupt = true;
        }

        _talk = talk;
    }

    private void SetBufferLow(bool low)
    {
        if (low && !_bufferLow)
        {
            _interrupt = true;
        }

        _bufferLow = low;
    }

    private void SetBufferEmpty(bool empty)
    {
        if (empty && !_bufferEmpty)
        {
            _interrupt = true;
        }

        _bufferEmpty = empty;
    }

    /// <summary>
    ///  Ends speech where it is: TS clears and a Speak External stops taking the writes.
    /// </summary>
    private void EndSpeech()
    {
        SetTalk(talk: false);
        _speakExternal = false;
        Silence();
    }

    /// <summary>
    ///  Halts speech for a Reset or power-up.
    /// </summary>
    private void Halt()
    {
        SetTalk(talk: false);
        Silence();
    }

    private void Silence()
    {
        _speaking = false;
        _stopping = false;
        _inhibit = false;
        _oldEnergyZero = true;
        _oldPitchZero = false;
        _pitchCount = 0;
        Array.Clear(_present);
        Array.Clear(_target);
        Array.Clear(_backward);
        Output = RestingOutput;
    }

    private void StartInterpolation()
    {
        int shift = InterpolationShifts[_interpolation];
        if (_interpolation != 0)
        {
            if (_speaking && !_inhibit)
            {
                for (int i = 0; i < Parameters; i++)
                {
                    _present[i] += (_target[i] - _present[i]) >> shift;
                }
            }

            return;
        }

        // IC0: the last step reaches the target, then the next frame comes in.
        Array.Copy(_target, _present, Parameters);
        if (_stopping)
        {
            EndSpeech();
            return;
        }

        if (_talk)
        {
            _speaking = true;
            ReadFrame();
        }
    }

    private void ReadFrame()
    {
        int energy = ReadField(4);
        if (energy < 0)
        {
            return;
        }

        bool energyZero = energy == 0;
        bool pitchZero = _oldPitchZero;
        _target[Energy] = EnergyTable[energy];
        if (energy == StopCode)
        {
            _stopping = true;
        }
        else if (!energyZero)
        {
            int repeat = ReadField(1);
            int pitch = repeat < 0 ? -1 : ReadField(6);
            if (pitch < 0)
            {
                return;
            }

            pitchZero = pitch == 0;
            _target[Pitch] = PitchTable[pitch];
            if (repeat == 0 && !ReadCoefficients(pitchZero ? 4 : 10))
            {
                return;
            }

            if (pitchZero)
            {
                Array.Clear(_target, FirstK + 4, 6);
            }
        }

        _inhibit = pitchZero != _oldPitchZero || (_oldEnergyZero && !energyZero);
        _oldEnergyZero = energyZero;
        _oldPitchZero = pitchZero;
    }

    private bool ReadCoefficients(int count)
    {
        for (int k = 0; k < count; k++)
        {
            int code = ReadField(KBits[k]);
            if (code < 0)
            {
                return false;
            }

            _target[FirstK + k] = Coefficient(k, code);
        }

        return true;
    }

    private void RunSample()
    {
        if (!_speaking)
        {
            Output = RestingOutput;
            return;
        }

        int excitation;
        int pitch = _present[Pitch];
        if (pitch == 0)
        {
            excitation = NextNoiseBit() ? -0x1000 : 0x1000;
        }
        else
        {
            excitation = _pitchCount < ChirpTable.Length ? (sbyte)ChirpTable[_pitchCount] << 6 : 0;
        }

        if (++_pitchCount >= pitch)
        {
            _pitchCount = 0;
        }

        int y = Wrap(((excitation * _present[Energy]) >> 15) | 1);
        for (int stage = 9; stage >= 0; stage--)
        {
            int k = _present[FirstK + stage];
            int b = stage == 0 ? _backward[0] & ~0xF : _backward[stage];
            y = Wrap(y - Multiply(k, b));
            if (stage < 9)
            {
                _backward[stage + 1] = Wrap(_backward[stage] + Multiply(k, y));
            }
        }

        _backward[0] = y;
        Output = Math.Clamp(y >> 4, -128, 127);
    }

    private bool NextNoiseBit()
    {
        for (int i = 0; i < TicksPerSample; i++)
        {
            int feedback = (_noise >> 12 ^ _noise >> 3 ^ _noise >> 2 ^ _noise) & 1;
            _noise = ((_noise << 1) | feedback) & 0x1FFF;
        }

        return (_noise & 1) != 0;
    }

    private static int Multiply(int k, int data) => ((k * data) >> 9) | 1;

    private static int Wrap(int value) => (value << (32 - DataBits)) >> (32 - DataBits);
}
