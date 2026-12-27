// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The two dumps of a PC AT's BIOS by MAME's names.
/// </summary>
/// <param name="Set">Their set.</param>
/// <param name="Even">The dump of the even addresses.</param>
/// <param name="Odd">The dump of the odd addresses.</param>
/// <param name="Date">The BIOS's date.</param>
/// <param name="Version">Its version in the SDK's source, from 1 on.</param>
internal sealed record AtRomPair(string Set, string Even, string Odd, string Date, int Version);
