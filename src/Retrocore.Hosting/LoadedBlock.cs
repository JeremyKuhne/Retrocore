// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Bytes of a program's file that load together.
/// </summary>
/// <param name="Address">The address of the first.</param>
/// <param name="Offset">Where it is in the file.</param>
/// <param name="Length">How many there are.</param>
internal readonly record struct LoadedBlock(int Address, int Offset, int Length);
