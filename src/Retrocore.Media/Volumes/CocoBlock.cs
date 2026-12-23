// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A block on a Color Computer tape.
/// </summary>
/// <param name="Start">Where the <c>$55</c> before its sync byte is.</param>
/// <param name="End">Where its checksum ends.</param>
/// <param name="Type">Its type: a name, data or the end.</param>
/// <param name="Data">Its data.</param>
/// <param name="IsGood">Whether its checksum is right.</param>
internal sealed record CocoBlock(int Start, int End, byte Type, byte[] Data, bool IsGood);
