// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The 128's own program chips of a year.
/// </summary>
/// <param name="BasicLow">BASIC's low ROM, 318018.</param>
/// <param name="BasicHigh">BASIC's high ROM with the monitor, 318019.</param>
/// <param name="Kernal">The screen editor, the Z80 BIOS and the kernal, 318020.</param>
internal sealed record C128ProgramRoms(byte[] BasicLow, byte[] BasicHigh, byte[] Kernal);
