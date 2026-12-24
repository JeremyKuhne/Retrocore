// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  A program in a T64 image.
/// </summary>
/// <param name="Name">Its name, 16 bytes of PETSCII, with spaces after it.</param>
/// <param name="Start">Where it loads.</param>
/// <param name="Bytes">Its bytes, at least one.</param>
internal sealed record T64Program(byte[] Name, ushort Start, byte[] Bytes);
