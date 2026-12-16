// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A daisy-chain device with one interrupt, for testing the chain's protocol.
/// </summary>
/// <param name="vector">The vector it supplies.</param>
internal sealed class FakeDaisyDevice(byte vector) : IZ80DaisyDevice
{
    /// <summary>
    ///  Gets or sets whether the device requests its interrupt.
    /// </summary>
    public bool Requesting { get; set; }

    /// <summary>
    ///  Gets how many times the Z80 acknowledged the device.
    /// </summary>
    public int Acknowledged { get; private set; }

    /// <inheritdoc/>
    public byte? PendingVector => Requesting && !InService ? vector : null;

    /// <inheritdoc/>
    public bool InService { get; private set; }

    /// <inheritdoc/>
    public void Acknowledge()
    {
        Acknowledged++;
        Requesting = false;
        InService = true;
    }

    /// <summary>
    ///  Gets how many times the chain ended the device's service.
    /// </summary>
    public int Returned { get; private set; }

    /// <inheritdoc/>
    public void ReturnFromInterrupt()
    {
        Returned++;
        InService = false;
    }
}
