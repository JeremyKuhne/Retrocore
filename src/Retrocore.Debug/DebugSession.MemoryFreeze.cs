// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// Retrocore Memory's frozen bytes: bytes held at a value while the machine runs.
internal sealed partial class DebugSession
{
    // The frozen bytes and the values they are held at, by bank name (null for memory as the CPU maps it), as the
    // Apple II builds its bank records again when a card changes. A byte of memory as the CPU maps it keeps the area
    // its write reached when frozen, such as the language card's bank 2, and is held only while writes reach it there,
    // so switching to bank 1 does not write the value into bank 1.
    private readonly Dictionary<(string? Bank, uint Address), (byte Value, Enum? Area)> _frozen = [];

    // The most frozen bytes checked as each instruction that writes ends; more, as a whole screen frozen is, are held
    // at each slice, as checking them all after every store would slow the machine many times over.
    private const int FreezesChecked = 256;

    // Whether the instruction running now has written anything, after which the frozen bytes are checked as it ends.
    private bool _freezeWritten;

    // Thaws every byte, as a new launch does.
    private void ThawAll()
    {
        _frozen.Clear();
        _freezeWritten = false;
    }

    // Notes whether the CPU's last bus cycle wrote, its own or, beside the SoftCard's Z80, the 6502's, and as an
    // instruction that wrote ends, puts back each frozen byte that no longer holds its value, while no more than
    // FreezesChecked are frozen. Checking the bytes
    // themselves, not the address written, catches a write through any address for the byte: the Apple III's moved
    // zero page, an X-byte, a SoftCard's translation, whatever it is now. An instruction that writes nothing changes no
    // frozen byte, so most instructions check none; a device's own writes go back at the next slice.
    private void FreezeCycle(IDebugProcessor cpu)
    {
        if (cpu.LastCycle.Operation is BusOperation.Write or BusOperation.IoWrite
            || cpu is IBusTakingProcessor { HostCycle.Operation: BusOperation.Write or BusOperation.IoWrite }
            || StepWrote(cpu))
        {
            _freezeWritten = true;
        }

        if (!_freezeWritten || !cpu.IsInstructionBoundary) { return; }
        _freezeWritten = false;
        ApplyFreezes();
    }

    // Whether a step that runs several bus cycles wrote in one.
    private static bool StepWrote(IDebugProcessor cpu)
    {
        foreach (ref readonly ProcessorCycle cycle in cpu.StepCycles)
        {
            if (cycle.Operation == BusOperation.Write) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Answers retro/memory/freeze: freezes bytes at values and thaws others, then lists the frozen bytes of the
    ///  reference's window.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>freeze</c> lists <c>{ offset, value }</c> and <c>thaw</c> offsets, from the reference; the answer's
    ///   <c>frozen</c> bytes are those in the reference's 64K window, at offsets in it. A frozen byte
    ///   is written at once, and again as each instruction that writes ends, wherever it no longer holds its value, so
    ///   the program never reads a value of its own there, however the write reached it: through another address for
    ///   the same byte, as the Apple III's zero page or a SoftCard's translation give. The bytes are also written at
    ///   the start of each slice the machine runs, for a device's own writes, and only then while more than 256 are
    ///   frozen, as checking that many after every store would slow the machine many times over. Only bytes a write can
    ///   reach now can be frozen.
    ///  </para>
    ///  <para>
    ///   A request is all or nothing: every byte is checked before any changes, and should a write still fail, the
    ///   bytes written and the freezes made are put back.
    ///  </para>
    /// </remarks>
    private JsonObject FreezeMemory(JsonObject args)
    {
        long start = MemoryReference(Required(args, "memoryReference"), out DebugMemoryBank? bank);
        long origin = CheckedAddress(start, bank) & ~(long)(ViewSize - 1);
        List<uint> thaws = [];
        foreach (JsonNode? offset in args["thaw"] as JsonArray ?? [])
        {
            thaws.Add(ByteAddress(start + (offset?.GetValue<long>() ?? throw new ArgumentException("A thawed byte needs an offset.")), bank));
        }

        List<(uint Address, byte Value)> freezes = [];
        foreach (JsonNode? item in args["freeze"] as JsonArray ?? [])
        {
            uint address = ByteAddress(start + (item.Long("offset") ?? throw new ArgumentException("A frozen byte needs an offset.")), bank);
            int value = item.Int("value") ?? throw new ArgumentException("A frozen byte needs a value.");
            if (value is < 0 or > 0xFF)
            {
                throw new ArgumentException($"A byte holds 0 to 255, not {value}, so {Reference(bank, address)} cannot be frozen at it.");
            }

            if (!Writable(bank, address))
            {
                throw new ArgumentException($"{Reference(bank, address)} is not RAM now, so it cannot be frozen.");
            }

            freezes.Add((address, (byte)value));
        }

        foreach (uint address in thaws)
        {
            _frozen.Remove((bank?.Name, address));
        }

        // A dictionary keeps the room its most entries took, and walking it walks that room, so after a large thaw
        // checking the few bytes left would cost what checking all of them did.
        if (thaws.Count != 0) { _frozen.TrimExcess(); }

        if (freezes.Count != 0)
        {
            Freeze(bank, freezes);
            ApplyFreezes();
            Invalidate();
            NotifyMemory();
        }

        // Watch expressions show which bytes are frozen.
        Notify("invalidated", new JsonObject { ["areas"] = new JsonArray("variables") });
        return new JsonObject
        {
            ["frozen"] = _frozen
                .Where(pair => string.Equals(pair.Key.Bank, bank?.Name, StringComparison.OrdinalIgnoreCase)
                    && pair.Key.Address >= origin
                    && pair.Key.Address < origin + ViewSize)
                .OrderBy(pair => pair.Key.Address)
                .Select(pair => (JsonNode?)new JsonObject
                {
                    ["address"] = pair.Key.Address - origin,
                    ["value"] = pair.Value.Value
                })
                .ToJsonArray()
        };
    }

    // Freezes bytes, writing each at once; should a write fail, the bytes written and the freezes made go back as
    // they were.
    private void Freeze(DebugMemoryBank? bank, List<(uint Address, byte Value)> freezes)
    {
        List<(uint Address, byte Old, (byte, Enum?)? Frozen)> done = [];
        foreach ((uint address, byte value) in freezes)
        {
            byte old = MemoryByte(bank, address) ?? 0;
            (byte, Enum?)? before = _frozen.TryGetValue((bank?.Name, address), out (byte, Enum?) held) ? held : null;
            if (!Write(bank, address, value))
            {
                foreach ((uint written, byte restore, (byte, Enum?)? frozen) in Enumerable.Reverse(done))
                {
                    Write(bank, written, restore);
                    if (frozen is { } kept) { _frozen[(bank?.Name, written)] = kept; }
                    else { _frozen.Remove((bank?.Name, written)); }
                }

                throw new ArgumentException($"{Reference(bank, address)} is not RAM now, so it cannot be frozen.");
            }

            _frozen[(bank?.Name, address)] = (value, bank is null ? Target.Processor.WriteArea(address) : null);
            done.Add((address, old, before));
        }
    }

    // An address within a bank, or the CPU's addresses.
    private uint ByteAddress(long address, DebugMemoryBank? bank) => address >= 0 && address <= AddressMask(bank)
        ? (uint)address
        : throw new ArgumentException(bank is null
            ? $"The bytes must be within the CPU's addresses, $0-${AddressMask(bank: null):X}."
            : $"The bytes must be within {bank.Label}'s ${HexIn(bank, 0)}-${HexIn(bank, AddressMask(bank))}.");

    // Whether a write can reach a byte now.
    private bool Writable(DebugMemoryBank? bank, uint address) => bank is null
        ? Target.Processor.CanPoke(address)
        : bank.Writable(address);

    // Writes a byte, reporting whether the write reached it.
    private bool Write(DebugMemoryBank? bank, uint address, byte value)
    {
        if (bank is not null) { return bank.PokeByte(address, value); }
        Target.Processor.Poke(address, value);
        return true;
    }

    // The bank a frozen byte's bank name names now; null for memory as the CPU maps it, or for a bank that is gone,
    // such as a slot's ROM after its card comes out.
    private DebugMemoryBank? FrozenBank(string? name, out bool gone)
    {
        gone = false;
        if (name is null) { return null; }
        IReadOnlyList<DebugMemoryBank> banks = Target.Banks;
        for (int index = 0; index < banks.Count; index++)
        {
            DebugMemoryBank candidate = banks[index];
            if (string.Equals(candidate.Name, name, StringComparison.OrdinalIgnoreCase))
            {
                return candidate;
            }
        }

        gone = true;
        return null;
    }

    // Whether a freeze holds now: a byte of the CPU's memory waits while another area is mapped where it was frozen.
    private bool Holds(Enum? area, uint address) => area is null || Equals(Target.Processor.WriteArea(address), area);

    // Writes the frozen bytes back where the program changed them; one whose memory is mapped away waits, and one
    // whose bank is gone is thawed.
    private void ApplyFreezes()
    {
        List<(string? Bank, uint Address)>? gone = null;
        foreach (((string? name, uint address), (byte value, Enum? area)) in _frozen)
        {
            DebugMemoryBank? bank = FrozenBank(name, out bool missing);
            if (missing)
            {
                (gone ??= []).Add((name, address));
                continue;
            }

            if (!Holds(area, address)) { continue; }
            if (MemoryByte(bank, address) == value || !Writable(bank, address)) { continue; }
            Write(bank, address, value);
        }

        if (gone is not null)
        {
            foreach ((string? Bank, uint Address) key in gone)
            {
                _frozen.Remove(key);
            }

            _frozen.TrimExcess();
        }
    }

    // Whether an expression reads a frozen byte, as [$4100], [aux:$0400], [$4100].w or [$4100].l do, so a watch
    // expression can say so. The address inside the brackets is read as the expression evaluator reads it, in the
    // frame's CPU, so [16] is $0010, and a word's or long's later bytes wrap as the evaluator's do: past the bank's or
    // the CPU's last address, $FFFF in one of 16 bits.
    private bool FrozenIn(string expression, int frameId)
    {
        if (_frozen.Count == 0 || MemoryExpression().Match(expression.Trim()) is not { Success: true } read)
        {
            return false;
        }

        try
        {
            IDebugProcessor processor = FrameProcessor(frameId);
            ExpressionEvaluator evaluator = new(
                Target,
                processor,
                _debug,
                read.Groups[1].Value,
                FrameRegisters(frameId),
                locals: () => LocalsOf(frameId));

            long address = evaluator.EvaluateReference(out DebugMemoryBank? bank, out bool cpu);
            uint mask = bank is null ? (cpu ? Target.Processor : processor).InstructionSet.AddressMask : AddressMask(bank);
            if (!cpu) { bank ??= ThreadBank(FrameIndex(frameId).Thread); }
            if (address < 0 || address > mask) { return false; }
            int length = ReadLength(read);
            for (int index = 0; index < length; index++)
            {
                uint at = (uint)(address + index) & mask;
                if (_frozen.TryGetValue((bank?.Name, at), out (byte Value, Enum? Area) frozen) && Holds(frozen.Area, at))
                {
                    return true;
                }
            }
        }
        catch (Exception exception) when (IsEvaluationError(exception))
        {
            // The expression evaluated already; an address it cannot resolve again is not frozen.
        }

        return false;
    }
}
