// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A recording found in a sound.
/// </summary>
/// <param name="From">The frame it starts at.</param>
/// <param name="Sync">The frame that its sync byte starts at.</param>
/// <param name="To">The frame after it.</param>
/// <param name="Bytes">Its bytes, from its leader on.</param>
/// <param name="Frames">The frame that each byte starts at.</param>
internal sealed record SoundPart(int From, int Sync, int To, List<byte> Bytes, List<int> Frames);
