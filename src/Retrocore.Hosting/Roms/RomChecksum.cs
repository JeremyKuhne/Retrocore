// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A byte of a ROM that is set so that the sum of a range of bytes is 0, as IBM's BIOSes check.
/// </summary>
/// <param name="Address">The byte's address, in the range.</param>
/// <param name="From">The range's first address.</param>
/// <param name="Size">How many bytes the range has.</param>
internal sealed record RomChecksum(int Address, int From, int Size);
