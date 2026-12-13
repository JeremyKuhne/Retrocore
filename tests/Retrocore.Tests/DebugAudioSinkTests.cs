// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  How the debugger's audio sink collects a machine's sound as 16-bit PCM for the panel and the Desktop to play.
/// </summary>
[TestClass]
public class DebugAudioSinkTests
{
    /// <summary>
    ///  A mono sink mixes each stereo frame's two sides; a stereo sink keeps both, interleaved.
    /// </summary>
    [TestMethod]
    public void MixesToItsChannels()
    {
        DebugAudioSink mono = new(channels: 1, sampleRate: 100);
        mono.WriteSamples([1f, 0f, -1f, -1f, 2f, 2f]);
        mono.Take(new HeldAudioSource(), out PcmBlock monoBlock).Should().BeTrue();
        monoBlock.Rate.Should().Be(100);
        monoBlock.Channels.Should().Be(1);
        monoBlock.Samples.ToArray().Should().Equal((short)(short.MaxValue / 2f), (short)-short.MaxValue, short.MaxValue);

        DebugAudioSink stereo = new(channels: 2, sampleRate: 100);
        stereo.WriteSamples([1f, -0.5f, 0f, 1f]);
        stereo.Take(new HeldAudioSource(), out PcmBlock stereoBlock).Should().BeTrue();
        stereoBlock.Channels.Should().Be(2);
        stereoBlock.Samples.ToArray().Should().Equal(
            short.MaxValue, (short)(-0.5f * short.MaxValue), (short)0, short.MaxValue);
    }

    /// <summary>
    ///  Taking flushes the machine's sound first, then empties the sink, so the next take has only what came after.
    /// </summary>
    [TestMethod]
    public void TakeFlushesThenEmpties()
    {
        DebugAudioSink sink = new(channels: 1, sampleRate: 100);
        HeldAudioSource source = new() { Sink = sink, Held = [0.5f, 0.5f] };
        sink.WriteSamples([1f, 1f]);

        sink.Take(source, out PcmBlock first).Should().BeTrue();
        first.Samples.ToArray().Should().Equal(short.MaxValue, (short)(0.5f * short.MaxValue));
        source.Flushes.Should().Be(1);

        sink.Take(source, out PcmBlock second).Should().BeFalse();
        second.Samples.Length.Should().Be(0);
    }

    /// <summary>
    ///  While nothing takes the sound, only the latest second is kept, whether it comes in small blocks or one large
    ///  one.
    /// </summary>
    [TestMethod]
    public void KeepsTheLatestSecond()
    {
        DebugAudioSink sink = new(channels: 2, sampleRate: 4);
        for (int frame = 0; frame < 6; frame++) { sink.WriteSamples([frame / 10f, -frame / 10f]); }
        sink.Take(new HeldAudioSource(), out PcmBlock small).Should().BeTrue();
        small.Samples.ToArray().Should().Equal(Expected(2, 3, 4, 5));

        float[] large = new float[14];
        for (int frame = 0; frame < 7; frame++)
        {
            large[frame * 2] = frame / 10f;
            large[frame * 2 + 1] = -frame / 10f;
        }

        sink.WriteSamples([0.9f, -0.9f]);
        sink.WriteSamples(large);
        sink.Take(new HeldAudioSource(), out PcmBlock big).Should().BeTrue();
        big.Samples.ToArray().Should().Equal(Expected(3, 4, 5, 6));

        static short[] Expected(params int[] frames) =>
            [.. frames.SelectMany(frame => new[]
            {
                (short)(frame / 10f * short.MaxValue),
                (short)(-frame / 10f * short.MaxValue)
            })];
    }

    /// <summary>
    ///  The block the debug adapter sends is the samples as base64 little-endian 16-bit PCM.
    /// </summary>
    [TestMethod]
    public void BlockSendsBase64Pcm()
    {
        JsonObject json = new PcmBlock(22050, 2, [1, -2]).ToJson();
        json["rate"]?.GetValue<int>().Should().Be(22050);
        json["channels"]?.GetValue<int>().Should().Be(2);
        Convert.FromBase64String(json["samples"]?.GetValue<string>() ?? "").Should().Equal(0x01, 0x00, 0xFE, 0xFF);
    }
}
