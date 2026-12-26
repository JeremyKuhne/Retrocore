// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using Retrocore.Assembler;
using Retrocore.Isa;
using Observed = (uint Registers, byte Flags, uint ReadRegisters, byte ReadFlags);
using Outcome = (
    Retrocore.Cpu.M6502.ProcessorRegisters Registers,
    System.Collections.Generic.List<(ushort Address, byte Value, Retrocore.Cpu.BusOperation Operation)> Accesses,
    Retrocore.Cpu.StepStop Stop);

namespace Retrocore.Tests;

/// <summary>
///  The <c>effects</c> lines of the instruction-set descriptions: the format, the 6502 family's data, and that
///  data checked against execution.
/// </summary>
[TestClass]
public class InstructionEffectsTests
{
    private const string Tiny = """
        [isa]
        registers A:8 X:8 S:8 P:8 PC:16
        flags P N=7 V=6 C=0
        flag N negative "Negative."
        flag V overflow "Overflow."
        flag C carry "Carry."
        stack S
        effects ADD                 reads A carry       writes A negative carry
        effects ADD:Imm             reads A             writes A carry=0
        effects :Idx                reads X
        effects PSH                 reads P S           writes S            push 1
        effects PUL                 reads S             writes P S          pull 1
        effects TST                 reads A             writes negative=bit7 overflow=bit6
        effects NOP none
        effects in Big NOP                              writes carry=1
        effects TAX                 reads A             writes X            copies X=A
        effects BRC                 reads carry negative overflow           taken carry=0|negative!=overflow
        [forms]
        Imp ""
        Imm "#{}"   fields=byte
        Idx "{},X"  fields=byte memory
        Abs "{}"    fields=byte memory
        [Small]
        00 NOP Imp
        01 ADD Imm
        02 ADD Idx
        03 ADD Abs
        04 PSH Imp
        05 PUL Imp
        06 TST Abs
        08 TAX Imp
        09 BRC Imm
        [Big : Small]
        07 NOP Abs
        """;

    private const int A = 0;
    private const int X = 1;
    private const int S = 2;
    private const int P = 3;

    private const int CasesPerOpcode = 64;

    private static readonly int RegisterA = Index("A");
    private static readonly int RegisterX = Index("X");
    private static readonly int RegisterY = Index("Y");
    private static readonly int RegisterS = Index("S");
    private static readonly byte AllFlags = (byte)M6502Isa.Description.Flags.Sum(flag => 1 << flag.Bit);

    /// <summary>
    ///  Registers and flags parse to bits; a form's line adds to the instruction's, an Instruction:Form line
    ///  replaces it, and naming the flags register reads or writes every flag.
    /// </summary>
    [TestMethod]
    public void EffectsParseToBits()
    {
        InstructionSet set = IsaParser.Parse(Tiny).InstructionSets["Small"];
        set.HasEffects.Should().BeTrue();

        InstructionEffects absolute = Effects(set, 0x03);
        absolute.IsKnown.Should().BeTrue();
        absolute.RegistersRead.Should().Be(1u << A);
        absolute.RegistersWritten.Should().Be(1u << A);
        absolute.FlagsRead.Should().Be(0x01);
        absolute.FlagsWritten.Should().Be(0x81);
        absolute.FlagsSet.Should().Be(0);
        absolute.FlagsCleared.Should().Be(0);

        InstructionEffects indexed = Effects(set, 0x02);
        indexed.RegistersRead.Should().Be((1u << A) | (1u << X), "the form's line adds X");
        indexed.FlagsRead.Should().Be(0x01);

        InstructionEffects immediate = Effects(set, 0x01);
        immediate.FlagsRead.Should().Be(0, "ADD:Imm replaces ADD's line");
        immediate.FlagsWritten.Should().Be(0x01);
        immediate.FlagsCleared.Should().Be(0x01);

        InstructionEffects push = Effects(set, 0x04);
        push.Reads(P).Should().BeTrue();
        push.FlagsRead.Should().Be(0xC1, "reading P reads every flag");
        push.Pushed.Should().Be(1);
        push.Writes(S).Should().BeTrue();

        InstructionEffects pull = Effects(set, 0x05);
        pull.FlagsWritten.Should().Be(0xC1);
        pull.Pulled.Should().Be(1);

        InstructionEffects test = Effects(set, 0x06);
        test.FlagsFromOperand.Should().Be(0xC0);
        test.OperandBit(7).Should().Be(7);
        test.OperandBit(6).Should().Be(6);
        test.OperandBit(0).Should().Be(-1);

        InstructionEffects none = Effects(set, 0x00);
        none.IsKnown.Should().BeTrue();
        none.Should().Be(new InstructionEffects { IsKnown = true });
    }

    /// <summary>
    ///  Parts make a pair stand for its halves, operand slots take the form's registers, a bracketed operand
    ///  reads its address register, may-write and may-push mark one path's changes, and a push can name its
    ///  stack.
    /// </summary>
    [TestMethod]
    public void PartsSlotsAndConditionalEffects()
    {
        const string Pairs = """
            [isa]
            literal-forms
            registers A:8 F:8 H:8 L:8 AF:16 HL:16 IX:16 SP:16 U:16 PC:16
            flags F Z=6 C=0
            flag Z zero "Zero."
            flag C carry "Carry."
            parts AF=A,F HL=H,L IX=IXH,IXL
            stack SP
            effects LD                  reads $2            writes $1
            effects ADD                 reads $1 $2         writes $1 zero carry
            effects CALL:Z,nn           reads zero SP       may-write SP        may-push 2
            effects PSHU                reads A U           writes U            push U 1
            effects POP                 reads SP            writes $1 SP        pull 2
            [forms]
            Implied ""
            [Cpu]
            00 LD A,H
            01 LD [HL],A
            02 LD IXH,A
            03 ADD HL,IX
            04 CALL Z,nn
            05 PSHU Implied
            06 POP AF
            """;

        IsaDescription description = IsaParser.Parse(Pairs);
        InstructionSet set = description.InstructionSets["Cpu"];
        uint a = description.RegisterMask("A"), h = description.RegisterMask("H"), l = description.RegisterMask("L");
        uint ixh = description.RegisterMask("IXH"), ixl = description.RegisterMask("IXL"), sp = description.RegisterMask("SP");
        description.RegisterMask("HL").Should().Be(h | l);
        description.RegisterMask("IX").Should().Be(ixh | ixl);
        description.EffectRegisters.Should().HaveCount(12, "IXH and IXL follow the registers line");

        Effects(set, 0x00).RegistersRead.Should().Be(h);
        Effects(set, 0x00).RegistersWritten.Should().Be(a);
        Effects(set, 0x01).RegistersRead.Should().Be(h | l | a, "[HL] reads HL for its address");
        Effects(set, 0x01).RegistersWritten.Should().Be(0);
        Effects(set, 0x02).RegistersWritten.Should().Be(ixh);

        InstructionEffects add = Effects(set, 0x03);
        add.RegistersRead.Should().Be(h | l | ixh | ixl);
        add.RegistersWritten.Should().Be(h | l);
        add.FlagsWritten.Should().Be(0x41);

        InstructionEffects call = Effects(set, 0x04);
        call.FlagsRead.Should().Be(0x40);
        call.RegistersWritten.Should().Be(0);
        call.RegistersMayWrite.Should().Be(sp);
        call.ChangesAny(sp).Should().BeTrue();
        (call.Pushed, call.MayPush).Should().Be(((byte)0, (byte)2));
        (1u << call.StackRegister).Should().Be(sp);

        InstructionEffects push = Effects(set, 0x05);
        (1u << push.StackRegister).Should().Be(description.RegisterMask("U"));
        push.Pushed.Should().Be(1);

        InstructionEffects pop = Effects(set, 0x06);
        pop.RegistersWritten.Should().Be(a | description.RegisterMask("F") | sp);
        pop.FlagsWritten.Should().Be(0x41, "writing AF writes F, every flag");
    }

    /// <summary>
    ///  An alias names only the effect parts its bit range covers, including a union of whole parts.
    /// </summary>
    [TestMethod]
    public void RegisterAliasesHaveExactEffectMasks()
    {
        IsaDescription description = IsaParser.Parse("""
            [isa]
            literal-forms
            registers A:24 P:8
            flags P Z=1
            register-alias Lo A 0 8
            register-alias Mid A 8 8
            register-alias Hi A 16 8
            register-alias AL A 0 8
            register-alias LowWord A 0 16
            register-alias Full A 0 24
            parts A=Lo,Mid,Hi
            effects LOAD writes AL
            effects COPY reads LowWord may-write AL
            effects CLEAR writes Full
            effects INDEX reads $1
            [forms]
            Implied ""
            [Cpu]
            EA LOAD Implied
            EB COPY Implied
            EC CLEAR Implied
            ED INDEX LowWord
            """);

        InstructionSet set = description.InstructionSets["Cpu"];
        uint low = description.RegisterMask("Lo");
        uint middle = description.RegisterMask("Mid");
        uint high = description.RegisterMask("Hi");
        low.Should().Be(0x04);
        Effects(set, 0xEA).RegistersWritten.Should().Be(low);
        Effects(set, 0xEB).RegistersRead.Should().Be(low | middle);
        Effects(set, 0xEB).RegistersMayWrite.Should().Be(low);
        Effects(set, 0xEC).RegistersWritten.Should().Be(low | middle | high);
        Effects(set, 0xED).RegistersRead.Should().Be(low | middle);
    }

    /// <summary>
    ///  An explicitly laid out partition cannot omit bits of the register it represents.
    /// </summary>
    /// <param name="register">The full-width name used by the effects.</param>
    /// <param name="layout">The part declarations.</param>
    /// <param name="complete">Whether every bit of the backing register is covered.</param>
    [TestMethod]
    [DataRow("Full", "parts W=Lo,Mid", false)]
    [DataRow("W", "parts W=Lo,Mid", false)]
    [DataRow("Full", "parts W=Lo,Mid,Hi", true)]
    [DataRow("Full", "parts W=Lo,Mid,Legacy", true)]
    [DataRow("W", "register-alias Upper W 16 4\nparts W=Lo,Mid,Upper,Legacy", false)]
    [DataRow("Full", "parts W=Lo,Legacy", false)]
    public void ExplicitEffectPartsMustCoverTheirRegister(string register, string layout, bool complete)
    {
        string text = $$"""
            [isa]
            registers W:24 P:8
            flags P Z=1
            register-alias Lo W 0 8
            register-alias Mid W 8 8
            register-alias Hi W 16 8
            register-alias Full W 0 24
            {{layout}}
            effects LOAD reads {{register}}
            [forms]
            Implied ""
            [Cpu]
            EA LOAD Implied
            """;

        if (!complete)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("*effect-register parts*cover*'W'*");
        }
        else
        {
            InstructionSet set = IsaParser.Parse(text).InstructionSets["Cpu"];
            IsaDescription description = set.Description;
            uint parts = description.RegisterMask("Lo") | description.RegisterMask("Mid");
            parts |= description.RegisterMask("Hi") | description.RegisterMask("Legacy");
            Effects(set, 0xEA).RegistersRead.Should().Be(parts);
        }
    }

    /// <summary>
    ///  Effect parts must be leaf registers regardless of declaration order.
    /// </summary>
    /// <param name="parts">The register partitions to admit.</param>
    /// <param name="valid">Whether the part H is a leaf.</param>
    [TestMethod]
    [DataRow("parts W=Lo,H", true)]
    [DataRow("parts W=Lo,H\nparts H=H0,H1", false)]
    [DataRow("parts H=H0,H1\nparts W=Lo,H", false)]
    public void EffectPartsCannotBeSplitInEitherDeclarationOrder(string parts, bool valid)
    {
        string text = $$"""
            [isa]
            registers W:32 H:16 P:8
            flags P Z=1
            register-alias Lo W 0 16
            register-alias Full W 0 32
            {{parts}}
            effects LOAD reads Full
            [forms]
            Implied ""
            [Cpu]
            EA LOAD Implied
            """;

        if (!valid)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("*Part 'H' of 'W' must be a single register.*");
        }
        else
        {
            InstructionSet set = IsaParser.Parse(text).InstructionSets["Cpu"];
            IsaDescription description = set.Description;
            Effects(set, 0xEA).RegistersRead.Should().Be(description.RegisterMask("Lo") | description.RegisterMask("H"));
        }
    }

    /// <summary>
    ///  A named part can represent a register alias only when it belongs to the alias's backing register.
    /// </summary>
    /// <param name="parts">The effect part bindings.</param>
    /// <param name="destination">The written register or part.</param>
    /// <param name="valid">Whether every use of Lo backs the declared register A.</param>
    [TestMethod]
    [DataRow("A=Lo,Hi", "Lo", true)]
    [DataRow("W=Lo,Hi", "Lo", false)]
    [DataRow("W=Lo,Hi", "W", false)]
    [DataRow("A=Lo,Upper W=Lo,Hi", "W", false)]
    public void AliasNamedPartsMustBelongToTheirBackingRegister(string parts, string destination, bool valid)
    {
        string text = $$"""
            [isa]
            registers A:16 W:16 P:8
            flags P Z=1
            register-alias Lo A 0 8
            parts {{parts}}
            effects LOAD writes {{destination}}
            [forms]
            Implied ""
            [Cpu]
            EA LOAD Implied
            """;

        if (!valid)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 4:*part 'Lo' must belong only to its backing register 'A'*");
            return;
        }

        IsaDescription description = IsaParser.Parse(text);
        uint low = description.RegisterMask("Lo");
        low.Should().NotBe(0);
        Effects(description.InstructionSets["Cpu"], 0xEA).RegistersWritten.Should().Be(low);
        (description.RegisterMask("A") & low).Should().Be(low);
        (description.RegisterMask("W") & low).Should().Be(0);
    }

    /// <summary>
    ///  Aliases can overlap as views, but cannot be independent effect parts of the same register.
    /// </summary>
    /// <param name="parts">The effect part declaration, if any.</param>
    /// <param name="high">The second part's explicit layout, if declared.</param>
    /// <param name="overlap">Whether the two independent effect parts overlap.</param>
    [TestMethod]
    [DataRow("parts A=Lo,Hi", "register-alias Hi A 4 8", true)]
    [DataRow("parts A=Lo,Hi", "register-alias Hi A 8 8", false)]
    [DataRow("", "register-alias Hi A 4 8", false)]
    [DataRow("parts A=Lo,Hi", "", false)]
    public void ExplicitEffectPartsMustNotOverlap(string parts, string high, bool overlap)
    {
        string text = $$"""
            [isa]
            registers A:16 P:8
            flags P Z=1
            {{parts}}
            register-alias Lo A 0 8
            {{high}}
            effects LOAD writes A
            [forms]
            Implied ""
            [Cpu]
            EA LOAD Implied
            """;

        if (overlap)
        {
            Action parse = () => IsaParser.Parse(text);
            parse.Should().Throw<FormatException>().WithMessage("Line 6:*parts 'Lo' and 'Hi' overlap in 'A'*");
            return;
        }

        IsaDescription description = IsaParser.Parse(text);
        uint written = Effects(description.InstructionSets["Cpu"], 0xEA).RegistersWritten;
        written.Should().Be(description.RegisterMask("A")).And.NotBe(0);
        if (parts.Length != 0)
        {
            uint low = description.RegisterMask("Lo");
            uint upper = description.RegisterMask("Hi");
            low.Should().NotBe(0);
            upper.Should().NotBe(0);
            (low & upper).Should().Be(0);
            written.Should().Be(low | upper);
        }
    }

    /// <summary>
    ///  Effects cannot claim a partial slice of an atomic register or of either of its named parts.
    /// </summary>
    /// <param name="parts">Whether the backing register is split into bytes.</param>
    /// <param name="slot">Whether the effects name the alias through an operand slot.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void UnrepresentableRegisterAliasesAreRejectedInEffects(bool parts, bool slot)
    {
        string declaration = parts ? "parts A=Lo,Hi" : "";
        string destination = slot ? "$1" : "Middle";
        string form = slot ? "Middle" : "Implied";
        string text = $"""
            [isa]
            literal-forms
            registers A:16 P:8
            flags P Z=1
            register-alias Lo A 0 8
            register-alias Hi A 8 8
            register-alias Middle A 4 8
            {declaration}
            effects LOAD writes {destination}
            [forms]
            Implied ""
            [Cpu]
            EA LOAD {form}
            """;

        Action parse = () => IsaParser.Parse(text);
        parse.Should().Throw<FormatException>().WithMessage("*alias 'Middle' does not cover whole effect-register parts*");
    }

    /// <summary>
    ///  Stack effects independently resolve M, X and the emulation frame width.
    /// </summary>
    [TestMethod]
    public void StackEffectsResolveModeDependentCounts()
    {
        InstructionSet set = IsaParser.Parse("""
            [isa]
            registers S:16 P:8
            flags P Z=1
            stack S
            effects STORE reads S writes S push m
            effects LOAD reads S writes S pull x
            effects FRAME reads S writes S push e
            effects :Implied reads S writes S push 1
            [forms]
            Implied ""
            [Cpu]
            10 STORE Implied
            11 LOAD Implied
            12 FRAME Implied
            """).InstructionSets["Cpu"];

        InstructionEffects store = Effects(set, 0x10);
        InstructionEffects load = Effects(set, 0x11);
        InstructionEffects frame = Effects(set, 0x12);
        IsaDecodeState native = new(E: false, M: false, X: true);
        IsaDecodeState emulated = new(E: true, M: null, X: null);
        store.BytesPushed(native).Should().Be(3);
        load.BytesPulled(native).Should().Be(1);
        frame.BytesPushed(native).Should().Be(5);
        store.BytesPushed(emulated).Should().Be(2);
        load.BytesPulled(emulated).Should().Be(1);
        frame.BytesPushed(emulated).Should().Be(4);
        frame.BytesPushed(new(E: null, M: true, X: true)).Should().BeNull();
        load.BytesPulled(state: default).Should().BeNull();
    }

    /// <summary>
    ///  Missing effects do not prove an instruction leaves the stack unchanged.
    /// </summary>
    [TestMethod]
    public void MissingEffectsDoNotImplyKnownStackCounts()
    {
        InstructionSet set = Retrocore.Cpu.M68000.M68000Isa.InstructionSet;
        Disassembler.TryDecode([0x4E, 0xB8, 0x00, 0x20], 0x1000, set, out DisassembledInstruction instruction).Should().BeTrue();
        instruction.Effects.IsKnown.Should().BeFalse();
        instruction.Effects.BytesPushed(state: default).Should().BeNull();
        instruction.Effects.BytesPulled(state: default).Should().BeNull();
    }

    /// <summary>
    ///  Knowing the mode does not make an out-of-range complete count representable.
    /// </summary>
    /// <param name="fixedBytes">The fixed contribution.</param>
    /// <param name="narrow">Whether M chooses the one-byte contribution.</param>
    /// <param name="count">The complete count, or null when it exceeds the supported range.</param>
    [TestMethod]
    [DataRow(254, true, 255)]
    [DataRow(253, false, 255)]
    [DataRow(254, false, null)]
    [DataRow(255, false, null)]
    public void ModeDependentStackCountsRespectTheRepresentationLimit(int fixedBytes, bool narrow, int? count)
    {
        InstructionSet set = IsaParser.Parse($$"""
            [isa]
            registers S:16 P:8
            flags P Z=1
            stack S
            effects SAVE reads S writes S push m
            effects :Implied reads S writes S push {{fixedBytes}}
            [forms]
            Implied ""
            [Cpu]
            10 SAVE Implied
            """).InstructionSets["Cpu"];

        Effects(set, 0x10).BytesPushed(new(E: false, M: narrow, X: null)).Should().Be(count);
    }

    /// <summary>
    ///  A count that an undecoded postbyte gives is unknown, while the decoded postbyte and the other direction's
    ///  fixed count stay known.
    /// </summary>
    /// <param name="opcode">PSHS or PULS.</param>
    /// <param name="mask">The postbyte's register mask.</param>
    /// <param name="count">The resolved byte count.</param>
    [TestMethod]
    [DataRow((byte)0x34, (byte)0x80, 2)]
    [DataRow((byte)0x35, (byte)0x80, 2)]
    [DataRow((byte)0x34, (byte)0x00, 0)]
    [DataRow((byte)0x35, (byte)0x00, 0)]
    public void PostbyteStackCountsAreUnknownUntilDecoded(byte opcode, byte mask, int count)
    {
        InstructionSet set = Retrocore.Cpu.M6809.M6809Isa.InstructionSet;
        set.TryDecode([opcode, mask], out int encoding, out _).Should().BeTrue();
        InstructionEffects undecoded = set.Effects(encoding);
        InstructionEffects decoded = set.Effects(encoding, mask);
        bool push = opcode == 0x34;
        (push ? undecoded.BytesPushed(state: default) : undecoded.BytesPulled(state: default)).Should().BeNull();
        (push ? undecoded.BytesPulled(state: default) : undecoded.BytesPushed(state: default)).Should().Be(0);
        (push ? decoded.BytesPushed(state: default) : decoded.BytesPulled(state: default)).Should().Be(count);
        (push ? decoded.BytesPulled(state: default) : decoded.BytesPushed(state: default)).Should().Be(0);
    }

    /// <summary>
    ///  A resolved stack count includes its whole register-list contribution, or remains unknown.
    /// </summary>
    /// <param name="instructionEffect">The instruction-level count.</param>
    /// <param name="formEffect">The added count from the form's effects.</param>
    /// <param name="field">The selected postbyte field.</param>
    /// <param name="count">The expected resolved count, if representable.</param>
    /// <param name="error">The rejection diagnostic for an invalid declaration.</param>
    [TestMethod]
    [DataRow("push $1", "push $1", "sysmask", null, "*two nonfixed stack counts*")]
    [DataRow("push 1", "push $2", "sysmask", null, "*stack count*'$1'*")]
    [DataRow("push 1", "push $1", "pair", null, "*register-list operand*")]
    [DataRow("push 255", "push 1", "sysmask", null, "*combined stack count exceeds 255*")]
    [DataRow("push 1", "push Aux $1", "sysmask", null, "*different stack registers*")]
    [DataRow("push 1", "push $1", "sysmask", 2, null)]
    [DataRow("push 1", "push Same $1", "sysmask", 2, null)]
    [DataRow("push 255", "push $1", "sysmask", null, null)]
    public void PostbyteStackCountsCannotCertifyPartialResults(
        string instructionEffect,
        string formEffect,
        string field,
        int? count,
        string? error)
    {
        string text = $$"""
            [isa]
            registers A:8 S:16 U:16 CC:8
            flags CC Z=2
            stack S
            register-alias Aux U 0 16
            register-alias Same S 0 16
            effects SAVE reads A S writes S {{instructionEffect}}
            effects :Save reads A S U writes S U {{formEffect}}
            [forms]
            Save "{}" fields={{field}}
            [Cpu]
            34 SAVE Save
            """;

        IsaDescription Parse() => IsaParser.Parse(text, _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);
        if (error is not null)
        {
            Action parse = () => Parse();
            parse.Should().Throw<FormatException>().WithMessage(error);
        }
        else
        {
            InstructionSet set = Parse().InstructionSets["Cpu"];
            Disassembler.TryDecode([0x34, 0x02], 0x1000, set, out DisassembledInstruction save).Should().BeTrue();
            save.Effects.BytesPushed(state: default).Should().Be(count);
        }
    }

    /// <summary>
    ///  A decoded copy requires matching widths, including explicitly sized register parts.
    /// </summary>
    /// <param name="alias">The explicit width declaration for X, if any.</param>
    /// <param name="yBits">The width of the destination register.</param>
    /// <param name="copies">Whether the transfer is a copy between equal-width registers.</param>
    [TestMethod]
    [DataRow("register-alias X W 0 16", 16, (byte)1)]
    [DataRow("register-alias X W 0 16", 8, (byte)0)]
    [DataRow("", 8, (byte)1)]
    public void PostbyteCopiesUseExplicitEffectPartWidths(string alias, int yBits, byte copies)
    {
        string high = alias.Length == 0 ? "" : "register-alias High W 16 16";
        IsaDescription description = IsaParser.Parse($$"""
            [isa]
            registers W:32 Y:{{yBits}} CC:8
            flags CC Z=2
            {{alias}}
            {{high}}
            parts W=X,High
            effects TFR reads $1 writes $2 copies $2=$1
            [forms]
            Pair "{}" fields=pair exclusive
            [Cpu]
            1F TFR Pair
            """, _ => Retrocore.Cpu.M6809.M6809PostbyteCodec.Instance);

        InstructionSet set = description.InstructionSets["Cpu"];
        Disassembler.TryDecode([0x1F, 0x12], 0, set, out DisassembledInstruction transfer).Should().BeTrue();
        InstructionEffects effects = transfer.Effects;
        uint x = description.RegisterMask("X");
        uint y = description.RegisterMask("Y");
        effects.RegistersRead.Should().Be(x);
        effects.RegistersWritten.Should().Be(y);
        effects.CopyCount.Should().Be(copies);
        if (copies != 0)
        {
            effects.GetCopy(0, out int destination, out int source);
            (1u << destination, 1u << source).Should().Be((y, x));
        }
    }

    /// <summary>
    ///  An alias of exactly one effect register works in copies and as a named stack, as it does in reads.
    /// </summary>
    [TestMethod]
    public void SingleRegisterAliasesWorkInCopiesAndNamedStacks()
    {
        IsaDescription description = IsaParser.Parse(AliasCopies("copies X=Acc", "push Stack 1"));
        InstructionSet set = description.InstructionSets["Cpu"];
        InstructionEffects move = Effects(set, 0x10);
        move.CopyCount.Should().Be(1);
        move.GetCopy(0, out int destination, out int source);
        (1u << destination, 1u << source).Should().Be((description.RegisterMask("X"), description.RegisterMask("A")));
        InstructionEffects push = Effects(set, 0x11);
        (1u << push.StackRegister).Should().Be(description.RegisterMask("S"));
        push.BytesPushed(state: default).Should().Be(1);
    }

    /// <summary>
    ///  A copy or named stack still needs exactly one representable effect register.
    /// </summary>
    /// <param name="copy">The copies clause.</param>
    /// <param name="stack">The push clause.</param>
    /// <param name="message">The expected diagnostic.</param>
    [TestMethod]
    [DataRow("copies X=Missing", "push Stack 1", "*copies Register=Register*")]
    [DataRow("copies X=Word", "push Stack 1", "*copies Register=Register*")]
    [DataRow("copies X=Middle", "push Stack 1", "*alias 'Middle' does not cover whole effect-register parts*")]
    [DataRow("copies X=Acc", "push Word 1", "*'Word' is not a stack register*")]
    public void CopiesAndNamedStacksRejectAliasesOfOtherThanOneRegister(string copy, string stack, string message)
    {
        Action parse = () => IsaParser.Parse(AliasCopies(copy, stack));
        parse.Should().Throw<FormatException>().WithMessage(message);
    }

    private static string AliasCopies(string copy, string stack) => $"""
        [isa]
        literal-forms
        registers A:16 X:16 S:16 W:16 P:8
        flags P Z=1
        register-alias Acc A 0 16
        register-alias Stack S 0 16
        register-alias Lo W 0 8
        register-alias Hi W 8 8
        register-alias Word W 0 16
        register-alias Middle W 4 8
        parts W=Lo,Hi
        effects MOVE reads A writes X {copy}
        effects PUSH reads S writes S {stack}
        [forms]
        Implied ""
        [Cpu]
        10 MOVE Implied
        11 PUSH Implied
        """;

    /// <summary>
    ///  An <c>effects in Set</c> line wins over the description's in that set and the sets built on it.
    /// </summary>
    [TestMethod]
    public void SetLinesWinInTheSetAndThoseBuiltOnIt()
    {
        IsaDescription description = IsaParser.Parse(Tiny);
        Effects(description.InstructionSets["Small"], 0x00).FlagsSet.Should().Be(0);
        Effects(description.InstructionSets["Big"], 0x00).FlagsSet.Should().Be(0x01);
        Effects(description.InstructionSets["Big"], 0x07).FlagsSet.Should().Be(0x01);
    }

    /// <summary>
    ///  A description without effects lines has none, and every encoding says so.
    /// </summary>
    [TestMethod]
    public void DescriptionsWithoutEffectsHaveNone()
    {
        InstructionSet set = IsaParser.Parse("[isa]\n[forms]\nImp \"\"\n[Cpu]\n00 NOP Imp\n").InstructionSets["Cpu"];
        set.HasEffects.Should().BeFalse();
        set.Effects(0).IsKnown.Should().BeFalse();
    }

    /// <summary>
    ///  A copy and a condition parse: TAX sets X to A, and BRC is taken when carry is clear or negative and
    ///  overflow differ, which every combination of the three flags checks; not taken, it says carry is set.
    /// </summary>
    [TestMethod]
    public void CopiesAndConditionsParse()
    {
        InstructionSet set = IsaParser.Parse(Tiny).InstructionSets["Small"];
        set.TryDecode([0x08], out int tax).Should().BeTrue();
        InstructionEffects copy = set.Effects(tax);
        copy.CopyCount.Should().Be(1);
        copy.GetCopy(0, out int destination, out int source);
        (destination, source).Should().Be((X, A));

        set.TryDecode([0x09, 0x00], out int brc).Should().BeTrue();
        InstructionEffects branch = set.Effects(brc);
        const byte N = 0x80, V = 0x40, C = 0x01;
        branch.ConditionFlags.Should().Be(N | V | C);
        for (int row = 0; row < 8; row++)
        {
            byte flags = (byte)(((row & 1) != 0 ? C : 0) | ((row & 2) != 0 ? N : 0) | ((row & 4) != 0 ? V : 0));
            bool taken = (flags & C) == 0 || ((flags & N) != 0) != ((flags & V) != 0);
            branch.Taken(0xFF, flags).Should().Be(taken, $"flags ${flags:X2}");
        }

        branch.Taken(0, 0).Should().BeNull();
        branch.Taken(C, 0).Should().BeTrue();
        branch.Implied(taken: false, known: 0, values: 0, out byte implied, out byte values);
        implied.Should().Be(C);
        values.Should().Be(C);
        branch.Implied(taken: true, known: C | N, values: C | N, out implied, out values);
        implied.Should().Be(N | V | C);
        values.Should().Be(N | C);
    }

    /// <summary>
    ///  Malformed or incomplete effects fail to parse, naming the line where there is one.
    /// </summary>
    /// <param name="replace">Text of the tiny description to replace.</param>
    /// <param name="with">What replaces it.</param>
    /// <param name="message">The expected message pattern.</param>
    [TestMethod]
    [DataRow("reads A carry ", "reads A Q ", "Line 8: 'Q' is not a register*")]
    [DataRow("reads A carry ", "reads A carry=1 ", "Line 8: Only written flags take a value*")]
    [DataRow("writes A carry=0", "writes A carry=2", "Line 9: Expected flag=0, flag=1, flag=bitN or flag=?*")]
    [DataRow("effects NOP none", "effects NOP none\neffects TSX reads S", "Line 15: No encoding takes the effects for 'TSX'.")]
    [DataRow("effects NOP none", "effects NOP none\neffects ADD:Abs none\neffects ADD:Idx none", "Line 8: No encoding takes the effects for 'ADD'.")]
    [DataRow("effects in Big ", "effects in Huge ", "Effects name an unknown instruction set 'Huge'.")]
    [DataRow("effects PUL ", "effects PUL PSH ", "Line 12: Effects for 'PSH' are malformed or already given.")]
    [DataRow("push 1", "push", "Line 11: Expected 'push [Register] n'*")]
    [DataRow("stack S\n", "", "Line 10: 'push' needs a 'stack' line*")]
    [DataRow("reads P S           writes S", "reads P             writes S", "Line 11: Pushes and pulls read and write S*")]
    [DataRow("effects NOP none", "effects NOP none\nparts P=A,X", "Line 15: Expected 'parts Register=Part,Part ...' before any effects line.")]
    [DataRow("effects NOP none", "effects NOP none reads A", "Line 14: Expected 'effects*")]
    [DataRow("effects NOP none", "effects NOP", "Line 14: Expected 'effects*")]
    [DataRow("effects NOP none", "# no NOP", "Instruction set 'Small': no effects line gives NOP Imp.")]
    [DataRow("taken carry=0|negative!=overflow", "taken carry!=0", "Line 17: Expected 'taken' and a condition*")]
    [DataRow("taken carry=0|negative!=overflow", "taken", "Line 17: Expected 'taken' and a condition*")]
    [DataRow("taken carry=0|negative!=overflow", "taken carry=0|", "Line 17: Expected 'taken' and a condition*")]
    [DataRow("reads carry negative overflow ", "reads carry negative ", "Line 17: A condition's flags are read*")]
    [DataRow("copies X=A", "copies X=Q", "Line 16: Expected 'copies Register=Register'*")]
    [DataRow("copies X=A", "copies X=A X=A X=A X=A X=A", "Line 16: Expected one to four copies.")]
    public void MalformedEffectsFail(string replace, string with, string message)
    {
        // In LF, as the rows' text is, so a replacement that spans a line finds it in a checkout with CRLF endings.
        string tiny = Tiny.ReplaceLineEndings("\n");
        tiny.Should().Contain(replace);
        Action parse = () => IsaParser.Parse(tiny.Replace(replace, with, StringComparison.Ordinal));
        parse.Should().Throw<FormatException>().WithMessage(message);
    }

    /// <summary>
    ///  Every 6502 family set, the 65SC02 subset included, says what each of its encodings does.
    /// </summary>
    [TestMethod]
    public void EveryM6502EncodingHasEffects()
    {
        foreach (InstructionSet set in M6502Isa.Description.InstructionSets.Values)
        {
            set.HasEffects.Should().BeTrue(set.Name);
            for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
            {
                set.Effects(encoding).IsKnown.Should().BeTrue($"{set.Name} {set.MnemonicName(set.GetEncoding(encoding).Mnemonic)}");
            }
        }
    }

    /// <summary>
    ///  The variants differ where the CPUs do: the CMOS BRK clears decimal mode, in every set built on the
    ///  65C02, and BIT immediate changes only zero.
    /// </summary>
    [TestMethod]
    public void M6502VariantsDifferWhereTheCpusDo()
    {
        IsaDescription description = M6502Isa.Description;
        int decimalBit = Flag(description, "decimal");
        Effects(M6502Isa.Get(ProcessorVariant.Mos6502), 0x00).FlagsCleared.Should().Be(0);
        foreach (string name in new[] { "Wdc65C02", "Rockwell65C02", "Ncr65C02", "65SC02" })
        {
            Effects(description.InstructionSets[name], 0x00).FlagsCleared.Should().Be((byte)(1 << decimalBit), name);
        }

        // The NMOS XAA and LAX #n take a constant that differs from chip to chip, which the core cannot know.
        InstructionSet nmos = M6502Isa.Get(ProcessorVariant.Mos6502);
        uint a = description.RegisterMask("A");
        Effects(nmos, 0x8B).RegistersHidden.Should().Be(a);
        Effects(nmos, 0xAB).RegistersHidden.Should().Be(a | description.RegisterMask("X"));
        Effects(nmos, 0xA9).RegistersHidden.Should().Be(0, "LDA #n's result is its operand");

        InstructionEffects immediate = Effects(M6502Isa.Get(ProcessorVariant.Wdc65C02), 0x89);
        immediate.FlagsWritten.Should().Be((byte)(1 << Flag(description, "zero")));
        immediate.FlagsFromOperand.Should().Be(0);
        Effects(M6502Isa.Get(ProcessorVariant.Wdc65C02), 0x2C).OperandBit(7).Should().Be(7);
        Effects(M6502Isa.Get(ProcessorVariant.Mos6502), 0x89).Should().Be(new InstructionEffects { IsKnown = true });
    }

    /// <summary>
    ///  Runs every opcode from random states on the core, which the SingleStepTests certify, and checks the
    ///  data both ways: what it says is not written keeps its value, constants take their value, a copied flag
    ///  is the operand's bit, the stack moves by the bytes pushed and pulled; and changing a register or flag
    ///  the data says is not read changes nothing else, on the bus or in the result, while each one it says is
    ///  read, or written, makes a difference in some case.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    [TestMethod]
    [DataRow(ProcessorVariant.Mos6502)]
    [DataRow(ProcessorVariant.Wdc65C02)]
    [DataRow(ProcessorVariant.Rockwell65C02)]
    [DataRow(ProcessorVariant.Ncr65C02)]
    public void M6502EffectsMatchExecution(ProcessorVariant variant)
    {
        InstructionSet set = M6502Isa.Get(variant);
        RecordingBus<ushort, byte> bus = new();
        Processor<RecordingBus<ushort, byte>> cpu = new(bus, variant);
        ProcessorSnapshot baseline = cpu.CaptureState();
        Random random = new(6502 + (int)variant);
        byte[] template = new byte[65536];
        List<string> failures = [];
        for (int opcode = 0; opcode < 256; opcode++)
        {
            set.TryDecode([(byte)opcode], out int encoding).Should().BeTrue($"opcode ${opcode:X2}");
            InstructionEffects effects = set.Effects(encoding);
            random.NextBytes(template);
            template.CopyTo(bus.Memory, 0);
            Observed observed = default;
            int before = failures.Count;
            for (int index = 0; index < CasesPerOpcode && failures.Count == before; index++)
            {
                ProcessorRegisters start = new()
                {
                    ProgramCounter = (ushort)random.Next(0x10000),
                    StackPointer = (byte)random.Next(256),
                    Accumulator = (byte)random.Next(256),
                    X = (byte)random.Next(256),
                    Y = (byte)random.Next(256),
                    Status = (StatusRegister)random.Next(256)
                };

                template[start.ProgramCounter] = (byte)opcode;
                bus.Memory[start.ProgramCounter] = (byte)opcode;
                Outcome outcome = Run(cpu, bus, baseline, template, start);
                string label = $"{variant} ${opcode:X2} case {index}";
                CheckOutcome(effects, start, outcome, label, failures, ref observed);
                Perturb(cpu, bus, baseline, template, effects, start, outcome, random, label, failures, ref observed);
            }

            CheckObserved(effects, observed, $"{variant} ${opcode:X2}", failures);
        }

        string.Join(Environment.NewLine, failures).Should().BeEmpty();
    }

    /// <summary>
    ///  Checks the 6502 family's effects against every SingleStepTests vector: what the data says is not
    ///  written is unchanged, constants take their value, a copied flag is the operand's bit, and the stack
    ///  moves by the bytes pushed and pulled, with one write for each byte pushed.
    /// </summary>
    /// <param name="variant">The CPU variant.</param>
    /// <param name="directory">The upstream fixture directory.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(ProcessorVariant.Mos6502, "6502")]
    [DataRow(ProcessorVariant.Wdc65C02, "wdc65c02")]
    [DataRow(ProcessorVariant.Rockwell65C02, "rockwell65c02")]
    public void M6502EffectsMatchSingleStepVectors(ProcessorVariant variant, string directory)
    {
        InstructionSet set = M6502Isa.Get(variant);
        List<string> failures = [];
        long total = 0;
        for (int opcode = 0; opcode < 256; opcode++)
        {
            byte[] bytes = ExternalTestData.Read(ExternalTestData.SingleStepPin, $"{directory}/v1/{opcode:x2}.json");
            if (bytes.Length == 0 && variant == ProcessorVariant.Wdc65C02 && opcode is 0xCB or 0xDB)
            {
                continue;
            }

            set.TryDecode([(byte)opcode], out int encoding).Should().BeTrue();
            InstructionEffects effects = set.Effects(encoding);
            using JsonDocument document = JsonDocument.Parse(bytes);
            int index = 0;
            Observed observed = default;
            foreach (JsonElement test in document.RootElement.EnumerateArray())
            {
                ProcessorRegisters start = Registers(test.GetProperty("initial"));
                List<(ushort Address, byte Value, BusOperation Operation)> accesses = [];
                foreach (JsonElement cycle in test.GetProperty("cycles").EnumerateArray())
                {
                    accesses.Add((
                        cycle[0].GetUInt16(),
                        cycle[1].GetByte(),
                        cycle[2].GetString() == "read" ? BusOperation.Read : BusOperation.Write));
                }

                Outcome outcome = (Registers(test.GetProperty("final")), accesses, StepStop.InstructionRetired);
                int before = failures.Count;
                CheckOutcome(effects, start, outcome, $"{directory}/{opcode:x2} case {index}", failures, ref observed);
                if (failures.Count > before) { break; }
                index++;
                total++;
            }
        }

        Console.WriteLine($"{directory}: {total:N0} vectors checked.");
        string.Join(Environment.NewLine, failures).Should().BeEmpty();
        total.Should().Be(variant == ProcessorVariant.Wdc65C02 ? 2540000 : 2560000);
    }

    // What the data says, checked against one execution from a start state.
    private static void CheckOutcome(
        InstructionEffects effects,
        ProcessorRegisters start,
        Outcome outcome,
        string label,
        List<string> failures,
        ref Observed observed)
    {
        ProcessorRegisters end = outcome.Registers;
        for (int index = 0; index < effects.CopyCount; index++)
        {
            // A copy leaves its destination with the source's value from before the instruction.
            effects.GetCopy(index, out int destination, out int source);
            if (GetRegister(end, destination) != GetRegister(start, source))
            {
                failures.Add($"{label}: {Name(destination)} is ${GetRegister(end, destination):X2}, not {Name(source)}'s ${GetRegister(start, source):X2}.");
            }
        }

        foreach ((int register, byte before, byte after) in RegisterPairs(start, end))
        {
            if (before != after) { observed.Registers |= 1u << register; }
            if (!effects.Writes(register) && before != after)
            {
                failures.Add($"{label}: {Name(register)} changed from ${before:X2} to ${after:X2} but is not written.");
            }
        }

        byte startFlags = (byte)start.Status;
        byte endFlags = (byte)end.Status;
        observed.Flags |= (byte)((startFlags ^ endFlags) & AllFlags);
        byte unwritten = (byte)(AllFlags & ~effects.FlagsWritten);
        if (((startFlags ^ endFlags) & unwritten) != 0)
        {
            failures.Add($"{label}: flags changed from ${startFlags:X2} to ${endFlags:X2}, outside the written ${effects.FlagsWritten:X2}.");
        }

        if ((endFlags & effects.FlagsSet) != effects.FlagsSet || (endFlags & effects.FlagsCleared) != 0)
        {
            failures.Add($"{label}: flags ${endFlags:X2} miss the set ${effects.FlagsSet:X2} or cleared ${effects.FlagsCleared:X2}.");
        }

        if (effects.FlagsFromOperand != 0)
        {
            // The memory operand is the instruction's last read, as for BIT.
            int operand = -1;
            foreach ((_, byte value, BusOperation operation) in outcome.Accesses)
            {
                if (operation == BusOperation.Read) { operand = value; }
            }

            for (int bit = 0; bit < 8; bit++)
            {
                int source = effects.OperandBit(bit);
                if (source >= 0 && ((endFlags >> bit) & 1) != ((operand >> source) & 1))
                {
                    failures.Add($"{label}: flag bit {bit} is not bit {source} of the operand ${operand:X2}.");
                }
            }
        }

        if (outcome.Stop == StepStop.InstructionRetired && (effects.Pushed | effects.Pulled) != 0)
        {
            int stackWrites = 0;
            foreach ((ushort address, _, BusOperation operation) in outcome.Accesses)
            {
                if (operation == BusOperation.Write && address >> 8 == 1) { stackWrites++; }
            }

            byte expected = (byte)(start.StackPointer - effects.Pushed + effects.Pulled);
            if (end.StackPointer != expected || stackWrites != effects.Pushed)
            {
                failures.Add($"{label}: S went from ${start.StackPointer:X2} to ${end.StackPointer:X2} with {stackWrites} stack writes; "
                    + $"expected ${expected:X2} and {effects.Pushed}.");
            }
        }
    }

    // Changes each register and flag in turn: one not read must change nothing but itself.
    private static void Perturb(
        Processor<RecordingBus<ushort, byte>> cpu,
        RecordingBus<ushort, byte> bus,
        ProcessorSnapshot baseline,
        byte[] template,
        InstructionEffects effects,
        ProcessorRegisters start,
        Outcome outcome,
        Random random,
        string label,
        List<string> failures,
        ref Observed observed)
    {
        byte change = (byte)random.Next(1, 256);
        int[] registers = [RegisterA, RegisterX, RegisterY, RegisterS];
        foreach (int register in registers)
        {
            ProcessorRegisters changed = start;
            if (register == RegisterA) { changed.Accumulator ^= change; }
            else if (register == RegisterX) { changed.X ^= change; }
            else if (register == RegisterY) { changed.Y ^= change; }
            else { changed.StackPointer ^= change; }

            Outcome other = Run(cpu, bus, baseline, template, changed);
            ProcessorRegisters expected = outcome.Registers;
            if (!effects.Writes(register))
            {
                // Unwritten, the register keeps its changed value; everything else must match.
                expected = SetRegister(expected, register, GetRegister(changed, register));
            }

            bool differs = !Same(expected, other.Registers, outcome, other);
            if (differs) { observed.ReadRegisters |= 1u << register; }
            if (differs && !effects.Reads(register))
            {
                failures.Add($"{label}: changing {Name(register)}, which is not read, changed the result.");
            }
        }

        for (int bit = 0; bit < 8; bit++)
        {
            byte mask = (byte)(1 << bit);
            if ((AllFlags & mask) == 0) { continue; }
            ProcessorRegisters changed = start;
            changed.Status ^= (StatusRegister)mask;
            Outcome other = Run(cpu, bus, baseline, template, changed);
            ProcessorRegisters expected = outcome.Registers;
            if (!effects.WritesFlag(bit)) { expected.Status ^= (StatusRegister)mask; }
            bool differs = !Same(expected, other.Registers, outcome, other);
            if (differs) { observed.ReadFlags |= mask; }
            if (differs && !effects.ReadsFlag(bit))
            {
                failures.Add($"{label}: changing flag bit {bit}, which is not read, changed the result.");
            }
        }
    }

    // Each register and flag the data says is read or written made a difference in some case.
    private static void CheckObserved(InstructionEffects effects, Observed observed, string label, List<string> failures)
    {
        int[] registers = [RegisterA, RegisterX, RegisterY, RegisterS];
        foreach (int register in registers)
        {
            if (effects.Reads(register) && (observed.ReadRegisters & (1u << register)) == 0)
            {
                failures.Add($"{label}: {Name(register)} is read, but changing it never made a difference.");
            }

            if (effects.Writes(register) && (observed.Registers & (1u << register)) == 0)
            {
                failures.Add($"{label}: {Name(register)} is written, but never changed.");
            }
        }

        byte flagsRead = (byte)(effects.FlagsRead & ~observed.ReadFlags);
        byte flagsWritten = (byte)(effects.FlagsWritten & ~observed.Flags);
        if (flagsRead != 0)
        {
            failures.Add($"{label}: flags ${flagsRead:X2} are read, but changing them never made a difference.");
        }

        if (flagsWritten != 0)
        {
            failures.Add($"{label}: flags ${flagsWritten:X2} are written, but never changed.");
        }
    }

    private static bool Same(ProcessorRegisters expected, ProcessorRegisters actual, Outcome first, Outcome second)
    {
        if (expected.ProgramCounter != actual.ProgramCounter
            || expected.Accumulator != actual.Accumulator
            || expected.X != actual.X
            || expected.Y != actual.Y
            || expected.StackPointer != actual.StackPointer
            || expected.Status != actual.Status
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

    private static Outcome Run(Processor<RecordingBus<ushort, byte>> cpu, RecordingBus<ushort, byte> bus, ProcessorSnapshot baseline, byte[] template, ProcessorRegisters start)
    {
        cpu.RestoreState(baseline);
        bus.Accesses.Clear();
        cpu.Registers = start;
        ProcessorExecutionResult result = cpu.StepInstruction();
        List<(ushort Address, byte Value, BusOperation Operation)> accesses = [.. bus.Accesses];
        foreach ((ushort address, _, BusOperation operation) in accesses)
        {
            if (operation == BusOperation.Write) { bus.Memory[address] = template[address]; }
        }

        return (cpu.Registers, accesses, result.Stop);
    }

    private static IEnumerable<(int Register, byte Before, byte After)> RegisterPairs(ProcessorRegisters before, ProcessorRegisters after) =>
    [
        (RegisterA, before.Accumulator, after.Accumulator),
        (RegisterX, before.X, after.X),
        (RegisterY, before.Y, after.Y),
        (RegisterS, before.StackPointer, after.StackPointer)
    ];

    private static byte GetRegister(ProcessorRegisters registers, int register)
    {
        if (register == RegisterA) { return registers.Accumulator; }
        if (register == RegisterX) { return registers.X; }
        return register == RegisterY ? registers.Y : registers.StackPointer;
    }

    private static ProcessorRegisters SetRegister(ProcessorRegisters registers, int register, byte value)
    {
        if (register == RegisterA) { registers.Accumulator = value; }
        else if (register == RegisterX) { registers.X = value; }
        else if (register == RegisterY) { registers.Y = value; }
        else { registers.StackPointer = value; }
        return registers;
    }

    private static ProcessorRegisters Registers(JsonElement state) => new()
    {
        ProgramCounter = state.GetProperty("pc").GetUInt16(),
        StackPointer = state.GetProperty("s").GetByte(),
        Accumulator = state.GetProperty("a").GetByte(),
        X = state.GetProperty("x").GetByte(),
        Y = state.GetProperty("y").GetByte(),
        Status = (StatusRegister)state.GetProperty("p").GetByte()
    };

    private static InstructionEffects Effects(InstructionSet set, byte opcode)
    {
        set.TryDecode([opcode], out int encoding).Should().BeTrue();
        return set.Effects(encoding);
    }

    private static int Flag(IsaDescription description, string word) =>
        description.Flags.Single(flag => flag.Words.Contains(word)).Bit;

    private static int Index(string name)
    {
        IReadOnlyList<IsaRegister> registers = M6502Isa.Description.Registers;
        for (int index = 0; index < registers.Count; index++)
        {
            if (registers[index].Name == name) { return index; }
        }

        throw new InvalidOperationException($"No register {name}.");
    }

    private static string Name(int register) => M6502Isa.Description.Registers[register].Name;
}
