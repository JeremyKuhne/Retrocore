// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  Reads and replaces the BASIC program in a machine's memory, for the debugger's and Desktop's editors.
/// </summary>
/// <param name="target">The machine, which nothing else runs meanwhile.</param>
/// <param name="runtime">Its BASIC.</param>
/// <param name="hasSource">
///  Whether a place in BASIC's code is where the source or symbols of the running ROM have it, asked where the machine
///  doesn't say that BASIC's code is in memory (<see cref="IBasicRuntime.RomInMemory"/>).
/// </param>
internal sealed class BasicProgramStore(IDebugTarget target, IBasicRuntime runtime, Func<uint, bool> hasSource)
{
    /// <summary>
    ///  Why the program can't be read or written while other memory is in its place.
    /// </summary>
    internal const string AwayMessage = "The machine has other memory in the BASIC program's place just now.";

    // How much longer, past StatementWaitSeconds, a save runs on to BASIC's own code when no statement came.
    private const double SettleSeconds = 0.25;

    private const ulong HashBasis = 0xCBF29CE484222325;
    private const ulong HashPrime = 0x100000001B3;

    private const string StopFirst = "Stop the program (Ctrl-C or BREAK), then try again.";
    private const string NoPromptMessage =
        $"BASIC is running a program, and there is no source for this ROM to bring it back to its prompt. {StopFirst}";

    /// <summary>
    ///  Gets how long, in the machine's seconds, a save waits for a running program to reach the start of a statement: a
    ///  quarter of a second, after which it runs on for up to <see cref="SettleSeconds"/> more to BASIC's own code.
    /// </summary>
    internal double StatementWaitSeconds { get; init; } = 0.25;

    /// <summary>
    ///  Gets whether <see cref="Store"/> ran the machine as it wrote the program, even if it then failed.
    /// </summary>
    internal bool HasRun { get; private set; }

    private BasicDialect Dialect =>
        runtime.Dialect ?? throw new InvalidOperationException("The machine has no BASIC in memory.");

    /// <summary>
    ///  Identifies the program in memory: a hash of where it is and its bytes, or "none" when BASIC is not set up.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   An interpreter that rewrites its lines as it runs, as MBASIC caches line pointers, is hashed by the lines read
    ///   back, as <see cref="VersionOf"/> hashes a file.
    ///  </para>
    /// </remarks>
    /// <returns>The version.</returns>
    internal string Version()
    {
        BasicDialect dialect = Dialect;
        (int start, int end) = dialect.ProgramBounds(runtime.Memory);
        if (start == 0 || end < start + 2) { return "none"; }
        if (dialect.RewritesLines)
        {
            try
            {
                return VersionOf(BasicProgram.Read(dialect, runtime.Memory));
            }
            catch (InvalidDataException)
            {
                // A program being changed: its bytes say it is a different one.
            }
        }

        IBasicMemory text = dialect.Text(runtime.Memory);
        ulong hash = HashBasis;
        hash = (hash ^ (ulong)start) * HashPrime;
        for (int address = start; address < end; address++)
        {
            hash = (hash ^ text.Read(address)) * HashPrime;
        }

        return hash.ToString("X16", CultureInfo.InvariantCulture);
    }

    /// <summary>
    ///  Gets the version the program in memory would have were it another, at BASIC's program pointer.
    /// </summary>
    /// <param name="program">The other program.</param>
    /// <returns>The version.</returns>
    internal string VersionOf(BasicProgram program)
    {
        BasicDialect dialect = Dialect;
        int start = dialect.ProgramBounds(runtime.Memory).Start;
        ulong hash = HashBasis;
        hash = (hash ^ (ulong)start) * HashPrime;
        foreach (byte value in dialect.MemoryImage(program, start)) { hash = (hash ^ value) * HashPrime; }
        return hash.ToString("X16", CultureInfo.InvariantCulture);
    }

    /// <summary>
    ///  Puts a program in place of the one in memory. A running program is first brought to the start of a statement, and
    ///  BASIC goes back to its prompt afterwards, as it does when a line is typed.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>Whether BASIC was running a program, and is back at its prompt.</returns>
    /// <exception cref="InvalidOperationException">It doesn't fit, or BASIC can't take it now.</exception>
    internal bool Store(BasicProgram program)
    {
        HasRun = false;
        BasicRom? prompt = null;
        if (!runtime.InDirectMode)
        {
            // A machine that knows another program is running, the Model 100 at its menu or in TEXT, refuses at once.
            if (!runtime.PagedIn && runtime.AwayMessage is { } away)
            {
                throw new InvalidOperationException(away);
            }

            // The ROM's addresses where its source or symbols give them, or where the target says BASIC's code is in memory.
            prompt = runtime.Rom is { } rom && (runtime.RomInMemory || hasSource(rom.StatementStart))
                ? rom
                : throw new InvalidOperationException(runtime.AwayMessage ?? NoPromptMessage);

            if (!ReachStatement(prompt))
            {
                // A program that ended while it was waited for is at the prompt already, which is where it is going.
                if (runtime.InDirectMode) { prompt = null; }
                else { RequireBasicCode(); }
            }
        }

        if (!runtime.ProgramPagedIn)
        {
            throw new InvalidOperationException($"{AwayMessage} Let it run on, and try again.");
        }

        // The ZX81 and the Spectrum run to where BASIC waits for a key, or give up, and the ZX81 then shows the program.
        ulong ticks = target.MachineTicks;
        try
        {
            runtime.Write(program);
        }
        finally
        {
            HasRun = target.MachineTicks != ticks;
        }

        if (prompt is not null) { runtime.EnterPrompt(prompt); }
        return prompt is not null;
    }

    // In the ROM, BASIC is between statements, but only if it is the ROM paged in, as a BBC Micro may be running the DFS in
    // BASIC's place, and not in an interrupt's handler (ReachStatement).
    private void RequireBasicCode()
    {
        uint pc = target.Processor.ProgramCounter;
        if (!runtime.InRom(pc))
        {
            throw new InvalidOperationException(
                $"BASIC did not reach a statement, and the CPU is at ${pc:X4}, outside the ROM. {StopFirst}");
        }

        if (!runtime.PagedIn)
        {
            throw new InvalidOperationException(
                $"BASIC did not reach a statement, and another ROM is paged in at ${pc:X4}. {StopFirst}");
        }

        if (target.Processor.CallStack.InInterrupt())
        {
            throw new InvalidOperationException(
                $"BASIC did not reach a statement, and the CPU is in an interrupt's handler at ${pc:X4}. {StopFirst}");
        }
    }

    // Runs to the statement dispatch, ignoring breakpoints, for at most StatementWaitSeconds of the machine's time,
    // then SettleSeconds more as below; ends between instructions either way. Returns whether it got there.
    //
    // A program waiting for a key, at INPUT or at the prompt after it ended, never gets there. Then it runs on, for at
    // most SettleSeconds more, to an instruction in BASIC's own code: in the ROM, BASIC's paged in, and in no
    // interrupt's handler. Where the wait happened to end is no place to save from: an IRQ may be at the RAM vector it
    // goes through, as the CoCo's $010C, or in its ROM handler, whose stacked registers the prompt would drop with
    // interrupts still masked; a handler returns long before the time runs out. For the same reason a statement start
    // reached inside a handler does not count.
    private bool ReachStatement(BasicRom rom)
    {
        ulong end = target.MachineTicks + (ulong)(target.MachineHertz * StatementWaitSeconds);
        ulong settled = end + (ulong)(target.MachineHertz * SettleSeconds);
        while (true)
        {
            if (target.Processor.IsInstructionBoundary)
            {
                if (target.Processor.ProgramCounter <= ushort.MaxValue
                    && runtime.Place((ushort)target.Processor.ProgramCounter) == rom.StatementStart
                    && runtime.PagedIn
                    && !target.Processor.CallStack.InInterrupt())
                {
                    return true;
                }

                if (target.MachineTicks >= end && (target.MachineTicks >= settled || InBasicCode)) { return false; }
            }

            target.Processor.StepCycle();
        }
    }

    // Whether the CPU is in BASIC's code, between instructions, rather than in another ROM, RAM or a handler.
    private bool InBasicCode =>
        runtime.InRom(target.Processor.ProgramCounter)
            && runtime.PagedIn
            && !target.Processor.CallStack.InInterrupt();
}
