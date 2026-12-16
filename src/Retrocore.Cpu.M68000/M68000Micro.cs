// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  One step of a 68000 micro-program: a transfer, an idle slot or a bus cycle.
/// </summary>
/// <param name="Kind">What the step does.</param>
/// <param name="Action">The transfer, for an action.</param>
/// <param name="First">The action's first argument (a register or offset), or an idle slot's clocks.</param>
/// <param name="Second">The action's second argument (an operand size or value).</param>
/// <param name="Access">How a read or write uses the bus.</param>
internal readonly record struct M68000Micro(
    M68000MicroKind Kind,
    M68000Action Action,
    byte First,
    byte Second,
    M68000Access Access);
