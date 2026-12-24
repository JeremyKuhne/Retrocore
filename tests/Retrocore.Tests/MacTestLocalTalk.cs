// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A computer's end of a LocalTalk cable in memory, which gives the frames of each to the others.
/// </summary>
/// <param name="cable">All ends of the cable, which this one becomes one of.</param>
internal sealed class MacTestLocalTalk(List<MacTestLocalTalk> cable) : ILocalTalkCable
{
    private readonly Queue<byte[]> _waiting = [];

    /// <summary>
    ///  Gets the frames that the computer has sent.
    /// </summary>
    public List<byte[]> Sent { get; } = [];

    /// <summary>
    ///  Gets or sets what happens each time the box looks for a frame, such as another computer's run to this time.
    /// </summary>
    public Action? Looking { get; set; }

    /// <summary>
    ///  Has a frame come to this computer.
    /// </summary>
    /// <param name="frame">The frame.</param>
    public void Deliver(params byte[] frame) => _waiting.Enqueue(frame);

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> frame)
    {
        byte[] copy = frame.ToArray();
        Sent.Add(copy);
        foreach (MacTestLocalTalk end in cable)
        {
            if (end != this) { end._waiting.Enqueue(copy); }
        }
    }

    /// <inheritdoc/>
    public byte[]? Receive()
    {
        Looking?.Invoke();
        return _waiting.TryDequeue(out byte[]? frame) ? frame : null;
    }
}
