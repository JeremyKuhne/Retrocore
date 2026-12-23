// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The jumpers that put each board's interrupt on one of the bus's eight vectored lines, for the PIC-8: 0 to 7, the
///  highest.
/// </summary>
/// <param name="MemoryProtection">
///  The memory boards', when a program writes a protected block. IMSAI's CP/M leaves 7 enabled for it.
/// </param>
/// <param name="Interval">The PIC-8's interval clock's.</param>
/// <param name="SerialA">The SIO 2's channel A's.</param>
/// <param name="SerialB">The SIO 2's channel B's.</param>
public sealed record ImsaiInterruptLevels(int MemoryProtection = 7, int Interval = 6, int SerialA = 5, int SerialB = 4);
