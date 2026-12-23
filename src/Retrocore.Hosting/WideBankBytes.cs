// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The bytes of a <see cref="DebugMemoryBank"/> whose addresses are wider than 16 bits, such as the four banks of the
///  Alto's memory that Mesa runs in.
/// </summary>
/// <param name="AddressBits">The width of an address, in bits. The bank has a byte at every address.</param>
/// <param name="Peek">Reads a byte without side effects.</param>
/// <param name="Poke">Writes a byte, returning false where a write changes none.</param>
/// <param name="CanPoke">Whether a write reaches an address.</param>
internal sealed record WideBankBytes(
    int AddressBits,
    Func<uint, byte> Peek,
    Func<uint, byte, bool> Poke,
    Func<uint, bool> CanPoke);
