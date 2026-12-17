// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// The disassemble request, which VS Code's Disassembly view reads, and where instruction breakpoints are set.
internal sealed partial class DebugSession
{
    // The longest instruction of any 16-bit CPU the debugger runs: a 6809 page 2 or 3 instruction with an extended
    // indirect postbyte, such as CMPD [$1234].
    private const int LongestInstruction = 5;

    // The longest instruction of a CPU: a wider one's, such as the 68000's ten-byte MOVE.L #imm,abs.l, as long as an
    // instruction can be.
    private static int LongestOf(InstructionSet set) =>
        set.AddressBits > 16 ? DisassembledInstruction.MaximumSize : LongestInstruction;

    // The bytes a CPU's instructions are aligned to: the 68000's start on even addresses, as words.
    private static int AlignmentOf(InstructionSet set) => set.Name == M68000Isa.Name ? 2 : 1;

    private JsonObject Disassemble(JsonObject args)
    {
        string reference = Required(args, "memoryReference");
        long start = MemoryReference(reference, out DebugMemoryBank? bank) + (args.Int("offset") ?? 0);
        RequireLinearDebugSpace(bank);

        // A bank disassembles as if it were mapped, with the lines and labels of the modules whose code is there.
        IDebugMemory memory = bank is null ? Target : new BankMemory(bank);

        // A coprocessor's addresses keep its bank's name, such as z80:0x0100, so an instruction breakpoint set from one
        // is its CPU's; the machine CPU's banks are views of its own addresses, so theirs stay plain.
        string prefix = SpaceOf(bank);

        int skip = args.Int("instructionOffset") ?? 0;
        int count = (args.Int("instructionCount") ?? 0);
        bool symbols = args.Bool("resolveSymbols") ?? true;
        // A start past the top of the CPU's addresses, or a bank's 64K, is refused, and instructions the listing runs
        // into past it are shown as invalid rather than wrapped.
        long end = (long)AddressMask(bank) + 1;
        if (count is < 0 or > 0x10000 || start < 0 || start >= end)
        {
            throw new ArgumentOutOfRangeException(nameof(args));
        }

        List<JsonNode?> instructions = [];
        long address = start;
        if (skip < 0)
        {
            address = Before(memory, address, end, -skip, out int missing);
            for (int index = 0; index < missing && instructions.Count < count; index++)
            {
                instructions.Add(new JsonObject
                {
                    ["address"] = "0x0",
                    ["instruction"] = "",
                    ["presentationHint"] = "invalid"
                });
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
                instructions.Add(new JsonObject
                {
                    ["address"] = $"0x{address:X}",
                    ["instruction"] = "",
                    ["presentationHint"] = "invalid"
                });

                address++;
                continue;
            }

            (int size, string text) = Decode(memory, address, end);
            uint at = (uint)address;
            string bytes = string.Join(" ", Enumerable.Range(0, size).Select(index => $"{memory.Peek(at + (uint)index):X2}"));
            SourceLine? line = _debug.Position(memory, at)?.Chain[^1];
            instructions.Add(new JsonObject
            {
                ["address"] = $"{prefix}0x{HexIn(bank, at)}",
                ["instructionBytes"] = bytes,
                ["instruction"] = text,
                ["symbol"] = symbols ? Symbol(memory, at) : null,
                ["location"] = line is { } source ? new JsonObject
                {
                    ["name"] = Path.GetFileName(source.Path),
                    ["path"] = source.Path
                } : null,
                ["line"] = line?.Line
            });

            address += size;
        }

        return new JsonObject { ["instructions"] = instructions.ToJsonArray() };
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
        int alignment = AlignmentOf(set);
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

    // The instruction set of the code in a memory: a coprocessor bank's own, else the machine CPU's.
    private InstructionSet SetOf(IDebugMemory memory) =>
        memory is BankMemory { Bank.InstructionSet: { } own } ? own : Target.InstructionSet;

    // Decodes the instruction at an address, or a byte that does not start one, or a word on a CPU whose instructions
    // are words; it reads no further than the end.
    private (int Size, string Text) Decode(IDebugMemory memory, long address, long end)
    {
        InstructionSet set = SetOf(memory);
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        int available = (int)Math.Min(LongestOf(set), end - address);
        for (int index = 0; index < available; index++) { bytes[index] = memory.Peek((uint)(address + index)); }
        if (Disassembler.TryDecode(bytes[..available], (uint)address, set, out DisassembledInstruction instruction))
        {
            return (instruction.Size, instruction.ToString());
        }

        return AlignmentOf(set) == 2 && available >= 2
            ? (2, $".dbyt ${bytes[0]:X2}{bytes[1]:X2}")
            : (1, $".byte ${bytes[0]:X2}");
    }

    // The label at exactly an address, from the module that applies there.
    private string? Symbol(IDebugMemory memory, uint address)
    {
        foreach (IDebugModule module in _debug.Modules)
        {
            if (!DebugInfo.Active(module, memory, address) || module.Position(memory, address) is null) { continue; }
            return module.Label(address) is { } label && module.TryResolve(label, out long value) && value == address
                ? label
                : null;
        }

        return null;
    }
}
