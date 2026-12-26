// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  One of a machine's sound outputs. The debugger sends each one's sound, naming it; the desktop plays the main
///  one and drops the others until it mixes them.
/// </summary>
internal interface IAudioOutput
{
    /// <summary>
    ///  Gets the output's id, unique within its machine, such as <c>main</c>.
    /// </summary>
    string Id { get; }

    /// <summary>
    ///  Gets the output's name, for people.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Gets the machine's sound mode, set at launch or by its sound request, such as <c>speaker</c> or <c>off</c>;
    ///  null for a machine without sound.
    /// </summary>
    string? Mode { get; }

    /// <summary>
    ///  Gets the sample format before any PCM is produced; null when this output does not produce sound.
    /// </summary>
    (int Rate, int Channels)? Format { get; }

    /// <summary>
    ///  Takes the audio the output made since the last call, for the panel to play while running.
    /// </summary>
    /// <returns>
    ///  The <c>rate</c>, <c>channels</c> and base64 16-bit PCM <c>samples</c>, or null when sound is off or nothing
    ///  has collected.
    /// </returns>
    JsonObject? Take();

    /// <summary>
    ///  Takes the audio the output made since the last call as 16-bit PCM, for a player in the same process.
    /// </summary>
    /// <param name="block">The samples, valid until the machine makes or takes more sound.</param>
    /// <returns>Whether sound is on and any samples had collected.</returns>
    bool Take(out PcmBlock block);
}
