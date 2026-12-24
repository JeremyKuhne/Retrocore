// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  A block that the kernal recorded, as it reads from a tape's pulses.
/// </summary>
/// <param name="Start">The pulse that its leader starts at.</param>
/// <param name="End">The pulse after its trailer.</param>
/// <param name="Data">Its bytes, with a zero for each that read from neither copy.</param>
/// <param name="Lost">Which of them read from neither.</param>
/// <param name="IsWhole">Whether every byte read, and they add up to the checksum.</param>
/// <param name="IsCut">Whether silence or the tape's end is where more of it can have been.</param>
internal sealed record CommodoreTapeBlock(int Start, int End, byte[] Data, int[] Lost, bool IsWhole, bool IsCut);
