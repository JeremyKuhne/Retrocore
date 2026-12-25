// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The state of an 8237A DMA controller, one clock each, by the names its data sheet gives them.
/// </summary>
public enum Dma8237State
{
    /// <summary>
    ///  SI: no service is in progress. The program can reach the registers, and the chip samples the requests.
    /// </summary>
    SI,

    /// <summary>
    ///  S0: the chip has asked for the bus and waits for it.
    /// </summary>
    S0,

    /// <summary>
    ///  S1: the high byte of the address goes to its latch.
    /// </summary>
    S1,

    /// <summary>
    ///  S2: the address is out, the request is acknowledged and the read strobe begins.
    /// </summary>
    S2,

    /// <summary>
    ///  S3: the write strobe begins. Compressed timing leaves it out.
    /// </summary>
    S3,

    /// <summary>
    ///  SW: READY was low, so the transfer waits.
    /// </summary>
    SW,

    /// <summary>
    ///  S4: the transfer is made and the strobes end.
    /// </summary>
    S4,

    /// <summary>
    ///  S11: the high byte of a memory-to-memory transfer's source address goes to its latch.
    /// </summary>
    S11,

    /// <summary>
    ///  S12: the source address is out and the read strobe begins.
    /// </summary>
    S12,

    /// <summary>
    ///  S13: the memory has another clock.
    /// </summary>
    S13,

    /// <summary>
    ///  S14: the chip takes the byte.
    /// </summary>
    S14,

    /// <summary>
    ///  S21: the high byte of the destination address goes to its latch.
    /// </summary>
    S21,

    /// <summary>
    ///  S22: the destination address is out.
    /// </summary>
    S22,

    /// <summary>
    ///  S23: the write strobe begins.
    /// </summary>
    S23,

    /// <summary>
    ///  S24: the memory takes the byte.
    /// </summary>
    S24,

    /// <summary>
    ///  A channel in cascade mode has the bus for the controller behind it. The data sheet doesn't name this state.
    /// </summary>
    Cascade
}
