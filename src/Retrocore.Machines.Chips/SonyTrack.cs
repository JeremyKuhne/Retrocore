// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A side of a track as a <see cref="SonyDrive"/> has it under its head.
/// </summary>
/// <param name="Bits">Its cells, most significant bit of each byte first, 1 for a transition.</param>
/// <param name="Count">How many there are in a revolution.</param>
/// <param name="IsMfm">Whether it is of the drive's MFM mode.</param>
/// <param name="CellTicks">How long a cell is, in units of 125 nanoseconds.</param>
internal readonly record struct SonyTrack(byte[] Bits, int Count, bool IsMfm, int CellTicks);
