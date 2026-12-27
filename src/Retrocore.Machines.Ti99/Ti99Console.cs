// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A console's chips run together: the TMS 9900 on <see cref="Ti99Bus"/>, the TMS 9901 and its timer,
///  the video display processor, the sound chip, the keyboard and the cassette, with their clocks and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/Ti99.md</c>, numbered as there: [1] the TMS 9900 data manual, [2] the TMS
///   9901 data manual, [3] the console technical data, [5] the Editor/Assembler manual, [8] the console schematic, [12]
///   the SN76489 data sheet and [22] the TMS9918A data manual.
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     Clocks: the processor runs at 3 MHz, from a 48 MHz crystal [8, sheet 2]; the 9901 counts its φ, so its timer
///     decrements every 64 processor clocks [2 §2.5]. The video display processor's master clock is its crystal,
///     marked 10.7 MHz [8, sheet 1], which the data manual designs for 10.738635 MHz [22]. The sound chip's clock
///     is the VDP's CPUCLK output, that over 3 [22] [8, sheet 1], which the Editor/Assembler manual gives as
///     3.579545 MHz, the chip's counters stepping at it over 16 [5 §20.1.2] [12]: one step each 48 master clocks.
///     (The schematic's note gives an SN94624 447 kHz instead [8]; if that chip lacks the divide-by-eight, as the
///     SN76494 does [12], it steps at the same rate.) Each step converts the processor's clocks into master clocks,
///     carrying the remainder.
///    </description>
///   </item>
///   <item>
///    <description>
///     Interrupts: the VDP's INT is the 9901's INT2 and the I/O port's EXTINT its INT1 [3 A.5] [8, sheets 1, 3],
///     which the port's peripherals hold (<see cref="ITi99IoPort.Interrupt"/>), taken before each step. The 9901's
///     INTREQ is the processor's, whose IC0-IC3 are tied to level 1 (IC3 high, the rest low) [8, sheet 2], so every
///     interrupt is taken at level 1 [3 A.5].
///    </description>
///   </item>
///   <item>
///    <description>
///     LOAD, from the I/O port [3 A.2], is <see cref="Load"/>.
///    </description>
///   </item>
///  </list>
///  <para>
///   The other chips' clocks catch up with the processor's after each of its steps (an instruction, a sequence or a pass
///   of the idle state), where it samples interrupts, and also within a step just before it reaches one of them:
///   the VDP, the sound chip, the speech module, a CRU bit but the keyboard's, or a peripheral's registers
///   (<see cref="Synchronize"/>). So each access comes at its own clock, and the chips cost nothing in between. They
///   catch up in runs of at most one speech sample, each mixed at the I/O port's level before it. The GROMs' clock (the
///   VDP's GROMCLK, the master clock over 24 [22]) is not modeled, since <see cref="Tmc0430"/> takes no time. The VDP's
///   <see cref="Tms9918.CyclesPerFrame"/> counts 3 master clocks a processor cycle, the ColecoVision's ratio, not the
///   console's 3.58, so it does not give the console's frame in processor clocks.
///  </para>
/// </remarks>
public sealed class Ti99Console
{
    /// <summary>
    ///  The processor's clock, in hertz [8, sheet 2].
    /// </summary>
    public const long ProcessorHz = 3_000_000;

    /// <summary>
    ///  The video display processor's master clock, in hertz [22].
    /// </summary>
    public const long VideoHz = 10_738_635;

    /// <summary>
    ///  The master clocks per step of the sound chip: its clock is the master clock over 3, divided by 16 [12].
    /// </summary>
    public const int VideoClocksPerSoundTick = 3 * 16;

    /// <summary>
    ///  The most processor clocks <see cref="Step"/> mixes before it advances the I/O port: one sample of the Speech
    ///  Synthesizer.
    /// </summary>
    private const long MaxPortRun = ProcessorHz * Tms5220.TicksPerSample / Tms5220.TicksPerSecond;

    private const int ExternalInterruptPin = 1;
    private const int VideoInterruptPin = 2;
    private const byte ProcessorInterruptLevel = 1;

    /// <summary>
    ///  The sample rate of <see cref="Audio"/>, in hertz.
    /// </summary>
    public const int AudioSampleRate = 48_000;

    // Processor clocks times VideoHz not yet turned into master clocks, in units of 1 / ProcessorHz.
    private long _videoRemainder;
    private int _soundRemainder;
    private bool _externalInterrupt;

    // The processor clock the other chips have reached.
    private ulong _reached;

    /// <summary>
    ///  Creates the console.
    /// </summary>
    /// <param name="rom">
    ///  The console ROM, at most <see cref="Ti99Bus.RomSize"/> bytes, each word's even byte first.
    /// </param>
    /// <param name="groms">The GROMs: the console's and a cartridge's.</param>
    /// <param name="video">
    ///  The video display processor: the 9918A (NTSC), the 9929A (PAL), or the 9918 for a TI-99/4, which has the 99/4's
    ///  keyboard too.
    /// </param>
    public Ti99Console(
        ReadOnlySpan<byte> rom,
        IReadOnlyList<Tmc0430> groms,
        Tms9918Model video = Tms9918Model.Tms9918A)
    {
        Keyboard = new(original: video == Tms9918Model.Tms9918);
        Bus = new(rom, new Tms9918(video), new Sn76489(), new Tms9901(), groms)
        {
            Keyboard = Keyboard,
            Cassette = Cassette
        };

        Processor = new(Bus);
        Bus.Console = this;
        Typing = new(Keyboard);
    }

    /// <summary>
    ///  Gets the memory, devices and CRU.
    /// </summary>
    public Ti99Bus Bus { get; }

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public Tms9900Processor<Ti99Bus> Processor { get; }

    /// <summary>
    ///  Gets the sound chip's output as samples, mono, integrated over the video display processor's master clocks.
    /// </summary>
    public PcmIntegrator Audio { get; } = new(AudioSampleRate, ClockRate.FromHertz((int)VideoHz));

    /// <summary>
    ///  Gets the keyboard and joysticks.
    /// </summary>
    public Ti99Keyboard Keyboard { get; }

    /// <summary>
    ///  Gets the typing on <see cref="Keyboard"/>, which each step advances.
    /// </summary>
    public Ti99Typing Typing { get; }

    /// <summary>
    ///  Gets the cassette interface, whose tapes each step moves on.
    /// </summary>
    public Ti99Cassette Cassette { get; } = new();

    /// <summary>
    ///  Gets or sets whether the I/O port holds EXTINT low, the 9901's INT1 [3 A.5]. With a peripheral on the port
    ///  (<see cref="Ti99Bus.IoPort"/>), each step sets it from the port's <see cref="ITi99IoPort.Interrupt"/>.
    /// </summary>
    public bool ExternalInterrupt
    {
        get => _externalInterrupt;
        set
        {
            _externalInterrupt = value;
            Bus.Psi.SetInterruptPin(ExternalInterruptPin, !value);
        }
    }

    /// <summary>
    ///  Runs one processor step, and the 9901, the video display processor, the sound chip, the I/O port's peripherals and
    ///  the cassette's tapes to its end.
    /// </summary>
    /// <returns>What the processor's step reached.</returns>
    public StepStop Step()
    {
        UpdateInterrupts();
        StepStop stop = Processor.Step();
        if (Bus.IoPort?.TakeReadyClocks() is > 0 and long ready)
        {
            Processor.AddWaitClocks((ulong)ready);
        }

        Synchronize(0);
        return stop;
    }

    /// <summary>
    ///  Runs the other chips up to the processor's clock, which during a memory cycle is the cycle's first and during a
    ///  CRU cycle its second.
    /// </summary>
    /// <param name="offset">The clocks into the cycle the chip is reached at, at most the cycle's length.</param>
    internal void Synchronize(int offset)
    {
        ulong clock = Processor.Clocks + (ulong)offset;

        // Another access at the same clock, as a word's second byte or a caller's own use of the bus between steps, finds
        // the chips here already.
        if (clock <= _reached) { return; }
        long clocks = (long)(clock - _reached);
        _reached = clock;
        Typing.Advance(clocks);

        // A peripheral can hold READY for many of the speech module's samples, so the port runs along with the mix.
        for (long left = clocks; left > 0;)
        {
            long run = Math.Min(left, MaxPortRun);
            Advance(run);
            Bus.IoPort?.Advance(run);
            left -= run;
        }

        Cassette.Advance(clocks, Bus.Psi);
    }

    /// <summary>
    ///  Runs the other chips up to the processor's clock and gives the 9901 the interrupt lines as they are then, for a
    ///  CRU bit.
    /// </summary>
    internal void SynchronizeCru()
    {
        Synchronize(0);
        UpdateInterruptPins();
    }

    /// <summary>
    ///  Runs steps until at least a number of processor clocks have passed.
    /// </summary>
    /// <param name="clocks">The processor clocks.</param>
    public void Run(ulong clocks)
    {
        ulong end = Processor.Clocks + clocks;
        while (Processor.Clocks < end)
        {
            Step();
        }
    }

    /// <summary>
    ///  Asserts RESET, which the console's power-up reset (U601) drives to the processor, the 9901's RST1 and the
    ///  video display processor [8, sheets 1-3]: the next step runs the RESET sequence, the 9901 masks its interrupts
    ///  and makes every port an input [2 §2.6], and the VDP resets (<see cref="Tms9918.Reset"/>). The sound chip has
    ///  no reset input.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Psi.Reset();
        Cassette.Sample(Bus.Psi);
        Bus.Video.Reset();
        Bus.Psi.SetInterruptPin(ExternalInterruptPin, !_externalInterrupt);
    }

    /// <summary>
    ///  Pulses LOAD from the I/O port [3 A.2]: the processor takes the vector at <c>&gt;FFFC</c> after its
    ///  instruction.
    /// </summary>
    public void Load() => Processor.Load();

    private void UpdateInterruptPins()
    {
        // A peripheral's INTA holds EXTINT low.
        if (Bus.IoPort is { } port)
        {
            bool interrupt = port.Interrupt;
            if (interrupt != _externalInterrupt)
            {
                ExternalInterrupt = interrupt;
            }
        }

        Bus.Psi.SetInterruptPin(VideoInterruptPin, !Bus.Video.InterruptRequest);
    }

    private void UpdateInterrupts()
    {
        UpdateInterruptPins();
        Bus.Keyboard?.Apply(Bus.Psi);
        Processor.InterruptLevel = Bus.Psi.InterruptLevel is null ? null : ProcessorInterruptLevel;
    }

    private void Advance(long clocks)
    {
        Bus.Psi.Advance(clocks);

        _videoRemainder += clocks * VideoHz;
        int videoClocks = (int)(_videoRemainder / ProcessorHz);
        _videoRemainder -= videoClocks * ProcessorHz;
        Bus.Video.Run(videoClocks);

        // The sound chip's output holds between its steps, so each run of master clocks goes to the samples at the
        // level it had.
        while (videoClocks > 0)
        {
            int run = Math.Min(videoClocks, VideoClocksPerSoundTick - _soundRemainder);
            Audio.Advance(run, Audio.Listening ? Bus.Sound.Output + Cassette.Heard + (Bus.IoPort?.Audio ?? 0) : 0);
            videoClocks -= run;
            _soundRemainder += run;
            if (_soundRemainder == VideoClocksPerSoundTick)
            {
                _soundRemainder = 0;
                Bus.Sound.Tick();
            }
        }
    }
}
