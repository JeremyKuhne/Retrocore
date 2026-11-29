// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  Records the machine's acknowledge and return notifications without modeling a peripheral decoder.
/// </summary>
internal sealed class DaisyProbeDevice : IZ80DaisyDevice
{
    /// <summary>
    ///  Gets or sets whether an interrupt is pending.
    /// </summary>
    internal bool Pending { get; set; }

    /// <inheritdoc/>
    public byte? PendingVector => Pending ? (byte)0x4D : null;

    /// <inheritdoc/>
    public bool InService { get; set; }

    /// <summary>
    ///  Gets the number of return notifications.
    /// </summary>
    internal int Returns { get; private set; }

    /// <inheritdoc/>
    public void Acknowledge()
    {
        Pending = false;
        InService = true;
    }

    /// <inheritdoc/>
    public void ReturnFromInterrupt()
    {
        InService = false;
        Returns++;
    }
}
