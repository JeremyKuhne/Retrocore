// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  A chip of a cartridge in a <see cref="CrtFile"/>.
/// </summary>
/// <param name="Bank">The bank it is in.</param>
/// <param name="Address">Where it loads in the bank.</param>
/// <param name="Bytes">Its bytes.</param>
internal readonly record struct CrtChip(int Bank, int Address, byte[] Bytes);
