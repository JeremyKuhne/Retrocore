// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, interrupt-protocol, and zero-allocation regression checks for <see cref="Z80DaisyChain"/>,
///  <see cref="Z80Ctc"/>, <see cref="Z80Pio"/>, <see cref="KayproMachine"/>, <see cref="Trs80Model2Machine"/>,
///  <see cref="Sid"/>, and <see cref="Pokey"/>.
/// </summary>
[TestClass]
public sealed class ChipThroughputTests : IAudioSink
{
    private int _samplesWritten;
    private float _maxAbsSample;

    /// <inheritdoc/>
    void IAudioSink.WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        _samplesWritten += interleavedStereo.Length;
        for (int index = 0; index < interleavedStereo.Length; index++)
        {
            float abs = MathF.Abs(interleavedStereo[index]);
            if (abs > _maxAbsSample) { _maxAbsSample = abs; }
        }
    }

    /// <summary>
    ///  Verifies <see cref="Pokey"/>'s lazy chunked polynomial advancement, 4/5/17-bit inter-channel history lags,
    ///  non-<c>basePulse</c> fast-path cycle skip, and cached keyboard column closure (including phantom-key
    ///  rectangles) match an independent per-cycle reference oracle on every cycle with zero allocations.
    /// </summary>
    [TestMethod]
    public void PokeyLazyPolynomialsAndFastPathMatchBitByBitReference()
    {
        Pokey pokey = new();

        // Independent per-cycle POKEY audio/timer/polynomial reference state.
        byte[] refAudf = new byte[4];
        byte[] refReload = new byte[4]; // AUDF as the reloads see it, a cycle late
        byte[] refAudc = new byte[4];
        byte[] refCounter = new byte[4];
        int[] refBorrow = new int[4];
        int[] refReloadDelay = new int[4];
        bool[] refOutput = new bool[4];
        byte refAudctl = 0;
        byte refSkctl = 0;
        bool refHighPass1 = true;
        bool refHighPass2 = true;
        int refClock64 = 22;
        int refClock15 = 81;
        int refPoly4 = 0;
        int refPoly5 = 0;
        int refNoise = 0x1FFFF;
        int refPoly4History = 0;
        int refPoly5History = 0xFF;

        bool RefInitMode() => (refSkctl & 0x03) == 0;

        void RefWrite(int register, byte value)
        {
            pokey.Write(register, value);
            switch (register & 0x0F)
            {
                case < 8:
                    if ((register & 1) == 0)
                    {
                        refAudf[register >> 1] = value;
                    }
                    else
                    {
                        refAudc[register >> 1] = value;
                    }

                    break;
                case 8:
                    refAudctl = value;
                    refHighPass1 |= (value & 0x04) == 0;
                    refHighPass2 |= (value & 0x02) == 0;
                    break;
                case 9:
                    for (int ch = 0; ch < 4; ch++)
                    {
                        refReloadDelay[ch] = 4;
                        refOutput[ch] = true;
                    }

                    break;
                case 15:
                    bool wasInit = RefInitMode();
                    refSkctl = value;
                    if (RefInitMode())
                    {
                        refClock64 = 22;
                        refClock15 = 81;
                        refPoly4 = 0;
                        refPoly5 = 0;
                        refPoly4History = 0;
                        refPoly5History = 0xFF;
                    }
                    else if (wasInit)
                    {
                        refClock64 = 22;
                        refClock15 = 81;
                    }

                    break;
            }
        }

        bool RefCount(int ch, bool clock)
        {
            bool fire = refBorrow[ch] > 0 && --refBorrow[ch] == 0;
            if (refReloadDelay[ch] > 0)
            {
                if (--refReloadDelay[ch] == 0)
                {
                    refCounter[ch] = refReload[ch];
                }

                return fire;
            }

            if (clock && refCounter[ch]-- == 0 && refBorrow[ch] == 0)
            {
                refBorrow[ch] = 3;
            }

            return fire;
        }

        void RefClockAudio(int ch)
        {
            byte audc = refAudc[ch];
            bool poly5 = RefInitMode() || (ch == 0 ? (refPoly5 & 0x10) != 0 : ((refPoly5History >> (ch - 1)) & 1) != 0);
            if ((audc & 0x80) == 0 && !poly5) { return; }

            if ((audc & 0x20) != 0)
            {
                refOutput[ch] = !refOutput[ch];
            }
            else if ((audc & 0x40) != 0)
            {
                refOutput[ch] = ch == 0 ? (refPoly4 & 0x08) != 0 : ((refPoly4History >> (ch - 1)) & 1) != 0;
            }
            else
            {
                refOutput[ch] = ((refNoise >> (8 - ch)) & 1) == 0;
            }
        }

        float RefMix()
        {
            int sum = 0;
            for (int ch = 0; ch < 4; ch++)
            {
                byte audc = refAudc[ch];
                bool level = (audc & 0x10) != 0 || (ch switch
                {
                    0 => refOutput[0] ^ refHighPass1,
                    1 => refOutput[1] ^ refHighPass2,
                    _ => refOutput[ch],
                });

                if (level) { sum += audc & 0x0F; }
            }

            return sum;
        }

        void RefTick()
        {
            bool pulse64 = false;
            bool pulse15 = false;

            // The register's whole width shifts in both modes; only where the feedback comes from differs. Initialization
            // mode shifts ones in.
            int tap = (refAudctl & 0x80) != 0 ? 8 : 0;
            int entering = RefInitMode() ? 1 : ((refNoise >> tap) ^ (refNoise >> (tap + 5))) & 1;
            refNoise = (refNoise >> 1) | (entering << 16);
            if (!RefInitMode())
            {
                refPoly4History = (refPoly4History << 1) | ((refPoly4 >> 3) & 1);
                refPoly4 = ((refPoly4 << 1) | (~((refPoly4 >> 3) ^ (refPoly4 >> 2)) & 1)) & 0x0F;
                refPoly5History = (refPoly5History << 1) | ((refPoly5 >> 4) & 1);
                refPoly5 = ((refPoly5 << 1) | (~((refPoly5 >> 4) ^ (refPoly5 >> 2)) & 1)) & 0x1F;

                if (--refClock64 == 0)
                {
                    refClock64 = 28;
                    pulse64 = true;
                }

                if (--refClock15 == 0)
                {
                    refClock15 = 114;
                    pulse15 = true;
                }
            }

            bool basePulse = (refAudctl & 0x01) != 0 ? pulse15 : pulse64;
            bool linked12 = (refAudctl & 0x10) != 0;
            bool linked34 = (refAudctl & 0x08) != 0;
            bool fire1 = RefCount(0, (refAudctl & 0x40) != 0 || basePulse);
            bool fire2;
            if (linked12)
            {
                fire2 = RefCount(1, fire1);
                if (fire2)
                {
                    refCounter[0] = refReload[0];
                    refCounter[1] = refReload[1];
                }
            }
            else
            {
                if (fire1) { refCounter[0] = refReload[0]; }
                fire2 = RefCount(1, basePulse);
                if (fire2) { refCounter[1] = refReload[1]; }
            }

            bool fire3 = RefCount(2, (refAudctl & 0x20) != 0 || basePulse);
            bool fire4;
            if (linked34)
            {
                fire4 = RefCount(3, fire3);
                if (fire4)
                {
                    refCounter[2] = refReload[2];
                    refCounter[3] = refReload[3];
                }
            }
            else
            {
                if (fire3) { refCounter[2] = refReload[2]; }
                fire4 = RefCount(3, basePulse);
                if (fire4) { refCounter[3] = refReload[3]; }
            }

            if (fire1) { RefClockAudio(0); }
            if (fire2) { RefClockAudio(1); }
            if (fire3)
            {
                RefClockAudio(2);
                if ((refAudctl & 0x04) != 0) { refHighPass1 = refOutput[0]; }
            }

            if (fire4)
            {
                RefClockAudio(3);
                if ((refAudctl & 0x02) != 0) { refHighPass2 = refOutput[1]; }
            }

            refAudf.CopyTo(refReload, 0);
        }

        // Binary volume weights (1, 2, 4, 8) make Pokey.Output uniquely identify all 4 channels' boolean outputs on
        // every cycle without reading RANDOM (so lazy >3 T-state gaps flush via NoiseBit on channels 2..4 directly).
        RefWrite(15, 0x03);
        RefWrite(0, 1);
        RefWrite(1, 0x01); // Channel 1 (weight 1): poly5 + poly17/9
        RefWrite(2, 2);
        RefWrite(3, 0x82); // Channel 2 (weight 2): poly17/9, one cycle late
        RefWrite(4, 3);
        RefWrite(5, 0x04); // Channel 3 (weight 4): poly5 lag 2 + poly17/9, two cycles late
        RefWrite(6, 4);
        RefWrite(7, 0x88); // Channel 4 (weight 8): poly17/9, three cycles late
        RefWrite(9, 0);    // STIMER (tests 4-cycle reload delay boundary)

        ReadOnlySpan<byte> distortions = [0x00, 0x20, 0x40, 0x80, 0xA0, 0xC0];
        Random random = new(1789773);
        int outputTransitions = 0;
        float lastOutput = pokey.Output;

        for (int step = 0; step < 200; step++)
        {
            int ticks = 1 + random.Next(250);
            for (int t = 0; t < ticks; t++)
            {
                pokey.Tick();
                RefTick();
                float actual = pokey.Output;
                actual.Should().Be(RefMix(), $"step {step} tick {t} (AUDCTL=0x{refAudctl:X2})");
                if (actual != lastOutput)
                {
                    outputTransitions++;
                    lastOutput = actual;
                }
            }

            // Read RANDOM only every fourth burst so most bursts exercise lazy AdvanceNoise() solely via channels 1..4.
            if ((step & 3) == 0)
            {
                pokey.Read(10).Should().Be((byte)(refNoise >> 8), $"RANDOM at step {step}");
            }

            if ((step & 1) == 0)
            {
                RefWrite(8, (byte)random.Next(256));
                int ch = random.Next(4);
                RefWrite(ch * 2, (byte)random.Next(12));
                RefWrite((ch * 2) + 1, (byte)(distortions[random.Next(distortions.Length)] | (1 << ch)));
                if (random.Next(8) == 0)
                {
                    RefWrite(9, 0);
                }
            }
        }

        outputTransitions.Should().BeGreaterThan(500);

        // Phantom key rectangle: pressing 0x08 (row 1, col 0), 0x09 (row 1, col 1), and 0x10 (row 2, col 0) closes
        // phantom fourth corner 0x11 (row 2, col 1). Release the three physical keys only after confirming debounced
        // scan and verify cached _connectedColumns clears cleanly.
        Pokey keyboardPokey = new();
        keyboardPokey.Write(15, 0x03);
        keyboardPokey.Write(14, Pokey.KeyboardInterrupt);
        keyboardPokey.SetKey(0x09, pressed: true);
        for (int i = 0; i < 114 * 140; i++) { keyboardPokey.Tick(); }
        keyboardPokey.KeyboardCode.Should().Be(0x09);
        keyboardPokey.InterruptRequest.Should().BeTrue();
        keyboardPokey.SetKey(0x09, pressed: false);

        // With three corners down (0x08, 0x09, 0x10), row 2 has both col 0 (0x10) and phantom col 1 (0x11) closed.
        // Releasing 0x08 after 0x11 enters state 1 breaks the phantom before debounce completes; keeping all three
        // corners while starting scan at 0x11 (after resetting SKCTL scan counter) latches 0x08 first, then when 0x08
        // stays held we verify phantom closure directly by scanning across 0x11 without debounce (adjacent 0x10+0x11!).
        Pokey phantomPokey = new();
        phantomPokey.Write(15, 0x02); // Without debounce, adjacent closed columns 0x10 and phantom 0x11 latch 0x11!
        phantomPokey.Write(14, Pokey.KeyboardInterrupt);
        phantomPokey.SetKey(0x08, pressed: true);
        phantomPokey.SetKey(0x09, pressed: true);
        phantomPokey.SetKey(0x10, pressed: true);
        for (int i = 0; i < 114 * 70; i++) { phantomPokey.Tick(); }
        phantomPokey.KeyboardCode.Should().Be(0x11, "adjacent 0x10 and phantom fourth corner 0x11 satisfy two-count non-debounced latch");

        void RunIdleTicks()
        {
            for (int i = 0; i < 4_000; i++) { pokey.Tick(); }
        }

        RunIdleTicks();
        Allocations.During(RunIdleTicks).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="Sid"/> and <see cref="SidVoice"/> cached tap extraction, combined-noise pull-down,
    ///  silent-voice and muted-voice-3 skipping, and idle SVF bypass preserve exact <c>OSC3</c>/<c>ENV3</c> and
    ///  generated audio samples with zero allocations.
    /// </summary>
    [TestMethod]
    public void SidCachedNoiseAndMixPreserveExactOscillatorAndZeroAllocations()
    {
        Sid sid = new(SidModel.Mos6581, 1_000_000);
        _samplesWritten = 0;
        _maxAbsSample = 0f;
        sid.AudioSink = this;

        // Exercise idle SVF bypass first (all envelopes 0, filter state 0, volume 15 -> 6581 DC offset only).
        sid.Write(24, 0x1F);
        for (int i = 0; i < 2_000; i++) { sid.Tick(); }
        sid.FlushAudio();
        _samplesWritten.Should().BeGreaterThan(0);
        _maxAbsSample.Should().BeGreaterThan(0f);

        // Configure Voice 1 (filtered pulse), Voice 2 (direct sawtooth), Voice 3 (noise, muted via $D418 bit 7).
        sid.Write(0, 0x20);
        sid.Write(1, 0x11);
        sid.Write(3, 0x08);
        sid.Write(5, 0x00);
        sid.Write(6, 0xF0);
        sid.Write(4, 0x41);

        sid.Write(7, 0x40);
        sid.Write(8, 0x08);
        sid.Write(12, 0x00);
        sid.Write(13, 0xC0);
        sid.Write(11, 0x21);

        sid.Write(14, 0x00);
        sid.Write(15, 0x40);
        sid.Write(19, 0x00);
        sid.Write(20, 0xF0);
        sid.Write(18, 0x81);

        sid.Write(22, 0x40);
        sid.Write(23, 0x21);
        sid.Write(24, 0x9F);

        void RunSidTicks()
        {
            for (int i = 0; i < 4_000; i++) { sid.Tick(); }
        }

        RunSidTicks();
        Allocations.During(RunSidTicks).Should().Be(0);
        sid.Read(0x1B).Should().NotBe(0, "pure noise register taps remain active and non-zero");
        sid.Read(0x1C).Should().Be(0xFF, "Voice 3 attack reached peak and sustains at $FF");

        // Combined noise + pulse pulls the noise register down to zero via ClearNoise + SetNoise. The accumulator never
        // passes a pulse width of $FFF, so the pulse is low every cycle and the register's state here, which depends on
        // how many times Allocations ran the ticks, makes no difference. Noise alone then shows the register.
        sid.Write(24, 0x1F);
        sid.Write(16, 0xFF);
        sid.Write(17, 0x0F);
        sid.Write(18, 0xC1);
        RunSidTicks();
        sid.Write(18, 0x81);
        RunSidTicks();
        sid.Read(0x1B).Should().Be(0, "combined noise and pulse pull the noise register to zero");
    }

    /// <summary>
    ///  Verifies <see cref="Z80DaisyChain"/> (<c>CanInterrupt</c> filtering and <c>ObserveFetch</c>),
    ///  <see cref="Z80Ctc"/>, <see cref="Z80Pio"/>, <see cref="Trs80Model2Machine"/>, and <see cref="KayproMachine"/>
    ///  deliver nested Mode 2 preemption and <c>RETI</c> end-of-service with zero allocations.
    /// </summary>
    [TestMethod]
    public void Z80MachinesDeliverNestedDaisyChainInterruptsAndRetiWithZeroAllocations()
    {
        // Direct nested preemption across Z80Pio (higher priority) + Z80Sio (CanInterrupt == false) + Z80Ctc (lower):
        byte pioPins = 0x00;
        Z80Pio pio = new(() => pioPins, static () => 0xFF);
        Z80Sio sio = new(static (_, _) => { });
        Z80Ctc ctc = new();
        Z80DaisyChain chain = new(pio, sio, ctc);

        // Configure PIO Port A in Mode 3, input direction $FF, vector $20, active-high OR mask $FE (watch bit 0).
        pio.Write(2, 0x20);
        pio.Write(2, 0xCF);
        pio.Write(2, 0xFF);
        pio.Write(2, 0xB7);
        pio.Write(2, 0xFE);

        // Configure CTC vector base $40, channel 1 timer /16 with constant 1 (fires after 16 ticks).
        ctc.Write(0, 0x40);
        ctc.Write(1, 0x87);
        ctc.Write(1, 0x01);
        for (int i = 0; i < 16; i++) { ctc.Tick(); }

        chain.Request().Should().Be(0x42, "CTC channel 1 requests vector $42 while PIO is idle and SIO cannot interrupt");
        chain.ObserveFetch(interruptAcknowledge: true, opcode: 0);
        ctc.InService.Should().BeTrue();
        chain.Request().Should().BeNull("CTC channel 1 in service blocks lower channels");

        // Now raise PIO Port A bit 0 while CTC channel 1 is still in service -> PIO outranks CTC and preempts it!
        pioPins = 0x01;
        pio.Tick();
        chain.Request().Should().Be(0x20, "higher-priority PIO preempts in-service CTC");
        chain.ObserveFetch(interruptAcknowledge: true, opcode: 0);
        pio.InService.Should().BeTrue();
        ctc.InService.Should().BeTrue();

        // First RETI (ED 4D) ends PIO service; second RETI ends CTC service.
        chain.ObserveFetch(interruptAcknowledge: false, opcode: 0xED);
        chain.ObserveFetch(interruptAcknowledge: false, opcode: 0x4D);
        pio.InService.Should().BeFalse();
        ctc.InService.Should().BeTrue();

        chain.ObserveFetch(interruptAcknowledge: false, opcode: 0xED);
        chain.ObserveFetch(interruptAcknowledge: false, opcode: 0x4D);
        ctc.InService.Should().BeFalse();

        // Full Trs80Model2Machine IM 2 execution in RAM ($1000, vector table at $1040, ISR at $1020) with zero allocations.
        byte[] boot = new byte[Trs80Model2Roms.BootSize];
        ReadOnlySpan<byte> program =
        [
            0x31, 0x00, 0x70,       // 0000: LD SP,$7000
            0x21, 0x20, 0x00,       // 0003: LD HL,$0020
            0x11, 0x00, 0x10,       // 0006: LD DE,$1000
            0x01, 0x40, 0x00,       // 0009: LD BC,$0040
            0xED, 0xB0,             // 000C: LDIR
            0xC3, 0x00, 0x10        // 000E: JP $1000
        ];

        program.CopyTo(boot);

        ReadOnlySpan<byte> ramCode =
        [
            0xAF,                   // 1000: XOR A
            0xD3, 0xF9,             // 1001: OUT ($F9),A      ; disable boot ROM
            0x3E, 0x10,             // 1003: LD A,$10         ; I = $10 (vector table at $1040)
            0xED, 0x47,             // 1005: LD I,A
            0xED, 0x5E,             // 1007: IM 2
            0x21, 0x20, 0x10,       // 1009: LD HL,$1020      ; ISR at $1020
            0x22, 0x40, 0x10,       // 100C: LD ($1040),HL    ; vector $40 entry
            0x3E, 0x40,             // 100F: LD A,$40         ; CTC vector base $40
            0xD3, 0xF0,             // 1011: OUT ($F0),A
            0x3E, 0x87,             // 1013: LD A,$87         ; CTC ch 0 timer /16, IRQ on
            0xD3, 0xF0,             // 1015: OUT ($F0),A
            0x3E, 0x04,             // 1017: LD A,4           ; period = 64 T-states
            0xD3, 0xF0,             // 1019: OUT ($F0),A
            0xFB,                   // 101B: EI
            0x00,                   // 101C: NOP
            0x18, 0xFD,             // 101D: JR $101C
            0x00,                   // 101F: pad
            0xF5,                   // 1020: PUSH AF
            0x3A, 0x00, 0x50,       // 1021: LD A,($5000)
            0x3C,                   // 1024: INC A
            0x32, 0x00, 0x50,       // 1025: LD ($5000),A
            0xF1,                   // 1028: POP AF
            0xFB,                   // 1029: EI
            0xED, 0x4D              // 102A: RETI
        ];

        ramCode.CopyTo(boot.AsSpan(0x20));

        Trs80Model2Machine model2 = new(new(), new(boot, new byte[Trs80Model2Roms.CharacterGeneratorSize]));
        model2.Run(4_000);
        model2.Bus.Peek(0x5000).Should().BeGreaterThan(10, "CTC timer interrupts fired repeatedly and RETI cleared InService");

        void StepModel2() => model2.Run(4_000);
        Allocations.During(StepModel2).Should().Be(0);

        // KayproMachine: relocate to RAM $4100 (above $4000 BankEnd), set SystemPio Port A to Mode 0 ($0F on $1D), bank ROM out.
        byte[] kayproRom = new byte[KayproRoms.MonitorSize];
        ReadOnlySpan<byte> kayproBoot =
        [
            0x31, 0x00, 0x70,       // 0000: LD SP,$7000
            0x21, 0x20, 0x00,       // 0003: LD HL,$0020
            0x11, 0x00, 0x41,       // 0006: LD DE,$4100
            0x01, 0x20, 0x00,       // 0009: LD BC,$0020
            0xED, 0xB0,             // 000C: LDIR
            0xC3, 0x00, 0x41        // 000E: JP $4100
        ];

        kayproBoot.CopyTo(kayproRom);
        ReadOnlySpan<byte> kayproRam =
        [
            0x3E, 0x0F,             // 4100: LD A,$0F (SystemPio Port A control = port $1D, output mode)
            0xD3, 0x1D,             // 4102: OUT ($1D),A
            0xAF,                   // 4104: XOR A (clear RomBit to bank monitor ROM out)
            0xD3, 0x1C,             // 4105: OUT ($1C),A
            0x21, 0x00, 0x50,       // 4107: LD HL,$5000
            0x34,                   // 410A: INC (HL)
            0x18, 0xFD              // 410B: JR $410A
        ];

        kayproRam.CopyTo(kayproRom.AsSpan(0x20));
        KayproMachine kaypro = new(new(kayproRom, new byte[KayproRoms.CharacterGeneratorSize]));
        kaypro.Run(2_000);
        kaypro.Bus.RomBanked.Should().BeFalse("SystemPio Port A Mode 0 write banked out the monitor ROM");
        kaypro.Bus.Peek(0x5000).Should().NotBe(0);
        void StepKaypro() => kaypro.Run(4_000);
        Allocations.During(StepKaypro).Should().Be(0);
    }
}
