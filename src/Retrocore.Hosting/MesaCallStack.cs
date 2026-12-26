// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks Mesa's calls, from its local frames.
/// </summary>
/// <remarks>
///  <para>
///   A procedure's local frame is a block of memory, allocated as it is called and freed as it returns, whose third
///   word links to the frame that called it. So the frames of the running procedure's callers are in memory, whether
///   their calls were followed or not, and a stack trace is read from there. The calls followed here add the callers'
///   registers at their calls, and tell a step over or out of a procedure when it returns.
///  </para>
///  <para>
///   A transfer that isn't a call or a return, such as one to another process or through a port, leaves the calls in
///   progress as they are: their frames wait in memory. A call ends as its procedure returns, and is lost, with the
///   calls made within it, when its caller goes on some other way, as for a signal that unwinds the procedures it
///   passes, or when its frame is allocated again.
///  </para>
///  <para>
///   A call can trap before its procedure starts, as one to a swapped-out code segment does. The trap's handler gets a
///   frame that links to the caller, and ends with <c>LSTF</c>, which frees that frame and makes the call again. So the
///   procedure <c>LSTF</c> starts takes the handler's place, called from the same code.
///  </para>
/// </remarks>
internal sealed class MesaCallStack : IDebugCallStack
{
    private static readonly byte s_return = Code("RET");
    private static readonly byte s_loadStateAndFree = Code("LSTF");

    private readonly MesaDebugProcessor _mesa;

    // The calls in progress by the called procedure's local frame, and those frames by their callers'.
    private readonly Dictionary<ushort, MesaCall> _calls = [];
    private readonly Dictionary<ushort, ushort> _called = [];
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="mesa">Mesa, whose memory has the frames.</param>
    internal MesaCallStack(MesaDebugProcessor mesa) => _mesa = mesa;

    /// <inheritdoc/>
    public ulong Next => _next;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A call made before the calls were followed is taken up here, so that a step out can wait for its return.
    ///  </para>
    /// </remarks>
    public ulong? Innermost
    {
        get
        {
            ushort frame = Running;
            if (_calls.TryGetValue(frame, out MesaCall call)) { return call.Identity; }
            if (frame == 0 || _mesa.CallerOf(frame) is not { } caller) { return null; }
            Begin(frame, _mesa.ResumeFrame(caller));
            return _calls[frame].Identity;
        }
    }

    // The running procedure's local frame, or 0 before Mesa is followed.
    private ushort Running => MesaDebugProcessor.LocalFrame(_mesa.Frame);

    /// <summary>
    ///  Records what a byte code did, as the next one starts.
    /// </summary>
    /// <param name="before">The registers as it started.</param>
    /// <param name="after">The registers now.</param>
    /// <param name="code">The byte code.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, byte code)
    {
        ushort from = MesaDebugProcessor.LocalFrame(before);
        ushort to = MesaDebugProcessor.LocalFrame(after);
        bool returns = code == s_return;
        bool resumes = code == s_loadStateAndFree;
        if (from == to && !returns && !resumes) { return; }
        MesaCall? handled = resumes && _calls.TryGetValue(from, out MesaCall trapped) ? trapped : null;
        if (returns || resumes) { End(from, returns ? FrameEnding.Returned : FrameEnding.Lost); }

        // A caller that goes on has no call in progress, however its procedure ended.
        if (_called.TryGetValue(to, out ushort called)) { End(called, FrameEnding.Lost); }
        if (returns) { return; }
        ushort? caller = _mesa.CallerOf(to);
        if (handled is { } call)
        {
            if (caller == call.CallerFrame) { Begin(to, call.Caller); }
        }
        else if (caller == from && !resumes)
        {
            Begin(to, before);
        }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        if (_calls.Count != 0)
        {
            foreach (MesaCall call in _calls.Values)
            {
                if (call.Identity != _watched) { continue; }
                _ending = FrameEnding.Lost;
                break;
            }

            _calls.Clear();
        }

        _called.Clear();
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        List<DebugFrame> frames = [current];
        HashSet<ushort> seen = [];
        ushort frame = MesaDebugProcessor.LocalFrame(current);
        while (frame != 0
            && seen.Add(frame)
            && frames.Count <= CallFrames.MaximumFrames
            && _mesa.CallerOf(frame) is { } caller)
        {
            frames.Add(_calls.TryGetValue(frame, out MesaCall call) && call.CallerFrame == caller
                ? call.Caller
                : _mesa.ResumeFrame(caller));

            frame = caller;
        }

        return [.. frames];
    }

    /// <inheritdoc/>
    public bool IsSuspended(int index) => false;

    /// <inheritdoc/>
    public bool IsSuspended(int index, int stackPointer) => false;

    /// <inheritdoc/>
    public bool InInterrupt() => false;

    /// <inheritdoc/>
    public bool IsInterrupted(int index) => false;

    /// <inheritdoc/>
    public int Depth() => _calls.Count;

    /// <inheritdoc/>
    public (uint Address, int StackPointer)? ReturnTarget() =>
        Running is not 0 and ushort frame && _mesa.CallerOf(frame) is { } caller
            ? (_mesa.ResumeFrame(caller).ProgramCounter, 0)
            : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The call with that identity itself, wherever Mesa is now, as another process may run while its procedure
    ///   waits; or a later one that the running procedure is within, which leaves out the other processes' calls.
    ///  </para>
    /// </remarks>
    public bool TrackedSince(ulong identity)
    {
        ushort frame = Running;
        for (int count = 0; count < CallFrames.MaximumFrames && _calls.TryGetValue(frame, out MesaCall call); count++)
        {
            if (call.Identity >= identity) { return true; }
            frame = call.CallerFrame;
        }

        return _calls.Values.Any(call => call.Identity == identity);
    }

    /// <inheritdoc/>
    public void Watch(ulong identity)
    {
        _watched = identity;
        _ending = null;
    }

    /// <inheritdoc/>
    public FrameEnding? Ending(ulong identity)
    {
        if (_calls.Values.Any(call => call.Identity == identity)) { return null; }
        return identity == _watched ? _ending ?? FrameEnding.Lost : FrameEnding.Lost;
    }

    private void Begin(ushort localFrame, in DebugFrame caller)
    {
        ushort callerFrame = MesaDebugProcessor.LocalFrame(caller);
        End(localFrame, FrameEnding.Lost);
        if (_called.TryGetValue(callerFrame, out ushort before)) { End(before, FrameEnding.Lost); }
        _calls[localFrame] = new(_next++, caller, callerFrame);
        _called[callerFrame] = localFrame;
    }

    // Ends the call of a local frame's procedure, if it is followed. The calls in progress within it are lost.
    private void End(ushort localFrame, FrameEnding ending)
    {
        while (_calls.Remove(localFrame, out MesaCall call))
        {
            _called.Remove(call.CallerFrame);
            if (call.Identity == _watched) { _ending = ending; }
            if (!_called.TryGetValue(localFrame, out localFrame)) { return; }
            ending = FrameEnding.Lost;
        }
    }

    private static byte Code(string name) =>
        (byte)Enumerable.Range(0, 256).Single(code => MesaByteCodes.Name((byte)code) == name);
}
