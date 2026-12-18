// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Debug.Project;

/// <summary>
///  A machine's CP/M system disk as the <c>cpm</c> environment builds on it.
/// </summary>
/// <param name="Set">The boot media set it is found by.</param>
/// <param name="Geometry">Its file system's geometry.</param>
/// <param name="Extension">The extension of the disk the build writes.</param>
/// <param name="ImageKind">What the build's disk is, as the build reports it.</param>
/// <param name="Records">Reads the disk's image into CP/M's record order.</param>
/// <param name="Image">Writes a copy of the disk's image, from the image and its records in CP/M's order.</param>
internal sealed record CpmSystem(
    string Set,
    CpmGeometry Geometry,
    string Extension,
    string ImageKind,
    Func<byte[], byte[]> Records,
    Func<byte[], byte[], byte[]> Image);
