// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using System.Numerics;

namespace Retrocore.Assembler;

internal sealed partial class AnalysisEngine
{
    private const int ModeCarry = 1;
    private const int ModeX = 2;
    private const int ModeM = 4;
    private const int ModeE = 8;
    private const ushort NativeModes = 0x00FF;
    private const ushort EmulationModes = 0xC000;
    private const ushort AllModes = NativeModes | EmulationModes;

    private ushort[]? _inferredModes;

    private IsaDecodeState DecodeModeAt(int offset)
    {
        ushort modes = _inferredModes is { } inferred ? inferred[offset] : (ushort)0;
        return modes == 0
            ? _project.DecodeModeHints?.GetValueOrDefault(_map.AddressAtOffset(offset)) ?? default
            : new(Agreement(modes, 0xFF00), Agreement(modes, 0xF0F0), Agreement(modes, 0xCCCC));
    }

    private static bool? Agreement(ushort modes, ushort setModes) =>
        (modes & setModes) == 0 ? false : (modes & setModes) == modes ? true : null;

    // Analyze concrete modes before claiming any inferred bytes. An offset receives each mode at most once;
    // different widths at a join remain unknown instead of keeping whichever predecessor happened to run first.
    private ushort[]? InferModes(ReadOnlySpan<int> pinnedStarts, ReadOnlySpan<DisassemblyReference> vectors)
    {
        ushort[] reached = new ushort[_length];
        ushort[] processed = new ushort[_length];
        Stack<int> pending = new();
        foreach (int offset in pinnedStarts) { Add(_map.AddressAtOffset(offset), AllModes); }
        foreach (uint address in _project.EntryPoints) { Add(address, AllModes); }
        if (_project.FollowVectors && _project.CpuVectors)
        {
            foreach (uint address in _set.EntryPoints) { Add(address, AllModes); }
        }

        IsaDescription description = _set.Description;
        foreach (DisassemblyReference vector in vectors)
        {
            int entry = (description.EmulationVectors.Values.Contains(vector.Source) ? EmulationModes : 0)
                | (description.NativeVectors.Values.Contains(vector.Source) ? NativeModes : 0);

            Add(vector.Target, entry == 0 || description.Vectors.Contains(vector.Source) ? AllModes : (ushort)entry);
        }

        bool circular = _map.IsCompleteBank;
        while (pending.TryPop(out int start))
        {
            _cancellationToken.ThrowIfCancellationRequested();
            uint remaining = (uint)(reached[start] & ~processed[start]);
            processed[start] = reached[start];
            for (; remaining != 0; remaining &= remaining - 1)
            {
                int mode = BitOperations.TrailingZeroCount(remaining);
                IsaDecodeState state = new((mode & ModeE) != 0, (mode & ModeM) != 0, (mode & ModeX) != 0);
                int maximum = circular ? _length : _length - start;
                if (!_map.TryDecode(_project.Image.Span, start, maximum, circular, _set, state, out DisassembledInstruction instruction, out _)
                    || !CanFollowInstruction(start, instruction.Size))
                {
                    continue;
                }

                ushort after = TransferMode(in instruction, mode);
                DisassemblyFlow flow = instruction.Flow;
                uint? target = instruction.DirectTarget;
                if (target is uint destination)
                {
                    Add(destination, after);
                }
                else if (flow is DisassemblyFlow.IndirectJump or DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch)
                {
                    // An opaque transfer can enter any otherwise known path, without the mode inferred there.
                    return null;
                }

                if (!FallsThrough(flow)) { continue; }
                int next = _map.StorageOffset(start + instruction.Size);
                if (flow == DisassemblyFlow.Call)
                {
                    if (target is uint callee && _project.Calls.TryGetValue(callee, out AnalysisCall? call))
                    {
                        if (call.Kind == AnalysisCallKind.NoReturn) { continue; }
                        int inline = InlineLength(call, next);
                        if (inline < 0) { continue; }
                        next = _map.StorageOffset(next + inline);
                    }

                    // The callee can return in a different mode; do not infer a calling convention from its opcode.
                    after = AllModes;
                }
                else if (flow is DisassemblyFlow.Break or DisassemblyFlow.Wait)
                {
                    after = AllModes;
                }

                if (next < _length) { Add(_map.AddressAtOffset(next), after); }
            }
        }

        return reached;

        void Add(uint address, ushort modes)
        {
            if (!_map.TryOffset(address, out int offset) || _pins[offset] == AnalysisRegionKind.Data) { return; }
            if (_project.DecodeModeHints?.TryGetValue(address, out IsaDecodeState hint) == true)
            {
                modes = ApplyHint(modes, hint);
            }

            if ((reached[offset] | modes) == reached[offset]) { return; }
            reached[offset] |= modes;
            pending.Push(offset);
        }
    }

    private bool CanFollowInstruction(int start, int size)
    {
        for (int index = start; index < start + size; index++)
        {
            int offset = _map.StorageOffset(index);
            if (_pins[offset] == AnalysisRegionKind.Data
                || (_owners[offset] != UnownedOffset && _owners[offset] != start))
            {
                return false;
            }
        }

        return true;
    }

    private static ushort ApplyHint(uint modes, IsaDecodeState hint)
    {
        ushort found = 0;
        for (; modes != 0; modes &= modes - 1)
        {
            int mode = BitOperations.TrailingZeroCount(modes);
            mode = At(mode, ModeE, hint.E);
            mode = At(mode, ModeM, hint.M);
            mode = At(mode, ModeX, hint.X);
            found |= ModeBit(mode);
        }

        return found;

        static int At(int mode, int bit, bool? value) => value switch
        {
            true => mode | bit,
            false => mode & ~bit,
            null => mode
        };
    }

    private static ushort TransferMode(in DisassembledInstruction instruction, int mode)
    {
        byte opcode = instruction.GetByte(0);
        switch (opcode)
        {
            case 0xFB: // XCE exchanges carry and emulation.
                int exchanged = (mode & (ModeM | ModeX))
                    | ((mode & ModeE) != 0 ? ModeCarry : 0)
                    | ((mode & ModeCarry) != 0 ? ModeE : 0);

                return ModeBit(exchanged);
            case 0xC2: // REP
            case 0xE2: // SEP
                byte mask = instruction.GetByte(1);
                int bits = ((mask >> 3) & (ModeM | ModeX)) | (mask & ModeCarry);
                return ModeBit(opcode == 0xE2 ? mode | bits : mode & ~bits);
            case 0x28: // PLP cannot change E, but its saved status is unknown.
                return (mode & ModeE) != 0 ? EmulationModes : NativeModes;
            default:
                InstructionEffects effects = instruction.Effects;
                if ((effects.FlagsSet & ModeCarry) != 0) { return ModeBit(mode | ModeCarry); }
                if ((effects.FlagsCleared & ModeCarry) != 0) { return ModeBit(mode & ~ModeCarry); }
                return !effects.IsKnown || ((effects.FlagsWritten | effects.FlagsMayWrite) & ModeCarry) != 0
                    ? (ushort)(ModeBit(mode | ModeCarry) | ModeBit(mode & ~ModeCarry))
                    : ModeBit(mode);
        }
    }

    private static ushort ModeBit(int mode) =>
        (ushort)(1 << ((mode & ModeE) != 0 ? mode | ModeM | ModeX : mode));
}
