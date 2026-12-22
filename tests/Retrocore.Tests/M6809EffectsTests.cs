// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Debug.Language;
using Retrocore.Isa;
using Observed = (uint Registers, byte Flags, uint ReadRegisters, byte ReadFlags);
using Outcome = (
    Retrocore.Cpu.M6809.M6809Registers Registers,
    System.Collections.Generic.List<(ushort Address, byte Value, Retrocore.Cpu.BusOperation Operation)> Accesses,
    Retrocore.Cpu.StepStop Stop);

namespace Retrocore.Tests;

/// <summary>
///  The MC6809 and HD6309 descriptions' <c>effects</c> lines, with the registers their postbytes name, checked
///  against execution, as <see cref="InstructionEffectsTests"/> checks the 6502 family's.
/// </summary>
[TestClass]
public class M6809EffectsTests
{
    // More cases than the 6502's and the Z80's: a 16-bit compare's low byte matters about once in 128, and a
    // postbyte's registers vary from case to case.
    private const int CasesPerEncoding = 1024;

    // Cycles past the longest instruction the test runs, a block transfer of $1FF bytes (W of $1xx with any
    // F) at 3 a byte.
    private const int LongestTransfer = 4096;

    // The registers a test can set and read one at a time: those without parts, but CC, whose bits are the flags,
    // and PC, which the flow lines describe. Set for the CPU under test, with its description.
    private (string Name, uint Mask, int Bits)[] _leaves = [];
    private IsaDescription _description = M6809Isa.Description;

    /// <summary>
    ///  Every MC6809 encoding has effects; those with a register list, pair or indexed postbyte depend on it, and
    ///  the codec fills them in.
    /// </summary>
    [TestMethod]
    public void EveryM6809EncodingHasEffects()
    {
        InstructionSet set = M6809Isa.InstructionSet;
        IsaDescription description = set.Description;
        set.HasEffects.Should().BeTrue();
        for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
        {
            set.Effects(encoding).IsKnown.Should().BeTrue(set.MnemonicName(set.GetEncoding(encoding).Mnemonic));
        }

        uint a = description.RegisterMask("A"), b = description.RegisterMask("B"), x = description.RegisterMask("X");
        uint s = description.RegisterMask("S"), u = description.RegisterMask("U"), pc = description.RegisterMask("PC");
        description.RegisterMask("D").Should().Be(a | b);

        // An unprefixed store immediate takes its flags from the instruction before it, which the core cannot know.
        int stores = 0;
        for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
        {
            IsaEncoding store = set.GetEncoding(encoding);
            string name = set.MnemonicName(store.Mnemonic);
            if (!name.StartsWith("XST", StringComparison.Ordinal) || store.OpcodeLength != 1) { continue; }
            set.Effects(encoding).FlagsHidden.Should().Be(0x0E, $"{name}'s N, Z and V");
            stores++;
        }

        stores.Should().Be(4, "XSTA, XSTB, XSTX and XSTU; XSTY and XSTS are prefixed, which sets N and clears Z and V");
        foreach (byte opcode in (byte[])[0x8F, 0xCF])
        {
            set.TryDecode([0x10, opcode, 0x12, 0x34], out int prefixedStore).Should().BeTrue();
            InstructionEffects prefixed = set.Effects(prefixedStore);
            (prefixed.FlagsHidden, prefixed.FlagsSet, prefixed.FlagsCleared).Should().Be(((byte)0, (byte)0x08, (byte)0x06), $"$10 ${opcode:X2}");
        }

        // PULS A,X,PC: pulls five bytes into A, X and PC through S.
        InstructionEffects puls = Effects(set, [0x35, 0x92]);
        puls.DependsOnPostbyte.Should().BeTrue();
        puls.RegistersWritten.Should().Be(a | x | pc | s);
        puls.Pulled.Should().Be(5);
        Effects(set, [0x35]).Pulled.Should().Be(0, "without the postbyte the list is unknown");

        // PSHU CC,S: reads every flag and S, through U.
        InstructionEffects pshu = Effects(set, [0x36, 0x41]);
        pshu.FlagsRead.Should().Be(0xFF);
        pshu.RegistersRead.Should().Be(description.RegisterMask("CC") | s | u);
        (1u << pshu.StackRegister).Should().Be(u);
        pshu.Pushed.Should().Be(3);

        // TFR A,CC writes every flag; EXG D,X reads and writes both.
        Effects(set, [0x1F, 0x8A]).FlagsWritten.Should().Be(0xFF);
        Effects(set, [0x1E, 0x01]).RegistersWritten.Should().Be(a | b | x);

        // LDA ,X+ reads and writes X; LDA B,Y reads B and Y; LDA [$1234] reads no register.
        InstructionEffects postIncrement = Effects(set, [0xA6, 0x80]);
        postIncrement.RegistersRead.Should().Be(x);
        postIncrement.RegistersWritten.Should().Be(a | x);
        Effects(set, [0xA6, 0xA5]).RegistersRead.Should().Be(b | description.RegisterMask("Y"));
        Effects(set, [0xA6, 0x9F, 0x12, 0x34]).RegistersRead.Should().Be(0);

        // LDA <$12 reads DP.
        Effects(set, [0x96, 0x12]).RegistersRead.Should().Be(description.RegisterMask("DP"));
    }

    /// <summary>
    ///  Postbyte expansion cannot claim known effects while dropping an explicit register alias.
    /// </summary>
    /// <param name="parts">Whether the alias has a whole effect-register bit.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PostbyteEffectsCannotDropAnExplicitAlias(bool parts)
    {
        string part = parts ? "parts W=A,High" : "";
        string text = $$"""
            [isa]
            endian big
            registers W:16 B:8 CC:8
            flags CC Z=2
            register-alias A W 0 8
            {{part}}
            effects TFR reads $1 writes $2 copies $2=$1
            [forms]
            Pair "{}" fields=pair exclusive
            [Cpu]
            1F TFR Pair
            """;

        IsaDescription Parse() => IsaParser.Parse(text, _ => M6809PostbyteCodec.Instance);
        if (!parts)
        {
            Action parse = () => Parse();
            parse.Should().Throw<FormatException>().WithMessage("*postbyte*alias 'A'*whole effect-register parts*");
        }
        else
        {
            InstructionSet set = Parse().InstructionSets["Cpu"];
            InstructionEffects move = Effects(set, [0x1F, 0x89]);
            move.RegistersRead.Should().Be(set.Description.RegisterMask("A")).And.NotBe(0);
            move.RegistersWritten.Should().Be(set.Description.RegisterMask("B"));
            move.CopyCount.Should().Be(1);
        }
    }

    /// <summary>
    ///  Both named effects and codec-expanded effects need the flags register to be a leaf.
    /// </summary>
    /// <param name="split">Whether the flags register itself is partitioned.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void StatusRegisterEffectsRequireALeaf(bool split)
    {
        string layout = split ? "parts CC=Low,High" : "parts Pack=A,CC";
        string flags = split ? "Low" : "CC";
        string text = $$"""
            [isa]
            registers Pack:16 A:8 S:16 CC:8
            flags CC Z=2 N=3
            stack S
            register-alias Low CC 0 4
            register-alias High CC 4 4
            {{layout}}
            effects LOAD writes {{flags}}
            effects PULS reads S writes S $1 pull $1
            [forms]
            Implied ""
            List "{}" fields=sysmask
            [Cpu]
            EA LOAD Implied
            35 PULS List
            """;

        IsaDescription Parse() => IsaParser.Parse(text, _ => M6809PostbyteCodec.Instance);
        if (split)
        {
            Action parse = () => Parse();
            parse.Should().Throw<FormatException>().WithMessage("*flags register 'CC' cannot be split*");
        }
        else
        {
            InstructionSet set = Parse().InstructionSets["Cpu"];
            Effects(set, [0xEA]).FlagsWritten.Should().Be(0x0C);
            Effects(set, [0x35, 0x01]).FlagsWritten.Should().Be(0x0C);
        }
    }

    /// <summary>
    ///  Only legal postbytes contribute possible flag outcomes to instruction documentation.
    /// </summary>
    /// <param name="omitValid">Whether a valid postbyte lacks its effect metadata.</param>
    /// <param name="flags">The expected flag summary.</param>
    [TestMethod]
    [DataRow(false, "Z")]
    [DataRow(true, "Z or unknown, by operands")]
    public void FlagSummaryDistinguishesInvalidAndUnknownPostbytes(bool omitValid, string flags)
    {
        InstructionSet set = IsaParser.Parse(
            """
            [isa]
            registers A:8 X:16 S:16 CC:8
            flags CC Z=2 N=3
            flag Z zero "Zero."
            flag N negative "Negative."
            effects LDA writes A zero
            [forms]
            Indexed "{}" fields=indexed memory indexed
            [Cpu]
            A6 LDA Indexed
            """,
            _ => new SparseM6809EffectsCodec(otherEffects: true, omitted: omitValid ? (byte)0xE0 : null)).InstructionSets["Cpu"];

        var brief = InstructionDocs.Brief("LDA", set) ?? throw new AssertFailedException("Expected instruction documentation.");
        brief.Flags.Should().Be(flags);
    }

    /// <summary>
    ///  Runs every encoding of a CPU, with random valid postbytes, from random states on the core, which the
    ///  functional, cycle and interrupt programs and the undocumented-behaviour tests check, and checks the data
    ///  both ways, as the 6502 family's test does: what is not written keeps its value, constants take theirs,
    ///  the stack moves by what is pushed and pulled; a register or flag not read changes nothing else, on the bus
    ///  or in the result; and each one read or written makes a difference in some case. The data is checked against
    ///  the union of an encoding's postbytes' effects, so a register claimed for some postbytes and used by others
    ///  is not caught. The HD6309 runs in both its modes; a division by zero, which traps, is left out, as the
    ///  effects leave it out, and block transfers are short.
    /// </summary>
    /// <param name="variant">The CPU.</param>
    [TestMethod]
    [DataRow(M6809Variant.MC6809)]
    [DataRow(M6809Variant.HD6309)]
    public void M6809EffectsMatchExecution(M6809Variant variant)
    {
        bool hd6309 = variant == M6809Variant.HD6309;
        InstructionSet set = hd6309 ? HD6309Isa.InstructionSet : M6809Isa.InstructionSet;
        _description = set.Description;
        _leaves = Leaves(_description);
        RecordingBus<ushort, byte> bus = new();
        M6809Processor<RecordingBus<ushort, byte>> cpu = new(bus, variant);
        M6809Snapshot baseline = cpu.CaptureState();
        Random random = new(6809);
        byte[] template = new byte[0x10000];
        byte[] bytes = new byte[8];
        List<string> failures = [];
        for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
        {
            IsaEncoding value = set.GetEncoding(encoding);
            OperandForm form = set.GetForm(value.Form);
            string mnemonic = set.MnemonicName(value.Mnemonic);
            string label = $"{mnemonic} {form.Name} ({Hex(value)})";
            int postbyteOffset = value.OpcodeLength + form.AddressField;
            random.NextBytes(template);
            template.CopyTo(bus.Memory, 0);
            Observed observed = default;
            InstructionEffects union = default;
            int before = failures.Count;

            // The HD6309's compares and register operations have more cases, for a low byte or one register of its
            // fifteen to matter.
            bool rare = hd6309 && mnemonic.StartsWith("CMP", StringComparison.Ordinal);
            int cases = CasesPerEncoding * (form.Name == "Operands" || rare ? 8 : 1);
            for (int index = 0; index < cases && failures.Count == before; index++)
            {
                int size = Encode(set, encoding, random, bytes);
                InstructionEffects effects = set.Effects(encoding, bytes[postbyteOffset]);
                union = Union(union, effects);
                M6809Registers start = RandomState(random, hd6309);
                if (hd6309)
                {
                    // The zeros of W and D and the carries between W's bytes, which random values seldom show: the
                    // postbytes of ,W++ and ,--W are $CF, $D0, $EF and $F0.
                    if (index % 32 == 2) { start.W = 0; }
                    else if (index % 32 == 3) { start.D = 0; }
                    if (form.HasPostbyte && bytes[postbyteOffset] is 0xCF or 0xD0) { start.F = 0xFF; }
                    else if (form.HasPostbyte && bytes[postbyteOffset] is 0xEF or 0xF0) { start.F = 0; }
                    if (mnemonic == "TFM") { start.W = (ushort)(random.Next(8) + (index % 32 == 5 ? 0x100 : 0)); }
                }


                // Every eighth case, A is the immediate operand's high byte, where a 16-bit compare's low byte counts.
                if (index % 8 == 1 && size > value.OpcodeLength) { start.A = bytes[value.OpcodeLength]; }
                for (int offset = 0; offset < size; offset++)
                {
                    ushort address = (ushort)(start.PC + offset);
                    template[address] = bytes[offset];
                    bus.Memory[address] = bytes[offset];
                }

                Outcome outcome = Run(cpu, bus, baseline, template, start);

                // A division writes nothing unless it traps.
                if (mnemonic.StartsWith("DIV", StringComparison.Ordinal)
                    && outcome.Accesses.Exists(access => access.Operation == BusOperation.Write))
                {
                    continue;
                }

                string name = $"{label} {Convert.ToHexString(bytes, 0, size)} case {index}";
                byte postbyte = bytes[postbyteOffset];
                bool indexed = form.HasPostbyte && form.Field(form.AddressField) == OperandFieldKind.IndexedPostbyte;
                bool autoStack = indexed && (postbyte & 0xE0) == 0xE0 && (postbyte & 0x0F) <= 3;
                CheckOutcome(effects, start, outcome, autoStack, hd6309, name, failures, ref observed);
                Perturb(cpu, bus, baseline, template, effects, start, outcome, random, name, failures, ref observed);
            }

            CheckObserved(union, observed, label, failures);
        }

        string.Join(Environment.NewLine, failures).Should().BeEmpty();
    }

    // What the data says, checked against one execution from a start state.
    private void CheckOutcome(
        InstructionEffects effects,
        M6809Registers start,
        Outcome outcome,
        bool autoStack,
        bool hd6309,
        string label,
        List<string> failures,
        ref Observed observed)
    {
        M6809Registers end = outcome.Registers;
        for (int index = 0; index < effects.CopyCount; index++)
        {
            // A copy leaves its destination with the source's value from before the instruction.
            effects.GetCopy(index, out int destination, out int source);
            string to = _description.EffectRegisters[destination];
            string from = _description.EffectRegisters[source];
            if (to is not ("PC" or "CC") && from is not ("PC" or "CC") && Get(end, to) != Get(start, from))
            {
                failures.Add($"{label}: {to} is ${Get(end, to):X2}, not {from}'s ${Get(start, from):X2}.");
            }
        }

        foreach ((string name, uint mask, _) in _leaves)
        {
            int before = Get(start, name);
            int after = Get(end, name);
            if (before == after) { continue; }
            observed.Registers |= mask;
            if (!effects.ChangesAny(mask))
            {
                failures.Add($"{label}: {name} changed from ${before:X2} to ${after:X2} but is not written.");
            }
        }

        byte changed = (byte)(start.CC ^ end.CC);
        observed.Flags |= changed;
        byte unwritten = (byte)~(effects.FlagsWritten | effects.FlagsMayWrite);
        if ((changed & unwritten) != 0)
        {
            failures.Add($"{label}: CC changed from ${start.CC:X2} to ${end.CC:X2}, outside the written ${effects.FlagsWritten:X2}.");
        }

        if ((end.CC & effects.FlagsSet) != effects.FlagsSet || (end.CC & effects.FlagsCleared) != 0)
        {
            failures.Add($"{label}: CC ${end.CC:X2} misses the set ${effects.FlagsSet:X2} or cleared ${effects.FlagsCleared:X2}.");
        }

        // An indexed operand that auto-increments or auto-decrements the stack pointer, as JSR [,S++], moves it too.
        bool moves = (effects.Pushed | effects.Pulled | effects.MayPush | effects.MayPull) != 0;
        if (moves && outcome.Stop == StepStop.InstructionRetired && !autoStack)
        {
            string stack = _description.EffectRegisters[effects.StackRegister];
            int from = Get(start, stack);
            int to = Get(end, stack);
            ushort always = (ushort)(from - effects.Pushed + effects.Pulled);
            ushort taken = (ushort)(always - effects.MayPush + effects.MayPull);

            // Emulation mode's RTI leaves out the two bytes, E and F, that native mode's pulls.
            if (hd6309 && effects.MayPull > 2 && (start.MD & 1) == 0) { taken -= 2; }
            if (to != always && to != taken)
            {
                failures.Add($"{label}: {stack} went from ${from:X4} to ${to:X4}; expected ${always:X4} or ${taken:X4}.");
            }
        }
    }

    // Changes each register and flag in turn: one not read must change nothing but itself.
    private void Perturb(
        M6809Processor<RecordingBus<ushort, byte>> cpu,
        RecordingBus<ushort, byte> bus,
        M6809Snapshot baseline,
        byte[] template,
        InstructionEffects effects,
        M6809Registers start,
        Outcome outcome,
        Random random,
        string label,
        List<string> failures,
        ref Observed observed)
    {
        foreach ((string name, uint mask, int bits) in _leaves)
        {
            // A block transfer's length, W, stays short: E is its high byte.
            int change = name == "E" && label.StartsWith("TFM", StringComparison.Ordinal) ? 1 : random.Next(1, 1 << bits);
            M6809Registers changed = Set(start, name, Get(start, name) ^ change);
            Outcome other = Run(cpu, bus, baseline, template, changed);
            M6809Registers expected = outcome.Registers;
            uint skip = 0;
            if ((effects.RegistersMayWrite & mask) != 0) { skip |= mask; }
            else if ((effects.RegistersWritten & mask) == 0) { expected = Set(expected, name, Get(changed, name)); }
            bool differs = !Same(expected, other.Registers, skip, 0, outcome, other);
            if (differs) { observed.ReadRegisters |= mask; }
            if (differs && !effects.ReadsAny(mask))
            {
                failures.Add($"{label}: changing {name}, which is not read, changed the result.");
            }
        }

        for (int bit = 0; bit < 8; bit++)
        {
            byte flag = (byte)(1 << bit);
            M6809Registers changed = start;
            changed.CC ^= flag;
            Outcome other = Run(cpu, bus, baseline, template, changed);
            M6809Registers expected = outcome.Registers;
            byte skip = (byte)(effects.FlagsMayWrite & flag);
            if (((effects.FlagsWritten | effects.FlagsMayWrite) & flag) == 0) { expected.CC ^= flag; }
            bool differs = !Same(expected, other.Registers, 0, skip, outcome, other);
            if (differs) { observed.ReadFlags |= flag; }
            if (differs && (effects.FlagsRead & flag) == 0)
            {
                failures.Add($"{label}: changing flag bit {bit}, which is not read, changed the result.");
            }
        }
    }

    // Each register and flag the data says, in some case, is read or written made a difference in some case.
    private void CheckObserved(InstructionEffects effects, Observed observed, string label, List<string> failures)
    {
        foreach ((string name, uint mask, _) in _leaves)
        {
            if (effects.ReadsAny(mask) && (observed.ReadRegisters & mask) == 0)
            {
                failures.Add($"{label}: {name} is read, but changing it never made a difference.");
            }

            if (effects.ChangesAny(mask) && (observed.Registers & mask) == 0)
            {
                failures.Add($"{label}: {name} is written, but never changed.");
            }
        }

        byte flagsRead = (byte)(effects.FlagsRead & ~observed.ReadFlags);
        byte flagsWritten = (byte)((effects.FlagsWritten | effects.FlagsMayWrite) & ~observed.Flags);
        if (flagsRead != 0)
        {
            failures.Add($"{label}: flags ${flagsRead:X2} are read, but changing them never made a difference.");
        }

        if (flagsWritten != 0)
        {
            failures.Add($"{label}: flags ${flagsWritten:X2} are written, but never changed.");
        }
    }

    // What the cases of one encoding claimed between them, as their postbytes vary.
    private static InstructionEffects Union(InstructionEffects first, InstructionEffects second) => second with
    {
        RegistersRead = first.RegistersRead | second.RegistersRead,
        RegistersWritten = first.RegistersWritten | second.RegistersWritten,
        RegistersMayWrite = first.RegistersMayWrite | second.RegistersMayWrite,
        FlagsRead = (byte)(first.FlagsRead | second.FlagsRead),
        FlagsWritten = (byte)(first.FlagsWritten | second.FlagsWritten),
        FlagsMayWrite = (byte)(first.FlagsMayWrite | second.FlagsMayWrite)
    };

    private bool Same(M6809Registers expected, M6809Registers actual, uint skipRegisters, byte skipFlags, Outcome first, Outcome second)
    {
        foreach ((string name, uint mask, _) in _leaves)
        {
            if ((skipRegisters & mask) == 0 && Get(expected, name) != Get(actual, name)) { return false; }
        }

        if (((expected.CC ^ actual.CC) & ~skipFlags) != 0
            || expected.PC != actual.PC
            || first.Stop != second.Stop
            || first.Accesses.Count != second.Accesses.Count)
        {
            return false;
        }

        for (int index = 0; index < first.Accesses.Count; index++)
        {
            if (first.Accesses[index] != second.Accesses[index]) { return false; }
        }

        return true;
    }

    private static Outcome Run(
        M6809Processor<RecordingBus<ushort, byte>> cpu,
        RecordingBus<ushort, byte> bus,
        M6809Snapshot baseline,
        byte[] template,
        M6809Registers start)
    {
        cpu.RestoreState(baseline);
        bus.Accesses.Clear();
        cpu.Registers = start;
        ProcessorExecutionResult result = cpu.StepInstruction(LongestTransfer);
        List<(ushort Address, byte Value, BusOperation Operation)> accesses = [.. bus.Accesses];
        foreach ((ushort address, _, BusOperation operation) in accesses)
        {
            if (operation == BusOperation.Write) { bus.Memory[address] = template[address]; }
        }

        return (cpu.Registers, accesses, result.Stop);
    }

    // The encoding's bytes with random operands, drawn again until a postbyte field is one the set decodes.
    private static int Encode(InstructionSet set, int encoding, Random random, byte[] bytes)
    {
        IsaEncoding value = set.GetEncoding(encoding);
        while (true)
        {
            random.NextBytes(bytes);
            for (int index = 0; index < value.OpcodeLength; index++)
            {
                bytes[index] = (byte)(value.Opcode >> (index * 8));
            }

            if (set.TryDecode(bytes, out int decoded, out int size) && decoded == encoding) { return size; }
        }
    }

    private static M6809Registers RandomState(Random random, bool hd6309)
    {
        M6809Registers registers = RandomState(random);
        if (hd6309)
        {
            registers.W = (ushort)random.Next(0x10000);
            registers.V = (ushort)random.Next(0x10000);
            registers.MD = (byte)random.Next(256);
        }

        return registers;
    }

    private static M6809Registers RandomState(Random random) => new()
    {
        A = (byte)random.Next(256),
        B = (byte)random.Next(256),
        X = (ushort)random.Next(0x10000),
        Y = (ushort)random.Next(0x10000),
        U = (ushort)random.Next(0x10000),
        S = (ushort)random.Next(0x10000),
        PC = (ushort)random.Next(0x10000),
        DP = (byte)random.Next(256),
        CC = (byte)random.Next(256)
    };

    private static int Get(M6809Registers registers, string name) => name switch
    {
        "A" => registers.A,
        "B" => registers.B,
        "X" => registers.X,
        "Y" => registers.Y,
        "U" => registers.U,
        "S" => registers.S,
        "DP" => registers.DP,
        "E" => registers.E,
        "F" => registers.F,
        "V" => registers.V,
        "MD" => registers.MD,
        _ => throw new ArgumentOutOfRangeException(nameof(name), name, "Not a register the test sets.")
    };

    private static M6809Registers Set(M6809Registers registers, string name, int value)
    {
        switch (name)
        {
            case "A": registers.A = (byte)value; break;
            case "B": registers.B = (byte)value; break;
            case "X": registers.X = (ushort)value; break;
            case "Y": registers.Y = (ushort)value; break;
            case "U": registers.U = (ushort)value; break;
            case "S": registers.S = (ushort)value; break;
            case "DP": registers.DP = (byte)value; break;
            case "E": registers.E = (byte)value; break;
            case "F": registers.F = (byte)value; break;
            case "V": registers.V = (ushort)value; break;
            case "MD": registers.MD = (byte)value; break;
            default: throw new ArgumentOutOfRangeException(nameof(name), name, "Not a register the test sets.");
        }

        return registers;
    }

    private static (string Name, uint Mask, int Bits)[] Leaves(IsaDescription description)
    {
        List<(string, uint, int)> leaves = [];
        for (int bit = 0; bit < description.EffectRegisters.Count; bit++)
        {
            string name = description.EffectRegisters[bit];
            if (name is "CC" or "PC" || description.RegisterMask(name) != 1u << bit) { continue; }
            leaves.Add((name, 1u << bit, name is "X" or "Y" or "U" or "S" or "V" ? 16 : 8));
        }

        return [.. leaves];
    }

    private static InstructionEffects Effects(InstructionSet set, byte[] bytes)
    {
        set.TryDecode([bytes[0], 0, 0, 0], out int encoding).Should().BeTrue();
        return bytes.Length > 1 ? set.Effects(encoding, bytes[1]) : set.Effects(encoding);
    }

    private static string Hex(IsaEncoding encoding)
    {
        string text = "";
        for (int index = 0; index < encoding.OpcodeLength; index++)
        {
            text += ((encoding.Opcode >> (index * 8)) & 0xFF).ToString("X2", System.Globalization.CultureInfo.InvariantCulture) + " ";
        }

        return text.TrimEnd();
    }
}
