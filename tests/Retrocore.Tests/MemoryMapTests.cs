// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's memory maps for bare targets: each keeps what its machine's ROM sources use, covers the RAM sizes the
///  machine takes, and the build makes a linker configuration from it and checks a program against it.
/// </summary>
[TestClass]
public sealed class MemoryMapTests
{
    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-maps-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  What a machine's ROM sources name, through its <c>&lt;machine.inc&gt;</c>, is in the reserved area the map
    ///  gives for it.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="kilobytes">Its RAM.</param>
    /// <param name="symbol">A name the machine's header gives.</param>
    /// <param name="why">The start of the reason of the area that must hold it.</param>
    [TestMethod]
    [DataRow("apple2-iiplus", 48, "InputBuffer", "the Monitor's input buffer")]
    [DataRow("apple2-iiplus", 16, "InputBuffer", "the Monitor's input buffer")]
    [DataRow("apple2-iiplus", 48, "BreakVector", "the vectors")]
    [DataRow("apple2-iiplus", 48, "UserIrqVector", "the vectors")]
    [DataRow("apple2-iiplus", 48, "TextPage1", "text and lo-res page 1")]
    [DataRow("apple2-iiplus", 48, "CharacterOut", "the ROMs: Applesoft")]
    [DataRow("apple1", 32, "InputBuffer", "the Woz Monitor's input buffer")]
    [DataRow("apple1", 4, "Keyboard", "the keyboard and display PIA")]
    [DataRow("apple1", 32, "CharacterOut", "the Woz Monitor's ROM")]
    [DataRow("apple3", 256, "TextPage", "text page 1")]
    [DataRow("apple3", 256, "KBD", "I/O and the slots")]
    [DataRow("apple3", 256, "ZPREG", "the boot ROM")]
    [DataRow("pet4032", 32, "SCREEN", "the screen")]
    [DataRow("pet4032", 32, "PIA1_PA", "the PIAs and the VIA")]
    [DataRow("pet2001", 8, "VIA_ORB", "the PIAs and the VIA")]
    [DataRow("pet4032", 32, "KernalCharacterOut", "the Kernal's ROM")]
    [DataRow("bbcb", 32, "USERV", "the MOS's vectors")]
    [DataRow("bbcb", 32, "KEYBOARD_BUFFER", "the MOS's VDU, cassette and keyboard")]
    [DataRow("bbca", 16, "SOUND_WORKSPACE", "the MOS's sound")]
    [DataRow("bbcb", 32, "NMI_ROUTINE", "the MOS's sound")]
    [DataRow("bbcb", 32, "SHEILA", "the I/O pages")]
    [DataRow("bbcb", 32, "OSRDCH", "the MOS's ROM: its entry points")]
    [DataRow("apple2gs", 4352, "InputBuffer", "the Monitor's input buffer")]
    [DataRow("apple2gs", 4352, "UserIrqVector", "the vectors")]
    [DataRow("apple2gs", 4352, "MemoryState", "the soft switches")]
    [DataRow("apple2gs-rom03", 5248, "CharacterOut", "the ROM: Applesoft")]
    [DataRow("sol20", 48, "CharacterOut", "the personality module ROM")]
    [DataRow("sol20", 48, "ScreenMemory", "the display RAM")]
    [DataRow("sol10", 1, "SystemRam", "SOLOS's variables")]
    [DataRow("sol10", 1, "StackTop", "the top of SOLOS's stack")]
    public void MapsKeepWhatTheRomSourcesUse(string machine, int kilobytes, string symbol, string why)
    {
        string cpu = CatalogMachine.Find(machine)?.Cpu?.Name ?? "6502";
        string end = cpu == "8080" ? "ret" : "rts";
        TargetBuild build = Build(machine, kilobytes, $".include <machine.inc>\n    {end}\n", cpu: cpu);
        build.Result.Symbols.TryGetValue(symbol, out long value).Should().BeTrue($"{machine}'s header gives {symbol}");
        MemoryMap map = build.Map ?? throw new AssertFailedException($"{machine} has no memory map.");
        map.Reserved.Should().Contain(area => area.Contains((int)value) && (area.Why ?? "").StartsWith(why, StringComparison.Ordinal),
            $"{symbol} (${value:X4}) is in the area for {why} in {Path.GetFileName(map.File)}");
    }

    /// <summary>
    ///  Each machine has a map for every RAM size it takes, whose free RAM is within the RAM the size has, and at its
    ///  default RAM the program loads where its launch loads one.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="sizes">The RAM sizes its launch takes, the default first.</param>
    [TestMethod]
    [DataRow("apple2-iiplus", new[] { 48, 32, 16 })]
    [DataRow("apple1", new[] { 4, 8, 16, 32 })]
    [DataRow("apple3", new[] { 256, 128, 512 })]
    [DataRow("pet4032", new[] { 32, 16, 8, 4 })]
    [DataRow("pet2001", new[] { 8, 4, 16, 32 })]
    [DataRow("bbcb", new[] { 32 })]
    [DataRow("bbca", new[] { 16 })]
    [DataRow("apple2gs", new[] { 4352, 256 })]
    [DataRow("apple2gs-rom03", new[] { 5248, 1152 })]
    [DataRow("sol20", new[] { 48, 32, 16, 8, 0 })]
    public void MapsCoverTheRamSizes(string machine, int[] sizes)
    {
        string cpu = CatalogMachine.Find(machine)?.Cpu?.Name ?? "6502";
        string end = cpu == "8080" ? "ret" : "rts";
        foreach (int kilobytes in sizes)
        {
            TargetBuild build = Build(machine, kilobytes, $"    {end}\n", cpu: cpu);
            MemoryMap map = build.Map ?? throw new AssertFailedException($"{machine} with {kilobytes}K has no memory map.");

            if (machine == "sol20" && kilobytes == 0)
            {
                map.Free.Should().OnlyContain(area => area.Start >= 0xCAB4 && area.End < 0xCC00, "0K Sol-20 uses onboard user RAM");
                map.Load.Should().Be(0xCAB4);
                continue;
            }

            // The Apple III's RAM above 48K is banked; a bare program's addresses reach bank 0 and the system bank.
            int top = Math.Min(kilobytes * 1024, 0xC000) - 1;
            map.Free.Max(area => area.End).Should().BeLessThanOrEqualTo(top, $"{machine} with {kilobytes}K has RAM to ${top:X4}");
            map.Free.Should().OnlyContain(area => area.End < 0xC000, "free RAM is below the I/O and ROMs");
            if (kilobytes == sizes[0])
            {
                map.Load.Should().Be(CatalogMachine.Find(machine)?.LoadAddress, "a bare program loads where its launch loads one");
            }
        }
    }

    /// <summary>
    ///  A target whose machine has a map links by one made from it, written to <c>obj/&lt;target&gt;/memory.cfg</c>:
    ///  its sections from the load address and its zero page in the largest run of free bytes.
    /// </summary>
    [TestMethod]
    public void TheBuildMakesALinkerConfigurationFromTheMap()
    {
        TargetBuild build = Build("apple2-iiplus", 48, """
            .section ZEROPAGE
            Pointer:
                .res 2
            .section CODE
            Start:
                lda Pointer
                rts
            .section BSS
            Scratch:
                .res 10
            """);

        File.ReadAllText(Path.Join(_folder, "obj", "t", "memory.cfg")).Should()
            .Contain("ZP: start = $06, size = $04,").And.Contain("RAM: start = $6000, size = $A000, file = %O;");

        build.Result.Symbols["Pointer"].Should().Be(0x06);
        build.Result.Symbols["Start"].Should().Be(0x6000);
        File.ReadAllBytes(build.Binary).Should().Equal(0xA5, 0x06, 0x60);
        build.Result.Symbols["Scratch"].Should().Be(0x6003);
    }

    /// <summary>
    ///  A section in a reserved area fails the build, naming the section, the area and the target, and how far over
    ///  its free RAM the program runs; the target's <c>memoryMap</c> can free the area.
    /// </summary>
    [TestMethod]
    public void ReservedAreasFailTheBuildUnlessTheTargetFreesThem()
    {
        Write("link.cfg", """
            MEMORY { SCREEN: start = $0400, size = $0400, file = %O; }
            SEGMENTS { CODE: load = SCREEN, type = ro; }
            """);

        const string Linked = "\"linkerConfiguration\": \"link.cfg\"";
        string screen = Error(() => Build("apple2-iiplus", 48, ".section CODE\n    rts\n", Linked));
        screen.Should().Contain("target t: apple2-48k.map.json:" + Environment.NewLine);
        screen.Should().EndWith(
            "section CODE ($0400) overlaps text and lo-res page 1, the screen, with the screen holes the cards use ($0400-$07FF) on target t.");

        const string Freed = Linked + ", \"memoryMap\": { \"free\": [{ \"start\": \"$0400\", \"end\": \"$07FF\" }] }";
        TargetBuild freed = Build("apple2-iiplus", 48, ".section CODE\n    rts\n", Freed);
        ProjectBuild.Image(freed).Address.Should().Be(0x0400);

        string over = Error(() => Build("apple1", 4, ".section CODE\n    .res 3400\n"));
        over.Should().Contain("section CODE ($0300-$1047) overlaps addresses with no RAM, as the machine has 4K from $0000 ($1000-$BFFF) on target t.");
        over.Should().EndWith(
            "The program does not fit: from $0300 its sections take 3400 bytes (CODE 3400), and the free RAM there ends at $0FFF, 3328 bytes, so it is 72 bytes over.");
    }

    /// <summary>
    ///  A TI-99/4A program that fits only the memory expansion's RAM fails on the console alone, naming the console's
    ///  bytes it would overlap, and builds at <c>$A000</c> with the target's <c>memoryExpansion</c>.
    /// </summary>
    /// <param name="option">The option's value, as the launch takes it.</param>
    [TestMethod]
    [DataRow("true")]
    [DataRow("\"true\"")]
    [DataRow("\"16-bit\"")]
    [DataRow("\"ams-1m\"")]
    public void TheMemoryExpansionChoosesTheTi99sMap(string option)
    {
        const string Source = ".section CODE\n    idle\n.section BSS\n    .res 200\n";
        Error(() => Build("ti99-4a", 32, Source, cpu: "tms9900")).Should()
            .Contain("ti99.map.json:", "the launch does not read ramKilobytes")
            .And.Contain("overlaps the GPL status block")
            .And.EndWith("the free RAM there ends at $836F, 112 bytes, so it is 90 bytes over.");

        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "maps", "cpu": "tms9900", "sources": ["main.s"],
              "targets": { "t": { "machine": "ti99-4a", "environment": "bare",
                "options": { "memoryExpansion": {{option}} } } } }
            """);

        TargetBuild expanded = ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
        expanded.Map?.Load.Should().Be(0xA000);
        ProjectBuild.Image(expanded).Address.Should().Be(0xA000);
        expanded.Result.Symbols["RC_RAM_KB"].Should().Be(32);
    }

    /// <summary>
    ///  An 8088's program has the 64K segment its map gives, or its target's <c>memoryMap</c>, which must be in RAM that
    ///  the BIOS doesn't keep, and it is assembled at offsets in it.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="kilobytes">Its RAM.</param>
    /// <param name="given">The target's segment, or null for the map's.</param>
    /// <param name="segment">The segment it has, or 0 when that is not all RAM.</param>
    [TestMethod]
    [DataRow("ibmpc", 640, null, 0x1000)]
    [DataRow("ibmpc", 128, null, 0x1000)]
    [DataRow("ibmpc", 96, null, 0)]
    [DataRow("ibmpc", 96, "$0800", 0x0800)]
    [DataRow("ibmpc", 640, "$9000", 0x9000)]
    [DataRow("ibmpc", 640, "$9001", 0)]
    [DataRow("ibmpcxt", 256, null, 0x1000)]
    [DataRow("ibmpcat", 256, null, 0x1000)]
    [DataRow("clone286", 256, null, 0x1000)]
    [DataRow("pcjr", 128, null, 0x0800)]
    [DataRow("pcjr", 64, null, 0)]
    [DataRow("tandy1000", 640, null, 0x1000)]
    [DataRow("tandy1000sx", 256, null, 0x1000)]
    [DataRow("tandy1000", 128, null, 0x0800)]
    [DataRow("tandy1000", 128, "$1000", 0)]
    [DataRow("tandy1000", 640, "$9000", 0)]
    public void ThePcsProgramsHaveASegment(string machine, int kilobytes, string? given, int segment)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "maps", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare", "options": { "ramKilobytes": {{kilobytes}} }{{(given is null ? "" : $", \"memoryMap\": {{ \"segment\": \"{given}\" }}")}} } } }
            """);

        Write("main.s", ".section CODE\n    mov si,Text\n    ret\nText:\n    .byte 1\n");
        ProjectTarget target = RetrocoreProject.Load(_folder).Target("t");
        if (segment == 0)
        {
            Error(() => ProjectBuild.Build(target)).Should().Contain("its program has the 64K from $").And.Contain("give it more RAM");
            return;
        }

        TargetBuild build = ProjectBuild.Build(target);
        (build.Map?.Segment).Should().Be(segment);
        (build.Map?.Base).Should().Be(segment * 16);
        File.ReadAllBytes(build.Binary).Should().Equal(0xBE, 0x04, 0x01, 0xC3, 1);
        File.ReadAllText(build.MapFile).Should().Contain($"\nload $0100-$0104 (5 bytes)\nsegment ${segment:X4}\nentry $0100\n");
    }

    /// <summary>
    ///  A program that runs past its segment, through its stack, fails the build, as one that a linker configuration of
    ///  its own puts past the segment does, and a machine without segments takes none.
    /// </summary>
    [TestMethod]
    public void ASegmentsEndIsTheProgramsEnd()
    {
        Error(() => Build("ibmpc", 640, ".section CODE\n    ret\n.section BSS\n    .res $FD00\n", cpu: "8088")).Should()
            .Contain("overlaps the program's stack").And.EndWith("so it is 1 bytes over.");

        Write("link.cfg", """
            MEMORY { RAM: start = $0100, size = $20000, file = %O; }
            SEGMENTS { CODE: load = RAM, type = ro; BSS: load = RAM, type = bss, start = $FFF0; }
            """);

        Write("retrocore.json", """
            { "sdk": "1", "name": "maps", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "ibmpc", "environment": "bare", "linkerConfiguration": "link.cfg" } } }
            """);

        Write("main.s", ".section CODE\n    ret\n.section BSS\n    .res $20\n");
        Error(() => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"))).Should()
            .Contain("section BSS ends at $1000F, past the 64K segment");

        Write("retrocore.json", """
            { "sdk": "1", "name": "maps", "cpu": "8088", "sources": ["main.s"], "entry": "Far",
              "targets": { "t": { "machine": "ibmpc", "environment": "bare" } } }
            """);

        Write("main.s", "Far = $10100\n    ret\n");
        Error(() => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"))).Should()
            .Contain("the entry 'Far', $10100, is past the program's 64K segment");

        Write("retrocore.json", """
            { "sdk": "1", "name": "maps", "cpu": "6502", "sources": ["main.s"],
              "targets": { "t": { "machine": "pet4032", "environment": "bare", "memoryMap": { "segment": "$1000" } } } }
            """);

        Error(() => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"))).Should()
            .Contain("its CPU has no segments, so its 'memoryMap' cannot give 'segment'");
    }

    /// <summary>
    ///  A zero-page section outside the bytes the map gives a program fails the build.
    /// </summary>
    [TestMethod]
    public void ZeroPageTheMachineKeepsFailsTheBuild()
    {
        Write("link.cfg", """
            MEMORY { ZP: start = $20, size = $10, file = ""; RAM: start = $6000, size = $1000, file = %O; }
            SEGMENTS { ZEROPAGE: load = ZP, type = zp; CODE: load = RAM, type = ro; }
            """);

        Error(() => Build("apple2-iiplus", 48, ".section ZEROPAGE\n    .res 2\n.section CODE\n    rts\n", "\"linkerConfiguration\": \"link.cfg\""))
            .Should().EndWith(
                "section ZEROPAGE ($0020-$0021) uses zero page $20-$21, which the memory map leaves to the machine; a program may use $06-$09, $FA-$FD on target t.");
    }

    /// <summary>
    ///  A target's <c>memoryMap</c> may move the load address and replace the zero page; one that loads outside
    ///  free RAM, or changes a map its machine lacks, or is malformed, is an error.
    /// </summary>
    [TestMethod]
    public void TargetsChangeTheirMaps()
    {
        TargetBuild moved = Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"load\": \"$0800\", \"zeroPage\": [\"$EB-$EF\"] }");
        ProjectBuild.Image(moved).Address.Should().Be(0x0800);
        moved.Map?.ZeroPage.Should().Equal(new MemoryArea(0xEB, 0xEF));

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"load\": \"$0400\" }")).Should().EndWith(
            "target t: its program loads at $0400, which its memory map does not give as free RAM.");

        Error(() => Build("trs80-model3", 48, "    ret\n", "\"memoryMap\": { \"load\": \"$7000\" }", cpu: "z80")).Should().EndWith(
            "target t gives 'memoryMap', but the SDK has no memory map for trs80-model3 in the 'bare' environment to change.");

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"reserved\": [{ \"start\": \"$6000\", \"end\": \"$60FF\" }] }"))
            .Should().EndWith("must say why.");

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"free\": 1 }")).Should().EndWith(
            "target t's 'memoryMap' 'free' must be a list of areas.");
    }

    /// <summary>
    ///  A target's zero page merges runs that touch, so the made configuration's zero page is the largest of them; a
    ///  zero page of nothing, or free areas in the zero page, are errors; and the made configuration is there when the
    ///  map's check fails.
    /// </summary>
    [TestMethod]
    public void ZeroPageOverridesMergeAndTheConfigurationOutlivesAFailure()
    {
        TargetBuild merged = Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"zeroPage\": [\"$06\", \"$07\", \"$08-$0B\", \"$0A\"] }");
        merged.Map?.ZeroPage.Should().Equal(new MemoryArea(0x06, 0x0B));
        File.ReadAllText(Path.Join(_folder, "obj", "t", "memory.cfg")).Should().Contain("ZP: start = $06, size = $06,");

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"zeroPage\": [] }")).Should().EndWith(
            "'zeroPage' must give at least one byte a program may use.");

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"zeroPage\": [\"$06-$100\"] }")).Should().EndWith(
            "in target t's 'memoryMap' 'zeroPage', '$06-$100' must be a byte or a run of them, such as \"$06-$09\".");

        Error(() => Build("apple2-iiplus", 48, "    rts\n", "\"memoryMap\": { \"free\": [{ \"start\": \"$0050\", \"end\": \"$0060\" }] }"))
            .Should().EndWith("the zero page is given by 'zeroPage', not as free or reserved areas.");

        File.Delete(Path.Join(_folder, "obj", "t", "memory.cfg"));
        _ = Error(() => Build("apple1", 4, ".section CODE\n    .res 3400\n"));
        File.ReadAllText(Path.Join(_folder, "obj", "t", "memory.cfg")).Should().Contain("from apple1-4k.map.json");
    }

    /// <summary>
    ///  A machine whose family has maps but none for its RAM is an error; one with no maps builds as before.
    /// </summary>
    [TestMethod]
    public void MissingMapsForARamSizeAreErrors()
    {
        Error(() => Build("apple2-iie", 64, "    rts\n")).Should().EndWith(
            "target t: the SDK has no memory map for apple2-iie with 64K in the 'bare' environment.");

        TargetBuild unmapped = Build("trs80-model3", 48, "    ret\n", cpu: "z80");
        unmapped.Map.Should().BeNull();
        ProjectBuild.Image(unmapped).Address.Should().Be(0x7000);
    }

    /// <summary>
    ///  Every map the SDK ships reads, in each environment's folder, which checks that it accounts for every address
    ///  from <c>$0100</c> once, and gives a description and a zero page; each is named for machines that run its
    ///  environment.
    /// </summary>
    [TestMethod]
    public void EveryShippedMapReads()
    {
        Dictionary<string, int> counts = new()
        {
            // The Apple II at 3 sizes, the Apple-1 at 4, the Apple III, the PET at 4, the BBC Micro at 2,
            // the TI-99/4A without the memory expansion and with it, the Apple IIgs, the IBM PC,
            // the PCjr, the Tandy 1000 at 2 sizes, the Sol-20 at 5 sizes, and the Sol-10.
            ["bare"] = 27,

            // The Apple-1 at 4 sizes.
            ["wozmon"] = 4,

            // The Apple II Plus and IIe with 48K, which DOS 3.3 as the SDK builds it runs on, and the Apple II, whose
            // HELLO is Integer BASIC's.
            ["dos33"] = 2,

            // The BBC Micro model B, and the model A with the disk interface.
            ["dfs"] = 2,

            // The PET at 4 sizes, the 64, and the VIC-20 at 6, one for each RAM expansion.
            ["basic"] = 11,

            // The Apple III.
            ["sos"] = 1,

            // The II Plus with its language card and the IIe, as a system file and as the BIN file BASIC.SYSTEM runs.
            ["prodos"] = 2,

            // The TRS-80 Model I with Level II and the Model III, each at 3 sizes.
            ["level2"] = 6,

            // The Model III with 48K, under LDOS, and the Model 4 and 4P, under TRSDOS 6.
            ["trsdos"] = 3,

            // Five map files: the CoCo 1 and 2 share the 16K and 64K ones, the CoCo 1 has a 32K one, and the CoCo 3 two.
            ["colorbasic"] = 5,

            // The same machines and sizes, with Disk BASIC.
            ["diskbasic"] = 5,

            // The Kaypro II, the Model 4, the Altair and the IMSAI with 64K, and the Apple II with the SoftCard.
            ["cpm"] = 5,

            // The IBM PC, the PCjr and the Tandy 1000.
            ["msdos"] = 3,

            // The Sol-20 at 5 sizes and the Sol-10 under SOLOS.
            ["solos"] = 6
        };

        string environments = Path.Join(SdkModules.SdkDirectory, "1", "environments");
        Directory.GetDirectories(environments).Select(Path.GetFileName).Should().BeEquivalentTo(counts.Keys);
        foreach ((string environment, int count) in counts)
        {
            string[] files = Directory.GetFiles(Path.Join(environments, environment), "*.map.json");
            files.Should().HaveCount(count, environment);
            foreach (string file in files)
            {
                MemoryMap map = MemoryMap.Read(file);
                map.Description.Should().NotBeNullOrWhiteSpace(file);
                // A map gives the bytes of zero page a program may use where the CPU has one, the 6502 family's; a cpm
                // program runs on a Z80 or 8080, the SoftCard's on the Apple II too.
                string name = Path.GetFileName(file)[..^".map.json".Length];
                bool zeroPage = environment != "cpm" && CatalogMachine.All.Any(machine => machine.Cpu?.Runs(ProjectCpu.Mos6502) == true && (name == machine.Id || name.StartsWith(machine.Id + "-", StringComparison.Ordinal) || name.StartsWith(machine.Family + "-", StringComparison.Ordinal) || name == machine.Family));
                if (zeroPage) { map.ZeroPage.Should().NotBeEmpty(file); }
                else { map.ZeroPage.Should().BeEmpty(file); }

                // Each map is for machines that run its environment, by a catalog id or a family.
                CatalogMachine.All.Should().Contain(
                    machine => ProjectTarget.Runs(machine, environment) && (name == machine.Id || name == machine.Family || name.StartsWith(machine.Id + "-", StringComparison.Ordinal) || name.StartsWith(machine.Family + "-", StringComparison.Ordinal)),
                    file);
            }
        }
    }

    /// <summary>
    ///  The Woz Monitor is the Apple-1's bare environment as well, so each <c>wozmon</c> map is its <c>bare</c> map but
    ///  for its description: the same load address, free RAM, zero page and reserved areas.
    /// </summary>
    [TestMethod]
    public void WozmonMapsAreTheBareApple1Maps()
    {
        string environments = Path.Join(SdkModules.SdkDirectory, "1", "environments");
        foreach (string file in Directory.GetFiles(Path.Join(environments, "wozmon"), "*.map.json"))
        {
            MemoryMap wozmon = MemoryMap.Read(file);
            MemoryMap bare = MemoryMap.Read(Path.Join(environments, "bare", Path.GetFileName(file)));
            (wozmon.Load, wozmon.Free, wozmon.ZeroPage, wozmon.Reserved).Should().BeEquivalentTo(
                (bare.Load, bare.Free, bare.ZeroPage, bare.Reserved), options => options.WithStrictOrdering(), file);

            wozmon.Description.Should().Contain("wozmon", file);
        }
    }

    /// <summary>
    ///  A 65C816's target may put its program in another bank with its own linker configuration: the map checks bank
    ///  <c>$00</c>'s sections and not those, wherever in their bank they are, and nor does the memory guard.
    /// </summary>
    [TestMethod]
    public void SectionsInOtherBanksAreNotChecked()
    {
        Write("banks.cfg", """
            MEMORY {
                FAR: start = $02D000, size = $1000, file = %O;
                DATA: start = $2000, size = $1000, file = "";
            }
            SEGMENTS {
                CODE: load = FAR, type = ro;
                BSS: load = DATA, type = bss;
            }
            """);

        const string Source = """
            .section CODE
            There:
                rtl
            .section BSS
                .res 2
            """;

        TargetBuild build = Build("apple2gs", 4352, Source, "\"linkerConfiguration\": \"banks.cfg\"", "w65c816");
        build.Result.Symbols["There"].Should().Be(0x2_D000);
        build.Segments.Select(segment => segment.Address).Should().Equal(0x2_D000);
        MemoryMap map = build.Map ?? throw new AssertFailedException("The Apple IIgs has a memory map.");
        MemoryGuard guard = new(map, [.. build.Segments, (0x2000, new byte[1])], stackPage: false);
        guard.Watches.Should().BeTrue();
        guard.Check(0x2_D000, 0x01FF, 0x03F0, 0x00).Should().BeNull("only bank $00's code is watched");
        guard.Check(0xD000, 0x01FF, 0x03F0, 0x00).Should().BeNull("the ROM's code is not the program's");
        guard.Check(0x2000, 0x01FF, 0x03F0, 0x00).Should().NotBeNull("a program in bank $00 is watched");
    }

    private TargetBuild Build(string machine, int kilobytes, string source, string? fields = null, string cpu = "6502")
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "maps", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare", "options": { "ramKilobytes": {{kilobytes}} }{{(fields is null ? "" : ", " + fields)}} } } }
            """);

        Write("main.s", source);
        return ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("t"));
    }

    private void Write(string path, string text)
    {
        string file = Path.Join(_folder, path);
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
    }

    private static string Error(Action action)
    {
        try
        {
            action();
        }
        catch (ProjectException exception)
        {
            return exception.Message;
        }

        throw new AssertFailedException("Expected a ProjectException.");
    }
}
