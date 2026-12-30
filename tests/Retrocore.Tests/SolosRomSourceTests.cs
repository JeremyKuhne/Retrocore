// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the Sol-20's SOLOS ROM, <c>Solos.asm</c>, and what its comments say its
///  routines do.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the build, so no ROM is needed: it is the SHA-256 of the SOLOS 1.3 dump. With the dump in the folder
///   <c>RETROCORE_SOL_ROMS</c> names, it also compares byte for byte, which names the first difference.
///  </para>
///  <para>
///   The routines run on the 8080 core with flat memory and the few ports that SOLOS uses, without the Sol's tape
///   modem or wait states. The keyboard gives scripted keys, and the tape what the test puts on it.
///  </para>
/// </remarks>
[TestClass]
public sealed class SolosRomSourceTests
{
    private const string RomHash = "8C7583B56FDD1A7DDFF8D88582968C02C6CB4AC3386D98525F2FD493DD4927D6";
    private const int RomSize = 0x800;
    private const ushort Program = 0x0100;
    private const ushort Header = 0x0200;

    private static readonly Lazy<AssemblyResult> s_solos = new(Assemble);

    // The symbol table at the end of the listing, but for the characters <ascii.inc> names (BLANK, CR, ESC, LF and
    // SPACE) and the two values the source doesn't define (CX and SOK).
    private const string ListingSymbols = """
        ADOUT=C3E8 AINP=C022 ALOAD=C548 AOUT=C01C ARET=C19B ARET1=C19D ARET2=C1A2 BACKS=005F BLKOF=0007
        BLOCK=C823 BOPEN=C5E0 BOT=C80A BOUT=C406 CHAR=C094 CHPCK=C05E CHRLI=C571 CLEAR=008B CLERA=C1B4
        CLIN1=C0FA CLINE=C0F4 COMN1=C1C0 COMND=C1C9 COMTAB=C24A CONT=C1FF COPRC=C205 CREM=C136 CRLF=C2F9
        CUR=C0D1 CURET=C1A6 CURSC=C0CF CUSE2=C5D3 CUSET=C5BD CUTAB=C83C DCRC2=C720 DCRCT=C715 DEFLT=C49A
        DELAY=C7F1 DFLTS=C804 DHCMP=C7D2 DHEAD=C82C DHLOP=C7D4 DISP0=C222 DISP1=C22B DISPD=C599 DISPT=C227
        DLOOP=C3C8 DLOP1=C7F4 DLP1=C3D3 DOCRC=C7A8 DOWN=009A DSTAT=00FE DUMP=C3BF ENLO1=C43C ENLO3=C459
        ENLOP=C42B ENTER=C423 EOFER=C5FF EOFW=C62B ERAS1=C0DB ERAS3=C0EE ERR1=C480 ERR2=C481 ERRIT=C2CB
        ERRM=C525 ERRO1=C2D6 ERROT=C2D2 ESCFL=C80C ESCS=C15F ESCSP=C168 EXEC=C45E EXEC1=C461 FBUF1=C863
        FCBA2=C85C FCBAS=C855 FCLOS=C00A FDCOM=C231 FDCOU=C22E FNUMF=C854 FOPEN=C007 GCLIN=C1E4 GOBACK=C06B
        GOBK=C07C GTBYT=C675 GTUN2=C7EA GTUNT=C7DE HBOUT=C3ED HCONV=C34D HCOV1=C35D HEOU1=C414 HEOUT=C40B
        HLEN=0010 HOME=008E HSPR=C829 HTYPE=C822 IGNCR=C811 INIT=C001 INPTR=C80E IOPRC=C026 IPORT=C806 ITAB=C29A
        KDATA=00FC KDR=0001 KSTAT=C02E LEFT=0081 LFCB=C633 LFCB1=C642 LINE=C809 LIST1=C539 LLIST=C531 LOADR=C825
        MODE=0080 NAME=C469 NAME1=C46E NAMES=C466 NAOUT=C550 NCHAR=C808 NCOM=C243 NEXT=C080 NFIL=C486 NLOOP=C56A
        NUCNT=C810 NULOP=C7B4 NULOT=C307 OCHAR=C098 OK=C0C1 OPORT=C807 OTAB=C292 OUTH=C41F OUTPR=C03B
        PASTAT=C2DD PBACK=C13E PCLOS=C603 PCR=C147 PCUR=C10F PDATA=00FD PDOWN=C0CB PDR=0002 PERSE=C0D5 PESC=C159
        PHEAD=C6A6 PHOME=C0E5 PLEFT=C10B PLF=C14D PLOAD=C6BF PRIT=C115 PROMPT=C2F1 PROUT=C2E6 PSCAN=C310
        PSTOR=C6B6 PTAP1=C6D3 PUP=C104 PXDR=0004 RDBLK=C013 RDBYT=C00D RDNBLK=C65C RETRN=C004 RFBLK=C6C8
        RHEA1=C725 RHEAD=C723 RHED1=C744 RHED2=C746 RIGHT=0093 RT1=C680 RTAP=C6F6 RTAP2=C6F7 RTAPE=C6CB
        RTBYT=C646 RTOF1=C711 RTOFF=C710 SBLK=C31B SBLK1=C31D SCD=0001 SCHR=C32E SCHR1=C330 SCONV=C33A
        SCROLL=C0AC SCTS=0020 SDATA=00F9 SDR=0040 SDROT=C04A SDSR=0002 SECOND=C190 SENSE=00FF SERST=00F8
        SET=C57A SETAB=C2A2 SETCI=C5A5 SETCO=C5A9 SETCR=C5B9 SETIN=C59D SETNU=C5B5 SETOT=C5A1 SETSP=C594
        SETTY=C5AD SETX=C188 SETXQ=C5B1 SETY=C18C SFE=0008 SHE1=C343 SHEX=C340 SINP=C01F SOE=0010 SOHL=C733
        SOUT=C019 SPE=0004 SPEED=C80B SROL=C0B0 SSTAT=C042 STAPT=00FA START=C000 STAT=C75D STBE=0080 STRTA=C1AF
        STSPD=C598 STUNT=C4A2 SYSRAM=C800 SYSTP=CBFF TAERR=C514 TAPE1=0080 TAPE2=0040 TAPIN=C76F TAPPT=00FA
        TASPD=C58E TBL=C273 TDATA=00FB TDR=0040 TERE0=C5FC TERE1=C5FB TERE2=C5FA TERM=C367 TERM1=C373 TERM2=C3B9
        TERR=C706 TFE=0008 THEAD=C81C TIMER=C077 TIN=C38B TLIST=C52B TLOA2=C4B5 TLOA3=C4C1 TLOAD=C4A7 TOE=0010
        TOFF=C70B TON=C7EF TOUT=C388 TREDY=C773 TSAVE=C4E6 TSPD=C80D TSRCH=C082 TTBE=0080 TXEQ=C4A6 UBUF=C5F5
        UIPRT=C800 UOPRT=C802 UP=0097 USARE=CAB4 VDAD=C123 VDAD2=C120 VDADD=C11C VDMEM=CC00 VDMOT=C054
        WFBLK=C77C WHEAD=C7AF WLOOP=C7C5 WRBLK=C016 WRBYT=C010 WRLO1=C790 WRTAP=C79D WRWAT=C79E WT1=C69B
        WTAP2=C791 WTAPE=C77F WTBL=C7C3 WTBYT=C683 WTLP1=C400 WTON=C7ED XEQAD=C827
        """;

    /// <summary>
    ///  The source builds the ROM byte for byte.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        ReadOnlySpan<byte> bytes = s_solos.Value.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(RomSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(RomHash);
    }

    /// <summary>
    ///  With the dump, the build compares byte for byte, naming the first byte that differs; inconclusive without it.
    /// </summary>
    [TestMethod]
    public void SourceComparesWithTheDump()
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_SOL_ROMS");
        string path = Path.Join(folder, "solos.bin");
        if (string.IsNullOrEmpty(folder) || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_SOL_ROMS to the folder with solos.bin.");
        }

        byte[] rom = File.ReadAllBytes(path);
        int first = s_solos.Value.Sections[0].Bytes.Span.CommonPrefixLength(rom);
        first.Should().Be(rom.Length, $"the first difference is at ${SolosMachine.RomAddress + first:X4}");
    }

    /// <summary>
    ///  Each name in the listing's symbol table still reaches the listing's value.
    /// </summary>
    [TestMethod]
    public void ListingNamesKeepTheirValues()
    {
        IReadOnlyDictionary<string, long> names = s_solos.Value.SymbolsWithHistoricalNames;
        string[] entries = ListingSymbols.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        entries.Length.Should().Be(277);
        foreach (string entry in entries)
        {
            string[] parts = entry.Split('=');
            names.Should().ContainKey(parts[0]);
            names[parts[0]].Should().Be(long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture), parts[0]);
        }
    }

    /// <summary>
    ///  A start clears the screen and prompts, and the commands work: DUMP prints a line of the ROM, ENTR stores bytes at
    ///  two addresses, and an unknown command gets a question mark.
    /// </summary>
    [TestMethod]
    public void StartsAndRunsCommands()
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Type("DUMP C000 C00F\r");
        sol.RunCommands();
        sol.Type("ENTR 1000\r12 345 3000: 7;/\r");
        sol.Type("ZZ\r");
        sol.RunCommands(restart: false);

        // The start leaves the prompt's line feed first, so the first prompt is on row 1.
        sol.Row(1).Should().Be(">DUMP C000 C00F");
        sol.Row(2).Should().Be("C000  00 C3 AF C1 C3 C9 C1 C3 E0 C5 C3 03 C6 C3 46 C6");
        sol.Row(3).Should().Be(">ENTR 1000");
        sol.Row(4).Should().Be(":12 345 3000: 7;/");
        sol.Row(5).Should().Be(">?Z");
        sol.Memory[0x1000].Should().Be(0x12);
        sol.Memory[0x1001].Should().Be(0x45, "the low byte counts");
        sol.Memory[0x3000].Should().Be(0x74, "a semicolon counts as 4");
    }

    /// <summary>
    ///  SAVE writes the documented tape format, and GET reads it back, to the address it came from or to another one.
    /// </summary>
    [TestMethod]
    public void SavesAndLoadsATape()
    {
        SolosMachine sol = new(s_solos.Value);
        byte[] data = [.. Enumerable.Range(0, 300).Select(value => (byte)(value * 7))];
        data.CopyTo(sol.Memory, 0x1000);
        sol.Type("SET TYPE 42\r");
        sol.Type("SAVE TEST/2 1000 112B\r");
        sol.RunCommands();

        sol.MotorsUsed.Should().Equal(0x40);
        byte[] header = [(byte)'T', (byte)'E', (byte)'S', (byte)'T', 0, 0, 0x42, 0x2C, 0x01, 0x00, 0x10, 0, 0, 0, 0, 0];
        byte[] first = data[..256];
        byte[] rest = data[256..];
        byte[] expected = [.. new byte[50], 1, .. header, Checksum(header), .. first, Checksum(first), .. rest, Checksum(rest)];
        sol.TapeWritten.Should().Equal(expected);

        SolosMachine loaded = new(s_solos.Value);
        loaded.PlayTape(expected);
        loaded.Type("GET TEST 2000\r");
        loaded.RunCommands();
        loaded.Memory.AsSpan(0x2000, data.Length).SequenceEqual(data).Should().BeTrue();
        loaded.Row(1).Should().Be(">GET TEST 2000 TEST  B 1000 012C", "the type prints as its character");

        // A wrong byte is an error, unless checksums are ignored.
        expected[100] ^= 1;
        SolosMachine damaged = new(s_solos.Value);
        damaged.PlayTape(expected);
        damaged.Type("GET\r");
        damaged.RunCommands();
        damaged.Row(2).Should().Be("ERROR  TEST  B 1000 012C");
        damaged = new(s_solos.Value);
        damaged.PlayTape(expected);
        damaged.Type("SET CRC FF\r");
        damaged.Type("GET\r");
        damaged.RunCommands();
        damaged.Row(2).Should().Be(">GET TEST  B 1000 012C");
        damaged.Memory[0x1000 + 299].Should().Be(data[299]);
    }

    /// <summary>
    ///  XEQ runs a program that its header allows, with HL the start of the ROM, and refuses data.
    /// </summary>
    /// <param name="type">The header's type.</param>
    /// <param name="runs">Whether it runs.</param>
    [TestMethod]
    [DataRow(0x00, true)]
    [DataRow(0x7F, true)]
    [DataRow(0x80, false)]
    public void XeqRunsOnlyPrograms(int type, bool runs)
    {
        // SHLD $2100, RET.
        byte[] program = [0x22, 0x00, 0x21, 0xC9];
        byte[] header = [(byte)'P', 0, 0, 0, 0, 0, (byte)type, 4, 0, 0x00, 0x20, 0x00, 0x20, 0, 0, 0];
        SolosMachine sol = new(s_solos.Value);
        sol.PlayTape([.. new byte[10], 1, .. header, Checksum(header), .. program, Checksum(program)]);
        sol.Type("XEQ P\r");
        sol.RunCommands();
        sol.Word(0x2100).Should().Be(runs ? SolosMachine.RomAddress : 0);
    }

    /// <summary>
    ///  A file written a byte at a time is 256-byte blocks, a shorter one and an empty one, and reads back to its end.
    /// </summary>
    [TestMethod]
    public void FilesReadBackWhatTheyWrote()
    {
        SolosMachine sol = new(s_solos.Value);
        "DATA"u8.CopyTo(sol.Memory.AsSpan(Header));
        sol.Call("OpenFile", a: 2, hl: Header).Carry.Should().BeFalse();
        byte[] data = [.. Enumerable.Range(0, 260).Select(value => (byte)(value ^ 0x5A))];
        foreach (byte value in data)
        {
            sol.Call("WriteFileByte", a: 2, bc: (ushort)(value << 8)).Carry.Should().BeFalse();
        }

        sol.Call("ReadFileByte", a: 2).Carry.Should().BeTrue("the file is being written");
        sol.Call("CloseFile", a: 2).Carry.Should().BeFalse();
        sol.Call("CloseFile", a: 2).Carry.Should().BeTrue("it is closed");
        sol.Call("WriteFileByte", a: 2).Carry.Should().BeTrue("it is closed");
        sol.Call("ReadFileByte", a: 2).Carry.Should().BeTrue("it is closed");
        sol.TapeWritten.Count.Should().Be((3 * (51 + 17)) + 257 + 5);

        sol.PlayTape([.. sol.TapeWritten]);
        sol.Call("OpenFile", a: 1, hl: Header);
        foreach (byte value in data)
        {
            SolosResult read = sol.Call("ReadFileByte", a: 1);
            read.Carry.Should().BeFalse();
            read.Registers.A.Should().Be(value);
        }

        sol.Call("WriteFileByte", a: 1).Carry.Should().BeTrue("the file is being read");
        SolosResult end = sol.Call("ReadFileByte", a: 1);
        end.Carry.Should().BeTrue();
        end.Negative.Should().BeTrue("the end is told from an error by the sign");
        sol.Call("CloseFile", a: 1).Carry.Should().BeFalse();
    }

    /// <summary>
    ///  Closing a file that was opened but not used writes the block of size 0 that ends a file.
    /// </summary>
    [TestMethod]
    public void ClosingAnUnusedFileWritesItsEnd()
    {
        SolosMachine sol = new(s_solos.Value);
        "DATA"u8.CopyTo(sol.Memory.AsSpan(Header));
        sol.Call("OpenFile", a: 1, hl: Header);
        sol.Call("CloseFile", a: 1).Carry.Should().BeFalse();
        sol.TapeWritten.Count.Should().Be(51 + 17);
    }

    /// <summary>
    ///  Opening an open file loses the return address, a fault of the ROM's: it returns to the address below on the
    ///  stack.
    /// </summary>
    [TestMethod]
    public void OpeningAnOpenFileLosesTheReturnAddress()
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Call("OpenFile", a: 1, hl: Header);

        // CALL OpenFile, with $0180 on the stack from before.
        ushort open = sol.Address("OpenFile");
        sol.Memory[Program] = 0xCD;
        sol.Memory[Program + 1] = (byte)open;
        sol.Memory[Program + 2] = (byte)(open >> 8);
        sol.Memory[SolosMachine.Stack - 2] = 0x80;
        sol.Memory[SolosMachine.Stack - 1] = 0x01;
        I8080Registers registers = new() { PC = Program, SP = SolosMachine.Stack - 2, A = 1, HL = Header };
        SolosResult result = sol.Run(registers, stop: 0x0180);
        result.Carry.Should().BeTrue();
        result.Registers.SP.Should().Be(SolosMachine.Stack);
    }

    /// <summary>
    ///  The console's entries keep the registers they say they keep, and an input that has nothing sets zero.
    /// </summary>
    [TestMethod]
    public void ConsoleKeepsRegisters()
    {
        SolosMachine sol = new(s_solos.Value);
        foreach (int port in (int[])[0, 1, 2])
        {
            foreach (byte character in (byte[])[(byte)'A', 0x0A, 0x0B, 0x0D, 0x17, 0x5F, 0x00, 0x7F])
            {
                ushort bc = (ushort)((character << 8) | 0x34);
                SolosResult printed = sol.Call("CharacterOutTo", a: (byte)port, bc: bc, de: 0x5678, hl: 0x9ABC);
                printed.Registers.DE.Should().Be(0x5678);
                printed.Registers.HL.Should().Be(0x9ABC);
                printed.Registers.C.Should().Be(0x34);
            }
        }

        SolosResult none = sol.Call("CharacterInFrom", a: 0, bc: 0x1234, de: 0x5678, hl: 0x9ABC);
        none.Zero.Should().BeTrue();
        sol.Type("k");
        SolosResult key = sol.Call("CharacterInFrom", a: 0, bc: 0x1234, de: 0x5678, hl: 0x9ABC);
        key.Zero.Should().BeFalse();
        key.Registers.A.Should().Be((byte)'k');
        key.Registers.BC.Should().Be(0x1234);
        key.Registers.DE.Should().Be(0x5678);
        key.Registers.HL.Should().Be(0x9ABC);
    }

    /// <summary>
    ///  The display's escape sequences do what its table says, and codes 3 and 4 return their values in BC.
    /// </summary>
    [TestMethod]
    public void EscapeSequencesDoWhatTheTableSays()
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Call("Display::Clear");
        sol.Print(0x1B, 1, 10);
        sol.Print(0x1B, 2, 5);
        sol.Print(0x1B, 3).Registers.BC.Should().Be((10 << 8) | 5);
        sol.Print(0x1B, 4).Registers.BC.Should().Be(0xCC00 + (5 * 64) + 10);
        sol.Print(0x1B, 9, 63);
        sol.Print(0x1B, 3).Registers.BC.Should().Be((63 << 8) | 5);
        sol.Print(0x1B, 7, 0x0B);
        sol.Memory[0xCC00 + (5 * 64) + 63].Should().Be(0x0B, "the control character is shown");
        sol.Print(0x1B, 3).Registers.BC.Should().Be(6, "the cursor went on to the next row");
        sol.Print(0x1B, 8, 3);
        sol.Memory[sol.Address("DisplaySpeed")].Should().Be(3);
        sol.Print(0x1B, 10, (byte)'X');
        sol.Memory[0xCC00 + (6 * 64)].Should().Be(0x20 | 0x80, "code 10 does nothing");
        sol.Print(0x1B, 0);
        sol.Memory[sol.Address("EscapeState")].Should().Be(0);
    }

    /// <summary>
    ///  A line feed on the last row scrolls by moving the top row, which blanks the old one, and keeps the column.
    /// </summary>
    [TestMethod]
    public void LineFeedScrollsAtTheBottom()
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Call("Display::Clear");
        sol.Print((byte)'T');
        sol.Print(0x1B, 2, 15);
        sol.Print((byte)'B', 0x0A);
        sol.DisplayRow.Should().Be(1);
        sol.Memory[0xCC00].Should().Be(0x20, "the old top row is the new bottom one, blank");
        sol.Row(14).Should().Be(" B");
        sol.Print(0x1B, 3).Registers.BC.Should().Be((2 << 8) | 15);
    }

    /// <summary>
    ///  CUST adds a command, and removes one that is there with every one after it. Of the name two letters count.
    /// </summary>
    [TestMethod]
    public void CustomCommandsAreAddedAndRemoved()
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Type("CUST BASIC 1000\r");
        sol.Type("CUST ALS8 E060\r");
        sol.RunCommands();
        ushort table = sol.Address("CustomCommands");
        sol.Memory.AsSpan(table, 9).ToArray().Should().Equal((byte)'B', (byte)'A', 0x00, 0x10, (byte)'A', (byte)'L', 0x60, 0xE0, 0);

        // SHLD $2000, STA $2002, RET. HL is the start of the ROM, and A its low byte.
        ((byte[])[0x22, 0x00, 0x20, 0x32, 0x02, 0x20, 0xC9]).CopyTo(sol.Memory, 0x1000);
        sol.Memory[0x2002] = 0xFF;
        sol.Type("BA\r");
        sol.RunCommands(restart: false);
        sol.Word(0x2000).Should().Be(SolosMachine.RomAddress);
        sol.Memory[0x2002].Should().Be(0);

        sol.Type("CUST BA\r");
        sol.RunCommands(restart: false);
        sol.Memory[table].Should().Be(0, "the table ends at the entry removed");

        // A command of one letter is added, but can't be run.
        sol.Type("CUST A 1000\r");
        sol.RunCommands();
        sol.Type("A\r");
        sol.RunCommands(restart: false);
        Enumerable.Range(0, 16).Select(sol.Row).Should().Contain(">?");

        // CUST doesn't find it either, and writes the new entry a byte into the old one, as the ROM does.
        sol.Type("CUST A 2000\r");
        sol.RunCommands(restart: false);
        sol.Memory.AsSpan(table, 5).ToArray().Should().Equal((byte)'A', (byte)'A', 0x00, 0x00, 0x20);
    }

    /// <summary>
    ///  <c>DigitValue</c> gives a hexadecimal digit's value with carry set, and takes the seven characters before the
    ///  letters as 3 to 9. Its caller stops at the first of them, the colon.
    /// </summary>
    [TestMethod]
    public void DigitsGiveTheirValues()
    {
        SolosMachine sol = new(s_solos.Value);
        for (int character = 0; character < 128; character++)
        {
            int expected = character switch
            {
                >= '0' and <= '9' => character - '0',
                >= ':' and <= 'F' => character - 'A' + 10,
                _ => -1
            };

            SolosResult result = sol.Call("Commands::DigitValue", a: (byte)character, bc: 0x1234, de: 0x5678, hl: 0x9ABC);
            result.Carry.Should().Be(expected >= 0, $"${character:X2}");
            if (expected >= 0) { result.Registers.A.Should().Be((byte)expected); }
            result.Registers.BC.Should().Be(0x1234);
            result.Registers.DE.Should().Be(0x5678);
            result.Registers.HL.Should().Be(0x9ABC);
        }
    }

    /// <summary>
    ///  A new line sends the nulls SET N= asks for, and none for a count over 128.
    /// </summary>
    /// <param name="count">The count.</param>
    /// <param name="nulls">The nulls sent.</param>
    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(3, 3)]
    [DataRow(128, 128)]
    [DataRow(129, 0)]
    public void NewLinesSendNulls(int count, int nulls)
    {
        SolosMachine sol = new(s_solos.Value);
        sol.Memory[sol.Address("NullCount")] = (byte)count;
        sol.Memory[sol.Address("OutputPort")] = 1;
        sol.Call("Commands::NewLine");
        sol.SerialSent.Should().Equal([0x0A, 0x0D, .. new byte[nulls]]);
    }

    /// <summary>
    ///  A count of the tape's delay takes 65536 passes of 24 cycles: 0.77 seconds at 2.045 MHz, without the wait states
    ///  that a Sol adds.
    /// </summary>
    [TestMethod]
    public void DelayTakesTheTimeItSays()
    {
        SolosMachine sol = new(s_solos.Value);
        ulong cycles = sol.Call("Tape::Delay", bc: 0x0100).Cycles;
        (cycles / 2.045e6).Should().BeApproximately(0.77, 0.005);
    }

    // The checksum by the comment of Tape::AddToChecksum: the complement of the byte less the old one.
    private static byte Checksum(byte[] bytes)
    {
        byte checksum = 0;
        foreach (byte value in bytes) { checksum = (byte)~(value - checksum); }
        return checksum;
    }

    private static AssemblyResult Assemble()
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Sol", "Solos.asm");
        AssemblyOptions options = new(I8080Isa.Name, SolosMachine.RomAddress, RomSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(path), path), options);
        result.Diagnostics.Should().BeEmpty();
        return result;
    }
}
