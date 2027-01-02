// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where a PET's kernal has the part of LOAD that reads the IEEE-488 bus.
/// </summary>
/// <param name="Start">Where the part starts, <c>LD15</c> in the kernal's source.</param>
/// <param name="ByteReturn">
///  The last byte of its loop's call for a byte, which is the return address on the stack.
/// </param>
/// <param name="Done">Where it goes on after the last byte.</param>
/// <param name="End">The first address after the part.</param>
/// <param name="Receive">The routine that receives a byte, <c>ACPTR</c>.</param>
internal readonly record struct PetKernalLayout(
    ushort Start,
    ushort ByteReturn,
    ushort Done,
    ushort End,
    ushort Receive);
