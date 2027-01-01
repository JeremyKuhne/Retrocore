// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A MIDI device of the host's that plays what it is sent.
/// </summary>
internal interface IMidiPort : IDisposable
{
    /// <summary>
    ///  Gets the device's name.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Sends one message, which may take as long as the device does.
    /// </summary>
    /// <param name="message">A whole message with its status: up to three bytes, or an exclusive one.</param>
    void Send(ReadOnlySpan<byte> message);
}
