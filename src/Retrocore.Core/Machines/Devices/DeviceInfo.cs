// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a device is, which does not change while the machine runs.
/// </summary>
public sealed record DeviceInfo
{
    /// <summary>
    ///  Gets the name the machine's own documentation uses, such as <c>Drive 0</c> or <c>Cassette</c>.
    /// </summary>
    public required string Name { get; init; }

    /// <summary>
    ///  Gets the few characters the machine's commands name the device by, such as <c>S6,D1</c>, <c>D1:</c> or
    ///  <c>8</c>, or its number where they don't; <see langword="null"/> when it is the only one of its kind and has none.
    /// </summary>
    public string? ShortName { get; init; }

    /// <summary>
    ///  Gets what the device is, such as <c>5¼-inch single-sided floppy drive</c>.
    /// </summary>
    public required string Description { get; init; }

    /// <summary>
    ///  Gets what drives the device, such as <c>FD1771 in the Expansion Interface</c>.
    /// </summary>
    public required string Controller { get; init; }

    /// <summary>
    ///  Gets the size of floppy disk the device takes, or <see cref="FloppySize.None"/> when it takes none.
    /// </summary>
    public FloppySize FloppySize { get; init; }

    /// <summary>
    ///  Gets the image file extensions the host can insert, without dots, such as <c>jv1</c> and <c>jv3</c>.
    /// </summary>
    public IReadOnlyList<string> Formats { get; init; } = [];

    /// <summary>
    ///  Gets the image file extensions the host can save the device's media as, without dots; empty when it saves
    ///  none.
    /// </summary>
    public IReadOnlyList<string> SaveFormats { get; init; } = [];

    /// <summary>
    ///  Gets the file extensions a recording can be made to, without dots, for a recorder that records to fewer than it
    ///  saves; empty when it records to those it saves (or, saving none, those it takes).
    /// </summary>
    public IReadOnlyList<string> RecordFormats { get; init; } = [];

    /// <summary>
    ///  Gets the kinds of blank medium the drive can make for a new image, whether by inserting a medium from an
    ///  <c>IBlankMediumSource</c> or by starting the machine's RECORD action.
    /// </summary>
    public IReadOnlyList<BlankMedium> Blanks { get; init; } = [];

    /// <summary>
    ///  Gets what the host can do to the device's media.
    /// </summary>
    public MediaOperations Operations { get; init; }

    /// <summary>
    ///  Gets the tracks the head can reach, or 0 when the device has none.
    /// </summary>
    public int Tracks { get; init; }

    /// <summary>
    ///  Gets the sides the device reads, or 0 when the device has none.
    /// </summary>
    public int Sides { get; init; }
}
