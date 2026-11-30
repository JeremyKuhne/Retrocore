// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The VIC's voices, noise and dividers run while no sink listens, so a sink attached later hears them where a sink
///  attached all along would.
/// </summary>
[TestClass]
public sealed class VicMutedVoicesTests
{
    /// <summary>
    ///  A chip that ran muted and one that was heard, both given a new sink at the same cycle, send the same samples
    ///  from then on: the sink's change clears both filters alike, and the voices must be in the same place.
    /// </summary>
    /// <param name="standard">The chip: the 6560 or the 6561.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc)]
    [DataRow(VicVideoStandard.Pal)]
    public void VoicesRunWhileMuted(VicVideoStandard standard)
    {
        Vic6560 muted = new(new BlankVicMemory(), standard);
        Vic6560 heard = new(new BlankVicMemory(), standard) { AudioSink = new CountingAudioSink() };

        // All four voices on, the noise among them, at full volume.
        foreach (Vic6560 chip in (Vic6560[])[muted, heard])
        {
            chip.Write(10, 0xC1);
            chip.Write(11, 0xD3);
            chip.Write(12, 0xE7);
            chip.Write(13, 0xF5);
            chip.Write(14, 0x0F);
        }

        for (int cycle = 0; cycle < 123_457; cycle++)
        {
            muted.Tick();
            heard.Tick();
        }

        CollectingAudioSink late = new();
        CollectingAudioSink along = new();
        muted.AudioSink = late;
        heard.AudioSink = along;
        for (int cycle = 0; cycle < 200_000; cycle++)
        {
            muted.Tick();
            heard.Tick();
        }

        muted.FlushAudio();
        heard.FlushAudio();
        late.Samples.Length.Should().BeGreaterThan(1000);
        late.Samples.ToArray().Should().Contain(sample => sample != 0, "the voices are heard");
        late.Samples.ToArray().Should().Equal(along.Samples.ToArray());
    }

    /// <summary>
    ///  A chip muted and heard in turns, its voice and volume registers written pseudo-randomly throughout, sends what a chip
    ///  heard all along sends while both are heard: the muted voices catch up exactly when a sink comes back or a
    ///  register is written.
    /// </summary>
    /// <param name="standard">The chip: the 6560 or the 6561.</param>
    [TestMethod]
    [DataRow(VicVideoStandard.Ntsc)]
    [DataRow(VicVideoStandard.Pal)]
    public void VoicesCatchUpThroughWritesAndMutes(VicVideoStandard standard)
    {
        Vic6560 muted = new(new BlankVicMemory(), standard);
        Vic6560 heard = new(new BlankVicMemory(), standard) { AudioSink = new CountingAudioSink() };
        CollectingAudioSink late = new();
        CollectingAudioSink along = new();
        uint random = 0x51ED_270B;
        for (int cycle = 0; cycle < 3_000_000; cycle++)
        {
            uint value = Next(ref random);
            if ((value & 0x3FF) == 0)
            {
                int register = 10 + (int)(value >> 10) % 5;
                byte data = (byte)(value >> 16);
                muted.Write(register, data);
                heard.Write(register, data);
            }

            // Every 100,000 cycles the first chip's sink comes or goes; the second's is swapped, so both filters clear
            // alike, and it keeps what it hears only while the first hears too.
            if (cycle % 100_000 == 0)
            {
                bool listen = (cycle / 100_000 & 1) != 0;
                muted.FlushAudio();
                heard.FlushAudio();
                muted.AudioSink = listen ? late : null;
                heard.AudioSink = listen ? along : new CountingAudioSink();
            }

            muted.Tick();
            heard.Tick();
        }

        muted.FlushAudio();
        heard.FlushAudio();
        late.Samples.Length.Should().BeGreaterThan(10_000);
        late.Samples.ToArray().Should().Contain(sample => sample != 0, "the voices are heard");
        late.Samples.ToArray().Should().Equal(along.Samples.ToArray());
    }

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
