// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Isa;

namespace Retrocore.Debug;

// Retrocore Memory's guesses at which bytes no source describes are code and which are data.
internal sealed partial class DebugSession
{
    // The register that holds where the CPU runs, the analysis's first entry point.
    private const string ProgramCounter = "PC";

    // How many times targets found in one readable run send analysis back to another before it stops.
    private const int GuessRounds = 8;

    // The last analysis, kept while its space's bytes and entry points stay the same, as they do while scrolling.
    private MemoryGuesses? _guesses;

    // Where each request reads the window to compare with the last analysis's bytes; it becomes those bytes when they
    // differ, so a request where nothing changed allocates nothing.
    private byte[] _guessScratch = new byte[ViewSize];

    /// <summary>
    ///  Analyzes a memory view's window from its entry points, or gives the last analysis where nothing it used has
    ///  changed.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each run of readable bytes is analyzed alone, so a pointer is never read from bytes that cannot be read;
    ///   a call or jump from one run to another starts analysis there, again until no run gains an entry point.
    ///   A Decode from here start is the user's: it is an instruction before anything is inferred, so no inferred
    ///   instruction can claim its bytes. A statement the sources make data, as it applies now, stays data, so
    ///   analysis does not run through it as code, unless a Decode from here start's instruction is in it.
    ///  </para>
    /// </remarks>
    private MemoryGuesses Guess(
        DebugMemoryBank? bank,
        ListingMemory memory,
        InstructionSet set,
        IEnumerable<int> entries,
        HashSet<int> forced,
        Func<int, DebugPosition?> position,
        IReadOnlyList<(int Start, int Length)> marked,
        uint? modeAddress,
        IsaDecodeState mode)
    {
        // The image holds the window's bytes, from its origin; the runs, entries, starts and regions are addresses.
        int origin = (int)memory.Origin, end = (int)memory.End;
        byte[] image = _guessScratch;
        image.AsSpan().Clear();
        List<int> runs = [];
        int run = -1;
        for (int address = origin; address <= end; address++)
        {
            bool readable = memory.Readable(address);
            if (readable)
            {
                image[address - origin] = memory.Peek((uint)address);
                if (run < 0) { run = address; }
            }
            else if (run >= 0)
            {
                runs.Add(run);
                runs.Add(address - run);
                run = -1;
            }
        }

        int[] starts = [.. forced.Where(start => memory.Readable(start)).Order()];
        List<AnalysisRegion> startRegions = StartRegions(memory, image, origin, set, starts, modeAddress, mode, out List<int> after);
        bool Readable(int address) => memory.Readable(address);
        List<AnalysisRegion> dataRegions = SourceData(position, startRegions, marked, Readable, origin, end, set.PcWrapBits < set.AddressBits);
        int[] data = [.. dataRegions.SelectMany(region => new[] { (int)region.Address, region.Length })];
        int[] ordered =
        [
            .. entries.Concat(after)
                .Where(entry => memory.Readable(entry) && !Inside(dataRegions, entry))
                .Distinct()
                .Order()
        ];

        string space = bank?.Name ?? "";
        if (_guesses is { } last
            && ReferenceEquals(last.Target, Target)
            && ReferenceEquals(last.Set, set)
            && last.Space == space
            && last.Origin == origin
            && last.ModeAddress == modeAddress
            && last.Mode == mode
            && last.Entries.AsSpan().SequenceEqual(ordered)
            && last.Starts.AsSpan().SequenceEqual(starts)
            && last.Data.AsSpan().SequenceEqual(data)
            && last.Runs.AsSpan().SequenceEqual(runs.ToArray())
            && last.Image.AsSpan().SequenceEqual(image))
        {
            return last;
        }

        List<AnalysisRegion> regions = [.. startRegions, .. dataRegions];
        (uint Address, IsaDecodeState Mode, bool Pin)? live = null;
        if (modeAddress is uint pc && memory.Readable(pc) && !Inside(dataRegions, (int)pc))
        {
            int pcMask = (1 << set.PcWrapBits) - 1;
            bool pin = DecodeWindow(memory, set, (int)pc, pcMask, mode, out DisassembledInstruction instruction)
                && Enumerable.Range(0, instruction.Size)
                    .All(index => !regions.Any(region => OverlapsWindow(region, origin + (((int)pc + index) & pcMask), 1, origin)));

            live = (pc, mode, pin);
        }

        GuessKind[] kinds = new GuessKind[ViewSize];

        // Targets one run's analysis finds in another start that one's, until no run gains any.
        List<HashSet<int>> found = [.. Enumerable.Range(0, runs.Count / 2).Select(_ => new HashSet<int>())];
        // Each run's references from its last analysis, which replaces the earlier ones.
        IReadOnlyList<DisassemblyReference>[] referencesOf = new IReadOnlyList<DisassemblyReference>[runs.Count / 2];
        HashSet<int> pending = [.. Enumerable.Range(0, runs.Count / 2)];
        for (int round = 0; round < GuessRounds && pending.Count > 0; round++)
        {
            HashSet<int> next = [];
            foreach (int index in pending.Order())
            {
                int start = runs[index * 2], length = runs[(index * 2) + 1];
                IEnumerable<int> inRun = ordered.Concat(found[index]);
                DisassemblyResult result = AnalyzeRun(image, origin, start, length, set, bank, inRun, starts, regions, kinds, live);
                referencesOf[index] = result.References;
                foreach (DisassemblyReference reference in result.References)
                {
                    // A jump through a pointer in another run, which this run's analysis cannot read, is followed
                    // here: the pointer is data in its run, and where it points an entry in that one's.
                    // Pointer bytes already data, as a source's .word is, are read as they are; bytes that are code
                    // make the pointer no pointer.
                    if (set.PcWrapBits == set.AddressBits
                        && reference.Kind == DisassemblyReferenceKind.IndirectJump
                        && Pointer(image, origin, runs, set, reference, index) is { } pointer
                        && !IsCode(regions, pointer.Low)
                        && !IsCode(regions, pointer.High))
                    {
                        foreach (int at in (int[])[pointer.Low, pointer.High])
                        {
                            if (Inside(regions, at)) { continue; }
                            regions.Add(new AnalysisRegion(at, 1, AnalysisRegionKind.Data));
                        }

                        next.Add(RunOf(runs, pointer.Low));
                        next.Add(RunOf(runs, pointer.High));
                        int pointed = RunOf(runs, pointer.Target);
                        if (pointed >= 0 && !Inside(regions, pointer.Target) && found[pointed].Add(pointer.Target))
                        {
                            next.Add(pointed);
                        }

                        continue;
                    }

                    if (reference.Kind is not (DisassemblyReferenceKind.Branch
                        or DisassemblyReferenceKind.Jump
                        or DisassemblyReferenceKind.Call
                        or DisassemblyReferenceKind.Vector))
                    {
                        continue;
                    }

                    int target = (int)reference.Target;
                    int other = RunOf(runs, target);
                    if (other >= 0 && other != index && !Inside(dataRegions, target) && found[other].Add(target))
                    {
                        next.Add(other);
                    }
                }
            }

            pending = next;
        }

        // The bytes read become the analysis's, and the last analysis's bytes the next request's scratch.
        _guessScratch = _guesses?.Image ?? new byte[ViewSize];
        List<DisassemblyReference> all = [];
        foreach (IReadOnlyList<DisassemblyReference> list in referencesOf)
        {
            if (list is not null) { all.AddRange(list); }
        }

        ILookup<int, DisassemblyReference> references = all.ToLookup(reference => (int)reference.Target);
        _guesses = new MemoryGuesses(Target, set, space, origin, image, [.. runs], ordered, starts, data, modeAddress, mode, kinds, references);
        return _guesses;
    }

    // Analyzes one readable run, marking what it finds in kinds, which hold the window from its origin.
    private static DisassemblyResult AnalyzeRun(
        byte[] image,
        int origin,
        int start,
        int length,
        InstructionSet set,
        DebugMemoryBank? bank,
        IEnumerable<int> entries,
        int[] starts,
        List<AnalysisRegion> regions,
        GuessKind[] kinds,
        (uint Address, IsaDecodeState Mode, bool Pin)? live)
    {
        int end = start + length;

        // The CPU's vectors, such as the 6502's at $FFFA, are its own only where it runs: in memory as it maps it,
        // or a coprocessor's space; a bank of RAM that holds those addresses holds no vectors, though an indirect
        // jump's pointer is followed anywhere.
        AnalysisProject project = new(image.AsSpan(start - origin, length), start, set)
        {
            GenerateLabels = false,
            CpuVectors = bank is null || bank.InstructionSet is not null
        };

        // An entry in data pinned since the entries were chosen, such as a pointer found in another run, would fail
        // the whole run's analysis, so it is left out.
        project.EntryPoints.Clear();
        foreach (int entry in entries.Concat(starts).Distinct())
        {
            bool data = regions.Any(region => region.Kind == AnalysisRegionKind.Data && Overlaps(region, entry, 1));
            if (entry >= start && entry < end && !data) { project.EntryPoints.Add((uint)entry); }
        }

        bool wrap = length == ViewSize && set.PcWrapBits < set.AddressBits;
        foreach (AnalysisRegion region in regions)
        {
            if (region.Address < start || region.Address >= end) { continue; }
            if (region.Address + region.Length <= end)
            {
                project.Regions.Add(region);
            }
            else if (wrap && region.Kind == AnalysisRegionKind.Code)
            {
                (project.PinnedInstructions ??= []).Add(region.Address);
            }
        }

        if (live is { } stop && stop.Address >= start && stop.Address < end)
        {
            if (stop.Mode != default) { project.DecodeModes[stop.Address] = stop.Mode; }
            if (stop.Pin) { (project.PinnedInstructions ??= []).Add(stop.Address); }
        }

        DisassemblyResult result = Disassembler.Analyze(project);
        kinds.AsSpan(start - origin, length).Clear();
        foreach (AnalysisRegion region in result.Regions)
        {
            if (region.Kind != AnalysisRegionKind.Data) { continue; }
            int at = (int)region.Address;
            kinds.AsSpan(at - origin, Math.Min(region.Length, end - at)).Fill(GuessKind.Data);
        }

        foreach (DisassembledInstruction instruction in result.Instructions)
        {
            int address = (int)instruction.Address;
            kinds[address - origin] = GuessKind.Start;
            for (int index = 1; index < instruction.Size; index++)
            {
                int operand = address + index;
                if (!wrap && operand >= end) { break; }
                kinds[(wrap ? (operand - origin) & (ViewSize - 1) : operand - origin)] = GuessKind.Operand;
            }
        }

        return result;
    }

    // Each Decode from here start as code one instruction long, which the analysis takes before inferring anything,
    // with after where the instruction goes on to the next, which an explicit region does not follow; a start
    // inside an earlier one's instruction, or that decodes to nothing, is left to the listing.
    private static List<AnalysisRegion> StartRegions(
        ListingMemory memory,
        byte[] image,
        int origin,
        InstructionSet set,
        int[] starts,
        uint? modeAddress,
        IsaDecodeState mode,
        out List<int> after)
    {
        List<AnalysisRegion> regions = [];
        after = [];
        int claimed = -1;
        int end = origin + ViewSize;
        bool banked = set.PcWrapBits < set.AddressBits;
        foreach (int start in starts)
        {
            if (start < claimed) { continue; }
            int available = Math.Min(LongestOf(set), end - start);
            bool decoded = banked
                ? DecodeWindow(memory, set, start, ViewSize - 1, modeAddress == (uint)start ? mode : default, out DisassembledInstruction instruction)
                : Disassembler.TryDecode(image.AsSpan(start - origin, available), (uint)start, set, out instruction);

            if (!decoded) { continue; }
            int next = start + instruction.Size;
            if (banked && next > end && regions.Any(region => Overlaps(region, origin, next - end))) { continue; }
            claimed = next;
            regions.Add(new AnalysisRegion(start, instruction.Size, AnalysisRegionKind.Code));
            if (instruction.Flow.CanFallThrough() && (banked || next < end))
            {
                after.Add(banked ? origin + ((next - origin) & (ViewSize - 1)) : next);
            }
        }

        return regions;
    }

    private static bool OverlapsWindow(AnalysisRegion region, int start, int length, int origin)
    {
        int wrapped = (int)region.Address + region.Length - (origin + ViewSize);
        return Overlaps(region, start, length) || (wrapped > 0 && start < origin + wrapped && start + length > origin);
    }

    // The statements the sources make data, as they apply now, which the analysis keeps out of: not one a Decode
    // from here start's instruction overlaps, nor one overlapping another taken first.
    private List<AnalysisRegion> SourceData(
        Func<int, DebugPosition?> position,
        List<AnalysisRegion> startRegions,
        IReadOnlyList<(int Start, int Length)> marked,
        Func<int, bool> readable,
        int origin,
        int last,
        bool banked)
    {
        List<AnalysisRegion> regions = [];
        bool[]? occupied = banked ? new bool[ViewSize] : null;
        IEnumerable<IDebugModule> modules = _debug.Modules;
        int claimed = -1;
        if (occupied is not null)
        {
            foreach (AnalysisRegion region in startRegions)
            {
                for (int offset = 0; offset < region.Length; offset++)
                {
                    occupied[((int)region.Address - origin + offset) & (ViewSize - 1)] = true;
                }
            }

            foreach (SourceMapModule module in modules.OfType<SourceMapModule>())
            {
                foreach ((uint start, AssemblyAddressRange range) in module.DataRuns)
                {
                    AddQualifiedSourceRange(range, (int)start);
                }
            }

            modules = modules.Where(module => module is not SourceMapModule);
        }

        IEnumerable<int> candidates = modules.SelectMany(module => module.DataStatements).Select(start => (int)start);
        foreach (int start in candidates.Distinct().Order())
        {
            // A statement starting below the window and running into it keeps the part inside.
            if (start >= last) { continue; }
            DebugPosition? statement = start < claimed ? null : position(start);
            int size = statement is not null && statement.Data && statement.Start == start ? statement.Size : 0;
            int end = Math.Min(last, start + size);
            int first = Math.Max(origin, start);
            if (end <= first)
            {
                claimed = Math.Max(claimed, end);
                continue;
            }

            bool overlapped = startRegions.Any(region => OverlapsWindow(region, first, end - first, origin));
            if (overlapped) { continue; }
            AddData(first, end);
            claimed = end;
        }

        // Data marked in the hints file, where neither a start's instruction nor the sources' data already is, in
        // pieces where bytes cannot be read, as each readable run is analyzed alone.
        foreach ((int start, int length) in marked)
        {
            int end = Math.Min(last, start + length);
            for (int at = Math.Max(origin, start); at < end;)
            {
                if (!readable(at) || Occupied(at))
                {
                    at++;
                    continue;
                }

                int stop = at;
                while (stop < end && readable(stop) && !Occupied(stop))
                {
                    stop++;
                }

                AddData(at, stop);
                at = stop;
            }
        }

        return regions;

        bool Occupied(int at) => occupied is not null
            ? occupied[at - origin]
            : startRegions.Any(region => OverlapsWindow(region, at, 1, origin)) || Inside(regions, at);

        void AddData(int first, int end)
        {
            regions.Add(new AnalysisRegion(first, end - first, AnalysisRegionKind.Data));
            occupied?.AsSpan(first - origin, end - first).Fill(value: true);
        }

        void AddQualifiedSourceRange(AssemblyAddressRange range, int statementStart)
        {
            int end = Math.Min(last, range.End);
            bool Applies(int at) => !Occupied(at)
                && position(at) is { Data: true, Start: { } source }
                && source == statementStart;

            for (int first = Math.Max(origin, range.Address); first < end;)
            {
                if (!Applies(first))
                {
                    first++;
                    continue;
                }

                int stop = first + 1;
                while (stop < end && Applies(stop)) { stop++; }
                AddData(first, stop);
                first = stop;
            }
        }
    }

    // The pointer of a plain indirect jump, such as JMP ($C100), when its bytes are readable but outside the jump's
    // own run; null for a jump through a register or an indexed table, or a pointer the run could read itself.
    private static (int Low, int High, int Target)? Pointer(
        byte[] image,
        int origin,
        List<int> runs,
        InstructionSet set,
        DisassemblyReference reference,
        int run)
    {
        int source = (int)reference.Source;
        ReadOnlySpan<byte> bytes = image.AsSpan(source - origin, Math.Min(LongestOf(set), origin + ViewSize - source));
        bool decoded = Disassembler.TryDecode(bytes, reference.Source, set, out DisassembledInstruction jump);
        OperandForm form = jump.Form;
        bool plain = decoded && jump.Flow == DisassemblyFlow.IndirectJump && !form.IsIndexed && !form.HasPostbyte;
        if (!plain) { return null; }

        int first = (int)reference.Target;
        int second = (int)((first + 1) & set.AddressMask);
        if (set.IndirectPageWrap && (first & 0xFF) == 0xFF) { second = first & ~0xFF; }
        int lowRun = RunOf(runs, first), highRun = RunOf(runs, second);
        if (lowRun < 0 || highRun < 0 || (lowRun == run && highRun == run)) { return null; }
        (int low, int high) = set.Endianness == Endianness.Big ? (second, first) : (first, second);
        return (low, high, image[low - origin] | (image[high - origin] << 8));
    }

    // Whether a region overlaps a range.
    private static bool Overlaps(AnalysisRegion region, int start, int length) =>
        region.Address < start + length && region.Address + region.Length > start;

    // Whether an address is in one of the code regions.
    private static bool IsCode(List<AnalysisRegion> regions, int address) =>
        regions.Any(region => region.Kind == AnalysisRegionKind.Code && Overlaps(region, address, 1));

    // Whether an address is in one of the regions.
    private static bool Inside(List<AnalysisRegion> regions, int address) =>
        regions.Any(region => address >= region.Address && address < region.Address + region.Length);

    // The index of the readable run an address is in, or -1.
    private static int RunOf(List<int> runs, int address)
    {
        for (int index = 0; index < runs.Count; index += 2)
        {
            if (address >= runs[index] && address < runs[index] + runs[index + 1]) { return index / 2; }
        }

        return -1;
    }

    // Where the analysis starts inferring: the PC of the CPU that runs the space, the machine's for memory as it maps
    // it and a coprocessor's for its own, but none for a bank of RAM, which no CPU runs as it stands; and each label
    // the sources give for code, from which the analysis follows calls and jumps into memory no source describes.
    private IEnumerable<int> GuessEntries(DebugMemoryBank? bank, IEnumerable<int> codeLabels, uint? modeAddress)
    {
        IDebugProcessor? runner = bank is null
            ? Target.Processor
            : bank.InstructionSet is not null
                ? Coprocessors.FirstOrDefault(processor => ReferenceEquals(processor.Memory, bank)) ?? SecondProcessor
                : null;

        InstructionSet set = bank?.InstructionSet ?? Target.Processor.InstructionSet;
        uint mask = set.AddressMask;
        if (IsBankedProgram(set, bank))
        {
            if (modeAddress is uint address) { yield return (int)address; }
        }
        else if (runner is { } processor && processor.Registers.Value(processor.Frame, ProgramCounter) is { } pc)
        {
            yield return (int)(pc & mask);
        }

        foreach (int label in codeLabels) { yield return label; }
    }
}
