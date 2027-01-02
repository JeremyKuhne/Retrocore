// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A part of a chip, where the debugger sees it.
/// </summary>
/// <param name="Area">The memory area it is in.</param>
/// <param name="Start">The address of its first byte.</param>
/// <param name="Size">How many addresses it has.</param>
/// <param name="Offset">Where it starts in the chip.</param>
internal readonly record struct RomChipPart(Enum? Area, int Start, int Size, int Offset = 0);
