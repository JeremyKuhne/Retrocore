// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    // Checks the cycle the machine's CPU just ran against the project program's memory guard: a write the program
    // makes into memory its map keeps writes a warning to the debug console, and with memoryGuard stop, stops once the
    // instruction ends, as a data breakpoint does; where the instruction also hit a data breakpoint that stops, that
    // stop is the one. Returns false when it stops.
    private bool GuardWrite(MemoryGuard guard, IDebugProcessor cpu)
    {
        ProcessorCycle cycle = cpu.LastCycle;
        if (cycle.Operation == BusOperation.Write
            && !cycle.IsStalled
            && guard.Check(_instructionStart, _instructionStack, cycle.Address, cycle.Value) is { } warning)
        {
            Notify("output", new JsonObject { ["category"] = "console", ["output"] = $"{warning}\n" });
            if (_stopOnMemoryGuard) { _memoryGuardHit ??= warning; }
        }

        if (_memoryGuardHit is not { } hit || !cpu.IsInstructionBoundary) { return true; }
        _memoryGuardHit = null;

        // A data breakpoint the instruction hit that stops is the stop; one whose condition fails leaves it to the guard.
        if (!HitsStop(cpu)) { return false; }
        Stopped("exception", description: hit, exception: "memory-guard");

        // The next instruction's breakpoints are checked as it resumes, as after a data breakpoint's stop.
        _unchecked = true;
        return false;
    }
}
