// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// retro/memory/listing: Retrocore Memory's listing of the bytes as instructions and data.
internal sealed partial class DebugSession
{
    // How far back the listing looks for where an instruction starts.
    private const int ListingLookBack = 32;

    // The most bytes one listing request covers, and one data line shows.
    private const int ListingMaximum = 0x1000;
    private const int DataPerLine = 8;

    // The register that holds the page a one-byte memory operand is in, on a CPU that has one.
    private const string DirectPageRegister = "DP";

    /// <summary>
    ///  Answers retro/memory/listing: the instructions and data in a range of a memory view's window.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Instruction boundaries are ambiguous in memory nobody described, so the listing starts at the nearest known
    ///   boundary at or before <c>address</c>: the start of the debug file's statement there, a label, or one of
    ///   <c>starts</c>, which the editor's Decode from here adds; failing those, <c>address</c> itself. A label or
    ///   start farther back than the short look for a statement still counts, up to 4096 bytes back, so a correction
    ///   holds as the view scrolls. From there a statement the sources mark as data lists as <c>.byte</c>, eight
    ///   bytes a line, and anything else decodes as an instruction, except where one would run over a later
    ///   boundary, which lists as a byte so the boundary starts a line. A start in <c>starts</c> decodes an
    ///   instruction even in data. Lines that end before <c>address</c> are left out.
    ///  </para>
    ///  <para>
    ///   Each line has its <c>address</c>, <c>size</c> and <c>text</c>, its <c>kind</c> (<c>code</c> or <c>data</c>
    ///   from the sources, <c>unknown</c> where none describes it), the <c>label</c> at its address, the
    ///   <c>target</c> an operand names in the window, the first where it names two, which the text gives by
    ///   label, the source <c>path</c> and <c>line</c>, and the hints file's <c>comment</c> on its bytes, with
    ///   <c>comments</c> giving each one's address, and the ids of the <c>breakpoints</c> that stop at its address, or null.
    ///   Data marked in the hints file lists as data over anything the sources say.
    ///  </para>
    /// </remarks>
    private JsonObject MemoryListing(JsonObject args)
    {
        long origin = ViewOrigin(args, out DebugMemoryBank? bank);
        int offset = args.Int("address") ?? 0;
        int count = args.Int("count") ?? 256;
        if (offset is < 0 or >= ViewSize || count is < 1 or > ListingMaximum)
        {
            throw new ArgumentOutOfRangeException(
                nameof(args),
                "A listing covers 1 to 4096 bytes from $0000-$FFFF of its window.");
        }

        SpaceAnalysis analysis = AnalyzeSpace(bank, args, origin);
        int from = (int)origin + offset;
        ListingMemory memory = analysis.Memory;
        InstructionSet set = analysis.Set;
        SortedDictionary<int, string> labels = analysis.Labels;
        SortedDictionary<int, string> names = analysis.Names;
        MemoryGuesses guesses = analysis.Guesses;
        HashSet<int> forced = analysis.Forced;
        Dictionary<int, int> markedCode = analysis.MarkedCode;
        Func<int, DebugPosition?> Position = analysis.Position;
        Func<int, bool> Marked = analysis.Marked;
        string space = HintSpace(bank);

        // A comment starts a data line, so each shows on the line it is about; one inside an instruction shows on it.
        IReadOnlyDictionary<int, string> comments = MarkHints.Comments(space);

        GuessKind Guessed(int address) => Position(address) is null ? guesses.Kind(address) : GuessKind.Unknown;
        Func<int, bool> Boundary = analysis.Boundary;
        Func<int, bool> MarkedCodeBoundary = analysis.MarkedCodeBoundary;

        // An operand's name applies where the window can go, and past the window in the CPU's view, as a Macintosh
        // program's [Ticks] is.
        bool Named(int address) => memory.Readable(address) || (bank is null && !memory.InWindow(address));

        int? directPage = DirectPage(set);
        int end = (int)Math.Min(memory.End, from + count);
        int first = -1;
        if (Position(from) is { Start: { } covering } && covering <= from)
        {
            first = (int)covering;
        }

        for (int back = from; back >= Math.Max(origin, from - ListingLookBack); back--)
        {
            if (Boundary(back))
            {
                first = Math.Max(first, back);
                break;
            }
        }

        // A marked instruction that holds the first address starts the listing, whatever starts inside it.
        foreach ((int code, int size) in markedCode)
        {
            if (code <= from && code + size > from) { first = code; }
        }

        if (first < 0)
        {
            // A Decode from here start or a label farther back still anchors the listing.
            int farthest = (int)Math.Max(origin, from - ListingMaximum);
            first = forced.Concat(labels.Keys).Where(start => start >= farthest && start <= from).DefaultIfEmpty(from).Max();
        }

        List<JsonNode?> lines = [];
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        int longest = LongestOf(set);
        int address = first;
        while (address < end)
        {
            // Bytes that cannot be read, such as past a bank's end, list nothing, as the grid shows nothing there.
            if (!memory.Readable(address))
            {
                address++;
                continue;
            }

            DebugPosition? position = Position(address);
            GuessKind guess = position is null ? guesses.Kind(address) : GuessKind.Unknown;
            bool guessed = guess is GuessKind.Start or GuessKind.Data;
            string kind = position is null ? guess switch
            {
                GuessKind.Start => "code",
                GuessKind.Data => "data",
                _ => "unknown"
            } : "code";

            int size;
            string text;
            int? target = null;
            int start = position?.Data == true && position.Start is { } begins ? (int)begins : -1;
            int length = position?.Size ?? 0;
            if (Marked(address) && !forced.Contains(address))
            {
                // Data marked in the hints file is data whatever the sources or analysis say, eight bytes a line.
                kind = "data";
                guessed = false;
                size = 1;
                while (size < DataPerLine
                    && address + size < memory.End
                    && Marked(address + size)
                    && memory.Readable(address + size)
                    && !comments.ContainsKey(address + size)
                    && !Boundary(address + size))
                {
                    size++;
                }

                text = DataText(memory, address, size);
            }
            else if (guess == GuessKind.Data && !forced.Contains(address))
            {
                // Data analysis guessed lists eight bytes a line, a line ending where the guess or the bytes do.
                size = 1;
                while (size < DataPerLine
                    && address + size < memory.End
                    && Guessed(address + size) == GuessKind.Data
                    && memory.Readable(address + size)
                    && !comments.ContainsKey(address + size)
                    && !Boundary(address + size))
                {
                    size++;
                }

                text = DataText(memory, address, size);
            }
            else if (start >= 0 && address < start + length && !forced.Contains(address))
            {
                // A data statement lists eight bytes a line, a line ending early where a later boundary starts.
                kind = "data";
                size = (int)Math.Min(DataPerLine, Math.Min(start + length, memory.End) - address);
                for (int index = 1; index < size; index++)
                {
                    if (!memory.Readable(address + index) || comments.ContainsKey(address + index) || Boundary(address + index))
                    {
                        size = index;
                        break;
                    }
                }

                text = DataText(memory, address, size);
            }
            else
            {
                // An instruction decodes from the bytes that can be read, up to the first that cannot.
                int available = 0;
                while (available < longest && memory.Readable(address + available))
                {
                    bytes[available] = memory.Peek((uint)(address + available));
                    available++;
                }

                if (Disassembler.TryDecode(bytes[..available], (uint)address, set, out DisassembledInstruction instruction)
                    && !RunsOver(address, instruction.Size, markedCode.ContainsKey(address) ? MarkedCodeBoundary : Boundary))
                {
                    size = instruction.Size;
                    (target, _) = ListingOperands.OperandAddress(instruction, directPage);

                    // An operand outside the space, as JSR $FDED is in a view of main RAM, goes nowhere from it.
                    if (target is { } going && !memory.Readable(going)) { target = null; }
                    text = ListingOperands.Named(instruction, directPage, names, Named);
                }
                else
                {
                    size = 1;
                    text = DataText(memory, address, 1);
                }
            }

            if (address + size <= from)
            {
                address += size;
                continue;
            }

            SourceLine? source = position?.Chain[^1];
            lines.Add(new JsonObject
            {
                ["address"] = address - origin,
                ["size"] = size,
                ["text"] = text,
                ["kind"] = kind,
                ["guess"] = guessed && position is null && !forced.Contains(address),
                ["comment"] = LineComment(comments, address, size),
                ["comments"] = LineComments(comments, address, size, origin),
                ["label"] = names.TryGetValue(address, out string? label) ? label : null,
                ["target"] = target - origin,
                ["path"] = source?.Path,
                ["line"] = source?.Line,
                ["breakpoints"] = BreakpointsAt(bank, memory, set, address)
            });

            address += size;
        }

        return new JsonObject { ["lines"] = lines.ToJsonArray() };
    }

    // Reads a memory view's window and analyzes it, from the request's Decode from here starts (starts, offsets in
    // the window) and the hints file's marks.
    private SpaceAnalysis AnalyzeSpace(DebugMemoryBank? bank, JsonObject args, long origin, bool bankedProgram = false)
    {
        IDebugProcessor cpu = Target.Processor;
        InstructionSet set = bank?.InstructionSet ?? cpu.InstructionSet;
        HashSet<int> forced = [];
        if (args["starts"] is JsonArray starts)
        {
            foreach (JsonNode? start in starts)
            {
                if (start?.GetValue<int>() is int value and >= 0 and < ViewSize) { forced.Add((int)origin + value); }
            }
        }

        long end = origin + ViewSize;
        uint? modeAddress = bankedProgram && !IsRunning && cpu.IsInstructionBoundary ? cpu.ProgramCounter : null;
        if (modeAddress < origin || modeAddress >= end) { modeAddress = null; }
        IsaDecodeState decodeMode = modeAddress is not null ? ReadDecodeState(cpu) : default;
        int pcMask = bankedProgram ? (1 << set.PcWrapBits) - 1 : -1;
        IDebugMemory modules = bank is null ? cpu : new BankMemory(bank);
        ListingMemory memory = new(modules, address => MemoryByte(bank, address), origin);

        // Code marked in the hints file starts instructions, as Decode from here's starts do, unless the bytes have
        // changed since so that its instruction now runs into data marked: the data, also marked, stays data.
        string space = HintSpace(bank);
        IReadOnlyList<(int Start, int Length)> markedData = MarkHints.Data(space);
        bool Marked(int address) => markedData.Any(range => address >= range.Start && address < range.Start + range.Length);
        // Its instruction is one line whatever source statement or label starts inside it.
        Dictionary<int, int> markedCode = [];
        foreach (int code in MarkHints.Code(space))
        {
            if (code < origin || code >= end) { continue; }
            int size = bankedProgram
                ? DecodeWindow(memory, set, code, pcMask, modeAddress == (uint)code ? decodeMode : default, out DisassembledInstruction instruction)
                    ? instruction.Size : 1
                : InstructionSize(bank, code);

            int high = code & ~pcMask;
            int count = bankedProgram ? size : (int)Math.Min(size, end - code);
            if (!Enumerable.Range(0, count).Any(index => Marked(high | ((code + index) & pcMask))))
            {
                forced.Add(code);
                markedCode[code] = size;
            }
        }

        // Each byte is read once, and each address's position found once, as a long data statement's would otherwise
        // be checked against memory again at every byte of it.
        Dictionary<int, DebugPosition?> positions = [];
        DebugPosition? Position(int address)
        {
            if (!positions.TryGetValue(address, out DebugPosition? position))
            {
                position = _debug.Position(memory, (uint)address);
                positions.Add(address, position);
            }

            return position;
        }

        (SortedDictionary<int, string> labels, SortedDictionary<int, string> names) = LabelsAndNames(bank, memory);
        // Analysis guesses at the bytes no source describes, from the PC, the starts and the sources' code.
        IEnumerable<int> codeLabels = labels.Keys.Where(label => memory.InWindow(label) && Position(label)?.Data == false);
        MemoryGuesses guesses = Guess(
            bank,
            memory,
            set,
            GuessEntries(bank, codeLabels, modeAddress),
            forced,
            Position,
            markedData,
            modeAddress,
            decodeMode);

        GuessKind Guessed(int address) => Position(address) is null ? guesses.Kind(address) : GuessKind.Unknown;
        bool Boundary(int address)
        {
            if (forced.Contains(address) || labels.ContainsKey(address)) { return true; }
            // Marked data starts a line of its own, so no instruction before it runs into it.
            if (Marked(address) && (address == origin || !Marked(address - 1))) { return true; }
            DebugPosition? position = Position(address);
            // Where analysis guessed an instruction starts, or its guessed data does, as a pointer's first byte.
            if (position is null)
            {
                GuessKind kind = guesses.Kind(address);
                return kind == GuessKind.Start
                    || (kind == GuessKind.Data && (address == origin || Guessed(address - 1) != GuessKind.Data));
            }

            return position is { Start: { } start } && start == address;
        }

        // What ends a marked instruction early: another start, or data marked, not a source's statement or a label.
        bool MarkedCodeBoundary(int address) => forced.Contains(address) || (Marked(address) && (address == origin || !Marked(address - 1)));

        return new SpaceAnalysis(
            memory,
            set,
            labels,
            names,
            guesses,
            forced,
            markedCode,
            Position,
            Marked,
            Boundary,
            MarkedCodeBoundary,
            pcMask,
            modeAddress,
            decodeMode);
    }

    // The comments on a line's bytes, in order, or null where it has none.
    private static string? LineComment(IReadOnlyDictionary<int, string> comments, int address, int size)
    {
        if (comments.Count == 0) { return null; }
        List<string> found = [];
        for (int index = 0; index < size; index++)
        {
            if (comments.TryGetValue(address + index, out string? comment)) { found.Add(comment); }
        }

        return found.Count == 0 ? null : string.Join(" ", found);
    }

    // Each comment on a line's bytes, as its address in the window and text, so one inside an instruction can be
    // edited; null where the line has none.
    private static JsonArray? LineComments(
        IReadOnlyDictionary<int, string> comments,
        int address,
        int size,
        long origin)
    {
        if (comments.Count == 0) { return null; }
        JsonArray? found = null;
        for (int index = 0; index < size; index++)
        {
            if (comments.TryGetValue(address + index, out string? comment))
            {
                found ??= [];
                found.Add((JsonNode)new JsonObject { ["address"] = address + index - origin, ["text"] = comment });
            }
        }

        return found;
    }

    // Whether an instruction would run over a later boundary, which must start a line of its own.
    private static bool RunsOver(int address, int size, Func<int, bool> boundary, int pcMask = -1)
    {
        int high = address & ~pcMask;
        for (int index = 1; index < size; index++)
        {
            if (boundary(high | ((address + index) & pcMask))) { return true; }
        }

        return false;
    }

    // Bytes as a .byte line.
    private static string DataText(IDebugMemory memory, int address, int size) =>
        ".byte " + string.Join(", ", Enumerable.Range(0, size).Select(index => $"${memory.Peek((uint)(address + index)):X2}"));

    // A direct-page register makes a one-byte memory operand an offset in its page, as the 6809's DP does; the page is
    // known for the CPU's own memory, from its registers at the stop, and -1 for another CPU's. Null for a CPU without.
    private int? DirectPage(InstructionSet set)
    {
        if (!set.Description.Registers.Any(register => register.Name == DirectPageRegister)) { return null; }
        bool own = ReferenceEquals(set.Description, Target.Processor.InstructionSet.Description);
        long? page = own ? Target.Processor.Registers.Value(Target.Processor.Frame, DirectPageRegister) : null;
        return page is { } value ? (int)(value & 0xFF) : -1;
    }

    // The ids of the breakpoints that could stop the listing's code at an address, as Hit decides without conditions or
    // hit counts: a bank's own, matched by name, as a card change makes the target's banks again while the bound sites
    // keep the old ones; a module's where it describes the listing's memory and still has a position there, so not over code written since; and the machine CPU's plain addresses in
    // code the machine's CPU runs, not a coprocessor's.
    private JsonArray? BreakpointsAt(DebugMemoryBank? bank, IDebugMemory memory, InstructionSet set, int address)
    {
        if (!_breakpoints.TryGetValue((uint)address, out List<BreakpointSite>? sites)) { return null; }
        bool machineCode = ReferenceEquals(set.Description, Target.Processor.InstructionSet.Description);
        bool Stops(BreakpointSite site) => site switch
        {
            { Bank: { } banked } => bank is not null && string.Equals(banked.Name, bank.Name, StringComparison.Ordinal),
            { Module: { } module } => DebugInfo.Active(module, memory, (uint)address)
                && module.Position(memory, (uint)address) is not null,
            _ => machineCode
        };

        JsonArray ids = [];
        foreach (int id in sites
            .Where(Stops)
            .Select(site => site.Breakpoint.Id)
            .Distinct())
        {
            ids.Add((JsonNode)id);
        }

        return ids.Count == 0 ? null : ids;
    }
}
