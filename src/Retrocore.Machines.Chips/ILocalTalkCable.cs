// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The cable a <see cref="LocalTalkBox"/> is connected to: it carries whole frames of the LocalTalk Link Access
///  Protocol, without their checksums and without the requests and clearances to send.
/// </summary>
public interface ILocalTalkCable
{
    /// <summary>
    ///  Sends a frame to the other computers.
    /// </summary>
    /// <param name="frame">The frame: the node it is for (255 for all), the one it is from, its type, its data.</param>
    void Send(ReadOnlySpan<byte> frame);

    /// <summary>
    ///  Takes the next frame another computer has sent.
    /// </summary>
    /// <returns>The frame, or <see langword="null"/> when there is none.</returns>
    byte[]? Receive();
}
