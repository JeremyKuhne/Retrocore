// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 128's BASIC 7.0: its words and pointers are the ROM's, as the SDK's source of it assembles them; its
///  <c>CRUNCH</c>, run on the machine, stores what the library tokenizes; and its program lies in bank 0 up to
///  <c>TEXT_TOP</c>, its variables in bank 1.
/// </summary>
[TestClass]
public sealed class Basic7DialectTests
{
    private const int ProgramStart = 0x1C01;
    private const int BankZeroTop = 0xFF00;
    private const int BankOneTop = 0xFF00;
    private const int TextTop = 0x1210;
    private const int MaximumText = 0x1212;
    private const ushort Sentinel = 0x0B00;
    private const int MaximumCycles = 2_000_000;
    private const byte JmpOpcode = 0x4C;
    private const byte FunctionPrefix = 0xCE;
    private const byte StatementPrefix = 0xFE;

    private static string Sources => Path.Join(BasicNames.Inputs, "Commodore", "C128");

    // Every word of BASIC 7.0's own and both two-byte lists, BASIC 2's words that change in it, each list's search
    // order and the ways CRUNCH stores text; none is longer than the 160 characters
    // of BASIC's input buffer. Uppercase, with no escapes outside strings: folding and escapes are the text form's.
    private static readonly string[] s_lines =
    [
        "PRINT \"HELLO, WORLD!\": REM GREET",
        "?A;B$",
        "IF SCORE > 5 THEN 100",
        "FOR I=S TO P:NEXT I",
        "GO TO 10:GOTO10:GO 64",
        "BANK 15:DOPEN#1,\"DATA\",D0,W:DCLOSE#1",
        "IF A THEN DOX=1",
        "DO WHILE A<10:A=A+1:LOOP UNTIL A>5:EXIT",
        "IF A THEN BEGIN:PRINT:BEND:ELSE PRINT",
        "X=POT(1)+BUMP(1)+PEN(0)+RSPPOS(0,0)+RSPRITE(0,1)+RSPCOLOR(1)+RWINDOW(0)+POINTER(A)+XOR(1,2)",
        "SLOW:FAST:SLEEP 1:TEMPO 8:PLAY \"CDE\":FILTER 1:ENVELOPE 0:VOL 8:SOUND 1,2,3",
        "GRAPHIC 1,1:BOX 1,0,0,9,9:CIRCLE 1,5,5,3:DRAW 1,0,0 TO 9,9:PAINT 1,5,5:CHAR 1,0,0,\"X\"",
        "LOCATE 0,0:COLOR 0,1:SCNCLR:SCALE 1:GSHAPE A$:SSHAPE A$,0,0",
        "SPRITE 1,1:MOVSPR 1,10,10:SPRCOLOR 1,2:SPRSAV 1,A$:SPRDEF:COLLISION 1,100:RREG A,X,Y,S",
        "CATALOG:APPEND#1,\"X\":BSAVE\"P\",P0 TO P9:BLOAD\"P\":RECORD#1,5:CONCAT\"A\" TO \"B\":DVERIFY\"P\":DCLEAR",
        "WINDOW 0,0,9,9:BOOT:WIDTH 2:QUIT:STASH 1,2,3,4:FETCH 1,2,3,4:SWAP 1,2,3,4:OFF:KEY 1,\"X\"",
        "TRAP 100:RESUME NEXT:TRON:TROFF:AUTO 10:RENUMBER:DELETE 10-20:HELP:MONITOR:PUDEF \" \"",
        "PRINT USING \"##\";A:A$=HEX$(DEC(\"FF\"))+ERR$(1):I=INSTR(A$,B$):J=JOY(1):R=RGR(0)+RCLR(1)+RDOT(0)",
        "DIRECTORY:DSAVE\"P\":DLOAD\"P\":HEADER\"D\",I01:SCRATCH\"C\":COLLECT:COPY\"A\" TO \"B\"",
        "RENAME\"A\" TO \"B\":BACKUP D0 TO D1:PRINT DS;DS$;ER;EL",
        "DATA BANK,DOPEN, \"A:B\" : PRINT",
        "DATA  A B C ,\"X\" : PEN",
        "REM  DOPEN BANK:THERE \"X",
        "A=PEEK(1)+FRE(1):POKE 1,2:SYS 1,2,3,4,5:WAIT 1,2",
        "A>B=C<D:C = A AND B OR NOT C",
        "PRINT \"UNCLOSED",
        "  PRINT  ;  ",
        "LOAD \"PROG\",8:SAVE\"X\":VERIFY:RUN\"X\":LIST 63999"
    ];

    /// <summary>
    ///  The name finds BASIC 7.0, which knows its two-byte words, and the PET's names do not.
    /// </summary>
    [TestMethod]
    public void DialectIsNamed()
    {
        BasicDialect dialect = BasicDialect.Basic7;
        BasicDialect.FromName("basic7").Should().BeSameAs(dialect);
        BasicDialect.FromName("cbmbasic").Should().BeSameAs(BasicDialect.PetBasic4);
        BasicDialect.FromName("petbasic").Should().BeSameAs(BasicDialect.PetBasic4);
        dialect.DisplayName.Should().Be("Commodore BASIC 7.0 (128)");
        dialect.DefaultLoadAddress.Should().Be(ProgramStart);
        dialect.MaximumLineNumber.Should().Be(63999);
        dialect.Keyword(0xCB).Should().Be("GO");
        dialect.Keyword(0xCC).Should().Be("RGR");
        dialect.Keyword(FunctionPrefix).Should().BeNull("$CE starts a function's two bytes");
        dialect.Keyword(0xFD).Should().Be("WHILE");
        dialect.Keyword(StatementPrefix).Should().BeNull();
        dialect.Word((FunctionPrefix << 8) | 0x02).Should().Be("POT");
        dialect.Word((StatementPrefix << 8) | 0x26).Should().Be("SLOW");
        dialect.Word((StatementPrefix << 8) | 0x20).Should().BeNull("the ROM's list has no word a line can match there");
        dialect.Word((StatementPrefix << 8) | 0x27).Should().BeNull();
        dialect.KeywordAt([StatementPrefix, 0x0D], 0, out int length).Should().Be("DOPEN");
        length.Should().Be(2);
        dialect.AllKeywords.Should().Contain(["POINTER", "BANK", "WHILE"]).And.NotContain(string.Empty);
    }

    /// <summary>
    ///  The one-byte words and both two-byte lists are the ROM's tables, in token order, and the pointers are its
    ///  page zero's and those it keeps from <c>$1200</c>.
    /// </summary>
    /// <param name="revision">The BASIC chips' revision.</param>
    [TestMethod]
    [DataRow(2)]
    [DataRow(4)]
    public void WordsAndPointersMatchTheRom(int revision)
    {
        AssemblyResult rom = C128SdkModules.AssembleBasicSource(Sources, revision);
        BasicDialect dialect = BasicDialect.Basic7;
        Words(rom, "RESLST").Should().Equal(dialect.Keywords);
        List<string> statements = Words(rom, "ESC_CMD_LST");
        statements.Select((word, index) => word.Trim().Length == 0 ? null : word).Should().Equal(
            Enumerable.Range(0, statements.Count).Select(index => dialect.Word((StatementPrefix << 8) | (2 + index))));

        List<string> functions = Words(rom, "ESC_FN_LST");
        functions.Should().Equal(
            Enumerable.Range(0, functions.Count).Select(index => dialect.Word((FunctionPrefix << 8) | (2 + index))));

        BasicPointers pointers = dialect.Pointers;
        string[] names = ["TXTTAB", "VARTAB", "ARYTAB", "STREND", "FRETOP", "MAX_MEM_1", "CURLIN", "OLDTXT", "DATPTR"];
        names.Select(name => (int)rom.Symbol(name)).Should().Equal(
            pointers.ProgramStart,
            pointers.Variables,
            pointers.Arrays,
            pointers.FreeStart,
            pointers.StringBottom,
            pointers.MemoryTop,
            pointers.CurrentLine,
            pointers.ContinueText,
            pointers.DataPointer);

        ((int)rom.Symbol("TEXT_TOP")).Should().Be(pointers.ProgramEnd);
        ((int)rom.Symbol("TEXT_TOP")).Should().Be(TextTop);
        ((int)rom.Symbol("MAX_MEM_0")).Should().Be(MaximumText);
        ((int)rom.Symbol("BASWRK")).Should().Be(dialect.DefaultLoadAddress);
        ((int)rom.Symbol("BUFLEN")).Should().Be(dialect.InputLimit + 1, "the buffer holds the line and its zero");
    }

    /// <summary>
    ///  The ROM's <c>CRUNCH</c>, run on a booted 128 over a line in its input buffer, stores what the library
    ///  tokenizes, and the library lists it back to the same bytes.
    /// </summary>
    [TestMethod]
    public void BasicStoresWhatTheLibraryTokenizes()
    {
        AssemblyResult rom = C128SdkModules.AssembleBasicSource(Sources, 4);
        C128Machine machine = C128MachineTests.ReadyMachine();
        BasicDialect dialect = BasicDialect.Basic7;
        foreach (string line in s_lines)
        {
            line.Length.Should().BeLessThanOrEqualTo(dialect.InputLimit, line);
            byte[] stored = Crunch(machine, rom, line);
            Convert.ToHexString(dialect.Tokenize(line)).Should().Be(Convert.ToHexString(stored), line);
            dialect.Tokenize(dialect.Detokenize(stored)).Should().Equal(stored, "the listing of {0}", line);
        }
    }

    /// <summary>
    ///  Two-byte words list back as their words, and a prefix with no word after it as escapes.
    /// </summary>
    [TestMethod]
    public void TwoByteWordsListBack()
    {
        BasicDialect dialect = BasicDialect.Basic7;
        Convert.ToHexString(dialect.Tokenize("DOPEN#1:X=PEN(0)")).Should().Be("FE0D23313A58B2CE04283029");
        dialect.Detokenize([StatementPrefix, 0x0D, (byte)'#', (byte)'1']).Should().Be("DOPEN#1");
        dialect.Detokenize([FunctionPrefix, 0x0A, (byte)'(', (byte)'A', (byte)')']).Should().Be("POINTER(A)");
        byte[] unknown = [StatementPrefix, 0x30, (byte)'1'];
        dialect.Tokenize(dialect.Detokenize(unknown)).Should().Equal(unknown);
        dialect.Tokenize("dopen#1").Should().Equal(dialect.Tokenize("DOPEN#1"), "unshifted letters are the uppercase ones");
    }

    /// <summary>
    ///  A program written into bank 0 ends at <c>TEXT_TOP</c> and leaves the variables' start in bank 1 alone, and
    ///  clearing turns TRAP off, forgets the last error and empties BASIC's own stack, as <c>CLEARC</c> does.
    /// </summary>
    [TestMethod]
    public void ProgramLiesInBankZero()
    {
        AssemblyResult rom = C128SdkModules.AssembleBasicSource(Sources, 4);
        BasicDialect dialect = BasicDialect.Basic7;
        BasicPointers pointers = dialect.Pointers;
        byte[] ram = new byte[0x10000];
        IBasicMemory memory = DelegateBasicMemory.Of(ram);
        Word(ram, pointers.ProgramStart, ProgramStart);
        Word(ram, pointers.Variables, 0x0400);
        Word(ram, pointers.MemoryTop, BankOneTop);
        Word(ram, MaximumText, BankZeroTop);
        Word(ram, (int)rom.Symbol("TOS"), 0x0900);
        ram[(int)rom.Symbol("TRAPNO") + 1] = 0x10;
        ram[(int)rom.Symbol("DSDESC")] = 40;

        BasicProgram program = BasicProgram.Parse("10 DOPEN#1,\"X\"\n20 TRAP 10\n", dialect).Program
            ?? throw new AssertFailedException("parse");

        program.Write(memory);
        int end = ProgramStart + program.ToImage(ProgramStart).Length;
        Read(ram, TextTop).Should().Be(end);
        Read(ram, pointers.Variables).Should().Be(0x0400, "the variables are in bank 1");
        Read(ram, pointers.Arrays).Should().Be(0x0400);
        Read(ram, pointers.FreeStart).Should().Be(0x0400);
        Read(ram, pointers.StringBottom).Should().Be(BankOneTop);
        Read(ram, pointers.DataPointer).Should().Be(ProgramStart - 1);
        Read(ram, (int)rom.Symbol("TOS")).Should().Be((int)rom.Symbol("STKBOT"));
        Read(ram, (int)rom.Symbol("ERRLIN")).Should().Be(0xFFFF);
        ram[(int)rom.Symbol("ERRNUM")].Should().Be(0xFF);
        ram[(int)rom.Symbol("TRAPNO") + 1].Should().Be(0xFF);
        ram[(int)rom.Symbol("DSDESC")].Should().Be(0);
        dialect.ProgramBounds(memory).Should().Be((ProgramStart, end));
        BasicProgram.Read(dialect, memory).ToText().Should().Be(program.ToText());

        Word(ram, MaximumText, end);
        program.Write(memory);
        Word(ram, MaximumText, end - 1);
        Action tooBig = () => program.Write(memory);
        tooBig.Should().Throw<InvalidOperationException>("MAX_MEM_0 limits the program");
    }

    /// <summary>
    ///  Labels resolve after BASIC 7.0's jumps, TRAP's and RESUME's among them, and a remark hides them.
    /// </summary>
    [TestMethod]
    public void TrapAndResumeTakeLabels()
    {
        BasicDialect dialect = BasicDialect.Basic7;
        BasicParseResult result = BasicProgram.Parse("start:\n    TRAP handler\n    GOTO start\nhandler:\n    RESUME start\n", dialect);
        result.Diagnostics.Should().BeEmpty();
        result.Program?.ToText().Should().Be("10 TRAP 30\n20 GOTO 10\n30 RESUME 10\n");
        BasicProgram.Parse("10 REM TRAP nowhere\n", dialect).Success.Should().BeTrue();
    }

    /// <summary>
    ///  A string edit marks the old string garbage anywhere in bank 1's string space, up to <c>MAX_MEM_1</c>, and
    ///  passes over the disk status's string by its address alone, as <c>STRADJ</c> does.
    /// </summary>
    [TestMethod]
    public void StringEditsFollowBankOnesStringSpace()
    {
        AssemblyResult rom = C128SdkModules.AssembleBasicSource(Sources, 4);
        BasicDialect dialect = BasicDialect.Basic7;
        BasicPointers pointers = dialect.Pointers;
        byte[] ram = new byte[0x10000];
        DelegateBasicMemory memory = DelegateBasicMemory.Of(ram);
        int status = (int)rom.Symbol("DSDESC");

        // A$ = "HI" at the top of string space, above $8000, its link back to the descriptor after it.
        const int Variables = 0x0400;
        int descriptor = Variables + 2;
        int text = BankOneTop - 4;
        byte[] entry = [0x41, 0x80, 0x02, (byte)text, (byte)(text >> 8), 0x00, 0x00];
        entry.CopyTo(ram, Variables);
        "HI"u8.CopyTo(ram.AsSpan(text));
        Word(ram, text + 2, descriptor);
        Word(ram, pointers.ProgramStart, ProgramStart);
        Word(ram, pointers.Variables, Variables);
        Word(ram, pointers.Arrays, Variables + 7);
        Word(ram, pointers.FreeStart, Variables + 7);
        Word(ram, pointers.StringBottom, text);
        Word(ram, pointers.MemoryTop, BankOneTop);
        Word(ram, status + 1, 0x1234);

        BasicVariables variables = new(dialect, memory);
        variables.Write(BasicVariableKind.String, descriptor, BasicValue.Of("NEW"u8.ToArray()));
        ram.AsSpan(text + 2, 2).ToArray().Should().Equal((byte)2, (byte)0xFF);

        // STRADJ passes over any string at the disk status's address, with a length or not, so A$'s string there
        // keeps its link.
        int current = Read(ram, descriptor + 1);
        ram[status] = 0;
        Word(ram, status + 1, current);
        byte link = ram[current + 3];
        variables.Write(BasicVariableKind.String, descriptor, BasicValue.Of("ANOTHER"u8.ToArray()));
        ram[current + 3].Should().Be(link, "STRADJ compares the address alone");
    }

    /// <summary>
    ///  The reserved variables are BASIC 4's and the last error's number and line.
    /// </summary>
    [TestMethod]
    public void ErrorVariablesAreReserved()
    {
        PetBasicDialect dialect = (PetBasicDialect)BasicDialect.Basic7;
        dialect.IsReservedVariable("ER").Should().BeTrue();
        dialect.IsReservedVariable("EL").Should().BeTrue();
        dialect.IsReservedVariable("ELAPSED").Should().BeTrue("BASIC keeps two letters");
        dialect.IsReservedVariable("DS$").Should().BeTrue();
        dialect.IsReservedVariable("ER$").Should().BeFalse("ERR$ is a function, ER$ a name");
        ((PetBasicDialect)BasicDialect.PetBasic4).IsReservedVariable("ER").Should().BeFalse();
    }

    // The words of a list in the ROM, each ending in a byte with bit 7 set, to its zero; a lone $80 is an empty place.
    private static List<string> Words(AssemblyResult rom, string list)
    {
        int at = (int)rom.Symbol(list);
        AssemblySection section = rom.Sections.First(candidate => at >= candidate.Origin && at < candidate.Origin + candidate.Bytes.Length);
        ReadOnlySpan<byte> image = section.Bytes.Span;
        List<string> words = [];
        List<char> word = [];
        for (int offset = at - section.Origin; image[offset] != 0; offset++)
        {
            char character = (char)(image[offset] & 0x7F);
            if (character != 0) { word.Add(character); }
            if (image[offset] >= 0x80)
            {
                words.Add(new string([.. word]));
                word.Clear();
            }
        }

        return words;
    }

    // Puts a line in BUF, points TXTPTR at it and calls CRUNCH, with a return to a loop at the sentinel; CRUNCH
    // leaves the stored line at BUF, ended by a zero.
    private static byte[] Crunch(C128Machine machine, AssemblyResult rom, string line)
    {
        machine.StepInstruction();
        Span<byte> ram = machine.Bus.Ram;
        int buffer = (int)rom.Symbol("BUF");
        int pointer = (int)rom.Symbol("TXTPTR");
        byte[] text = [.. BasicText.Parse(line).Select(unit => (byte)unit), 0];
        text.CopyTo(ram[buffer..]);
        ram[pointer] = (byte)buffer;
        ram[pointer + 1] = (byte)(buffer >> 8);
        ram[Sentinel] = JmpOpcode;
        ram[Sentinel + 1] = Sentinel & 0xFF;
        ram[Sentinel + 2] = Sentinel >> 8;

        // RTS returns to the address after the one pushed.
        ProcessorRegisters registers = machine.Processor.Registers;
        int stack = 0x100 + registers.StackPointer;
        ram[stack] = (Sentinel - 1) >> 8;
        ram[stack - 1] = (Sentinel - 1) & 0xFF;
        registers.StackPointer -= 2;
        registers.ProgramCounter = (ushort)rom.Symbol("CRUNCH");
        machine.Processor.Registers = registers;
        machine.RunUntil(static m => m.Processor.Registers.ProgramCounter == Sentinel, MaximumCycles)
            .Should().BeTrue("CRUNCH returns");

        int end = buffer;
        while (ram[end] != 0) { end++; }
        return ram[buffer..end].ToArray();
    }

    private static void Word(byte[] ram, int address, int value)
    {
        ram[address] = (byte)value;
        ram[address + 1] = (byte)(value >> 8);
    }

    private static int Read(byte[] ram, int address) => ram[address] | (ram[address + 1] << 8);

    /// <summary>
    ///  DO's entries on BASIC 7.0's stack start with its token, which the walks over FOR's and GOSUB's entries step
    ///  over.
    /// </summary>
    [TestMethod]
    public void DoEntriesStartWithItsToken()
    {
        PetBasicDialect.C128.Keywords[PetBasicDialect.Basic7DoToken - BasicDialect.FirstToken].Should().Be("DO");
    }

    /// <summary>
    ///  The language server reads a <c>retrocore-basic7</c> document as BASIC 7.0.
    /// </summary>
    [TestMethod]
    public void LanguageIdNamesBasic7()
    {
        LanguageHost.Basic7Id.Should().Be("retrocore-basic7");
        LanguageHost.IsBasic(LanguageHost.Basic7Id).Should().BeTrue();
        BasicDocuments.DialectOf(LanguageHost.Basic7Id).Should().BeSameAs(BasicDialect.Basic7);
    }
}
