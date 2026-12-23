// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A recording's sound as a picture has it.
/// </summary>
[TestClass]
public class WaveSignalTests
{
    /// <summary>
    ///  Each part has its lowest and highest sample, and every sample is in one.
    /// </summary>
    [TestMethod]
    public void PartsHaveTheirExtremes()
    {
        byte[] wave = WaveFile.Create(10, 5);
        for (int sample = 0; sample < 10; sample++)
        {
            WaveFile.Put(wave, sample, (short)(sample % 2 == 0 ? sample * 100 : sample * -100));
        }

        WaveSignal signal = WaveSignal.Read(wave, 3) ?? throw new AssertFailedException("It has a signal.");
        signal.Seconds.Should().Be(2);
        signal.Parts.Should().Equal((-100, 200), (-500, 400), (-900, 800));
        WaveSignal.Read(wave, 100)?.Parts.Should().HaveCount(10);
    }

    /// <summary>
    ///  What is no recording, or one without samples, has no signal.
    /// </summary>
    [TestMethod]
    public void OthersHaveNone()
    {
        WaveSignal.Read([], 10).Should().BeNull();
        WaveSignal.Read([.. "RIFF"u8, 0, 0, 0, 0, .. "WAVE"u8], 10).Should().BeNull();
        WaveSignal.Read(WaveFile.Create(0, 8000), 10).Should().BeNull();
    }
}
