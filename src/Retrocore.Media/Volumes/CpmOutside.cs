// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What a CP/M disk has outside its records to start its system, such as a drive's own directory.
/// </summary>
/// <param name="Bytes">Its bytes.</param>
/// <param name="Image">Makes the image of the disk from its records and another disk's bytes.</param>
/// <param name="Takes">Whether another disk's bytes start this one too.</param>
internal sealed record CpmOutside(byte[] Bytes, Func<byte[], byte[], byte[]> Image, Func<byte[], bool> Takes);
