// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

/// <summary>
///  The sound chips' mixed output, through a long run of pseudo-random register writes, is the output the chips gave
///  before their mixers kept the mix between changes: pinned by a hash of the bits of POKEY's level each cycle, the
///  SN76489's each step, and each sample the VIC sends.
/// </summary>
/// <remarks>
///  <para>
///   The hashes were taken from the mixers that summed the channels on every read, so a change to when a mix is
///   recomputed that misses one of the writes or steps that change it changes the hash. The VIC still sums its voices
///   each cycle, as keeping its mix gained nothing measurable; its pin guards a later attempt. Its pin was retaken when
///   its samples moved onto the shared integrator at the clock the machine is paced by, which
///   <c>PcmIdealResamplerTests</c> checks against an ideal resampler. POKEY's was retaken when its clocks' phase, noise
///   and reloads moved to the cycles that the Altirra Hardware Reference Manual gives, which <c>PokeyTests</c> checks.
///  </para>
/// </remarks>
[TestClass]
public class SoundMixExactnessTests
{
    private const int Cycles = 4_000_000;

    /// <summary>
    ///  POKEY's level each cycle, through writes to its frequencies, controls, AUDCTL, STIMER and SKCTL.
    /// </summary>
    [TestMethod]
    public void PokeyLevelsAreUnchanged()
    {
        Pokey pokey = new();
        pokey.Write(15, 0x03);
        uint random = 0x1234_5678;
        ulong hash = Offset;
        float previous = 0;
        int changes = 0;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            if ((cycle & 0x3FF) == 0)
            {
                uint value = Next(ref random);
                int register = (int)(value % 11);
                byte data = (byte)(value >> 8);
                switch (register)
                {
                    case < 8:
                        pokey.Write(register, (register & 1) == 0 ? (byte)(data >> 2) : data);
                        break;
                    case 8:
                        pokey.Write(8, data);
                        break;
                    case 9:
                        pokey.Write(9, 0);
                        break;
                    default:
                        // SKCTL: about a quarter of the writes hold POKEY in initialization; half of the rest set
                        // two-tone.
                        pokey.Write(15, (data & 0x30) == 0 ? (byte)0x00 : (byte)(0x03 | (data & 0x08)));
                        break;
                }
            }

            pokey.Tick();
            float level = pokey.Output;
            if (level != previous) { changes++; }
            previous = level;
            hash = Mix(hash, level);
        }

        changes.Should().BeGreaterThan(10_000, "the run should make sound");
        hash.Should().Be(2019261648061093669UL);
    }

    /// <summary>
    ///  The SN76489's level each step, through latched and data writes to every register and the power-on
    ///  attenuations.
    /// </summary>
    [TestMethod]
    public void Sn76489LevelsAreUnchanged()
    {
        Sn76489 chip = new();
        uint random = 0x9E37_79B9;
        ulong hash = Offset;
        float previous = 0;
        int changes = 0;
        for (int step = 0; step < Cycles / 4; step++)
        {
            if ((step & 0xFF) == 0)
            {
                uint value = Next(ref random);
                if ((value & 0xF000_0000) == 0) { chip.SetAllAttenuations((byte)(value >> 8)); }
                else { chip.Write((byte)(value >> 8)); }
            }

            chip.Tick();
            float level = chip.Output;
            if (level != previous) { changes++; }
            previous = level;
            hash = Mix(hash, level);
        }

        changes.Should().BeGreaterThan(10_000, "the run should make sound");
        hash.Should().Be(16301396564006891839UL);
    }

    /// <summary>
    ///  The Tandy's PCM bits through writes to the generator, timer and source switch, at either CPU speed.
    /// </summary>
    /// <param name="dots">Dots per CPU clock.</param>
    /// <param name="expected">The PCM hash before sound runs were batched.</param>
    [TestMethod]
    [DataRow(2, 17497941110398378569UL)]
    [DataRow(3, 2952429395380272041UL)]
    public void TandySamplesAreUnchanged(int dots, ulong expected)
    {
        Tandy1000Sound sound = new(speakerSwitch: true);
        HashingAudioSink sink = new();
        sound.Sink = sink;
        uint random = 0x4A49_65AE;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            if ((cycle & 0x7F) == 0)
            {
                uint value = Next(ref random);
                sound.Write((byte)(value >> 8));
                sound.Control = (byte)(value >> 16);
            }

            sound.Timer = (cycle & 0x40) != 0;
            sound.Advance(dots);
        }

        sound.Flush();
        sink.Changes.Should().BeGreaterThan(10_000);
        sink.Hash.Should().Be(expected);
    }

    /// <summary>
    ///  Writes between generator steps keep the same PCM as integrating every CPU clock.
    /// </summary>
    /// <param name="dots">Dots per CPU clock.</param>
    /// <param name="expected">The PCM hash of the eager integration.</param>
    [TestMethod]
    [DataRow(2, 6913140772401185835UL)]
    [DataRow(3, 15073257305536173887UL)]
    public void TandySoundWritesSplitRuns(int dots, ulong expected)
    {
        Tandy1000Sound sound = new(speakerSwitch: true);
        HashingAudioSink sink = new();
        sound.Sink = sink;
        uint random = 0x789B_CDEF;
        for (int cycle = 0; cycle < 200_000; cycle++)
        {
            if (cycle % 73 == 1)
            {
                uint value = Next(ref random);
                sound.Write((byte)(value >> 8));
                sound.Control = (byte)(value >> 16);
            }

            sound.Timer = (cycle & 63) < 19;
            sound.Advance(dots);
        }

        sound.Flush();
        sink.Changes.Should().BeGreaterThan(500);
        sink.Hash.Should().Be(expected);
    }

    /// <summary>
    ///  The VIC's samples, through writes to its voices, noise and volume.
    /// </summary>
    /// <param name="standard">The chip: the 6560 or the 6561.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc)]
    [DataRow(VicVideoStandard.Pal)]
    public void VicSamplesAreUnchanged(VicVideoStandard standard)
    {
        Vic6560 chip = new(new BlankVicMemory(), standard);
        HashingAudioSink sink = new();
        chip.AudioSink = sink;
        uint random = 0x85EB_CA6B;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            if ((cycle & 0x7FF) == 0)
            {
                uint value = Next(ref random);
                chip.Write(10 + (int)(value % 5), (byte)(value >> 8));
            }

            chip.Tick();
        }

        chip.FlushAudio();
        sink.Changes.Should().BeGreaterThan(10_000, "the run should make sound");
        sink.Hash.Should().Be(standard == VicVideoStandard.Ntsc ? 17470233733655170095UL : 14195641230327070943UL);
    }

    private static ulong Offset => HashingAudioSink.Offset;

    private static ulong Mix(ulong hash, float level) => HashingAudioSink.Mix(hash, level);

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
