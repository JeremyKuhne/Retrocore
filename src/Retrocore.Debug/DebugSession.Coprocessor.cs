// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The machine's other processors, such as the Z80 SoftCard's or the Adam's 6801s: each its own thread beside the
// machine's CPU, from FirstCoprocessorThread up in the order of IDebugTarget.Processors.
//
// Where only the CPU that has the bus runs, as the SoftCard's Z80 and the Apple's 6502 do, the run checks
// breakpoints, steps and observes calls on that CPU, and a stop is that CPU's thread's. Each thread keeps its
// own frames, registers and disassembly; a coprocessor's memory references name its address space as a bank, such as
// z80:0x0100 or keyboard:0x0080.
//
// Where the others run beside the machine's CPU, in its steps, as the Adam's 6801s do (IBesideProcessor), the run
// steps the machine's CPU and checks each one's breakpoints as it reaches a boundary, stopping on its thread with the
// machine's CPU wherever it is. Stepping one runs the machine until that one has finished its instruction.
internal sealed partial class DebugSession
{
    // The first coprocessor's thread; the others follow it in the order of IDebugTarget.Processors.
    private const int FirstCoprocessorThread = 4;

    // The first coprocessor thread's frame ids start after this; the machine CPU's are 1 up to it. Every CPU's frame
    // ids stay below the Pascal thread's (PascalFrameBase), since a frame's register references are twice its id and
    // must stay below the documentation scopes' (DocumentationScope).
    private const int CoprocessorFrameBase = 8192;

    // The frame ids each coprocessor thread has, and so the most frames its stack trace shows: as many as a call stack
    // holds (CallFrames.MaximumFrames), though its macro levels can push a full stack's bottom out.
    private const int CoprocessorFrames = 4096;

    // The most coprocessor threads: as many as end below the Pascal thread's frame ids.
    private const int MaximumCoprocessors = (PascalFrameBase - CoprocessorFrameBase) / CoprocessorFrames;

    // The thread of the last stop, whose top frame hides the macro levels the stop hides.
    private int _stoppedThread = 1;

    /// <summary>
    ///  Gets the processor that has the bus: the SoftCard Z80's while it has it, else the machine's CPU.
    /// </summary>
    private IDebugProcessor Cpu => _target?.ActiveProcessor ?? Target.Processor;

    // Whether a processor is the machine's own CPU rather than a coprocessor.
    private bool IsMachineCpu(IDebugProcessor processor) => ReferenceEquals(processor, _target?.Processor);

    // The coprocessors' threads, built from the list of processors they came from, which stays the same list while
    // its processors do; one object, so a lookup on the run's thread sees a list and its threads together.
    private Tuple<IReadOnlyList<IDebugProcessor>?, CoprocessorThread[]> _coprocessorThreads = new(item1: null, []);

    // The machine's other processors' threads, in the order of IDebugTarget.Processors from FirstCoprocessorThread.
    private CoprocessorThread[] CoprocessorThreads
    {
        get
        {
            IReadOnlyList<IDebugProcessor>? processors = _target?.Processors;
            Tuple<IReadOnlyList<IDebugProcessor>?, CoprocessorThread[]> built = _coprocessorThreads;
            if (!ReferenceEquals(processors, built.Item1))
            {
                List<CoprocessorThread> threads = [];
                for (int index = 1; processors is not null && index < processors.Count && index <= MaximumCoprocessors; index++)
                {
                    threads.Add(new(FirstCoprocessorThread + index - 1, processors[index]));
                }

                built = new(processors, [.. threads]);
                _coprocessorThreads = built;
            }

            return built.Item2;
        }
    }

    // The thread a CPU runs as.
    private int ThreadOf(IDebugProcessor processor)
    {
        if (IsMachineCpu(processor) || _target is null) { return 1; }
        foreach (CoprocessorThread thread in CoprocessorThreads)
        {
            if (ReferenceEquals(thread.Processor, processor)) { return thread.Id; }
        }

        return FirstCoprocessorThread;
    }

    // The processor of a coprocessor's thread the machine has now; null for any other thread.
    private IDebugProcessor? CoprocessorOf(int thread)
    {
        foreach (CoprocessorThread coprocessor in CoprocessorThreads)
        {
            if (coprocessor.Id == thread) { return coprocessor.Processor; }
        }

        return null;
    }

    // Whether a processor is one of the machine's coprocessors now: false once its card has gone.
    private bool IsCoprocessor(object processor)
    {
        foreach (CoprocessorThread thread in CoprocessorThreads)
        {
            if (ReferenceEquals(thread.Processor, processor)) { return true; }
        }

        return false;
    }

    // The machine's second processor, such as the SoftCard's Z80, whose thread is FirstCoprocessorThread; null
    // without one.
    private IDebugProcessor? SecondProcessor => CoprocessorOf(FirstCoprocessorThread);

    // Tells the client of the coprocessor threads that started or exited since the threads were these, as a card
    // going in or out does; a stop on a thread that exited becomes the machine CPU's.
    private void NotifyThreadChanges(CoprocessorThread[] before)
    {
        CoprocessorThread[] after = CoprocessorThreads;
        if (!ReferenceEquals(before, after)) { _besideOf = null; }
        foreach (CoprocessorThread thread in before)
        {
            if (after.Contains(thread)) { continue; }
            if (_stoppedThread == thread.Id) { _stoppedThread = 1; }
            Notify("thread", new JsonObject { ["reason"] = "exited", ["threadId"] = thread.Id });
        }

        foreach (CoprocessorThread thread in after)
        {
            if (before.Contains(thread)) { continue; }
            Notify("thread", new JsonObject { ["reason"] = "started", ["threadId"] = thread.Id });
        }
    }

    // The processors that run beside the machine's CPU in its steps, such as the Adam's 6801s, with the machine they
    // are for and how many boundaries each had reached at the last check. The list is built again when a card's
    // processor comes or goes (NotifyThreadChanges).
    private IDebugTarget? _besideOf;
    private (IDebugProcessor Processor, IBesideProcessor Beside)[] _beside = [];
    private ulong[] _besideMet = [];

    // Whether every boundary reached so far counts as met, though _besideMet hasn't been brought up to that. Asking an
    // idle Atari drive for its count makes it run what it was only counting, so a run with no breakpoints doesn't ask.
    private bool _besideAllMet;

    // The processors that run beside the machine's CPU, in thread order.
    private (IDebugProcessor Processor, IBesideProcessor Beside)[] Beside
    {
        get
        {
            if (!ReferenceEquals(_besideOf, _target))
            {
                _besideOf = _target;
                _beside = [.. Coprocessors.OfType<IBesideProcessor>().Select(processor => ((IDebugProcessor)processor, processor))];
                _besideMet = [.. _beside.Select(beside => beside.Beside.Boundaries)];
                _besideAllMet = false;
            }

            return _beside;
        }
    }

    // Stops at a breakpoint a processor beside the machine's CPU has reached since the last check, between the CPU's
    // cycles, mid-instruction if need be, as a beam break does; with no breakpoints to check, only counts the boundaries
    // reached as met. Each boundary is met once: a new one at the address of the last, as a loop's, is met again, but
    // not one an interrupt returns to, which the processor does not count again. Returns false when it stops.
    private bool BesideStops(bool check)
    {
        if (!check)
        {
            _besideAllMet = true;
            _besideUnchecked = false;
            return true;
        }

        NoteBeside();
        (IDebugProcessor Processor, IBesideProcessor Beside)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++)
        {
            ulong boundaries = beside[index].Beside.Boundaries;
            if (boundaries == _besideMet[index]) { continue; }
            _besideMet[index] = boundaries;
            IDebugProcessor cpu = beside[index].Processor;
            if (!cpu.IsInstructionBoundary) { continue; }
            LeftBoundary(cpu);
            if (Hit(cpu.ProgramCounter, cpu) is { } hit)
            {
                Stopped(hit, ThreadOf(cpu));
                return false;
            }
        }

        _besideUnchecked = false;
        return true;
    }

    // Whether a stop may have left boundaries the processors beside the CPU reached unchecked: any in the last cycle
    // before a beam break, a step's end or the CPU's own breakpoint, or another's in the cycle one of them stopped in.
    // Resuming checks them rather than passing them. They stay unchecked until a check runs, so also after a resume that
    // stops before running anything.
    private bool _besideUnchecked;

    // Passes the boundaries the processors beside the machine's CPU are at, as continuing does.
    private void PassBeside()
    {
        (IDebugProcessor Processor, IBesideProcessor Beside)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++) { _besideMet[index] = beside[index].Beside.Boundaries; }
        _besideAllMet = false;
    }

    // Brings the boundaries met up to date before they're compared. A run with no breakpoints leaves them behind after
    // every cycle, so all that have been reached by now count as met.
    private void NoteBeside()
    {
        if (_besideAllMet) { PassBeside(); }
    }

    // Counts the boundary a processor beside the machine's CPU is at as met by a step's own check, which follows, so
    // the run does not meet it again; a new one, even at the address of the last. Returns whether it is new: one an
    // interrupt returns to was met before the interrupt was taken, so its breakpoints are not checked again, as the
    // run does not check them (BesideStops).
    private bool MetBeside(IDebugProcessor cpu)
    {
        bool met = false;
        NoteBeside();
        (IDebugProcessor Processor, IBesideProcessor Beside)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++)
        {
            if (!ReferenceEquals(beside[index].Processor, cpu) || _besideMet[index] == beside[index].Beside.Boundaries)
            {
                continue;
            }

            _besideMet[index] = beside[index].Beside.Boundaries;
            LeftBoundary(cpu);
            met = true;
        }

        return met;
    }

    // The machine's other processors, in thread order from FirstCoprocessorThread.
    private IEnumerable<IDebugProcessor> Coprocessors => CoprocessorThreads.Select(thread => thread.Processor);

    // Whether a thread is a coprocessor's that the machine has now.
    private bool IsCoprocessorThread(int thread) => CoprocessorOf(thread) is not null;

    // The processor a thread shows: a coprocessor for its thread while it is installed, else the machine's CPU.
    private IDebugProcessor ThreadProcessor(int thread) => CoprocessorOf(thread) ?? Target.Processor;

    // The bank that names a thread's addresses in memory references: a coprocessor's own address space, none for the
    // machine's CPU.
    private DebugMemoryBank? ThreadBank(int thread) =>
        CoprocessorOf(thread)?.Memory as DebugMemoryBank;

    // The frame ids of a thread's frames start after this.
    private static int FrameBase(int thread) =>
        thread >= FirstCoprocessorThread ? CoprocessorFrameBase + (CoprocessorFrames * (thread - FirstCoprocessorThread)) : 0;

    // The most frames a thread's stack trace shows: as many as its frame ids hold.
    private static int MaximumFrames(int thread) => thread >= FirstCoprocessorThread ? CoprocessorFrames : CoprocessorFrameBase;

    // A frame id's thread and its index in that thread's frames. The coprocessors' frames run up from
    // CoprocessorFrameBase to the Pascal thread's, CoprocessorFrames ids to a thread; any other id is the machine CPU's.
    private static (int Thread, int Index) FrameIndex(int frameId)
    {
        if (frameId <= CoprocessorFrameBase || frameId >= PascalFrameBase) { return (1, frameId - 1); }
        int coprocessor = (frameId - CoprocessorFrameBase - 1) / CoprocessorFrames;
        return (FirstCoprocessorThread + coprocessor, frameId - FrameBase(FirstCoprocessorThread + coprocessor) - 1);
    }

    // The processor whose registers and memory a frame shows.
    private IDebugProcessor FrameProcessor(int frameId) => ThreadProcessor(FrameIndex(frameId).Thread);
}
