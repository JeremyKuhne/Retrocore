// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A ROM cartridge slot whose machine-specific cartridge type is known.
/// </summary>
/// <typeparam name="TCartridge">The machine's cartridge type; it need not be a mutable medium.</typeparam>
public interface ICartridgeSlot<TCartridge> : ICartridgeSlot where TCartridge : class
{
    /// <summary>
    ///  Gets the cartridge in the slot, or null when it is empty.
    /// </summary>
    TCartridge? Cartridge { get; }

    /// <summary>
    ///  Gets the mounted cartridge and its metadata together, or null when the slot is empty.
    /// </summary>
    CartridgeMount<TCartridge>? Mount { get; }

    /// <summary>
    ///  Inserts or replaces a cartridge. Validation must finish before the current mount is changed; failure leaves
    ///  the old cartridge, metadata, generation and pending reset untouched.
    /// </summary>
    /// <param name="cartridge">The cartridge, already parsed and validated by the machine or host.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>CRT</c>; empty when it is unknown.</param>
    /// <param name="board">Its board or hardware type, when known.</param>
    /// <param name="source">Its source, such as an image path or a distinct in-memory overlay identifier.</param>
    /// <param name="sourceHash">The source's hash when known, such as a SHA-256 digest.</param>
    /// <exception cref="NotSupportedException">The slot does not support runtime insert.</exception>
    /// <exception cref="ArgumentException">The candidate or its metadata is invalid.</exception>
    void Insert(
        TCartridge cartridge,
        string label,
        string format,
        string? board = null,
        string? source = null,
        string? sourceHash = null);
}
