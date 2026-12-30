// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  Traces of an MSX's sound, recorded from the mixer that ran every source on each clock.
/// </summary>
[TestClass]
public class MsxAudioTraceTests : IAudioSink
{
    private ulong _hash = 14695981039346656037UL;

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        foreach (float sample in interleavedStereo) { Mix(BitConverter.SingleToUInt32Bits(sample)); }
    }

    /// <summary>
    ///  Random writes to the sound chips, the sound bit, a cartridge's chip that comes and goes, and a sink that does,
    ///  give the samples and registers traced.
    /// </summary>
    /// <param name="sources">
    ///  What the machine has: nothing more, <c>music</c>, <c>cartridge</c>, <c>unit</c> or <c>system</c>.
    /// </param>
    /// <param name="seed">The random numbers' seed.</param>
    /// <param name="hash">The trace's hash.</param>
    [TestMethod]
    [DataRow("", 1, 9849437299998302377UL)]
    [DataRow("", 2, 15636333939032391315UL)]
    [DataRow("music", 3, 3603953347909381797UL)]
    [DataRow("music", 4, 10582566609973910058UL)]
    [DataRow("cartridge", 5, 14258170594498491095UL)]
    [DataRow("unit", 6, 14171719651553435942UL)]
    [DataRow("system", 7, 1460547618389116963UL)]
    public void RunsAsTraced(string sources, int seed, ulong hash)
    {
        Random random = new(seed);
        MsxAudio audio = new() { Sink = this };
        if (sources is "music" or "system") { audio.Music = new(); }
        MsxS1990? system = sources == "system" ? new() : null;
        audio.System = system;
        K051649? cartridge = sources == "cartridge" ? new() : null;
        K051649? second = sources == "cartridge" ? new() : null;
        Ym2151? unit = sources == "unit" ? new() : null;
        audio.FmUnit = unit;
        bool soundBit = false;
        bool isPlugged = true;
        bool isSecondPlugged = true;
        for (int step = 0; step < 30_000; step++)
        {
            // Now and then a while in which little is written, and the channels are off.
            bool isQuiet = (step / 1_000) % 3 == 2;
            switch (random.Next(isQuiet ? 40 : 10))
            {
                case <= 4:
                    int register = random.Next(16);
                    audio.Chip.LatchAddress((byte)register);
                    audio.Chip.Write((byte)(isQuiet && register is >= 8 and <= 10 ? 0 : random.Next(256)));
                    break;
                case 5:
                    soundBit = !soundBit;
                    break;
                case 6:
                    // The cartridges' first: a look at the YM2413 would catch them up.
                    if (random.Next(20) == 0) { second?.Reset(); }
                    int channel = random.Next(5);
                    cartridge?.Write(random.Next(0x80), (byte)random.Next(256));
                    cartridge?.Write(random.Next(0x80, 0x90), (byte)random.Next(256));
                    second?.Write(channel * 16, (byte)random.Next(256));
                    second?.Write(0x80 + (channel * 2) + random.Next(2), (byte)random.Next(256));
                    second?.Write(0x8A + random.Next(6), (byte)(isQuiet ? 0 : random.Next(256)));
                    int address = random.Next(0x39);
                    audio.Music?.Write(0, (byte)address);
                    audio.Music?.Write(1, (byte)(isQuiet && address >= 0x0E ? 0 : random.Next(256)));
                    unit?.Write(0, (byte)random.Next(256));
                    unit?.Write(1, (byte)random.Next(256));
                    system?.Write(0xA5, (byte)(random.Next(4) == 0 ? random.Next(32) : 2), 0);
                    system?.Write(0xA4, (byte)random.Next(256), 0);
                    system?.LatchSample();
                    break;
                case 7:
                    audio.Chip.LatchAddress((byte)random.Next(14));
                    Mix(audio.Chip.Read());
                    Mix(audio.Chip.NoiseState);
                    Mix((uint)audio.Chip.EnvelopeLevel);
                    break;
                case 8 when random.Next(20) == 0:
                    isPlugged = random.Next(2) == 0;
                    isSecondPlugged = random.Next(2) == 0;
                    break;
                case 9 when random.Next(20) == 0:
                    if (random.Next(2) == 0) { audio.Flush(); }
                    audio.Sink = audio.Sink is null ? this : null;
                    break;
                case 9 when system is not null && random.Next(20) == 0:
                    system.IsPaused = !system.IsPaused;
                    system.Write(0xA7, (byte)random.Next(4), 0);
                    break;
            }

            int clocks = random.Next(20) == 0 ? random.Next(6_000) : random.Next(100);
            for (int clock = 0; clock < clocks; clock++)
            {
                unit?.Tick();
                audio.Tick(soundBit, isPlugged ? cartridge : null, isSecondPlugged ? second : null);
            }
        }

        audio.Flush();
        _hash.Should().Be(hash);
    }

    private void Mix(uint value) => _hash = (_hash ^ value) * 1099511628211UL;
}
