// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  A SingleStepTests m68000 state: the registers, with the program counter as the next prefetch's address, the
///  prefetch's two words and the memory words the test touches.
/// </summary>
/// <param name="Registers">The registers.</param>
/// <param name="Ir">The prefetch's first word.</param>
/// <param name="Irc">The prefetch's second word.</param>
/// <param name="Memory">Memory words by even address.</param>
internal sealed record M68000SingleStepState(
    M68000Registers Registers,
    ushort Ir,
    ushort Irc,
    List<(uint Address, ushort Value)> Memory);
