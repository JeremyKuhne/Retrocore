// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What an 8237A DMA controller's strobes do in the transfer in progress.
/// </summary>
public enum Dma8237Transfer
{
    /// <summary>
    ///  No transfer is in progress.
    /// </summary>
    None,

    /// <summary>
    ///  The chip puts out addresses with no strobe.
    /// </summary>
    Verify,

    /// <summary>
    ///  IOR and MEMW: the acknowledged device's byte goes to memory.
    /// </summary>
    DeviceToMemory,

    /// <summary>
    ///  MEMR and IOW: a byte of memory goes to the acknowledged device.
    /// </summary>
    MemoryToDevice,

    /// <summary>
    ///  MEMR alone: a byte of memory goes to the chip's temporary register.
    /// </summary>
    MemoryRead,

    /// <summary>
    ///  MEMW alone: the temporary register goes to memory.
    /// </summary>
    MemoryWrite
}
