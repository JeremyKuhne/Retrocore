// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A processor that runs beside the machine's CPU, in the machine's steps, rather than taking the bus from it, such
///  as one of the Adam's 6801s: its instructions start and end anywhere in the CPU's.
/// </summary>
internal interface IBesideProcessor
{
    /// <summary>
    ///  Gets the instruction boundaries it has reached: each time it ends an instruction or an interrupt's response
    ///  and goes on to the instruction at its PC, but not while it waits for an interrupt or is being reset.
    /// </summary>
    ulong Boundaries { get; }
}
