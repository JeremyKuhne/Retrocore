// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// The local variables of a CPU's frames, where the program's debug information has them.
internal sealed partial class DebugSession
{
    private IReadOnlyList<DebugLocal> LocalsOf(int frameId)
    {
        (int thread, int index) = FrameIndex(frameId);
        return LocalsAt(ThreadProcessor(thread), DisplayOf(thread)[index].Pc, FrameRegisters(frameId));
    }

    // The variables of the code a CPU is at, for a breakpoint's condition or message.
    private IReadOnlyList<DebugLocal> LocalsAt(IDebugProcessor processor) =>
        LocalsAt(processor, processor.ProgramCounter, processor.Frame);

    private IReadOnlyList<DebugLocal> LocalsAt(IDebugProcessor processor, uint pc, DebugFrame registers) =>
        _debug.Locals(processor, pc, name => processor.Registers.Value(registers, name));

    // The variable an expression names, unless a register has the name, or null.
    private DebugLocal? LocalNamed(int frameId, string name)
    {
        if (FrameProcessor(frameId).Registers.Value(FrameRegisters(frameId), name) is not null) { return null; }
        foreach (DebugLocal local in LocalsOf(frameId))
        {
            if (local.Name == name) { return local; }
        }

        return null;
    }

    private JsonObject LocalVariables(int frameId) => new()
    {
        ["variables"] = LocalsOf(frameId).Select(local =>
        {
            JsonObject variable = Local(local, frameId, "value");
            variable["name"] = local.Name;
            variable["evaluateName"] = local.Name;
            return variable;
        }).ToJsonArray()
    };

    // Where a data breakpoint watches a variable, both its bytes, or null for no variable's name.
    private (bool Port, DebugMemoryBank? Bank, int Start, int Length)? LocalWatch(int frameId, string name) =>
        LocalNamed(frameId, name) is { } local
            ? (false, ThreadBank(FrameIndex(frameId).Thread), (int)local.Address, sizeof(ushort))
            : null;

    // A variable's value under the name a reply gives it, with its place for the memory view.
    private JsonObject Local(DebugLocal local, int frameId, string value) => new()
    {
        [value] = $"${local.Value:X4} ({(short)local.Value})",
        ["variablesReference"] = 0,
        ["memoryReference"] = Reference(ThreadBank(FrameIndex(frameId).Thread), (int)local.Address)
    };
}
