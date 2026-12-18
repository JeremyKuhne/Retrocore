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
// breakpoints, steps and observes calls on that CPU's view, and a stop is that CPU's thread's. Each thread keeps its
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
    ///  Gets the view of the processor that has the bus: the SoftCard Z80's while it has it, else the machine's CPU.
    /// </summary>
    private IDebugTarget Cpu => _target?.ActiveProcessor is IDebugTarget active ? active : Target;

    // Whether a view is the machine's own CPU rather than a coprocessor.
    private bool IsMachineCpu(IDebugTarget view) => ReferenceEquals(view, _target);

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
                    if (processors[index] is IDebugTarget view)
                    {
                        threads.Add(new(FirstCoprocessorThread + index - 1, view));
                    }
                }

                built = new(processors, [.. threads]);
                _coprocessorThreads = built;
            }

            return built.Item2;
        }
    }

    // The thread a CPU's view runs as.
    private int ThreadOf(IDebugTarget view)
    {
        if (IsMachineCpu(view) || _target is null) { return 1; }
        foreach (CoprocessorThread thread in CoprocessorThreads)
        {
            if (ReferenceEquals(thread.View, view)) { return thread.Id; }
        }

        return FirstCoprocessorThread;
    }

    // The view of a coprocessor's thread the machine has now; null for any other thread.
    private IDebugTarget? CoprocessorOf(int thread)
    {
        foreach (CoprocessorThread coprocessor in CoprocessorThreads)
        {
            if (coprocessor.Id == thread) { return coprocessor.View; }
        }

        return null;
    }

    // Whether a processor's view is one of the machine's coprocessors now: false once its card has gone.
    private bool IsCoprocessor(object view)
    {
        foreach (CoprocessorThread thread in CoprocessorThreads)
        {
            if (ReferenceEquals(thread.View, view)) { return true; }
        }

        return false;
    }

    // The machine's second processor, such as the SoftCard's Z80, whose thread is FirstCoprocessorThread; null
    // without one.
    private IDebugTarget? SecondProcessor => CoprocessorOf(FirstCoprocessorThread);

    // Tells the client of the coprocessor threads that started or exited since the threads were these, as a card
    // going in or out does; a stop on a thread that exited becomes the machine CPU's.
    private void NotifyThreadChanges(CoprocessorThread[] before)
    {
        CoprocessorThread[] after = CoprocessorThreads;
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
    // are for and how many boundaries each had reached at the last check. A machine's list is fixed once built, as
    // the Adam's is; the SoftCard's Z80, which comes and goes, takes the bus instead.
    private IDebugTarget? _besideOf;
    private (IDebugTarget View, IBesideProcessor Processor)[] _beside = [];
    private ulong[] _besideMet = [];

    // The processors that run beside the machine's CPU, in thread order.
    private (IDebugTarget View, IBesideProcessor Processor)[] Beside
    {
        get
        {
            if (!ReferenceEquals(_besideOf, _target))
            {
                _besideOf = _target;
                _beside = [.. Coprocessors.OfType<IBesideProcessor>().Select(processor => ((IDebugTarget)processor, processor))];
                _besideMet = [.. _beside.Select(beside => beside.Processor.Boundaries)];
            }

            return _beside;
        }
    }

    // Stops at a breakpoint a processor beside the machine's CPU has reached since the last check, between the CPU's
    // cycles, mid-instruction if need be, as a beam break does; with no breakpoints to check, only notes the
    // boundaries reached. Each boundary is met once: a new one at the address of the last, as a loop's, is met again,
    // but not one an interrupt returns to, which the processor does not count again. Returns false when it stops.
    private bool BesideStops(bool check)
    {
        (IDebugTarget View, IBesideProcessor Processor)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++)
        {
            ulong boundaries = beside[index].Processor.Boundaries;
            if (boundaries == _besideMet[index]) { continue; }
            _besideMet[index] = boundaries;
            IDebugTarget view = beside[index].View;
            if (!check || !view.Processor.IsInstructionBoundary) { continue; }
            LeftBoundary(view);
            if (Hit(view.Processor.ProgramCounter, view) is { } hit)
            {
                Stopped(hit, ThreadOf(view));
                return false;
            }
        }

        return true;
    }

    // Whether a stop in the middle of the CPU's cycles, a beam break's or one beside it, may have left boundaries the
    // processors beside it reached unchecked: another's in the same cycle, or any in the cycle a beam break stopped
    // before. Resuming checks them rather than passing them.
    private bool _besideUnchecked;

    // Takes whether a stop left boundaries beside the CPU unchecked, for the run or step resuming.
    private bool ResumeBeside()
    {
        bool result = _besideUnchecked;
        _besideUnchecked = false;
        return result;
    }

    // Passes the boundaries the processors beside the machine's CPU are at, as continuing does.
    private void PassBeside()
    {
        (IDebugTarget View, IBesideProcessor Processor)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++) { _besideMet[index] = beside[index].Processor.Boundaries; }
    }

    // Counts the boundary a processor beside the machine's CPU is at as met by a step's own check, which follows, so
    // the run does not meet it again; a new one, even at the address of the last.
    private void MetBeside(IDebugTarget view)
    {
        (IDebugTarget View, IBesideProcessor Processor)[] beside = Beside;
        for (int index = 0; index < beside.Length; index++)
        {
            if (!ReferenceEquals(beside[index].View, view) || _besideMet[index] == beside[index].Processor.Boundaries)
            {
                continue;
            }

            _besideMet[index] = beside[index].Processor.Boundaries;
            LeftBoundary(view);
        }
    }

    // The machine's other processors' views, in thread order from FirstCoprocessorThread.
    private IEnumerable<IDebugTarget> Coprocessors => CoprocessorThreads.Select(thread => thread.View);

    // Whether a thread is a coprocessor's that the machine has now.
    private bool IsCoprocessorThread(int thread) => CoprocessorOf(thread) is not null;

    // The view a thread shows: a coprocessor's for its thread while it is installed, else the machine's CPU.
    private IDebugTarget ThreadTarget(int thread) => CoprocessorOf(thread) ?? Target;

    // The bank that names a thread's addresses in memory references: a coprocessor's own address space, none for the
    // machine's CPU.
    private DebugMemoryBank? ThreadBank(int thread) =>
        CoprocessorOf(thread) is { } view ? view.Processor.Memory as DebugMemoryBank : null;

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

    // The view whose registers and memory a frame shows.
    private IDebugTarget FrameTarget(int frameId) => ThreadTarget(FrameIndex(frameId).Thread);
}
