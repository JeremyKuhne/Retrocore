// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M68030;
using Retrocore.Cpu.Tms9900;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// The disassemble request, which VS Code's Disassembly view reads, and where instruction breakpoints are set.
internal sealed partial class DebugSession
{
    // The longest instruction of any other 16-bit CPU the debugger runs: a 6809 page 2 or 3 instruction with an
    // extended indirect postbyte, such as CMPD [$1234].
    private const int LongestInstruction = 5;

    // The longest instruction of a wider CPU: the 68000's ten-byte MOVE.L #imm,abs.l.
    private const int LongestWideInstruction = 10;

    // The 68030's longest instruction: a MOVE whose two addresses each have a full extension word and two long
    // displacements.
    private const int Longest68030Instruction = 22;

    // The longest instruction of a CPU: a wider one's, the TMS 9900's six-byte MOV @a,@b, and GPL's thirteen-byte MOVE
    // with three indexed form V operands.
    private static int LongestOf(InstructionSet set) => set.Name switch
    {
        M68030Isa.Name => Longest68030Instruction,
        Tms9900Isa.Name => 6,
        GplIsa.Name => 13,
        _ => set.AddressBits > 16 ? LongestWideInstruction : LongestInstruction
    };

    // The bytes a CPU's instructions are aligned to: those of the 68000, the 68030 and the TMS 9900 start on even
    // addresses, as words.
    private static int AlignmentOf(InstructionSet set) =>
        set.Name is M68000Isa.Name or M68030Isa.Name or Tms9900Isa.Name ? 2 : 1;

    private JsonObject Disassemble(JsonObject args)
    {
        string reference = Required(args, "memoryReference");
        long start = MemoryReference(reference, out DebugMemoryBank? bank) + (args.Int("offset") ?? 0);
        InstructionSet set = bank?.InstructionSet ?? Target.Processor.InstructionSet;
        bool bankedProgram = IsBankedProgram(set, bank);
        if (!bankedProgram) { RequireLinearDebugSpace(bank); }
        int skip = args.Int("instructionOffset") ?? 0;
        int count = args.Int("instructionCount") ?? 0;
        bool symbols = args.Bool("resolveSymbols") ?? true;
        long end = (long)AddressMask(bank) + 1;
        if (count is < 0 or > 0x10000 || start < 0 || start >= end)
        {
            throw new ArgumentOutOfRangeException(nameof(args));
        }

        if (bankedProgram) { return DisassembleBankedProgram(set, (uint)start, skip, count, symbols); }

        // A bank disassembles as if it were mapped, with the lines and labels of the modules whose code is there.
        IDebugMemory memory = bank is null ? Target.Processor : new BankMemory(bank);
        List<JsonNode?> instructions = [];
        long address = start;
        if (skip < 0)
        {
            address = Before(memory, address, end, -skip, out int missing);
            for (int index = 0; index < missing && instructions.Count < count; index++)
            {
                instructions.Add(UnavailableInstruction());
            }
        }
        else
        {
            for (int index = 0; index < skip && address < end; index++)
            {
                address += Decode(memory, address, end).Size;
            }
        }

        while (instructions.Count < count)
        {
            if (address >= end)
            {
                instructions.Add(UnavailableInstruction($"0x{address:X}"));

                address++;
                continue;
            }

            (int size, string text) = Decode(memory, address, end);
            uint at = (uint)address;
            string bytes = string.Join(" ", Enumerable.Range(0, size).Select(index => $"{memory.Peek(at + (uint)index):X2}"));
            instructions.Add(DisassemblyRow(memory, bank, at, text, bytes, symbols));
            address += size;
        }

        return new JsonObject { ["instructions"] = instructions.ToJsonArray() };
    }

    private static bool IsBankedProgram(InstructionSet set, DebugMemoryBank? bank) =>
        bank is null && set.Name == "W65C816" && set.PcWrapBits < set.AddressBits;

    private JsonObject DisassembleBankedProgram(InstructionSet set, uint start, int skip, int count, bool symbols)
    {
        IDebugProcessor cpu = Target.Processor;
        IDebugMemory sourceMemory = _debug.Modules.Count == 0 ? cpu : new DisassemblyMemory(cpu);
        uint pcMask = uint.MaxValue >> (32 - set.PcWrapBits);
        uint end = (start | pcMask) + 1;
        uint? stoppedPc = !IsRunning && cpu.IsInstructionBoundary ? cpu.ProgramCounter : null;
        IDebugCallNotes? calls = cpu as IDebugCallNotes;
        BankedDecodeState state = default;
        List<JsonNode?> instructions = [];

        // Without mode and known instruction starts there is no reliable way to walk backward from this address.
        for (long missing = -(long)skip; missing > 0 && instructions.Count < count; missing--)
        {
            instructions.Add(UnavailableInstruction());
        }

        for (uint at = start; at < end && instructions.Count < count;)
        {
            if (at == stoppedPc) { state.Start(ReadDecodeState(cpu)); }
            if (!TryDecodeBanked(cpu, set, at, pcMask, state.Widths, out DisassembledInstruction instruction))
            {
                if (skip <= 0)
                {
                    instructions.Add(UnavailableInstruction($"0x{Hex(at)}", "Unknown instruction width."));
                }

                break;
            }

            if (Shows())
            {
                string? note = calls?.CallNote(at, state.Index, stopped: at == stoppedPc);
                string bytes = string.Join(" ", Enumerable.Range(0, instruction.Size).Select(i => $"{instruction.GetByte(i):X2}"));
                AddRow(at, note is null ? instruction.ToString() : $"{instruction} ; {note}", bytes);
            }

            IReadOnlyList<int> parameters = calls?.CallParameters(at) ?? [];
            state.Pass(instruction);

            // Operand fetch can wrap, but the ordered listing of instruction starts ends at the bank seam.
            at += (uint)instruction.Size;
            foreach (int size in parameters)
            {
                if (at < end && Shows()) { AddParameter(at, size); }
                at += (uint)size;
            }
        }

        while (instructions.Count < count) { instructions.Add(UnavailableInstruction()); }
        return new JsonObject { ["instructions"] = instructions.ToJsonArray() };

        // Whether the next row is one to show, rather than one to skip or past the last.
        bool Shows() => skip-- <= 0 && instructions.Count < count;

        void AddRow(uint at, string text, string bytes) =>
            instructions.Add(DisassemblyRow(sourceMemory, bank: null, at, text, bytes, symbols, bankedProgram: true));

        void AddParameter(uint at, int size)
        {
            byte[] bytes = new byte[size];
            for (int index = 0; index < size; index++)
            {
                bytes[index] = cpu.Peek((at & ~pcMask) | ((at + (uint)index) & pcMask));
            }

            AddRow(
                at,
                $"{(size == 2 ? ".word" : ".dword")} ${Convert.ToHexString([.. bytes.Reverse()])}",
                string.Join(" ", bytes.Select(value => $"{value:X2}")));
        }
    }

    private static IsaDecodeState ReadDecodeState(IDebugProcessor cpu)
    {
        DebugFrame frame = cpu.Frame;
        DebugRegisters registers = cpu.Registers;
        return new(
            Bit(registers.Value(frame, "E")),
            Bit(registers.Kept(frame, "accumulator-width")),
            Bit(registers.Kept(frame, "index-width")));

        static bool? Bit(long? value) => value is long bit ? bit != 0 : null;
    }

    private static bool TryDecodeBanked(
        IDebugMemory memory,
        InstructionSet set,
        uint address,
        uint pcMask,
        IsaDecodeState state,
        out DisassembledInstruction instruction)
    {
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        bytes[0] = memory.Peek(address);
        if (!set.TryDecode(bytes[..1], state, out _, out int size))
        {
            instruction = default;
            return false;
        }

        uint bank = address & ~pcMask;
        for (int i = 1; i < size; i++) { bytes[i] = memory.Peek(bank | ((address + (uint)i) & pcMask)); }
        return Disassembler.TryDecode(bytes[..size], address, set, state, out instruction);
    }

    private static JsonObject UnavailableInstruction(string address = "0x0", string text = "") => new()
    {
        ["address"] = address,
        ["instruction"] = text,
        ["presentationHint"] = "invalid"
    };

    private JsonObject DisassemblyRow(
        IDebugMemory memory, DebugMemoryBank? bank, uint address, string text, string bytes, bool symbols, bool bankedProgram = false)
    {
        (SourceLine? line, string? symbol) = bankedProgram
            ? BankedAnnotation(memory, address, symbols)
            : (_debug.Position(memory, address)?.Chain[^1], symbols ? Symbol(memory, address) : null);

        if (_isVSCode && symbols && !bankedProgram)
        {
            text = $"{(symbol is null ? "" : $"{symbol}:"),-ShownLabelWidth} {Named(memory, address, text),-ShownTextWidth} {bytes}";
            bytes = "";
        }

        return new JsonObject
        {
            ["address"] = $"{SpaceOf(bank)}0x{HexIn(bank, address)}",
            ["instructionBytes"] = bytes,
            ["instruction"] = text,
            ["symbol"] = symbol,
            ["location"] = line is { } source ? new JsonObject
            {
                ["name"] = Path.GetFileName(source.Path),
                ["path"] = source.Path
            } : null,
            ["line"] = line?.Line
        };
    }

    // VS Code's Disassembly view shows no symbols, and pads the bytes before an instruction to thirty columns, so for it
    // the label and the bytes are part of the text, in these widths, with the bytes last.
    private const int ShownLabelWidth = 22;
    private const int ShownTextWidth = 26;

    // An instruction's text with the name of the place it jumps to, calls or branches to, where that has one.
    private string Named(IDebugMemory memory, uint address, string text)
    {
        if (OwnDisassembly(memory) is not null) { return text; }
        InstructionSet set = SetOf(memory);
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        int length = (int)Math.Min(LongestOf(set), bytes.Length);
        for (int index = 0; index < length; index++) { bytes[index] = memory.Peek(address + (uint)index); }
        if (!Disassembler.TryDecode(bytes[..length], address, set, out DisassembledInstruction instruction)
            || instruction.DirectTarget is not { } target
            || Symbol(memory, target) is not { } name)
        {
            return text;
        }

        return text.Replace($"${target:X4}", name, StringComparison.Ordinal);
    }

    private (SourceLine? Line, string? Symbol) BankedAnnotation(IDebugMemory memory, uint address, bool symbols)
    {
        // A listing may visit any bank once. Do not retain a dense coverage page for each visited bank.
        foreach (IDebugModule module in _debug.Modules)
        {
            if (module.Covers(address)
                && DebugInfo.Active(module, memory, address)
                && module.Position(memory, address) is { } position)
            {
                return (position.Chain[^1], symbols ? ExactSymbol(module, address) : null);
            }
        }

        return default;
    }

    /// <summary>
    ///  Finds where to start disassembling so a given number of instructions end at an address: the earliest
    ///  start, within reach, whose instructions land exactly on it.
    /// </summary>
    /// <param name="memory">The memory to decode: the CPU's, or a bank's.</param>
    /// <param name="address">The address the instructions end at.</param>
    /// <param name="end">The address past the memory's last.</param>
    /// <param name="count">The instructions wanted before it.</param>
    /// <param name="missing">How many fewer than that there are, such as near $0000.</param>
    /// <returns>The address of the first instruction.</returns>
    private long Before(IDebugMemory memory, long address, long end, int count, out int missing)
    {
        InstructionSet set = SetOf(memory);
        int alignment = OwnDisassembly(memory)?.InstructionAlignment ?? AlignmentOf(set);
        long earliest = Math.Max(0, address - count * LongestOf(set));
        for (long from = earliest + ((address - earliest) % alignment); from < address; from += alignment)
        {
            List<long> starts = [];
            long at = from;
            while (at < address)
            {
                starts.Add(at);
                at += Decode(memory, at, end).Size;
            }

            if (at != address) { continue; }
            missing = Math.Max(0, count - starts.Count);
            return starts[Math.Max(0, starts.Count - count)];
        }

        missing = count;
        return address;
    }

    // The processor's own disassembly, for the memory of a processor that writes its instructions itself.
    private IDebugDisassembly? OwnDisassembly(IDebugMemory memory) =>
        memory is BankMemory view ? view.Bank.Disassembly : Target.Processor as IDebugDisassembly;

    // The instruction set of the code in a memory: a coprocessor bank's own, else the machine CPU's.
    private InstructionSet SetOf(IDebugMemory memory) =>
        memory is BankMemory { Bank.InstructionSet: { } own } ? own : Target.Processor.InstructionSet;

    // Decodes the instruction at an address, or a byte that does not start one, or a word on a CPU whose instructions
    // are words; it reads no further than the end.
    private (int Size, string Text) Decode(IDebugMemory memory, long address, long end)
    {
        if (OwnDisassembly(memory) is { } own)
        {
            return own.Disassemble((uint)address, (int)Math.Min(int.MaxValue, end - address));
        }

        InstructionSet set = SetOf(memory);
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        int available = (int)Math.Min(LongestOf(set), end - address);
        for (int index = 0; index < available; index++) { bytes[index] = memory.Peek((uint)(address + index)); }
        if (Disassembler.TryDecode(bytes[..available], (uint)address, set, out DisassembledInstruction instruction))
        {
            string? named = memory is BankMemory
                ? null
                : Target.Processor.SystemCallAt((uint)address, memory.Peek);

            return (instruction.Size, named is null ? instruction.ToString() : $"{instruction} ; {named}");
        }

        if (AlignmentOf(set) != 2 || available < 2) { return (1, $".byte ${bytes[0]:X2}"); }

        // A word the CPU has no instruction for may be a call of its machine's system.
        ushort word = (ushort)((bytes[0] << 8) | bytes[1]);
        string? call = set.Name == Target.Processor.InstructionSet.Name ? Target.Processor.SystemCallWord(word) : null;
        return (2, call ?? $".dbyt ${word:X4}");
    }

    // The label at exactly an address, from the module that applies there.
    private string? Symbol(IDebugMemory memory, uint address)
    {
        foreach (IDebugModule module in _debug.Modules)
        {
            if (!DebugInfo.Active(module, memory, address)
                || !(module.Covers(address) && module.LabelApplies(memory, address)))
            {
                continue;
            }

            return ExactSymbol(module, address);
        }

        return null;
    }

    private static string? ExactSymbol(IDebugModule module, uint address) =>
        module.Label(address) is { } label && module.TryResolve(label, out long value) && value == address ? label : null;
}
