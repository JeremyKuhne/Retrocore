// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's sound, sent to an <see cref="IAudioSink"/> as it is made.
/// </summary>
public interface IAudioSource
{
    /// <summary>
    ///  Gets the channels the sound has now: one for a speaker or a single sound chip, two where the machine makes
    ///  stereo, as a Mockingboard's two sound chips do, which can change as a card goes in or out. The sink is always
    ///  given stereo frames.
    /// </summary>
    int Channels { get; }

    /// <summary>
    ///  Gets the sample frames a second the sink is given.
    /// </summary>
    int SampleRate { get; }

    /// <summary>
    ///  Sends the sound to a sink, replacing any before, or to none.
    /// </summary>
    /// <param name="sink">The sink, or null to stop making samples.</param>
    void Attach(IAudioSink? sink);

    /// <summary>
    ///  Sends the sink the samples made so far that a full block has not yet carried.
    /// </summary>
    void Flush();
}
