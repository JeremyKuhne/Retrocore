// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using Touki.Text;

namespace Retrocore.Tests;

/// <summary>
///  Tests for Phase 4 ("Text tapes": <c>.ENT</c> and <c>.SVT</c>) of the Sol-20 and Sol-10: strict parsing with
///  1-based line-numbered errors, phase-continuous CUTS synthesis at 1200 and 300 baud, SOLOS <c>CAT</c>/<c>XEQ</c>
///  execution, debug-target and catalog wiring, and the full TOSEC <c>[ENT]</c>/<c>[SVT]</c> corpus.
/// </summary>
[TestClass]
public sealed class SolTextTapesTests
{
    private const ushort SolosRomAddress = SolBus.PersonalityBase;
    private const int SolosRomSize = SolBus.PersonalitySize;
    private const int CyclesPerSecond = SolTiming.ClockHertz;

    private static readonly Lazy<AssemblyResult> s_solos = new(AssembleSolos);
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-sol-text-tapes-").FullName;

    /// <summary>
    ///  Deletes temporary files created by the test.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Verifies <c>.ENT</c> variants (<c>EN</c>, <c>ENT</c>, <c>ENTR</c>, <c>ENTER</c>, address jumps with gap
    ///  zero-fill, optional trailing <c>/</c>, prompt echo <c>:</c>, and trailing CP/M EOF <c>0x1A</c>) parse and
    ///  execute on a Sol-20 via SOLOS <c>XEQ</c>.
    /// </summary>
    [TestMethod]
    public void EntVariantsParseAndExecuteUnderSolos()
    {
        // Program at $0100 prints "OK" via SOLOS CharacterOut ($C019) and returns to SOLOS.
        // Jump to $0110 to leave a zero-filled gap ($010A..$010F), then store "OK" at $0110.
        string entText = string.Join(
            "\r\n",
            "",
            "en 0100",
            "0100: 06 4F CD 19 C0 06 4B CD 19 C0 C9",
            ": 0110: 5A A5",
            "");

        byte[] entBytes = [.. Encoding.ASCII.GetBytes(entText), 0x1A, 0x1A];
        IReadOnlyList<SolTapeBlock> blocks = SolTextTape.ParseEnt(entBytes, "ok-prog!1");
        blocks.Should().HaveCount(1);
        SolTapeBlock block = blocks[0];
        block.Name.Should().Be("OKPRO");
        block.Type.Should().Be(0x00);
        block.LoadAddress.Should().Be(0x0100);
        block.StartAddress.Should().Be(0x0100);
        block.BaudRate.Should().Be(1200);
        block.Data.Length.Should().Be(0x12);
        block.Data.Span.Slice(0x0B, 5).ToArray().Should().Equal(0, 0, 0, 0, 0);
        block.Data.Span[0x10].Should().Be(0x5A);
        block.Data.Span[0x11].Should().Be(0xA5);

        // Verify ENT/ENTR/ENTER forms and explicit trailing slash are accepted.
        foreach (string cmd in (string[])["ENT", "ENTR", "ENTER"])
        {
            byte[] bytes = Encoding.ASCII.GetBytes($"{cmd} 0200\nC9 /\n");
            IReadOnlyList<SolTapeBlock> parsed = SolTextTape.ParseEnt(bytes, "r");
            parsed.Should().HaveCount(1);
            parsed[0].Name.Should().Be("R");
            parsed[0].LoadAddress.Should().Be(0x0200);
            parsed[0].StartAddress.Should().Be(0x0200);
            parsed[0].Data.ToArray().Should().Equal(0xC9);
        }

        // Valid single byte at $FFFF and maximum valid 65,535-byte span ($0000..$FFFE).
        IReadOnlyList<SolTapeBlock> topByte = SolTextTape.ParseEnt(
            Encoding.ASCII.GetBytes("ENTER FFFF\r\nFFFF: AA /\r\n"),
            "top");

        topByte.Should().HaveCount(1);
        topByte[0].LoadAddress.Should().Be(0xFFFF);
        topByte[0].StartAddress.Should().Be(0xFFFF);
        topByte[0].Data.ToArray().Should().Equal(0xAA);

        IReadOnlyList<SolTapeBlock> maxSpan = SolTextTape.ParseEnt(
            Encoding.ASCII.GetBytes("ENTER 0000\r\n0000: 12\r\nFFFE: 34 /\r\n"),
            "max");

        maxSpan.Should().HaveCount(1);
        maxSpan[0].LoadAddress.Should().Be(0x0000);
        maxSpan[0].Data.Length.Should().Be(65_535);
        maxSpan[0].Data.Span[0].Should().Be(0x12);
        maxSpan[0].Data.Span[65_534].Should().Be(0x34);

        // Verify execution under SOLOS XEQ.
        // Prints "OK\r" via SOLOS CharacterOut ($C019).
        byte[] progEnt = Encoding.ASCII.GetBytes(
            "ENTR 0100\r\n0100: 06 4F CD 19 C0 06 4B CD 19 C0 C9 /\r\n");

        LevelTape tape = SolTextTape.FromEnt(progEnt, "ok");
        tape.SampleRate.Should().Be(SolTextTape.CutsSampleRate);
        tape.IsDirty.Should().BeFalse();

        SolMachine sol = CreateSol20();
        sol.Cassette1.Play(tape, "ok.ent", "ENT");
        sol.Run((ulong)(CyclesPerSecond / 2));

        TypeString(sol, "XEQ\r");
        RunUntilRow(sol, row => row.Trim() == "OK", 10 * CyclesPerSecond);
    }

    /// <summary>
    ///  Verifies malformed <c>.ENT</c> inputs throw <see cref="InvalidDataException"/> naming the exact 1-based line.
    /// </summary>
    [TestMethod]
    public void EntRejectsMalformedLinesWithOneBasedLineNumbers()
    {
        ExpectEntError("INPUT 0100\r\n0100: C9 /\r\n", "1");
        ExpectEntError("\r\n\r\n", "1");
        ExpectEntError("ENTER 0100 /\r\n", "1");
        ExpectEntError("ENTER 0100\r\n0100: 41 4 42 /\r\n", "2");
        ExpectEntError("ENTER 0100\n0100: 41\n0101: ... corrupt at 0101 ...\n/\n", "3");
        ExpectEntError("ENTER 0100\r\n0100: C9 / extra\r\n", "2");
        ExpectEntError("ENTER 0100\r\n0100: C9 /\r\n0101: 00\r\n", "3");
        ExpectEntError("ENTER FFFF\r\nFFFF: 01 02 /\r\n", "2");
        ExpectEntError("ENTER 0000\r\n0000: 12\r\nFFFF: 34 /\r\n", "3");
    }

    /// <summary>
    ///  Verifies a multi-file <c>.SVT</c> tape containing both 1200-baud and 300-baud blocks (plus an empty-size
    ///  header) lists all headers with SOLOS <c>CAT</c>, runs the second 1200-baud file via <c>XEQ</c>, and runs
    ///  the 300-baud file after <c>SET TA 1</c>.
    /// </summary>
    [TestMethod]
    public void SvtMultiFileTapeListsWithCatAndRunsBothBaudRates()
    {
        // Program 1 (1200 baud): prints "A" via $C019.
        // Empty block (size 0) in the middle.
        // Program 2 (1200 baud): prints "B" via $C019.
        // Program 3 (300 baud): prints "C" via $C019.
        string svtText = string.Join(
            "\r\n",
            "SVT1: Solace Virtual Tape Format 1",
            "L Synthetic multi-file test tape",
            "S 2",
            "B 1200",
            "C 10",
            "H FIRST 00 0006 0100 0100",
            "D 06 41 CD 19 C0 C9",
            "C 5",
            "H EMPTY 20 0000 0100 0100",
            "C 5",
            "H SEC 00 0006 0100 0100",
            "D 0642CD19C0C9",
            "B 300",
            "C 5",
            "H SLOW 00 0006 0100 0100",
            "D 06 43 CD 19 C0 C9",
            "");

        IReadOnlyList<SolTapeBlock> blocks = SolTextTape.ParseSvt(Encoding.ASCII.GetBytes(svtText));
        blocks.Should().HaveCount(4);
        blocks[0].Name.Should().Be("FIRST");
        blocks[0].BaudRate.Should().Be(1200);
        blocks[1].Name.Should().Be("EMPTY");
        blocks[1].Data.Length.Should().Be(0);
        blocks[2].Name.Should().Be("SEC");
        blocks[2].BaudRate.Should().Be(1200);
        blocks[3].Name.Should().Be("SLOW");
        blocks[3].BaudRate.Should().Be(300);

        LevelTape tape = SolTextTape.ToLevelTape(blocks);
        tape.IsDirty.Should().BeFalse();

        // 1) CAT lists all 1200-baud headers (FIRST, EMPTY, SEC).
        SolMachine catSol = CreateSol20();
        catSol.Cassette1.Play(tape, "multi.svt", "SVT");
        catSol.Run((ulong)(CyclesPerSecond / 2));
        TypeString(catSol, "CAT\r");
        RunUntil(
            catSol,
            () =>
            {
                string screen = ScreenText(catSol);
                return screen.Contains("FIRST", StringComparison.Ordinal)
                    && screen.Contains("EMPTY", StringComparison.Ordinal)
                    && screen.Contains("SEC", StringComparison.Ordinal);
            },
            25 * CyclesPerSecond);

        // 2) XEQ SEC skips FIRST and EMPTY, then loads and runs SEC (prints "B").
        SolMachine secSol = CreateSol20();
        secSol.Cassette1.Play(tape, "multi.svt", "SVT");
        secSol.Run((ulong)(CyclesPerSecond / 2));
        TypeString(secSol, "XEQ SEC\r");
        RunUntilRow(secSol, row => row.Trim() == "B", 25 * CyclesPerSecond);

        // 3) 300-baud block runs after SET TA 1.
        string slowOnly = string.Join(
            "\n",
            "SVT1: Solace Virtual Tape Format 1",
            "B 300",
            "H SLOW 00 0006 0100 0100",
            "D 06 43 CD 19 C0 C9",
            "");

        SolMachine slowSol = CreateSol20();
        slowSol.Cassette1.Play(SolTextTape.FromSvt(Encoding.ASCII.GetBytes(slowOnly)), "slow.svt", "SVT");
        slowSol.Run((ulong)(CyclesPerSecond / 2));
        TypeString(slowSol, "SET TA 1\r");
        slowSol.Run((ulong)(CyclesPerSecond / 4));
        TypeString(slowSol, "XEQ SLOW\r");
        RunUntilRow(slowSol, row => row.Trim() == "C", 12 * CyclesPerSecond);
    }

    /// <summary>
    ///  Verifies malformed <c>.SVT</c> inputs throw <see cref="InvalidDataException"/> naming the exact 1-based line.
    /// </summary>
    [TestMethod]
    public void SvtRejectsMalformedLinesWithOneBasedLineNumbers()
    {
        ExpectSvtError("SVT2: Wrong header\nH A 00 0001 0100 0100\nD 00\n", "1");
        ExpectSvtError("SVT1: Ok\nB 2400\nH A 00 0001 0100 0100\nD 00\n", "2");
        ExpectSvtError("SVT1: Ok\nH A 00 0002 0100 0100\nD 012\n", "3");
        ExpectSvtError("SVT1: Ok\nH A 00 0002 0100 0100\nD 01\nH B 00 0001 0100 0100\nD 02\n", "4");
        ExpectSvtError("SVT1: Ok\nH A 00 0002 0100 0100\nD 01\n", "4");
        ExpectSvtError("SVT1: Ok\nH A 00 0001 0100 0100\nD 01 02\n", "3");
        ExpectSvtError("SVT1: Ok\nH A 00 0001 0100 0100\nD 01 02 03\n", "3");
        ExpectSvtError("SVT1: Ok\nZ 123\n", "2");
        ExpectSvtError("SVT1: Ok\nD 00\n", "2");

        // Multi-run (>256-byte) framed block: valid passes, CRC error on Run 1 reports Run 1's exact D line.
        string run1Data = new('0', 512);
        byte run1Crc = ComputeRunChecksum(new byte[256]);
        string run2Data = "1122";
        byte run2Crc = ComputeRunChecksum([0x11, 0x22]);
        string validMultiRun = string.Join(
            "\n",
            "SVT1: MultiRun",
            "B 1200",
            "H BIG 00 0102 0100 0100",
            $"D {run1Data}",
            $"D {run1Crc:X2}", // line 5
            $"D {run2Data}",
            $"D {run2Crc:X2}",
            "");

        IReadOnlyList<SolTapeBlock> parsedMulti = SolTextTape.ParseSvt(Encoding.ASCII.GetBytes(validMultiRun));
        parsedMulti.Should().HaveCount(1);
        parsedMulti[0].Data.Length.Should().Be(258);
        parsedMulti[0].Data.Span[256].Should().Be(0x11);
        parsedMulti[0].Data.Span[257].Should().Be(0x22);

        string badRun1 = validMultiRun.Replace(
            $"D {run1Crc:X2}\n",
            $"D {(byte)(run1Crc ^ 0xFF):X2}\n",
            StringComparison.Ordinal);

        ExpectSvtError(badRun1, "5");

        // Empty-name sentinel block ("") with D 00 parses cleanly; size 0 with non-zero D reports the D line.
        IReadOnlyList<SolTapeBlock> sentinel = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: Sentinel\nH \"\" 00 0000 0000 0000\nD 00\n"));

        sentinel.Should().HaveCount(1);
        sentinel[0].Name.Should().BeEmpty();
        sentinel[0].Data.Length.Should().Be(0);

        ExpectSvtError("SVT1: BadZero\nH Z 00 0000 0000 0000\nD 55\nH NEXT 00 0001 0100 0100\nD 00\n", "3");

        // Escaped header names (\20 space, trailing \00 padding) decode cleanly; malformed escapes are rejected.
        IReadOnlyList<SolTapeBlock> escaped = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: Escaped\nH A\\20B\\00 00 0001 0100 0100\nD C9\n"));

        escaped.Should().HaveCount(1);
        escaped[0].Name.Should().Be("A B");

        ExpectSvtError("SVT1: BadEsc\nH A\\ZZ 00 0001 0100 0100\nD C9\n", "2");
        ExpectSvtError("SVT1: ShortEsc\nH A\\2 00 0001 0100 0100\nD C9\n", "2");

        // S (silence) and C (carrier), both in tenths of a second, are preserved on leading and trailing blocks.
        IReadOnlyList<SolTapeBlock> shortTiming = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: Short\nS 0\nC 5\nH ONE 00 0001 0100 0100\nD C9\nC 5\nH TWO 00 0001 0100 0100\nD C9\n"));

        IReadOnlyList<SolTapeBlock> longTiming = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: Long\nS 5\nC 5\nH ONE 00 0001 0100 0100\nD C9\nS 5\nC 20\nH TWO 00 0001 0100 0100\nD C9\nC 10\nS 5\n"));

        longTiming[0].LeadingSilenceTenths.Should().Be(5);
        longTiming[1].LeadingSilenceTenths.Should().Be(5);
        longTiming[1].LeadingCarrierTenths.Should().Be(20);
        longTiming[1].TrailingCarrierTenths.Should().Be(10);
        longTiming[1].TrailingSilenceTenths.Should().Be(5);
        // S 5 = 0.5 s = 4,800 samples at 9,600 Hz (3 * S 5 + delta C 15 + delta trailing C 5).
        (SolTextTape.ToLevelTape(longTiming).Frames - SolTextTape.ToLevelTape(shortTiming).Frames)
            .Should().BeGreaterThanOrEqualTo(3 * 4_800);

        // Baud rate change between H and D applies to subsequent data; mid-data B change is rejected.
        IReadOnlyList<SolTapeBlock> splitBaud = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: SplitBaud\nB 1200\nH MIX 00 0004 0100 0100\nB 300\nD 01 02 03 04\n"));

        splitBaud.Should().HaveCount(1);
        splitBaud[0].BaudRate.Should().Be(1200);
        splitBaud[0].DataBaudRate.Should().Be(300);

        IReadOnlyList<SolTapeBlock> fastBaud = SolTextTape.ParseSvt(
            Encoding.ASCII.GetBytes("SVT1: FastBaud\nB 1200\nH MIX 00 0004 0100 0100\nD 01 02 03 04\n"));

        SolTextTape.ToLevelTape(splitBaud).Frames
            .Should().BeGreaterThan(SolTextTape.ToLevelTape(fastBaud).Frames);

        ExpectSvtError("SVT1: MidDataBaud\nB 1200\nH MIX 00 0002 0100 0100\nD 01\nB 300\nD 02\n", "6");

        // MM carrier markers and per-byte error flags in D records are explicitly rejected.
        ExpectSvtError("SVT1: Marker\nH A 00 0002 0100 0100\nD 01 MM 02\n", "3");
        ExpectSvtError("SVT1: ErrFlag\nH A 00 0001 0100 0100\nD 01*\n", "3");
    }

    /// <summary>
    ///  Verifies <see cref="SolDebugTarget"/> launch and <c>retro/media</c> insertion for <c>.ent</c> and
    ///  <c>.svt</c> tapes, error preservation of the mounted tape, and <see cref="StartFile"/> selection.
    /// </summary>
    [TestMethod]
    public void DebugTargetAndCatalogWireEntAndSvtTapes()
    {
        string romDir = WriteDumpFolder();
        string entPath = Path.Join(_folder, "demo.ent");
        string svtPath = Path.Join(_folder, "demo.svt");
        string badEntPath = Path.Join(_folder, "bad.ent");

        File.WriteAllText(entPath, "ENTER 0100\r\n0100: C9 /\r\n");
        File.WriteAllText(svtPath, "SVT1: Demo\r\nB 1200\r\nH DEMO 00 0001 0100 0100\r\nD C9\r\n");
        File.WriteAllText(badEntPath, "ENTER 0100\r\n0100: 4 /\r\n");

        // Launch with .ent and .svt mounted.
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["cassette1"] = entPath,
            ["cassette2"] = svtPath
        });

        target.Machine.Cassette1.Info.Formats.Should().Equal("wav", "svt", "ent");
        target.Machine.Cassette1.Info.SaveFormats.Should().Equal("wav");
        target.Machine.Cassette1.Media.Should().NotBeNull();
        MediaState media1 = target.Machine.Cassette1.Media.GetValueOrDefault();
        media1.Format.Should().Be("ENT");
        media1.Changed.Should().BeFalse();
        media1.WriteProtected.Should().BeTrue();
        target.Machine.Cassette2.Media.Should().NotBeNull();
        MediaState media2 = target.Machine.Cassette2.Media.GetValueOrDefault();
        media2.Format.Should().Be("SVT");
        media2.Changed.Should().BeFalse();

        // Save in place on a mounted .ent reports readOnly/format and leaves the source file byte-identical.
        byte[] originalEntBytes = File.ReadAllBytes(entPath);
        JsonObject readOnlySave = MediaActions.Save(target.Machine.Cassette1, []);
        readOnlySave["outcome"]?.GetValue<string>().Should().Be("readOnly");
        readOnlySave["reason"]?.GetValue<string>().Should().Be("format");
        File.ReadAllBytes(entPath).Should().Equal(originalEntBytes);

        // Save As .wav writes a recording, updates Format to WAV, and leaves the original .ent untouched.
        string savedWavPath = Path.Join(_folder, "exported.wav");
        JsonObject saveAsResult = MediaActions.Save(
            target.Machine.Cassette1,
            new JsonObject { ["path"] = savedWavPath });

        saveAsResult["outcome"]?.GetValue<string>().Should().Be("saved");
        File.Exists(savedWavPath).Should().BeTrue();
        target.Machine.Cassette1.Media.GetValueOrDefault().Format.Should().Be("WAV");
        File.ReadAllBytes(entPath).Should().Equal(originalEntBytes);

        // Re-insert .ent/.svt and verify MachineConfiguration.Capture omits spurious "lock" and Restore works.
        target.DeviceAction(target.Machine.Cassette1, "insert", new JsonObject { ["path"] = entPath });
        JsonObject capturedText = MachineConfiguration.Capture(target);
        capturedText["media"]?["cassette1"]?["lock"].Should().BeNull();
        capturedText["media"]?["cassette2"]?["lock"].Should().BeNull();

        using SolDebugTarget restored = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir });
        MachineConfiguration.Restore(restored, capturedText).Should().BeEmpty();
        restored.Machine.Cassette1.Media.GetValueOrDefault().Format.Should().Be("ENT");
        restored.Machine.Cassette2.Media.GetValueOrDefault().Format.Should().Be("SVT");

        // Verify .wav mount also omits spurious "lock" in MachineConfiguration.Capture.
        target.DeviceAction(target.Machine.Cassette1, "insert", new JsonObject { ["path"] = savedWavPath });
        JsonObject capturedWav = MachineConfiguration.Capture(target);
        capturedWav["media"]?["cassette1"]?["lock"].Should().BeNull();

        // Inserting a bad .ent leaves the already-mounted tape undisturbed and reports the 1-based line.
        LevelTape? previousTape = target.Machine.Cassette1.Tape;
        Action badInsert = () => target.DeviceAction(
            target.Machine.Cassette1,
            "insert",
            new JsonObject { ["path"] = badEntPath });

        badInsert.Should().Throw<InvalidDataException>().WithMessage("*2*");
        target.Machine.Cassette1.Tape.Should().BeSameAs(previousTape);

        // Launching with a bad .ent throws ArgumentException carrying the 1-based line number.
        Action badLaunch = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["cassette1"] = badEntPath
        });

        badLaunch.Should().Throw<ArgumentException>().WithMessage("*2*");

        // Inserting a valid .svt replaces Cassette1 cleanly.
        target.DeviceAction(
            target.Machine.Cassette1,
            "insert",
            new JsonObject { ["path"] = svtPath });

        MediaState replaced = target.Machine.Cassette1.Media.GetValueOrDefault();
        replaced.Format.Should().Be("SVT");
        replaced.Changed.Should().BeFalse();

        // StartFile picks sol20 by default and allows explicit sol10.
        StartFile.Best(entPath)?.Machine.Id.Should().Be("sol20");
        StartFile.Best(svtPath)?.Machine.Id.Should().Be("sol20");
        CatalogMachine sol10 = MachineCatalog.Machines.Single(machine => machine.Id == "sol10");
        StartFile.On(entPath, sol10)?.Machine.Id.Should().Be("sol10");
        StartFile.On(svtPath, sol10)?.Machine.Id.Should().Be("sol10");
    }

    /// <summary>
    ///  Validates every <c>[ENT]</c> (213) and <c>[SVT]</c> (12) archive in the staged TOSEC Sol-20 collection,
    ///  without opening any other folders (such as <c>[ASM]</c>).
    /// </summary>
    [TestMethod]
    public void TosecCorpusValidatesAllEntAndSvtEntries()
    {
        string zipPath = GetOptionalMediaPath("tosec-sol-20-2012-04-23.zip");
        int entTotal = 0;
        int entOk = 0;
        int svtTotal = 0;
        int svtOk = 0;
        List<(string Name, string Message)> entFailures = [];

        using ZipArchive outer = ZipFile.OpenRead(zipPath);
        foreach (ZipArchiveEntry outerEntry in outer.Entries)
        {
            if (!outerEntry.FullName.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            bool isEnt = outerEntry.FullName.Contains("[ENT]", StringComparison.Ordinal);
            bool isSvt = outerEntry.FullName.Contains("[SVT]", StringComparison.Ordinal);
            if (!isEnt && !isSvt)
            {
                continue;
            }

            using ZipArchive inner = OpenNestedZip(outerEntry);
            foreach (ZipArchiveEntry innerEntry in inner.Entries)
            {
                if (isEnt && innerEntry.Name.EndsWith(".ent", StringComparison.OrdinalIgnoreCase))
                {
                    entTotal++;
                    byte[] data = ReadEntryBytes(innerEntry);
                    try
                    {
                        IReadOnlyList<SolTapeBlock> blocks = SolTextTape.ParseEnt(
                            data,
                            Path.GetFileNameWithoutExtension(innerEntry.Name));

                        blocks.Should().NotBeEmpty(innerEntry.Name);
                        entOk++;
                    }
                    catch (InvalidDataException exception)
                    {
                        entFailures.Add((innerEntry.Name, exception.Message));
                    }
                }
                else if (isSvt && innerEntry.Name.EndsWith(".svt", StringComparison.OrdinalIgnoreCase))
                {
                    svtTotal++;
                    byte[] data = ReadEntryBytes(innerEntry);
                    IReadOnlyList<SolTapeBlock> blocks = SolTextTape.ParseSvt(data);
                    blocks.Should().NotBeEmpty(innerEntry.Name);
                    svtOk++;
                }
            }
        }

        entTotal.Should().Be(213);
        entOk.Should().Be(210);
        svtTotal.Should().Be(12);
        svtOk.Should().Be(12);
        entFailures.Should().HaveCount(3);
        FailureMessage(entFailures, "ZZZ-UNK-util.b.ent").Should().Contain("228");
        FailureMessage(entFailures, "ZZZ-UNK-tassm.s.ent").Should().Contain("141");
        FailureMessage(entFailures, "ZZZ-UNK-dutil-com.ent").Should().Contain("1");
    }

    private static string FailureMessage(List<(string Name, string Message)> failures, string name) =>
        failures.Single(failure => failure.Name.Equals(name, StringComparison.OrdinalIgnoreCase)).Message;

    /// <summary>
    ///  Loads and executes <c>Sol BASIC5 (1977)(Processor Technology).ent</c> on a 48 KB Sol-20 via SOLOS
    ///  <c>XEQ</c>, runs <c>PRINT 6*7</c>, and verifies <c>42</c> appears on screen.
    /// </summary>
    [TestMethod]
    public void TosecBasic5EntRunsOnSol20()
    {
        byte[] entBytes = ReadTosecEntry("[ENT]", "Sol BASIC5 (1977)(Processor Technology).zip", ".ent");
        SolMachine sol = CreateSol20();
        sol.Cassette1.Play(SolTextTape.FromEnt(entBytes, "BASIC"), "BASIC5.ent", "ENT");
        sol.Run((ulong)(CyclesPerSecond / 2));

        TypeString(sol, "XEQ\r");
        RunUntilRow(sol, row => row.Contains("READY", StringComparison.Ordinal), 150 * CyclesPerSecond);
        sol.Run((ulong)(CyclesPerSecond / 2));

        TypeString(sol, "PRINT 6*7\r");
        RunUntilRow(sol, row => row.Trim() == "42", 5 * CyclesPerSecond);
    }

    /// <summary>
    ///  Loads and executes <c>Trek80 (19xx)(Processor Technology).ent</c> on a 48 KB Sol-20 via SOLOS <c>XEQ</c> and
    ///  verifies its sign-on text appears on screen.
    /// </summary>
    [TestMethod]
    public void TosecTrek80EntRunsOnSol20()
    {
        byte[] entBytes = ReadTosecEntry("[ENT]", "Trek80 (19xx)(Processor Technology).zip", ".ent");
        SolMachine sol = CreateSol20();
        sol.Cassette1.Play(SolTextTape.FromEnt(entBytes, "TREK"), "Trek80.ent", "ENT");
        sol.Run((ulong)(CyclesPerSecond / 2));

        TypeString(sol, "XEQ\r");
        RunUntil(
            sol,
            () => ScreenText(sol).Contains("TREK", StringComparison.OrdinalIgnoreCase),
            150 * CyclesPerSecond);
    }

    /// <summary>
    ///  Loads a real multi-file <c>.SVT</c> archive on a 48 KB Sol-20 and verifies SOLOS <c>CAT</c> lists its
    ///  programs and <c>XEQ</c> runs one of its executables.
    /// </summary>
    [TestMethod]
    public void TosecSvtProgramRunsOnSol20()
    {
        byte[] svtBytes = ReadTosecEntry("[SVT]", "Spaces Games (19xx)(Creative Computing Software).zip", ".svt");
        IReadOnlyList<SolTapeBlock> blocks = SolTextTape.ParseSvt(svtBytes);
        blocks.Should().HaveCountGreaterThanOrEqualTo(2);

        LevelTape tape = SolTextTape.ToLevelTape(blocks);
        SolMachine sol = CreateSol20();
        sol.Cassette1.Play(tape, "Spaces Games.svt", "SVT");
        sol.Run((ulong)(CyclesPerSecond / 2));

        // Execute the first program on the tape (ASTER, executable type 0x20).
        string firstName = blocks[0].Name;
        TypeString(sol, $"XEQ {firstName}\r");
        RunUntil(
            sol,
            () =>
            {
                string screen = ScreenText(sol);
                return screen.Contains("A  S  T  E  R  O  I  D", StringComparison.Ordinal)
                    && screen.Contains("PRESS SPACE BAR", StringComparison.Ordinal);
            },
            60 * CyclesPerSecond);
    }

    private string WriteDumpFolder()
    {
        string folder = Directory.CreateDirectory(Path.Join(_folder, "roms")).FullName;
        File.WriteAllBytes(Path.Join(folder, "solos.bin"), s_solos.Value.Sections[0].Bytes.ToArray());
        return folder;
    }

    private static byte ComputeRunChecksum(ReadOnlySpan<byte> run)
    {
        byte checksum = 0;
        foreach (byte value in run)
        {
            byte diff = unchecked((byte)(value - checksum));
            checksum = unchecked((byte)(0xFF - diff));
        }

        return checksum;
    }

    private static void ExpectEntError(string content, string expectedLine)
    {
        Action act = () => SolTextTape.ParseEnt(Encoding.ASCII.GetBytes(content), "test");
        act.Should().Throw<InvalidDataException>()
            .Which.Message.Should().MatchRegex($@"(?i)\bline\s+{expectedLine}\b");
    }

    private static void ExpectSvtError(string content, string expectedLine)
    {
        Action act = () => SolTextTape.ParseSvt(Encoding.ASCII.GetBytes(content));
        act.Should().Throw<InvalidDataException>()
            .Which.Message.Should().MatchRegex($@"(?i)\bline\s+{expectedLine}\b");
    }

    private static byte[] ReadTosecEntry(string folderMarker, string archiveFileName, string innerExtension)
    {
        string zipPath = GetOptionalMediaPath("tosec-sol-20-2012-04-23.zip");
        using ZipArchive outer = ZipFile.OpenRead(zipPath);
        ZipArchiveEntry outerEntry = outer.Entries.Single(
            entry => entry.FullName.Contains(folderMarker, StringComparison.Ordinal)
                && entry.Name.Equals(archiveFileName, StringComparison.OrdinalIgnoreCase));

        using ZipArchive inner = OpenNestedZip(outerEntry);
        ZipArchiveEntry innerEntry = inner.Entries.Single(entry =>
            entry.Name.EndsWith(innerExtension, StringComparison.OrdinalIgnoreCase));

        return ReadEntryBytes(innerEntry);
    }

    private static ZipArchive OpenNestedZip(ZipArchiveEntry outerEntry)
    {
        MemoryStream buffer = new();
        using Stream stream = outerEntry.Open();
        stream.CopyTo(buffer);
        buffer.Position = 0;
        return new ZipArchive(buffer, ZipArchiveMode.Read, leaveOpen: false);
    }

    private static byte[] ReadEntryBytes(ZipArchiveEntry entry)
    {
        using MemoryStream buffer = new();
        using Stream stream = entry.Open();
        stream.CopyTo(buffer);
        return buffer.ToArray();
    }

    private static string GetOptionalMediaPath(string relativePath)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_SOL_MEDIA");
        if (string.IsNullOrEmpty(folder))
        {
            Assert.Inconclusive($"Set RETROCORE_SOL_MEDIA to the folder containing {relativePath}.");
        }

        string path = Path.Join(folder, relativePath);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Missing {relativePath} in RETROCORE_SOL_MEDIA ({folder}).");
        }

        return path;
    }

    private static SolMachine CreateSol20()
    {
        SolConfiguration config = new()
        {
            Model = SolModel.Sol20,
            RamKilobytes = 48
        };

        return new SolMachine(config, new SolRoms { Personality = s_solos.Value.Sections[0].Bytes });
    }

    private static void TypeString(SolMachine sol, string text)
    {
        foreach (char character in text)
        {
            sol.Keyboard.Type(character).Should().BeTrue();
        }
    }

    private static string ScreenText(SolMachine sol)
    {
        Span<char> buffer = stackalloc char[256];
        using ValueStringBuilder builder = new(buffer);
        for (int row = 0; row < SolTiming.ActiveRows; row++)
        {
            builder.Append(sol.Display.RowText(row).TrimEnd());
            builder.AppendLine();
        }

        return builder.ToString();
    }

    private static void RunUntil(SolMachine sol, Func<bool> condition, int maxCycles)
    {
        const int Step = 4_000;
        for (int elapsed = 0; elapsed < maxCycles; elapsed += Step)
        {
            sol.Run(Step);
            if (condition())
            {
                return;
            }
        }

        Assert.Fail($"Condition was not met within {maxCycles:N0} cycles.\nScreen:\n{ScreenText(sol)}");
    }

    private static void RunUntilRow(SolMachine sol, Func<string, bool> match, int maxCycles) =>
        RunUntil(
            sol,
            () =>
            {
                for (int row = 0; row < SolTiming.ActiveRows; row++)
                {
                    if (match(sol.Display.RowText(row).TrimEnd()))
                    {
                        return true;
                    }
                }

                return false;
            },
            maxCycles);

    private static AssemblyResult AssembleSolos()
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Sol", "Solos.asm");
        AssemblyOptions options = new(I8080Isa.Name, SolosRomAddress, SolosRomSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(path), path),
            options);

        result.Diagnostics.Should().BeEmpty();
        return result;
    }
}
