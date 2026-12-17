// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A ROM cartridge and the host's description of it, as a launch or a successful insert supplies them.
/// </summary>
/// <typeparam name="TCartridge">The machine's cartridge type.</typeparam>
public sealed record CartridgeMount<TCartridge> where TCartridge : class
{
    /// <summary>
    ///  Creates a mount description.
    /// </summary>
    /// <param name="cartridge">The cartridge; the machine owns its ROM and any runtime state.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>CRT</c>; empty when it is unknown.</param>
    /// <param name="board">Its board or hardware type, when known.</param>
    /// <param name="source">Its source, such as an image path or a distinct in-memory overlay identifier.</param>
    /// <param name="sourceHash">
    ///  The source's hash when known, such as a SHA-256 digest; Core does not compute it.
    /// </param>
    /// <exception cref="ArgumentException">The cartridge or label is missing, or the format is null.</exception>
    public CartridgeMount(
        TCartridge cartridge,
        string label,
        string format,
        string? board = null,
        string? source = null,
        string? sourceHash = null)
    {
        ArgumentNullException.ThrowIfNull(cartridge);
        ArgumentException.ThrowIfNullOrWhiteSpace(label);
        ArgumentNullException.ThrowIfNull(format);
        Cartridge = cartridge;
        Label = label;
        Format = format;
        Board = board;
        Source = source;
        SourceHash = sourceHash;
    }

    /// <summary>
    ///  Gets the cartridge.
    /// </summary>
    public TCartridge Cartridge { get; }

    /// <summary>
    ///  Gets what the host calls it.
    /// </summary>
    public string Label { get; }

    /// <summary>
    ///  Gets its image format, or an empty string when it is unknown.
    /// </summary>
    public string Format { get; }

    /// <summary>
    ///  Gets its board or hardware type, when known.
    /// </summary>
    public string? Board { get; }

    /// <summary>
    ///  Gets its source, when known; an in-memory overlay must not look like a saved image.
    /// </summary>
    public string? Source { get; }

    /// <summary>
    ///  Gets the source's hash, when known.
    /// </summary>
    public string? SourceHash { get; }
}
