// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

// What a save state keeps: the job, whose characters and paper moves give back the printer's modes, the line and the
// paper, and what is not in those.
public sealed partial class ImageWriter
{
    ulong IStateful.StateLayout => 1 + (_job is IStateful job ? job.StateLayout : 0);

    void IStateful.WriteState(StateWriter writer)
    {
        writer.Values(_buffer);
        writer.Value(_now);
        writer.Value(_busyUntil);
        writer.Value(_repeats);
        writer.Value(IsReady);
        writer.Object(_job);
    }

    void IStateful.ReadState(StateReader reader)
    {
        reader.Into(_buffer);
        _now = reader.Value<long>();
        long busyUntil = reader.Value<long>();
        int repeats = reader.Value<int>();
        IsReady = reader.Value<bool>();
        reader.Object(_job);

        // The computer has had the printer's answers. A command that prints again and again stops where it was.
        (Action<byte>? answer, _answer) = (_answer, null);
        if (repeats == 0) { _job?.Replay(); }
        else
        {
            _job?.Replay(Take);
            while (_repeats > repeats) { Repeat(); }
        }

        _answer = answer;
        _busyUntil = busyUntil;
    }
}
