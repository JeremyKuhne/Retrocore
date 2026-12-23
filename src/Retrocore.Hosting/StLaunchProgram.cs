// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A GEMDOS program an Atari ST's launch starts.
/// </summary>
/// <param name="Path">Its path.</param>
/// <param name="Program">The program.</param>
/// <param name="CommandLine">What its basepage has for a command line.</param>
/// <param name="Disk">The sectors of a disk that starts it.</param>
internal sealed record StLaunchProgram(string Path, StProgram Program, string CommandLine, byte[] Disk);
