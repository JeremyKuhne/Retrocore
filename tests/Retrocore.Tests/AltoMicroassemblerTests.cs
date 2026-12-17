// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoMicroassembler"/> against the rules and examples of <i>Mu: Alto Microassembler</i>.
/// </summary>
/// <remarks>
///  The symbols are defined here as the document's appendix I describes, three words each: the type and value as a
///  destination or function (the type in the top 6 bits), the type and value as a source, and the attributes (bits 0-2
///  0 where L, the bus or the ALU output must be defined, bits 8-10 set where the source defines them, bit 14 where it
///  defines the ALU output once the bus is defined).
/// </remarks>
[TestClass]
public class AltoMicroassemblerTests
{
    // L<- (type 20B, needs the ALU) and <-L (type 17B, defines L); T<- (25B, needs the bus) and <-T (26B, ALUF 1,
    // defines the ALU); MD<- (F2 6) and <-MD (BS 5, defines the bus); +T (ALUF 7 once the bus is defined); SINK<- (an
    // F3 destination needing the bus); TASK (F1 2) and BUS=0 (F2 1); AC0 is R3; constants 5, 6 and 0; a mask constant.
    private const string Definitions = """
        $L$L040000,036000,140200;
        $T$L052000,054001,120040;
        $MD$L026006,014005,120100;
        $+T$L000000,050007,000002;
        $SINK$L044000,000000,120000;
        $TASK$L016002,000000,000000;
        $BUS=0$L024001,000000,000000;
        $AC0$R3;
        $FIVE$5;
        $SIX$6;
        $ALSO5$5;
        $ZERO$0;
        $ONES5$M5:177777;
        """;

    private static AltoMicroassembly Assemble(string source) =>
        AltoMicroassembler.Assemble(
            "Test.mu",
            name => name switch
            {
                "Test.mu" => "#Definitions.mu;\n" + source,
                "Definitions.mu" => Definitions,
                _ => null
            });

    private static AltoMicroinstruction At(AltoMicroassembly assembly, int address) => new(assembly.Microcode[address]);

    /// <summary>
    ///  A statement goes to the lowest free location, and one without a goto continues at the next statement.
    /// </summary>
    [TestMethod]
    public void StatementsFallThroughToTheNext()
    {
        AltoMicroassembly assembly = Assemble("""
            START: L_ AC0, TASK;
            AC0_ L, :START;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        assembly.Labels["START"].Should().Be(0);

        // L_ AC0: the R register defines the bus, so the ALU passes it (ALUF 0).
        AltoMicroinstruction first = At(assembly, address: 0);
        first.RSelect.Should().Be(3);
        first.BusSource.Should().Be(AltoBusSource.ReadR);
        first.AluFunction.Should().Be(0);
        first.Function1.Should().Be(AltoFunction1.Task);
        first.LoadL.Should().BeTrue();
        first.Next.Should().Be(1);

        AltoMicroinstruction second = At(assembly, address: 1);
        second.RSelect.Should().Be(3);
        second.BusSource.Should().Be(AltoBusSource.LoadR);
        second.Next.Should().Be(0);
    }

    /// <summary>
    ///  <c>&lt;-</c> and <c>←</c> are the same as Mu's <c>_</c>, and letter case is ignored.
    /// </summary>
    [TestMethod]
    public void ArrowsAndCaseAreEquivalent()
    {
        AltoMicroassembly assembly = Assemble("""
            A: L_ AC0, :A;
            B: l<- ac0, :b;
            C: L← AC0, :C;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        At(assembly, address: 1).Value.Should().Be(At(assembly, address: 0).Value | 1);
        At(assembly, address: 2).Value.Should().Be(At(assembly, address: 0).Value | 2);
    }

    /// <summary>
    ///  A source that isn't a symbol is split into a bus source and an ALU function, the bus on the left.
    /// </summary>
    [TestMethod]
    public void SourceSplitsIntoBusAndAluFunction()
    {
        AltoMicroassembly assembly = Assemble("""
            L_ MD+T, :X;
            X: L_ T+MD, :X;
            """);

        AltoMicroinstruction first = At(assembly, address: 0);
        first.BusSource.Should().Be(AltoBusSource.ReadMemoryData);
        first.AluFunction.Should().Be(7);
        first.LoadL.Should().BeTrue();
        assembly.Diagnostics.Should().ContainSingle().Which.Line.Should().Be(3);
    }

    /// <summary>
    ///  <c>!n,k,names;</c> reserves k locations whose last address ANDed with n is n; a missing name leaves its
    ///  location free, and a name that was used before it is an error.
    /// </summary>
    [TestMethod]
    public void PredefinitionPlacesBlocks()
    {
        AltoMicroassembly assembly = Assemble("""
            !3,4,FOO0,,FOO2;
            !1,2,X0,X1;
            TASK, :FOO0;
            FOO2: TASK, :X1;
            X1: TASK, :X0;
            FOO0: TASK, :FOO2;
            X0: TASK, :X0;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        assembly.Labels["FOO0"].Should().Be(0);
        assembly.Labels["FOO2"].Should().Be(2);
        assembly.Labels["X0"].Should().Be(4);
        assembly.Labels["X1"].Should().Be(5);

        // The unnamed location 1 takes the first free statement.
        assembly.Sources[1].Should().NotBeNull().And.Match<AltoMicroassemblySource>(source => source.Line == 4);
        At(assembly, address: 1).Next.Should().Be(0);
    }

    /// <summary>
    ///  The document's <c>%</c> examples: <c>%1,1,0,x0,x1</c> puts x0 at an even location and x1 after it, and
    ///  <c>%360,377,17,L0,L1,...</c> puts L0 at xx17, L1 at xx37 and L2 at xx57.
    /// </summary>
    [TestMethod]
    public void MaskedPredefinitionFollowsTheDocumentsExamples()
    {
        AltoMicroassembly assembly = Assemble("""
            %1,1,0,E0,E1;
            %360,377,17,L0,L1,L2;
            E0: TASK, :E1;
            E1: TASK, :L0;
            L0: TASK, :L1;
            L1: TASK, :L2;
            L2: TASK, :E0;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        assembly.Labels["E0"].Should().Be(0);
        assembly.Labels["E1"].Should().Be(1);
        assembly.Labels["L0"].Should().Be(0x0F);
        assembly.Labels["L1"].Should().Be(0x1F);
        assembly.Labels["L2"].Should().Be(0x2F);
    }

    /// <summary>
    ///  With bits of mask2 in init, the names take mask2's other bits, ORed into P: <c>%17,17,14,D0,,D2,D3</c> puts D0
    ///  at 14B, D2 at 16B and D3 at 17B, and leaves 15B free.
    /// </summary>
    [TestMethod]
    public void MaskedPredefinitionOrsIntoInit()
    {
        AltoMicroassembly assembly = Assemble("""
            %17,17,14,D0,,D2,D3;
            %16,17,15,S0,S1;
            D0: TASK, :D2;
            D2: TASK, :D3;
            D3: TASK, :S0;
            S0: TASK, :S1;
            S1: TASK, :D0;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        assembly.Labels["D0"].Should().Be(0x0C);
        assembly.Labels["D2"].Should().Be(0x0E);
        assembly.Labels["D3"].Should().Be(0x0F);
        assembly.Labels["S0"].Should().Be(0x1D);
        assembly.Labels["S1"].Should().Be(0x1F);
    }

    /// <summary>
    ///  Too many names for a <c>%</c> block is an error.
    /// </summary>
    [TestMethod]
    public void MaskedPredefinitionWithTooManyNamesFails()
    {
        AltoMicroassembly assembly = Assemble("""
            %1,1,0,A,B,C;
            A: TASK, :B;
            B: TASK, :A;
            """);

        assembly.Diagnostics.Should().ContainSingle().Which.Message.Should().Contain("3 names");
    }

    /// <summary>
    ///  A constant goes to the first location, searching up from 0, that is free or already holds its value; a mask
    ///  constant goes to a location of its bus source; a constant is gated with F1 = 7, or F2 = 7 when F1 is taken.
    /// </summary>
    [TestMethod]
    public void ConstantsAreSharedAndGated()
    {
        AltoMicroassembly assembly = Assemble("""
            L_ ALSO5, :X;
            X: L_ SIX, TASK, :Y;
            Y: SINK_ ONES5, BUS=0, :X;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        assembly.Constants[1].Should().Be(5);
        assembly.Constants[2].Should().Be(6);
        assembly.Constants[5].Should().Be(0xFFFF);
        assembly.ConstantsUsed.Count(used => used).Should().Be(4);

        AltoMicroinstruction first = At(assembly, address: 0);
        first.RSelect.Should().Be(0);
        first.BusSource.Should().Be(1);
        first.Function1.Should().Be(AltoFunction1.Constant);

        AltoMicroinstruction second = At(assembly, address: 1);
        second.BusSource.Should().Be(2);
        second.Function1.Should().Be(AltoFunction1.Task);
        second.Function2.Should().Be(AltoFunction2.Constant);

        // A mask constant is read through BS 5 with no gate.
        AltoMicroinstruction third = At(assembly, address: 2);
        third.RSelect.Should().Be(0);
        third.BusSource.Should().Be(AltoBusSource.ReadMemoryData);
        third.Function1.Should().Be(AltoFunction1.None);
        third.Function2.Should().Be(AltoFunction2.BusIsZero);
    }

    /// <summary>
    ///  Constant 0 is left out when the statement loads R, which puts 0 on the bus.
    /// </summary>
    [TestMethod]
    public void ConstantZeroIsLeftOutWhenLoadingR()
    {
        AltoMicroassembly assembly = Assemble("""
            L_ ZERO, :X;
            X: AC0_ L, L_ ZERO, :X;
            """);

        assembly.Diagnostics.Should().BeEmpty();
        At(assembly, address: 0).Function1.Should().Be(AltoFunction1.Constant);

        AltoMicroinstruction loadR = At(assembly, address: 1);
        loadR.Function1.Should().Be(AltoFunction1.None);
        loadR.BusSource.Should().Be(AltoBusSource.LoadR);
        loadR.RSelect.Should().Be(3);
        loadR.LoadL.Should().BeTrue();
    }

    /// <summary>
    ///  Errors carry the file and line, counting carriage returns, line feeds or both as one line end.
    /// </summary>
    [TestMethod]
    public void ErrorsNameTheirLine()
    {
        AltoMicroassembly assembly = AltoMicroassembler.Assemble(
            "Test.mu",
            name => name switch
            {
                "Test.mu" => "#Definitions.mu;\r\n\r\nL_ AC0, :NOWHERE;\rL_ NOTHING, :A;\nA: L_ MD, BUS=0, TASK;",
                "Definitions.mu" => Definitions,
                _ => null
            });

        assembly.Succeeded.Should().BeFalse();
        assembly.Diagnostics.Select(diagnostic => (diagnostic.File, diagnostic.Line)).Should().Equal(
            ("Test.mu", 4),
            ("Test.mu", 3),
            ("Test.mu", 5));
    }

    /// <summary>
    ///  A predefinition after its name is used, a missing include, conflicting fields and a field value too large are
    ///  errors.
    /// </summary>
    [TestMethod]
    public void MisuseIsReported()
    {
        AltoMicroassembly assembly = Assemble("""
            #Missing.mu;
            $WIDE$L016020,000000,000000;
            L_ AC0, :Q;
            !1,2,Q,R;
            Q: L_ FIVE, L_ SIX, :Q;
            WIDE, :Q;
            """);

        assembly.Diagnostics.Select(diagnostic => diagnostic.Message).Should().Equal(
            "There is no file 'Missing.mu'.",
            "'Q' is already used or predefined.",
            "Two constants in one statement.",
            "20B is too large for F1.");
    }
}
