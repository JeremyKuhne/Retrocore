// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// retro/memory/find: Retrocore Memory's find by instruction, such as STA $C0??.
internal sealed partial class DebugSession
{
    /// <summary>
    ///  Answers retro/memory/find: the nearest instruction in a memory view's window whose text matches a pattern.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The <c>pattern</c> is an instruction as the listing shows it, such as <c>STA $C0??</c>, <c>JSR COUT</c> or
    ///   <c>LD A,(*)</c>: <c>?</c> stands for any one character and <c>*</c> for any run of them; case and the
    ///   spaces around commas do not matter. It matches an instruction's text with its operand as a number or as
    ///   its label. Every byte is tried as an instruction's start, from <c>from</c> forward, or back with
    ///   <c>backward</c>, wrapping around once.
    ///  </para>
    ///  <para>
    ///   The answer gives the match's <c>address</c>, <c>size</c> and <c>text</c>, or a null address where nothing
    ///   matches.
    ///  </para>
    /// </remarks>
    private JsonObject MemoryFind(JsonObject args)
    {
        long origin = ViewOrigin(args, out DebugMemoryBank? bank);
        InstructionPattern pattern = new(args.String("pattern") ?? "");
        int from = args.Int("from") ?? 0;
        bool backward = args.Bool("backward") ?? false;

        InstructionSet set = bank?.InstructionSet ?? Target.Processor.InstructionSet;
        IDebugMemory modules = bank is null ? Target.Processor : new BankMemory(bank);
        ListingMemory memory = new(modules, address => MemoryByte(bank, address), origin);
        (_, SortedDictionary<int, string> names) = LabelsAndNames(bank, memory);
        int? directPage = DirectPage(set);
        int longest = LongestOf(set);
        Span<byte> bytes = stackalloc byte[DisassembledInstruction.MaximumSize];
        for (int step = 0; step < ViewSize; step++)
        {
            int offset = ((backward ? from - step : from + step) % ViewSize + ViewSize) % ViewSize;
            int address = (int)origin + offset;
            int available = 0;
            while (available < longest && memory.Readable(address + available))
            {
                bytes[available] = memory.Peek((uint)(address + available));
                available++;
            }

            if (available == 0
                || !Disassembler.TryDecode(bytes[..available], (uint)address, set, out DisassembledInstruction instruction))
            {
                continue;
            }

            string text = instruction.ToString();
            string named = ListingOperands.Named(instruction, directPage, names);
            if (pattern.IsMatch(text) || pattern.IsMatch(named))
            {
                return new JsonObject { ["address"] = offset, ["size"] = instruction.Size, ["text"] = named };
            }
        }

        return new JsonObject { ["address"] = null };
    }
}
