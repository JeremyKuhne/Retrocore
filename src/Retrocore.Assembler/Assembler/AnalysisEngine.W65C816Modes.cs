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
    private const int ModeMask = 15;
    private const int NearReturn = 16;
    private const int FarReturn = 32;
    private const ushort NativeModes = 0x00FF;
    private const ushort EmulationModes = 0xC000;
    private const ushort AllModes = NativeModes | EmulationModes;

    private ulong[]? _inferredModes;

    private IsaDecodeState DecodeModeAt(int offset)
    {
        ulong states = _inferredModes is { } inferred ? inferred[offset] : 0;
        ushort modes = unchecked((ushort)(states | (states >> NearReturn) | (states >> FarReturn)));
        return modes == 0
            ? _project.DecodeModeHints?.GetValueOrDefault(_map.AddressAtOffset(offset)) ?? default
            : new(Agreement(modes, 0xFF00), Agreement(modes, 0xF0F0), Agreement(modes, 0xCCCC));
    }

    private static bool? Agreement(ushort modes, ushort setModes) =>
        (modes & setModes) == 0 ? false : (modes & setModes) == modes ? true : null;

    // Analyze concrete modes before claiming any inferred bytes. The two upper 16-bit groups keep modes whose
    // return still belongs to a modeled near or far call. Other returns may transfer anywhere in the image.
    private ulong[]? InferModes(ReadOnlySpan<DisassemblyReference> vectors)
    {
        ulong[] reached = new ulong[_length];
        ulong[] processed = new ulong[_length];
        Stack<int> pending = new();
        int[]? linearPinBytes = null;
        SortedSet<int>? continuations = null;
        foreach (AnalysisRegion region in _project.Regions)
        {
            if (region.Kind != AnalysisRegionKind.Code) { continue; }
            _map.TryOffset(region.Address, out int start);
            linearPinBytes ??= new int[_length];
            for (int i = 0; i < region.Length; i++)
            {
                linearPinBytes[_map.StorageOffset(start + i)] = region.Length - i;
            }

            Add(region.Address, AllModes);
        }

        if (_instructionPins is { } pins)
        {
            foreach ((int start, _) in pins) { Add(_map.AddressAtOffset(start), AllModes); }
        }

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
        while (true)
        {
            _cancellationToken.ThrowIfCancellationRequested();
            if (!pending.TryPop(out int start))
            {
                if (continuations is not { Count: > 0 }) { break; }
                int next = continuations.Min;
                continuations.Remove(next);
                if (reached[next] == 0) { Add(_map.AddressAtOffset(next), AllModes); }
                continue;
            }

            ulong remaining = reached[start] & ~processed[start];
            processed[start] = reached[start];
            for (; remaining != 0; remaining &= remaining - 1)
            {
                int incoming = BitOperations.TrailingZeroCount(remaining);
                int mode = incoming & ModeMask;
                int frame = incoming & ~ModeMask;
                IsaDecodeState state = new((mode & ModeE) != 0, (mode & ModeM) != 0, (mode & ModeX) != 0);
                int pinRemaining = linearPinBytes?[start] ?? 0;
                int maximum = pinRemaining != 0 ? pinRemaining : circular ? _length : _length - start;
                if (!_map.TryDecode(_project.Image.Span, start, maximum, circular, _set, state, out DisassembledInstruction instruction, out _)
                    || !CanFollowInstruction(start, instruction.Size))
                {
                    continue;
                }

                DisassemblyFlow flow = instruction.Flow;
                byte opcode = instruction.GetByte(0);
                bool fallsThrough = FallsThrough(flow);
                if (!fallsThrough) { AddLinearContinuation(start, instruction.Size); }
                if (flow == DisassemblyFlow.Return)
                {
                    if (!((opcode == 0x60 && frame == NearReturn) || (opcode == 0x6B && frame == FarReturn)))
                    {
                        return null;
                    }

                    continue;
                }

                int outgoingFrame = flow == DisassemblyFlow.Call
                    ? NewReturnFrame(opcode, state)
                    : frame != 0 && PreservesReturnFrame(in instruction, state) ? frame : 0;

                ulong after = (ulong)TransferMode(in instruction, mode) << outgoingFrame;
                uint? target = flow == DisassemblyFlow.IndirectJump ? PinnedIndirectTarget(in instruction) : instruction.DirectTarget;
                if (target is uint destination)
                {
                    Add(destination, after);
                }
                else if (flow is DisassemblyFlow.IndirectJump or DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch)
                {
                    // An opaque transfer can enter any otherwise known path, without the mode inferred there.
                    return null;
                }

                if (!fallsThrough) { continue; }
                int distance = instruction.Size;
                if (flow == DisassemblyFlow.Call)
                {
                    if (target is uint callee && _project.Calls.TryGetValue(callee, out AnalysisCall? call))
                    {
                        if (call.Kind == AnalysisCallKind.NoReturn)
                        {
                            AddLinearContinuation(start, instruction.Size);
                            continue;
                        }

                        int inline = InlineLength(call, _map.StorageOffset(start + distance));
                        if (inline != 0) { AddLinearContinuation(start, instruction.Size); }
                        if (inline < 0) { continue; }
                        distance += inline;
                    }

                    // The callee can return in a different mode; do not infer a calling convention from its opcode.
                    after = AllModes;
                }
                else if (flow is DisassemblyFlow.Break or DisassemblyFlow.Wait)
                {
                    after = AllModes;
                }

                if (pinRemaining == 0 || distance < pinRemaining)
                {
                    int next = _map.StorageOffset(start + distance);
                    if (next < _length) { Add(_map.AddressAtOffset(next), after); }
                }
            }
        }

        return reached;

        void Add(uint address, ulong modes)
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

        void AddLinearContinuation(int start, int size)
        {
            // Only a fragment without a modeled incoming edge needs an independent unknown-mode entry.
            if (linearPinBytes is not null && size < linearPinBytes[start])
            {
                int next = _map.StorageOffset(start + size);
                if (reached[next] == 0) { (continuations ??= []).Add(next); }
            }
        }
    }

    private bool CanFollowInstruction(int start, int size)
    {
        bool pinned = _pins[start] == AnalysisRegionKind.Code;
        for (int index = start; index < start + size; index++)
        {
            if (BlocksCode(_map.StorageOffset(index), pinned)) { return false; }
        }

        return true;
    }

    private uint? PinnedIndirectTarget(in DisassembledInstruction instruction)
    {
        if (!_project.FollowVectors
            || !HasStaticPointerTarget(in instruction)
            || IndirectPointer(in instruction) is not { } pointer)
        {
            return null;
        }

        Span<uint> bytes = stackalloc uint[pointer.Size];
        PointerBytes(pointer.Address, bytes);
        Span<int> offsets = stackalloc int[bytes.Length];
        return ReadPointerTarget(bytes, offsets, pointer.Mask, pointer.Bank, requireData: true);
    }

    private static ulong ApplyHint(ulong modes, IsaDecodeState hint)
    {
        ulong found = 0;
        for (; modes != 0; modes &= modes - 1)
        {
            int incoming = BitOperations.TrailingZeroCount(modes);
            int mode = incoming & ModeMask;
            mode = At(mode, ModeE, hint.E);
            mode = At(mode, ModeM, hint.M);
            mode = At(mode, ModeX, hint.X);
            int frame = ((incoming ^ mode) & ModeE) == 0 ? incoming & ~ModeMask : 0;
            found |= (ulong)ModeBit(mode) << frame;
        }

        return found;

        static int At(int mode, int bit, bool? value) => value switch
        {
            true => mode | bit,
            false => mode & ~bit,
            null => mode
        };
    }

    private static int NewReturnFrame(byte opcode, IsaDecodeState state) => opcode switch
    {
        0x20 => NearReturn,
        // Emulation JSL can normalize S away from the linear slot. The mode pass has no value for S.
        0x22 when state.E == false => FarReturn,
        _ => 0
    };

    private static bool PreservesReturnFrame(in DisassembledInstruction instruction, IsaDecodeState state)
    {
        // A write may alias the saved slot. TCS, TXS and XCE can move S without a push or pull.
        if (instruction.GetByte(0) is 0x1B or 0x9A or 0xFB
            || instruction.Flow == DisassemblyFlow.Repeat
            || instruction.InstructionSet.EncodingAccess(instruction.EncodingId) is MemoryAccess.Write or MemoryAccess.ReadWrite)
        {
            return false;
        }

        InstructionEffects effects = instruction.Effects;
        return effects.BytesPushed(state) == 0
            && effects.BytesPulled(state) == 0
            && effects.MayPush == 0
            && effects.MayPull == 0;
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
