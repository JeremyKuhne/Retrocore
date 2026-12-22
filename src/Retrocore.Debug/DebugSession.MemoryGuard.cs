// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    // Checks the cycles the machine's CPU just ran against the project program's memory guard: a write the program
    // makes into memory its map keeps writes a warning to the debug console, and with memoryGuard stop, stops once the
    // instruction ends, as a data breakpoint does; where the instruction also hit a data breakpoint that stops, that
    // stop is the one. A step of several cycles is a whole instruction, whose writes count, or else an interrupt's or
    // RESET's sequence, whose writes are not the program's. Returns false when it stops.
    private bool GuardStep(MemoryGuard guard, IDebugProcessor cpu, bool instruction)
    {
        ReadOnlySpan<ProcessorCycle> cycles = cpu.StepCycles;
        if (cycles.IsEmpty)
        {
            GuardWrite(guard, cpu.LastCycle);
        }
        else if (instruction)
        {
            foreach (ref readonly ProcessorCycle cycle in cycles) { GuardWrite(guard, cycle); }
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

    private void GuardWrite(MemoryGuard guard, in ProcessorCycle cycle)
    {
        if (cycle.Operation != BusOperation.Write || cycle.IsStalled) { return; }
        string? warning = guard.Check(
            _instructionStart,
            _instructionStack,
            cycle.Address,
            cycle.Value,
            cycle.IsWord,
            _instructionStackInPageOne);

        if (warning is null) { return; }
        Notify("output", new JsonObject { ["category"] = "console", ["output"] = $"{warning}\n" });
        if (_stopOnMemoryGuard) { _memoryGuardHit ??= warning; }
    }
}
