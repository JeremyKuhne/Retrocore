// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Isa;
using System.Buffers;
using System.Collections;
using System.Globalization;

namespace Retrocore.Assembler;

/// <summary>
///  Bounded recursive-descent analysis using explicit work and byte-ownership arrays.
/// </summary>
/// <remarks>
///  <para>
///   Working positions are image-relative offsets; public instructions, references and diagnostics use CPU
///   addresses. Each owned byte records its instruction's starting offset, allowing a target in the middle
///   of an operand to be distinguished from an already analyzed instruction boundary.
///  </para>
///  <para>
///   Caller pins and decoded ownership are separate. Pins constrain discovery, while the result partition
///   reports what was actually decoded. Queued block starts are tracked independently to bound loops and
///   repeated references without using the CLR call stack.
///  </para>
///  <para>
///   This single-use engine rents the ownership map. A single bank uses <see cref="Run"/>; sparse analysis retains
///   each engine until no new banks have entry points to follow. Only the image-length prefix of a rental is
///   initialized or read, and the final snapshot is independent of the returned storage.
///  </para>
/// </remarks>
internal sealed partial class AnalysisEngine
{
    private const int UnownedOffset = -1;

    private const int InitialReferenceCapacity = 256;

    // A source and the kind's byte fit below the target in 64 bits where addresses are at most 24 bits wide.
    private const int PackedAddressBits = 24;

    private const int TargetKeyShift = 32;

    private const int SourceKeyShift = 8;

    // A prefix letter and an underscore, before the address's digits, such as L_C000 or L_FE00F6.
    private const int GeneratedNamePrefixLength = 2;

    // The bytes of a pointer a CPU with addresses wider than 16 bits keeps, such as a 68000 vector's long word.
    private const int WidePointerSize = 4;

    private readonly AnalysisProject _project;
    private readonly InstructionSet _set;
    private readonly AnalysisImageMap _map;
    private readonly CancellationToken _cancellationToken;
    private readonly int _length;
    private readonly int[] _owners;
    private readonly AnalysisRegionKind[] _pins;
    private readonly bool[] _queued;
    private readonly Stack<int> _work = new();
    private int _instructionCount;
    private readonly DisassembledInstruction[] _decoded;
    private DisassemblyReference[] _references;
    private int _referenceCount;
    private bool _canTrace;
    private readonly List<DisassemblyDiagnostic> _diagnostics = [];
    private List<(int Start, int Size)>? _instructionPins;
    private BitArray? _undecodedCodePins;

    /// <summary>
    ///  Creates independent analysis state.
    /// </summary>
    /// <param name="project">The immutable image and editable overrides.</param>
    /// <param name="cancellationToken">Cancellation.</param>
    internal AnalysisEngine(AnalysisProject project, CancellationToken cancellationToken)
    {
        _project = project;
        _set = project.InstructionSet;
        _map = project.ImageMap;
        _cancellationToken = cancellationToken;
        _length = project.Image.Length;
        _pins = new AnalysisRegionKind[_length];
        _queued = new bool[_length];
        _owners = ArrayPool<int>.Shared.Rent(_length);
        Array.Fill(_owners, UnownedOffset, 0, _length);

        // Pooled scratch keeps repeated analyses to output-only allocations; each decode is kept for output.
        _decoded = ArrayPool<DisassembledInstruction>.Shared.Rent(_length);
        _references = ArrayPool<DisassemblyReference>.Shared.Rent(InitialReferenceCapacity);
    }

    /// <summary>
    ///  Runs all passes once and returns the rented ownership map after creating independent output.
    /// </summary>
    /// <returns>An immutable analysis snapshot, including invalid-model diagnostics.</returns>
    internal DisassemblyResult Run()
    {
        try
        {
            Discover();
            return Snapshot();
        }
        finally
        {
            ReturnScratch();
        }
    }

    /// <summary>
    ///  Validates and traces the project's own roots before any entries supplied by another bank.
    /// </summary>
    internal void Discover()
    {
        _canTrace = Validate();
        if (!_canTrace) { return; }
        if (_project.InferDecodeModes)
        {
            if (_project.FollowVectors && _project.CpuVectors) { FollowCpuVectors(); }
            _inferredModes = InferModes(_references.AsSpan(0, _referenceCount));
        }

        foreach (AnalysisRegion region in _project.Regions)
        {
            // A caller's code range remains code even after an otherwise terminal instruction.
            if (region.Kind == AnalysisRegionKind.Code)
            {
                _map.TryOffset(region.Address, out int start);
                Trace(start, start + region.Length, linear: true, pinned: true);
            }
        }

        if (_instructionPins is { } pins)
        {
            foreach ((int start, int size) in pins)
            {
                Trace(start, start + size, linear: _project.Mode == DisassemblyMode.Linear, pinned: true, oneInstruction: true);
            }
        }

        if (_project.Mode == DisassemblyMode.Linear)
        {
            Trace(start: 0, _length, linear: true);
        }
        else
        {
            if (!_project.InferDecodeModes && _project.FollowVectors && _project.CpuVectors)
            {
                FollowCpuVectors();
            }

            foreach (uint entry in _project.EntryPoints) { Enqueue(entry, entryPoint: true); }
            TracePending();
        }
    }

    /// <summary>
    ///  Gets references in discovery order, without copying. A subsequent trace may replace the underlying buffer.
    /// </summary>
    internal ReadOnlySpan<DisassemblyReference> DiscoveredReferences => _references.AsSpan(0, _referenceCount);

    /// <summary>
    ///  Follows a resolved entry from another bank without replacing existing code, data pins, or mode hints.
    /// </summary>
    /// <param name="address">The absolute target address.</param>
    /// <returns>Whether tracing discovered more references to follow.</returns>
    internal bool FollowExternalEntry(uint address)
    {
        if (!_canTrace) { return false; }
        int before = _referenceCount;
        Enqueue(address, entryPoint: false);
        TracePending();
        return before != _referenceCount;
    }

    /// <summary>
    ///  Creates the final independent output, after all entries have been followed.
    /// </summary>
    /// <returns>The analysis snapshot.</returns>
    internal DisassemblyResult Snapshot()
    {
        // References need target-first ordering; instruction order is recovered directly from byte ownership.
        SortReferences();
        DisassemblyReference[] references = _references[.._referenceCount];
        return new(_project, Instructions(), Regions(), references, Symbols(references), _diagnostics.ToArray());
    }

    /// <summary>
    ///  Returns the rented buffers once the caller has finished or abandoned discovery.
    /// </summary>
    internal void ReturnScratch()
    {
        ArrayPool<int>.Shared.Return(_owners);
        ArrayPool<DisassembledInstruction>.Shared.Return(_decoded);
        ArrayPool<DisassemblyReference>.Shared.Return(_references);
    }

    private void TracePending()
    {
        while (_work.TryPop(out int start)) { Trace(start, _length, linear: false); }
    }

    /// <summary>
    ///  Orders references by target, then source, then kind.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Packing the three fields into one key orders them exactly as comparing each field in turn would,
    ///   while letting the sort compare primitives instead of calling a comparison delegate.
    ///  </para>
    /// </remarks>
    private void SortReferences()
    {
        if (_set.AddressBits > PackedAddressBits)
        {
            SortWideReferences();
            return;
        }

        ulong[] keys = ArrayPool<ulong>.Shared.Rent(_referenceCount);
        try
        {
            for (int index = 0; index < _referenceCount; index++)
            {
                DisassemblyReference reference = _references[index];
                keys[index] = ((ulong)reference.Target << TargetKeyShift)
                    | ((ulong)reference.Source << SourceKeyShift)
                    | (byte)reference.Kind;
            }

            Array.Sort(keys, _references, 0, _referenceCount);
        }
        finally
        {
            ArrayPool<ulong>.Shared.Return(keys);
        }
    }

    private void SortWideReferences()
    {
        UInt128[] keys = ArrayPool<UInt128>.Shared.Rent(_referenceCount);
        try
        {
            for (int index = 0; index < _referenceCount; index++)
            {
                DisassemblyReference reference = _references[index];
                keys[index] = new(reference.Target, ((ulong)reference.Source << SourceKeyShift) | (byte)reference.Kind);
            }

            Array.Sort(keys, _references, 0, _referenceCount);
        }
        finally
        {
            ArrayPool<UInt128>.Shared.Return(keys);
        }
    }

    /// <summary>
    ///  Appends a reference, growing the pooled buffer when it is full.
    /// </summary>
    /// <param name="source">The referring address.</param>
    /// <param name="target">The referenced address.</param>
    /// <param name="kind">The reference's meaning.</param>
    private void AddReference(uint source, uint target, DisassemblyReferenceKind kind)
    {
        if (_referenceCount == _references.Length)
        {
            DisassemblyReference[] larger = ArrayPool<DisassemblyReference>.Shared.Rent(_references.Length * 2);
            Array.Copy(_references, larger, _referenceCount);
            ArrayPool<DisassemblyReference>.Shared.Return(_references);
            _references = larger;
        }

        _references[_referenceCount++] = new(source, target, kind);
    }

    /// <summary>
    ///  Materializes accepted instruction starts in address order without a second growable list or sort.
    /// </summary>
    /// <returns>Owned copies of the values decoded while tracing, ordered by the accepted ownership map.</returns>
    private DisassembledInstruction[] Instructions()
    {
        DisassembledInstruction[] instructions = new DisassembledInstruction[_instructionCount];
        int written = 0;
        // After a PC wrap the second storage span has the lower CPU addresses.
        Collect(_map.FirstSpanLength, _length);
        Collect(0, _map.FirstSpanLength);
        return instructions;

        void Collect(int start, int end)
        {
            for (int offset = start; offset < end; offset++)
            {
                if (_owners[offset] != offset) { continue; }
                DisassembledInstruction instruction = _decoded[offset];
                instructions[written++] = instruction;
                offset += instruction.Size - 1;
            }
        }
    }

    /// <summary>
    ///  Validates editable overrides and compiles non-overlapping caller regions into the pin map.
    /// </summary>
    /// <returns>Whether tracing can proceed without invalid-model errors.</returns>
    /// <remarks>
    ///  <para>
    ///   Invalid names, ranges and entry points prevent export. Discovery conflicts are handled separately
    ///   as warnings, allowing the exporter to preserve ambiguous or incomplete bytes as data.
    ///  </para>
    /// </remarks>
    private bool Validate()
    {
        if (!Enum.IsDefined(_project.Mode))
        {
            Error("RCDIS001", _project.Origin, "The analysis mode is invalid.");
        }

        if (_project.InferDecodeModes && (_project.Mode != DisassemblyMode.Flow || _set != W65C816Isa.Set))
        {
            Error("RCDIS014", _project.Origin, "Mode inference requires W65C816 flow analysis.");
        }

        HashSet<string> names = [with(StringComparer.Ordinal)];
        foreach (KeyValuePair<uint, string> pair in _project.Symbols)
        {
            if (pair.Value is null || !AssemblySyntax.IsPlainIdentifier(pair.Value) || !names.Add(pair.Value))
            {
                Error("RCDIS002", pair.Key, "Symbol names must be valid, unique native identifiers.");
            }
            else if (pair.Key > _set.AddressMask)
            {
                Error("RCDIS002", pair.Key, "A symbol's address must be one the CPU has.");
            }
        }

        foreach (KeyValuePair<uint, string> pair in _project.Comments)
        {
            if (!_map.TryOffset(pair.Key, out _) || pair.Value is null)
            {
                Error("RCDIS003", pair.Key, "Comments need an image address and non-null text.");
            }
        }

        // Explicit Unexplored pins still reserve a range even though their enum value matches an unpinned byte.
        BitArray? occupied = null;
        foreach (AnalysisRegion region in _project.Regions)
        {
            _cancellationToken.ThrowIfCancellationRequested();
            if (region is null)
            {
                Error("RCDIS004", _project.Origin, "A pinned region cannot be null.");
                continue;
            }

            if (!_map.TryRange(region.Address, region.Length, out int start))
            {
                Error("RCDIS004", region.Address, "A pinned region must fit inside the image.");
                continue;
            }

            Reserve(region.Address, start, region.Length, region.Kind);
        }

        if (_project.DecodeModeHints is { Count: > 0 } modes)
        {
            bool supportsMode = _set.Encodings.Any(encoding => _set.Forms[encoding.Form].StateWidth != IsaStateWidth.Fixed);
            foreach ((uint address, IsaDecodeState state) in modes)
            {
                _cancellationToken.ThrowIfCancellationRequested();
                if (!supportsMode)
                {
                    Error("RCDIS013", address, $"CPU mode hints are not supported for {_set.Name}.");
                }
                else if (state == default || !_map.TryOffset(address, out int offset) || _pins[offset] == AnalysisRegionKind.Data)
                {
                    Error("RCDIS013", address, "A mode hint must specify a bit at an image address outside pinned data.");
                }
            }
        }

        if (_project.PinnedInstructions is { } pins)
        {
            foreach (uint address in pins)
            {
                _cancellationToken.ThrowIfCancellationRequested();
                IsaDecodeState state = _project.DecodeModeHints?.GetValueOrDefault(address) ?? default;
                if (!_map.TryOffset(address, out int start)
                    || !_map.TryDecode(_project.Image.Span, start, _length, circular: true, _set, state, out DisassembledInstruction instruction, out _))
                {
                    Error("RCDIS004", address, "A complete, decodable pinned instruction must fit inside the image.");
                    continue;
                }

                Reserve(address, start, instruction.Size, AnalysisRegionKind.Code);
                (_instructionPins ??= []).Add((start, instruction.Size));
            }
        }

        foreach (KeyValuePair<uint, AnalysisCall> pair in _project.Calls)
        {
            if (pair.Value is null)
            {
                Error("RCDIS010", pair.Key, "A subroutine hint cannot be null.");
            }
            else if (pair.Key > _set.AddressMask)
            {
                Error("RCDIS010", pair.Key, "A subroutine hint's address must be one the CPU has.");
            }
        }

        if (_project.Mode == DisassemblyMode.Flow)
        {
            foreach (uint entry in _project.EntryPoints)
            {
                if (!_map.TryOffset(entry, out int offset) || _pins[offset] == AnalysisRegionKind.Data)
                {
                    Error("RCDIS005", entry, "An entry point must be inside the image and outside pinned data.");
                }
            }
        }

        return !_diagnostics.Any(diagnostic => diagnostic.IsError);

        void Reserve(uint address, int start, int count, AnalysisRegionKind kind)
        {
            occupied ??= new(_length);
            for (int index = start; index < start + count; index++)
            {
                int offset = _map.StorageOffset(index);
                if (occupied[offset])
                {
                    Error("RCDIS004", address, "Pinned regions cannot overlap.");
                    return;
                }

                occupied[offset] = true;
                _pins[offset] = kind;
            }
        }
    }

    /// <summary>
    ///  Discovers instructions in a bounded range, optionally stopping when sequential control flow ends.
    /// </summary>
    /// <param name="start">The first image-relative offset.</param>
    /// <param name="end">The exclusive cursor limit, including pinned bytes past the storage seam.</param>
    /// <param name="linear">Whether to continue past terminators for linear mode or an explicit code pin.</param>
    /// <param name="pinned">Whether this trace owns the caller's code reservation.</param>
    /// <param name="oneInstruction">Whether to queue the continuation of an exact instruction pin.</param>
    /// <remarks>
    ///  <para>
    ///   Branch and call targets are queued rather than recursively entered. Sequential tracing keeps the
    ///   caller's return path, while jumps, returns and reset-only halts end an inferred block.
    ///  </para>
    /// </remarks>
    private void Trace(int start, int end, bool linear, bool pinned = false, bool oneInstruction = false)
    {
        bool circular = _map.IsCompleteBank && (!linear || end > _length);
        int cursor = start;
        while (cursor < end)
        {
            _cancellationToken.ThrowIfCancellationRequested();
            int offset = _map.StorageOffset(cursor);
            if (!pinned && linear && _undecodedCodePins?[offset] == true) { return; }
            if (BlocksCode(offset, pinned))
            {
                // Inferred flow cannot reinterpret owned bytes; a linear scan can skip them and resume later.
                if (!linear)
                {
                    if (_owners[offset] != UnownedOffset && _owners[offset] != offset)
                    {
                        Conflict(offset, "A control-flow target lands inside an existing instruction.");
                    }

                    return;
                }

                cursor++;
                continue;
            }

            int maximum = !linear && !pinned && circular ? _length : end - cursor;
            IsaDecodeState state = DecodeModeAt(offset);
            if (!_map.TryDecode(_project.Image.Span, offset, maximum, circular, _set, state, out DisassembledInstruction instruction, out bool needsMode))
            {
                uint address = _map.AddressAtOffset(offset);
                _diagnostics.Add(needsMode
                    ? new("RCDIS012", address, "An instruction needs CPU mode information and was preserved as data.")
                    : new("RCDIS006", address, "A truncated instruction was preserved as data."));

                if (pinned && _project.Mode == DisassemblyMode.Linear && _map.BankSize != 0)
                {
                    // This pin supplies a starting address, not the length of the undecoded instruction.
                    (_undecodedCodePins ??= new(_length))[offset] = true;
                }

                return;
            }

            bool conflict = false;
            for (int index = offset; index < offset + instruction.Size; index++)
            {
                if (BlocksCode(_map.StorageOffset(index), pinned))
                {
                    conflict = true;
                    break;
                }
            }

            if (conflict)
            {
                Conflict(offset, "An instruction overlaps pinned bytes or an existing instruction.");
                if (!linear) { return; }
                cursor++;
                continue;
            }

            // Claim every encoding byte so later targets into operands are visible as conflicts.
            int tail = Math.Min(instruction.Size, _length - offset);
            Array.Fill(_owners, offset, offset, tail);
            if (tail < instruction.Size) { Array.Fill(_owners, offset, 0, instruction.Size - tail); }
            _decoded[offset] = instruction;
            _instructionCount++;
            AddReferences(in instruction, offset);
            if (_project.Mode == DisassemblyMode.Flow && instruction.DirectTarget is { } target)
            {
                Enqueue(target, entryPoint: false);
            }

            if (_project.Mode == DisassemblyMode.Flow
                && _project.FollowVectors
                && instruction.Flow == DisassemblyFlow.IndirectJump
                && HasStaticPointerTarget(in instruction))
            {
                FollowIndirectJump(in instruction);
            }

            cursor += instruction.Size;

            if (instruction.Flow == DisassemblyFlow.Call
                && instruction.DirectTarget is { } callee
                && _project.Calls.TryGetValue(callee, out AnalysisCall? call))
            {
                // A code pin bounds the call's instruction bytes, not its inline operands.
                int next = _map.StorageOffset(cursor);
                if (instruction.Encoding.IsConditional)
                {
                    // A conditional call, such as the 8080's CNZ or the Z80's CALL NZ, continues at the next
                    // instruction when it is not taken. When it is taken, a subroutine that reads inline bytes returns
                    // past them, so that path is traced as well; the bytes are not pinned as data, since the other
                    // path may run them.
                    if (_project.Mode == DisassemblyMode.Flow
                        && call.Kind != AnalysisCallKind.NoReturn
                        && InlineLength(call, next) is > 0 and var skip)
                    {
                        Enqueue(_map.AddressAtOffset(next + skip) & _set.AddressMask, entryPoint: false);
                    }
                }
                else if (call.Kind == AnalysisCallKind.NoReturn)
                {
                    // A linear scan decodes every byte anyway; only inferred flow ends at the call.
                    if (!linear) { return; }
                    continue;
                }
                else
                {
                    int inline = InlineLength(call, next);
                    if (inline < 0 || !PinData(next, inline))
                    {
                        Conflict(next, "Inline subroutine arguments run past the image or overlap pinned code or an instruction.");
                        if (!linear || (!pinned && (_map.BankSize == 0 || inline < 0)))
                        {
                            return;
                        }
                    }
                    else
                    {
                        cursor += inline;
                    }
                }
            }

            if (!linear
                && instruction.Flow == DisassemblyFlow.Break
                && !_project.StopOnBreak
                && instruction.Mnemonic == "BRK"
                && !HasSignatureField(instruction.Form))
            {
                // Native BRK encodes one byte, but an interrupt return resumes after the signature byte too.
                cursor++;
            }

            if (!linear && !FallsThrough(instruction.Flow)) { return; }
            if (oneInstruction)
            {
                if (!linear) { Enqueue(_map.AddressAtOffset(cursor), entryPoint: false); }
                return;
            }

            if (!linear && circular) { cursor = _map.StorageOffset(cursor); }
        }
    }

    private bool BlocksCode(int offset, bool pinned) => _owners[offset] != UnownedOffset
        || _pins[offset] == AnalysisRegionKind.Data
        || (!pinned && _pins[offset] == AnalysisRegionKind.Code);

    /// <summary>
    ///  Gets whether a form decodes a signature byte as its own operand, so the instruction's size already covers it.
    /// </summary>
    /// <param name="form">The instruction's form.</param>
    /// <returns>Whether any field is a signature.</returns>
    private static bool HasSignatureField(OperandForm form)
    {
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (form.Field(index) == OperandFieldKind.Signature) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Measures the inline bytes a hinted subroutine reads after its JSR.
    /// </summary>
    /// <param name="call">The subroutine hint.</param>
    /// <param name="offset">The image offset immediately after the JSR.</param>
    /// <returns>The byte count, or -1 when not all argument bytes lie inside the image.</returns>
    private int InlineLength(AnalysisCall call, int offset)
    {
        if (call.Kind == AnalysisCallKind.InlineBytes)
        {
            int available = _map.IsCompleteBank ? _length : _length - offset;
            return call.InlineLength <= available ? call.InlineLength : -1;
        }

        int terminator = offset < _length ? _project.Image.Span[offset..].IndexOf((byte)0) : -1;
        if (terminator < 0 && _map.IsCompleteBank)
        {
            int head = _project.Image.Span[..offset].IndexOf((byte)0);
            if (head >= 0) { terminator = _length - offset + head; }
        }

        return terminator < 0 ? -1 : terminator + 1;
    }

    /// <summary>
    ///  Pins unowned image bytes as data so tracing and export treat them as non-code.
    /// </summary>
    /// <param name="offset">The first image offset.</param>
    /// <param name="length">The byte count.</param>
    /// <returns>False, pinning nothing, when any byte overlaps decoded or reserved code.</returns>
    private bool PinData(int offset, int length)
    {
        for (int index = offset; index < offset + length; index++)
        {
            int slot = _map.StorageOffset(index);
            if (_owners[slot] != UnownedOffset || _pins[slot] == AnalysisRegionKind.Code) { return false; }
        }

        int tail = Math.Min(length, _length - offset);
        Array.Fill(_pins, AnalysisRegionKind.Data, offset, tail);
        if (tail < length) { Array.Fill(_pins, AnalysisRegionKind.Data, 0, length - tail); }
        return true;
    }

    private static bool HasStaticPointerTarget(in DisassembledInstruction instruction)
    {
        OperandForm form = instruction.Form;

        // A postbyte can also name a fixed pointer, such as the MC6809's JMP [$FFFE] or JMP [Table,PCR].
        return form.HasPostbyte
            ? instruction.PostbyteReference == PostbyteReference.Pointer
            : form is { Role: OperandRole.Pointer, FieldCount: > 0, IsIndexed: false, IsRegisterRelative: false }
                && (form.HasAddressOperand || instruction.GetExtensionReference(0) != ExtensionReference.None);
    }

    private int VectorPointerSize => _map.BankSize != 0
        ? (_set.PcWrapBits + 7) / 8
        : _set.AddressBits > 16 ? WidePointerSize : sizeof(ushort);

    private uint VectorTargetMask => _map.BankSize != 0 ? (uint)(_map.BankSize - 1) : _set.AddressMask;

    private void FollowCpuVectors()
    {
        IsaDescription description = _set.Description;
        foreach (uint vector in description.Vectors)
        {
            FollowPointer(vector, VectorPointerSize, VectorTargetMask);
        }

        if (description.EmulationVectors.Count != 0 || description.NativeVectors.Count != 0)
        {
            HashSet<uint> seen = [.. description.Vectors];
            foreach (uint vector in description.EmulationVectors.Values.Concat(description.NativeVectors.Values))
            {
                if (seen.Add(vector)) { FollowPointer(vector, VectorPointerSize, VectorTargetMask); }
            }
        }

        foreach (uint entry in _set.EntryPoints) { Enqueue(entry, entryPoint: false); }
    }

    /// <summary>
    ///  Follows the pointer of an indirect jump, such as <c>JMP (abs)</c> or <c>JMP [abs]</c>, whose bytes lie
    ///  inside the image.
    /// </summary>
    /// <param name="instruction">The indirect jump.</param>
    private void FollowIndirectJump(in DisassembledInstruction instruction)
    {
        OperandForm form = instruction.Form;
        uint? pointerAddress = form.HasPostbyte || instruction.GetExtensionReference(0) != ExtensionReference.None
            ? instruction.Operand & _set.AddressMask
            : instruction.MemoryOperandAddress();

        if (pointerAddress is not uint pointer) { return; }
        int size = VectorPointerSize;
        uint targetMask = VectorTargetMask;
        uint targetBank = 0;
        if (_map.BankSize != 0)
        {
            if (form.PointerBank == IsaBankSource.None) { return; }
            switch (form.AddressBank)
            {
                case IsaBankSource.Program:
                    targetBank = instruction.Address & ~targetMask;
                    break;
                case IsaBankSource.Zero:
                    break;
                case IsaBankSource.Pointer:
                    size = (_set.AddressBits + 7) / 8;
                    targetMask = _set.AddressMask;
                    break;
                default:
                    return;
            }
        }
        else if (form.IsBankQualified)
        {
            // A qualified form on a flat set does not establish a banked pointer layout.
            return;
        }

        if (instruction.InstructionSet.IndirectPageWrap && (pointer & byte.MaxValue) == byte.MaxValue)
        {
            // NMOS parts do not carry into the pointer's high byte, so JMP ($xxFF) reads it from $xx00.
            uint high = pointer & ~(uint)byte.MaxValue;
            string message = $"{instruction} reads its high byte from ${high:X4} on NMOS processors.";
            _diagnostics.Add(new("RCDIS008", instruction.Address, message));
            FollowVector(pointer, [pointer, high], targetMask, targetBank);
            return;
        }

        FollowPointer(pointer, size, targetMask, targetBank);
    }

    /// <summary>
    ///  Follows a pointer in the CPU's byte order, wrapping fetches in the pointer's bank or in the flat bus.
    /// </summary>
    /// <param name="pointer">The address of the pointer's first byte.</param>
    /// <param name="size">The byte count of the stored target.</param>
    /// <param name="targetMask">The bits of the target the pointer supplies.</param>
    /// <param name="targetBank">The bank for a stored bank-local target.</param>
    private void FollowPointer(uint pointer, int size, uint targetMask, uint targetBank = 0)
    {
        Span<uint> bytes = stackalloc uint[size];
        for (int index = 0; index < size; index++)
        {
            // Least significant first.
            int place = _set.Endianness == Endianness.Little ? index : size - 1 - index;
            bytes[index] = (uint)AssemblyAddressRange.Advance((int)pointer, place, _map.BankSize) & _set.AddressMask;
        }

        FollowVector(pointer, bytes, targetMask, targetBank);
    }

    /// <summary>
    ///  Reads a code address stored in the image, pins its bytes as data and queues the target.
    /// </summary>
    /// <param name="source">The address recorded as the reference source.</param>
    /// <param name="bytes">The addresses of the target's bytes, least significant first.</param>
    /// <param name="targetMask">The bits of the target the pointer supplies.</param>
    /// <param name="targetBank">The bank for a bank-local target.</param>
    /// <remarks>
    ///  <para>
    ///   A pointer byte that is already part of an instruction or a caller's code region makes the pointer
    ///   ambiguous, so it is not followed. A target is masked to the CPU's address width.
    ///  </para>
    /// </remarks>
    private void FollowVector(uint source, ReadOnlySpan<uint> bytes, uint targetMask, uint targetBank)
    {
        Span<int> offsets = stackalloc int[bytes.Length];
        for (int index = 0; index < bytes.Length; index++)
        {
            if (!_map.TryOffset(bytes[index], out int offset)) { return; }
            if (_owners[offset] != UnownedOffset || _pins[offset] == AnalysisRegionKind.Code) { return; }
            offsets[index] = offset;
        }

        ReadOnlySpan<byte> image = _project.Image.Span;
        uint target = 0;
        for (int index = 0; index < bytes.Length; index++)
        {
            int offset = offsets[index];
            _pins[offset] = AnalysisRegionKind.Data;
            target |= (uint)image[offset] << (index * InstructionEncoding.BitsPerByte);
        }

        target = targetBank | (target & targetMask);
        AddReference(source, target, DisassemblyReferenceKind.Vector);
        Enqueue(target, entryPoint: false);
    }

    /// <summary>
    ///  Records static control targets and encoded memory bases without resolving live effective addresses.
    /// </summary>
    /// <param name="instruction">The newly accepted instruction.</param>
    /// <param name="offset">The instruction's offset in the image.</param>
    private void AddReferences(in DisassembledInstruction instruction, int offset)
    {
        uint? directTarget = instruction.GetDirectTarget(out int targetField);
        if (directTarget is { } target)
        {
            DisassemblyReferenceKind kind = instruction.Flow switch
            {
                DisassemblyFlow.Call => DisassemblyReferenceKind.Call,
                DisassemblyFlow.Jump => DisassemblyReferenceKind.Jump,
                _ => DisassemblyReferenceKind.Branch
            };

            AddReference(instruction.Address, target, kind);
        }

        OperandForm form = instruction.Form;
        if (_set.HasOpcodePatterns)
        {
            AddExtensionReferences(in instruction, form, targetField);
        }

        if (form.HasPostbyte)
        {
            // Only a postbyte that names a static address refers to one; registers and offsets do not.
            PostbyteReference reference = instruction.PostbyteReference;
            if (reference == PostbyteReference.None)
            {
                return;
            }

            if (instruction.Flow == DisassemblyFlow.IndirectJump)
            {
                AddReference(instruction.Address, instruction.Operand & _set.AddressMask, DisassemblyReferenceKind.IndirectJump);
            }
            else if (reference == PostbyteReference.Pointer)
            {
                AddReference(instruction.Address, instruction.Operand & _set.AddressMask, DisassemblyReferenceKind.Read);
            }
            else if (directTarget is null)
            {
                DisassemblyReferenceKind kind = instruction.InstructionSet.EncodingAccess(instruction.EncodingId) switch
                {
                    MemoryAccess.Write => DisassemblyReferenceKind.Write,
                    MemoryAccess.ReadWrite => DisassemblyReferenceKind.ReadWrite,
                    _ => DisassemblyReferenceKind.Read
                };

                AddReference(instruction.Address, instruction.Operand & _set.AddressMask, kind);
            }

            return;
        }

        if (targetField == 0 || (instruction.MemoryOperandAddress() ?? InferredMemoryAddress(offset, in instruction)) is not uint address)
        {
            return;
        }


        if (instruction.Flow == DisassemblyFlow.IndirectJump)
        {
            AddReference(instruction.Address, address, DisassemblyReferenceKind.IndirectJump);
        }
        else if (form.Role == OperandRole.Pointer)
        {
            // Indirect stores read their pointer; their eventual write address requires register/RAM state.
            AddReference(instruction.Address, address, DisassemblyReferenceKind.Read);
        }
        else if (form.Role == OperandRole.Memory)
        {
            // A direct target is already recorded, but a separate leading memory operand still names a cell.
            DisassemblyReferenceKind kind = instruction.InstructionSet.EncodingAccess(instruction.EncodingId) switch
            {
                MemoryAccess.Write => DisassemblyReferenceKind.Write,
                MemoryAccess.ReadWrite => DisassemblyReferenceKind.ReadWrite,
                _ => DisassemblyReferenceKind.Read
            };

            AddReference(instruction.Address, address, kind);
        }
    }

    /// <summary>
    ///  Records the memory addresses an opcode-pattern instruction's effective addresses name, absolute or relative to
    ///  the program counter, such as the 68000's <c>[$FCDD81]</c> or <c>LEA [Table,PC],A0</c>; its branch, jump or
    ///  call target is recorded as its direct target.
    /// </summary>
    /// <param name="instruction">The newly accepted instruction.</param>
    /// <param name="form">The instruction's operand form.</param>
    /// <param name="targetField">The field already recorded as the control target, or -1.</param>
    private void AddExtensionReferences(in DisassembledInstruction instruction, OperandForm form, int targetField)
    {
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (index == targetField || instruction.GetExtensionReference(index) == ExtensionReference.None)
            {
                continue;
            }

            uint address = instruction.Field(index) & _set.AddressMask;
            if (index == 0 && form.Role == OperandRole.Pointer)
            {
                AddReference(instruction.Address, address, instruction.Flow == DisassemblyFlow.IndirectJump
                    ? DisassemblyReferenceKind.IndirectJump : DisassemblyReferenceKind.Read);

                continue;
            }

            DisassemblyReferenceKind kind = instruction.InstructionSet.EncodingAccess(instruction.EncodingId) switch
            {
                MemoryAccess.Write => DisassemblyReferenceKind.Write,
                MemoryAccess.ReadWrite => DisassemblyReferenceKind.ReadWrite,
                _ => DisassemblyReferenceKind.Read
            };

            AddReference(instruction.Address, address, kind);
        }
    }

    /// <summary>
    ///  Schedules an in-image block start at most once while keeping caller-pinned data protected.
    /// </summary>
    /// <param name="address">The absolute target address.</param>
    /// <param name="entryPoint">Whether validation already checked this caller-supplied root.</param>
    private void Enqueue(uint address, bool entryPoint)
    {
        // External targets remain references, but this image has no bytes with which to trace them.
        if (!_map.TryOffset(address, out int offset)) { return; }
        if (_queued[offset]) { return; }
        _queued[offset] = true;
        if (_pins[offset] == AnalysisRegionKind.Data)
        {
            if (!entryPoint) { Conflict(offset, "A control-flow target lands inside pinned data."); }
            return;
        }

        _work.Push(offset);
    }

    /// <summary>
    ///  Determines whether inferred tracing should continue at the next sequential instruction.
    /// </summary>
    /// <param name="flow">The instruction's static flow category.</param>
    /// <returns>Whether a fallthrough path is retained under the project's BRK policy.</returns>
    private bool FallsThrough(DisassemblyFlow flow) =>
        flow == DisassemblyFlow.Break ? !_project.StopOnBreak : flow.CanFallThrough();

    /// <summary>
    ///  Records an invalid project input that prevents successful analysis/export.
    /// </summary>
    /// <param name="code">The stable diagnostic family.</param>
    /// <param name="address">The affected absolute address.</param>
    /// <param name="message">The actionable explanation.</param>
    private void Error(string code, uint address, string message) => _diagnostics.Add(new(code, address, message, isError: true));

    /// <summary>
    ///  Records a discovery conflict without discarding the underlying bytes.
    /// </summary>
    /// <param name="offset">The affected image-relative offset.</param>
    /// <param name="message">The reason the proposed decoding could not be accepted.</param>
    private void Conflict(int offset, string message) =>
        _diagnostics.Add(new("RCDIS007", _map.AddressAtOffset(offset), message));

    /// <summary>
    ///  Coalesces equal adjacent classifications into a gap-free partition of the complete image.
    /// </summary>
    /// <returns>Image-ordered regions, including unexplored bytes that must survive export.</returns>
    private AnalysisRegion[] Regions()
    {
        List<AnalysisRegion> regions = [];
        int start = 0;
        while (start < _length)
        {
            AnalysisRegionKind kind = Kind(start);
            int end = start + 1;
            int limit = start < _map.FirstSpanLength ? _map.FirstSpanLength : _length;
            while (end < limit && Kind(end) == kind) { end++; }
            regions.Add(new((int)_map.AddressAtOffset(start), end - start, kind));
            start = end;
        }

        return regions.ToArray();
    }

    /// <summary>
    ///  Classifies actual decoded ownership before considering an explicit data pin.
    /// </summary>
    /// <param name="offset">The image-relative byte offset.</param>
    /// <returns>Code, explicitly pinned data, or unexplored bytes.</returns>
    private AnalysisRegionKind Kind(int offset) => _owners[offset] != UnownedOffset ? AnalysisRegionKind.Code
        : _pins[offset] == AnalysisRegionKind.Data ? AnalysisRegionKind.Data : AnalysisRegionKind.Unexplored;

    /// <summary>
    ///  Copies caller labels and adds collision-free names for otherwise unnamed reference targets.
    /// </summary>
    /// <param name="references">The target-sorted references.</param>
    /// <returns>The independent symbol snapshot; generated names are never written back to the project.</returns>
    private Dictionary<uint, string> Symbols(DisassemblyReference[] references)
    {
        Dictionary<uint, string> symbols = [with(_project.Symbols.Count + references.Length)];
        foreach (KeyValuePair<uint, string> pair in _project.Symbols) { symbols.Add(pair.Key, pair.Value); }
        if (!_project.GenerateLabels || _diagnostics.Any(diagnostic => diagnostic.IsError)) { return symbols; }

        // Each target gets one generated base name, and a numbered suffix never matches another base name,
        // so generated names can collide only with caller names.
        HashSet<string> names = new(_project.Symbols.Values, StringComparer.Ordinal);
        string digits = $"X{_set.AddressDigits}";
        foreach (DisassemblyReference reference in references)
        {
            if (symbols.ContainsKey(reference.Target)) { continue; }
            char prefix = reference.Kind is DisassemblyReferenceKind.Jump
                or DisassemblyReferenceKind.Call
                or DisassemblyReferenceKind.Branch
                or DisassemblyReferenceKind.Vector ? 'L' : reference.Kind == DisassemblyReferenceKind.IndirectJump ? 'V' : 'D';

            string name = string.Create(
                GeneratedNamePrefixLength + _set.AddressDigits,
                (prefix, reference.Target, digits),
                static (span, state) =>
                {
                    span[0] = state.prefix;
                    span[1] = '_';
                    state.Target.TryFormat(span[2..], out _, state.digits, CultureInfo.InvariantCulture);
                });

            string candidate = name;
            int suffix = 0;
            while (names.Contains(candidate)) { candidate = $"{name}_{++suffix}"; }
            symbols.Add(reference.Target, candidate);
        }

        return symbols;
    }
}
