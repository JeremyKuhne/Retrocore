// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The part of a word's list that a line of a FORTH source file compiled.
/// </summary>
/// <param name="Line">The line, from 1.</param>
/// <param name="Start">The address of the first word that it put in the list.</param>
/// <param name="Bytes">What it compiled, with the distances of jumps as they are once the file is done.</param>
internal sealed record JupiterAceForthRange(int Line, ushort Start, byte[] Bytes);
