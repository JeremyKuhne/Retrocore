// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Machines.Apple2gs;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A launch with <c>project</c> and <c>target</c> builds the target as <c>retrocore build</c> does and debugs it on
///  the target's machine, with its options and cards.
/// </summary>
[TestClass]
public sealed class ProjectLaunchTests
{
    // A live PET LOAD reads the tape's leader and header in the machine's time before Skip can take the data: about
    // 10.2 million cycles, some 5 s of a Release run alone, and over the default 30 s while other suites share the
    // host.
    private static readonly TimeSpan s_tapeHeaderWait = TimeSpan.FromSeconds(120);

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-launch-" + Guid.NewGuid().ToString("N"));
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
    ///  The launch builds the target into its artifacts, loads it on the target's machine, stops at its entry, and
    ///  binds breakpoints in its sources.
    /// </summary>
    [TestMethod]
    public void ProjectLaunchDebugsTheTarget()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "apple2": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        string main = Write("src/main.s", "DATA:\n    .byte 1\nSTART:\n    lda DATA\n    rts\n");

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("apple2"));
        File.Exists(Path.Join(_folder, "artifacts", "apple2", "hello.bin")).Should().BeTrue();
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$6001");

        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "START"
        }).String("result").Should().StartWith("$6001");

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        JsonObject trace = client.Request("stackTrace", new JsonObject { ["threadId"] = 1 });
        ((string?)trace["stackFrames"]?[0]?["source"]?["path"]).Should().Be(main);
    }

    /// <summary>
    ///  A standalone source may name only the machine's CPUs, while macro-only dialects and a SoftCard remain usable.
    /// </summary>
    [TestMethod]
    public void StandaloneSourceChecksMachineCpus()
    {
        string source = Write("main.s", ".cpu M6800\nldaa #$42");
        JsonObject launch = new()
        {
            ["machine"] = "apple2",
            ["model"] = "iiplus",
            ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
            ["controllers"] = false,
            ["sound"] = "off",
            ["source"] = source
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", launch).Should().Contain(".cpu M6800").And.Contain("CPU");

        Write("switch.inc", ".cpu M6800");
        Write("main.s", ".include \"switch.inc\"\nldaa #$42");
        client.Fails("launch", launch).Should().Contain("switch.inc").And.Contain(".cpu M6800");

        Write("main.s", ".cpu Z80\nret");
        client.Fails("launch", launch).Should().Contain(".cpu Z80").And.Contain("CPU");
        launch["softCard"] = 4;
        client.Request("launch", launch);
        Write("main.s", ".cpu I8085\nnop");
        client.Fails("launch", launch).Should().Contain(".cpu I8085");
        Write("main.s", ".cpu Mos6502\nnop\n.cpu Z80\nret");
        client.Request("launch", launch);

        launch.Remove("softCard");
        Write("main.s", ".cpu Pcode\n.cpu Mos6502\nrts");
        client.Request("launch", launch);
        Write("main.s", ".if 0\n.cpu M6800\n.endif\nrts");
        client.Request("launch", launch);
        Write("main.s", ".cpu NoSuchCpu\nnop");
        client.Fails("launch", launch).Should().Contain("Expected '.cpu'");

        launch["dialect"] = "ca65";
        Write("main.s", ".setcpu \"65C02\"\nnop");
        client.Fails("launch", launch).Should().Contain("Rockwell65C02");
        launch["model"] = "iie-enhanced";
        client.Request("launch", launch);
    }

    /// <summary>
    ///  A name known to assembly does not make the W65C816 available to a launch or turn a high load into low RAM.
    /// </summary>
    [TestMethod]
    public void StandaloneLaunchRejectsW65C816SourcesAndHighRawLoads()
    {
        string source = Write("main.s", ".cpu W65C816\n    jml $128000");
        JsonObject launch = new()
        {
            ["machine"] = "apple2",
            ["model"] = "iiplus",
            ["controllers"] = false,
            ["sound"] = "off",
            ["bootSeconds"] = 0,
            ["source"] = source
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", launch).Should().Contain(".cpu W65C816").And.Contain("this machine lacks");

        launch.Remove("source");
        string binary = Path.Join(_folder, "main.bin");
        File.WriteAllBytes(binary, [0x5C, 0x00, 0x80, 0x12]);
        launch["program"] = binary;
        launch["loadAddress"] = 0x128000;
        client.Fails("launch", launch).Should().Contain("$128000").And.Contain("outside the CPU's addresses");
        launch["loadAddress"] = 0xFFFE;
        client.Fails("launch", launch).Should().Contain("$10001").And.Contain("outside the CPU's addresses");

        launch["dos"] = "3.3";
        client.Fails("launch", launch).Should().Contain("linear 16-bit address range");
    }

    /// <summary>
    ///  An 8080 source runs on the Z80 SoftCard, including addresses translated into the Apple's main RAM.
    /// </summary>
    [TestMethod]
    public void Standalone8080SourceRunsOnSoftCard()
    {
        string source = Write("main.s", ".cpu I8080\n.org $FE00\nmvi a,$42\nnop");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "apple2",
            ["model"] = "iiplus",
            ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
            ["controllers"] = false,
            ["sound"] = "off",
            ["softCard"] = 4,
            ["loadAddress"] = 0xFE00,
            ["source"] = source
        });

        client.Request("configurationDone", []);
        client.Event("stopped").Int("threadId").Should().Be(4);
        Register("PC").Should().StartWith("$FE00");
        client.Request("next", new JsonObject { ["threadId"] = 4, ["granularity"] = "instruction" });
        client.Event("stopped").Int("threadId").Should().Be(4);
        Register("A").Should().StartWith("$42");

        string Register(string name)
        {
            JsonObject trace = client.Request("stackTrace", new JsonObject { ["threadId"] = 4 });
            int frame = trace["stackFrames"]?[0]?["id"]?.GetValue<int>() ?? throw new AssertFailedException("No SoftCard frame.");
            JsonObject arguments = new() { ["expression"] = name, ["frameId"] = frame };
            return client.Request("evaluate", arguments).String("result") ?? throw new AssertFailedException($"No value for {name}.");
        }
    }

    /// <summary>
    ///  Standalone launches accept native and compatible subset CPUs on the supported machine families.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="cpu">The source's CPU.</param>
    /// <param name="instruction">An instruction for that CPU.</param>
    [TestMethod]
    [DataRow("apple2-iiplus", "Mos6502", "nop")]
    [DataRow("apple2-iie-enhanced", "65SC02", "stz $00")]
    [DataRow("trs80-model1-level2", "I8080", "nop")]
    [DataRow("altair", "I8080", "nop")]
    [DataRow("imsai", "I8080", "nop")]
    [DataRow("coco2", "M6809", "nop")]
    [DataRow("osi400-6800", "M6800", "nop")]
    public void StandaloneSourceAcceptsCompatibleCpu(string machine, string cpu, string instruction)
    {
        CatalogMachine catalog = CatalogMachine.Find(machine) ?? throw new AssertFailedException(machine);
        string source = Write("main.s", $".cpu {cpu}\n{instruction}");
        JsonObject launch = new()
        {
            ["machine"] = catalog.Machine,
            ["model"] = catalog.Model,
            ["rom"] = catalog.Rom,
            ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
            ["controllers"] = false,
            ["sound"] = "off",
            ["source"] = source
        };

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", launch);
        client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result")
            .Should().StartWith($"${catalog.LoadAddress:X}");
    }

    /// <summary>
    ///  A bare target launches on a machine of each family at the address the build loaded it, and the launch says
    ///  which machine it started.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="cpu">The project's CPU.</param>
    /// <param name="instruction">An instruction for it.</param>
    [TestMethod]
    [DataRow("apple2-iie-enhanced", "6502", "rts")]
    [DataRow("apple2-ii", "6502", "rts")]
    [DataRow("apple1", "6502", "rts")]
    [DataRow("apple3", "6502", "rts")]
    [DataRow("pet4032", "6502", "rts")]
    [DataRow("bbcb", "6502", "rts")]
    [DataRow("atari800", "6502", "rts")]
    [DataRow("coco2", "6809", "rts")]
    [DataRow("trs80-model1-level2", "z80", "ret")]
    [DataRow("trs80-model4", "z80", "ret")]
    [DataRow("altair", "8080", "ret")]
    [DataRow("imsai", "8080", "ret")]
    [DataRow("osi400-6502", "6502", "rts")]
    [DataRow("osi400-6800", "6800", "rts")]
    public void EachMachineLoadsWhereTheBuildPlacedIt(string machine, string cpu, string instruction)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "one", "cpu": "{{cpu}}", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        Write("main.s", instruction);
        CatalogMachine catalog = CatalogMachine.Find(machine) ?? throw new AssertFailedException(machine);
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launched = client.Request("launch", Launch("t"));
        client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result")
            .Should().StartWith($"${catalog.LoadAddress:X}");

        ((string?)launched["project"]?["catalogMachine"]).Should().Be(machine);
        ((string?)launched["project"]?["machine"]).Should().Be(catalog.Machine);
        ((string?)launched["project"]?["model"]).Should().Be(catalog.Model);
        ((string?)launched["project"]?["rom"]).Should().Be(catalog.Rom);
        ((int?)launched["project"]?["entry"]).Should().Be(catalog.LoadAddress);
    }

    /// <summary>
    ///  A target whose code is for the 6309 has it in its Color Computer without asking; a launch may put it under a
    ///  6809 target, but not the 6809 under a 6309 one.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="cpu">The launch's <c>cpu</c>, or null for none.</param>
    /// <param name="fitted">The number of the CPU the machine has, or null when the launch is refused.</param>
    [TestMethod]
    [DataRow("old", null, "6809")]
    [DataRow("old", "6309", "6309")]
    [DataRow("new", null, "6309")]
    [DataRow("new", "6309", "6309")]
    [DataRow("new", "6809", null)]
    public void ColorComputerHasTheTargetsCpu(string target, string? cpu, string? fitted)
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6809", "sources": ["main.s"], "targets": {
                "old": { "machine": "coco2", "environment": "bare" },
                "new": { "machine": "coco2", "environment": "bare", "cpu": "6309" } } }
            """);

        Write("main.s", "rts");
        JsonObject launch = Launch(target);
        if (cpu is not null) { launch["cpu"] = cpu; }
        using DapTestClient client = new();
        client.Request("initialize", []);
        if (fitted is null)
        {
            Action refused = () => client.Request("launch", launch);
            refused.Should().Throw<Exception>().WithMessage("*its 6309 code does not run on the 6809 its launch gives.*");
            return;
        }

        client.Request("launch", launch);
        ((string?)client.Request("threads", [])["threads"]?[0]?["name"]).Should().Be($"CoCo 2 {fitted}");
    }

    /// <summary>
    ///  A step runs a whole block transfer, 16 KB in one instruction, and stops after it.
    /// </summary>
    [TestMethod]
    public void StepRunsABlockTransfer()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6309", "sources": ["main.s"], "targets": {
                "coco": { "machine": "coco3", "environment": "bare" } } }
            """);

        Write("main.s", "orcc #$50\nldx #$8000\nldy #$4000\nldw #$4000\ntfm x+,y+\nrts");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("coco"));
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        string[] stops = ["$3002", "$3005", "$3009", "$300D", "$3010"];
        foreach (string at in stops)
        {
            client.Request("next", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            Register("PC").Should().StartWith(at);
        }

        Register("W").Should().StartWith("$0 ");
        Register("Y").Should().StartWith("$8000");

        string? Register(string name) =>
            client.Request("evaluate", new JsonObject { ["expression"] = name }).String("result");
    }

    /// <summary>
    ///  A target's cards go in its machine's slots.
    /// </summary>
    [TestMethod]
    public void TargetCardsGoInTheSlots()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "iie": { "machine": "apple2-iie", "environment": "bare", "cards": { "4": "mockingboard" } } } }
            """);

        Write("main.s", "rts");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("iie"));
        JsonObject devices = client.Request("retro/devices", []);
        ((string?)devices["configuration"]?["cards"]?["4"]).Should().Be("mockingboard");
    }

    /// <summary>
    ///  A target's options reach the launch, and the launch's own attributes of the same name override them.
    /// </summary>
    [TestMethod]
    public void LaunchAttributesOverrideTargetOptions()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "iiplus": { "machine": "apple2-iiplus", "environment": "bare", "options": { "slot0": "empty" } } } }
            """);

        Write("main.s", "rts");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("iiplus"));
        ((string?)client.Request("retro/devices", [])["configuration"]?["cards"]?["0"]).Should().Be("empty");

        JsonObject overridden = Launch("iiplus");
        overridden["slot0"] = "languageCard";
        client.Request("launch", overridden);
        ((string?)client.Request("retro/devices", [])["configuration"]?["cards"]?["0"]).Should().Be("languageCard");
    }

    /// <summary>
    ///  A project launch that gives what the project decides, no target, an unknown target, cards for a machine
    ///  without slots, or a target that fails to build, fails naming what is wrong.
    /// </summary>
    [TestMethod]
    public void ProjectLaunchErrors()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "6502", "sources": ["main.s"], "targets": {
                "apple1": { "machine": "apple1", "environment": "bare", "cards": { "1": "mockingboard" } },
                "iiplus": { "machine": "apple2-iiplus", "environment": "bare" },
                "disk": { "machine": "apple2-iiplus", "environment": "bare", "cards": { "6": "diskII" } },
                "disk16": { "machine": "apple2-iiplus", "environment": "bare", "cards": { "6": "diskII16" } },
                "held": { "machine": "apple2-iie", "environment": "bare", "options": { "diskImage": "BOOT" }, "cards": { "7": "mouse" } },
                "held6": { "machine": "apple2-iiplus", "environment": "bare", "options": { "diskController": "diskII" }, "cards": { "6": "mockingboard" } } } }
            """);

        Write("main.s", "rts");
        using DapTestClient client = new();
        client.Request("initialize", []);

        JsonObject withSource = Launch("iiplus");
        withSource["source"] = Path.Join(_folder, "main.s");
        client.Fails("launch", withSource).Should().Contain("cannot give 'source'");

        JsonObject noTarget = Launch("iiplus");
        noTarget.Remove("target");
        client.Fails("launch", noTarget).Should().Contain("give target");

        client.Fails("launch", Launch("pet")).Should().Contain("There is no target 'pet'; the targets are");
        client.Fails("launch", Launch("apple1")).Should().EndWith("target apple1: apple1 has no slots for its cards.");
        client.Fails("launch", Launch("disk")).Should().EndWith(
            "target disk: slot 6's diskII comes with its media from the target's options, such as diskImage, not from its cards.");

        JsonObject sixteenSector = Launch("disk16");
        client.Fails("launch", sixteenSector).Should().Contain("slot 6's diskII16 comes with its media");

        File.WriteAllBytes(Path.Join(_folder, "boot.po"), new byte[143360]);
        Write("retrocore.json", File.ReadAllText(Path.Join(_folder, "retrocore.json")).Replace("BOOT", Path.Join(_folder, "boot.po").Replace('\\', '/'), StringComparison.Ordinal));
        string held = "target held: slot 7 holds the blockController its options give, so it cannot take mouse.";
        client.Fails("launch", Launch("held")).Should().EndWith(held);
        client.Fails("launch", Launch("held6")).Should().MatchRegex("target held6: slot 6 holds the diskII(16)? its options give, so it cannot take mockingboard\\.$");

        JsonObject longBoot = Launch("iiplus");
        longBoot["bootSeconds"] = 61;
        client.Fails("launch", longBoot).Should().Be("bootSeconds must be from 0 to 60.");

        JsonObject withExecutable = Launch("iiplus");
        withExecutable["executable"] = Path.Join(_folder, "game.xex");
        client.Fails("launch", withExecutable).Should().Contain("cannot give 'executable'");

        Write("main.s", "stz $00");
        client.Fails("launch", Launch("iiplus")).Should().Contain("target iiplus:").And.Contain("main.s(1)");

        // A machine an environment does not build for yet fails the launch, as its build does.
        string project = File.ReadAllText(Path.Join(_folder, "retrocore.json"));
        Write("main.s", "ret");
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "z80", "sources": ["main.s"], "targets": { "dos": { "machine": "trs80-model1-level2", "environment": "trsdos" } } }
            """);

        client.Fails("launch", Launch("dos")).Should().EndWith("the 'trsdos' environment builds only for the Model III, the Model 4 and the 4P yet, whose DOS disks the SDK lists; trs80-model1-level2 needs one of its own.");
        Write("retrocore.json", project);

        // The machine the launch names gives way to the target's.
        Write("main.s", "rts");
        JsonObject named = Launch("iiplus");
        named["machine"] = "pet";
        client.Request("launch", named);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$6000");
    }

    /// <summary>
    ///  A <c>dos33</c> target's launch boots its disk in slot 6, from the SDK's Disk II firmware and DOS, on the II
    ///  (with the Autostart ROM) with Integer BASIC's HELLO, and on the II Plus and both IIe models with AppleSoft's, or
    ///  in the IIc's built-in drive or the IIc Plus's first outside, and stops at its entry once HELLO has loaded the program: by BLOAD and CALL when the
    ///  entry is past its first byte, by BRUN when it is there. The program's data file is on the disk.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="entry">The project's entry label.</param>
    [TestMethod]
    [DataRow("apple2-ii", "START")]
    [DataRow("apple2-iiplus", "START")]
    [DataRow("apple2-iiplus", "DATA")]
    [DataRow("apple2-iie", "START")]
    [DataRow("apple2-iie-enhanced", "START")]
    [DataRow("apple2-iic", "START")]
    [DataRow("apple2-iic-plus", "START")]
    public void Dos33LaunchBootsItsDisk(string machine, string entry)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "{{entry}}",
              "targets": { "dos": { "machine": "{{machine}}", "environment": "dos33", "files": [{ "path": "data.bin", "name": "DATA.BIN", "address": "$4000" }] } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        File.WriteAllBytes(Path.Join(_folder, "data.bin"), [1, 2, 3]);

        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launched = client.Request("launch", WithIIcRoms(Launch("dos"), machine));
        int address = entry == "DATA" ? 0x6000 : 0x6001;
        launched["project"]?["entry"]?.GetValue<int>().Should().Be(address);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith($"${address:X4}");

        IReadOnlyList<Retrocore.Media.DosFile> files = Retrocore.Media.DosDisk.ReadFiles(
            File.ReadAllBytes(Path.Join(_folder, "artifacts", "dos", "game.dsk")));

        files.Select(file => file.Name).Should().Equal("HELLO", "GAME", "DATA.BIN");
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  A <c>prodos</c> target's launch boots its disk in slot 6, ProDOS 2.4.3's boot blocks and PRODOS found by the
    ///  disk's hash, on the II Plus with its language card, both IIe models, the IIc and the IIc Plus: ProDOS starts the system file at its
    ///  first byte, whose <c>JMP</c> goes on to the entry, where the launch stops, with the program's data file on the
    ///  disk. Without ProDOS 2.4.3 the launch fails naming it, so the test is inconclusive.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("apple2-iiplus")]
    [DataRow("apple2-iie")]
    [DataRow("apple2-iie-enhanced")]
    [DataRow("apple2-iic")]
    [DataRow("apple2-iic-plus")]
    public void ProdosLaunchBootsItsDisk(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "prodos": { "machine": "{{machine}}", "environment": "prodos", "files": [{ "path": "data.bin", "name": "DATA.BIN", "address": "$4000" }] } } }
            """);

        string main = Write("src/main.s", "    jmp START\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        File.WriteAllBytes(Path.Join(_folder, "data.bin"), [1, 2, 3]);

        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = WithIIcRoms(Launch("prodos"), machine);
        launch["checkContracts"] = "stop";
        JsonObject? launched = client.TryRequest("launch", launch, out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("ProDOS 2.4.3's disk").And.Contain("was not found by its hash");
            Assert.Inconclusive($"ProDOS 2.4.3's disk was not found: {failure}");
        }

        launched["project"]?["entry"]?.GetValue<int>().Should().Be(0x2003);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$2003");

        SosVolume volume = SosVolume.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "prodos", "game.po")), proDosOrder: true);
        volume.Files.Select(file => file.Name).Should().Equal("PRODOS", "GAME.SYSTEM", "DATA.BIN");
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program's lines are mapped where ProDOS loads it");
    }

    /// <summary>
    ///  A <c>prodos</c> target whose image boots <c>basic</c> boots ProDOS, which runs BASIC.SYSTEM, which runs
    ///  <c>STARTUP</c>, which <c>BRUN</c>s the program, on the II Plus and the enhanced IIe: the launch stops at its
    ///  entry, the program's first byte, and once it returns BASIC.SYSTEM's prompt shows below what it wrote. Without
    ///  ProDOS 2.4.3 the test is inconclusive.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("apple2-iiplus")]
    [DataRow("apple2-iie-enhanced")]
    public void ProdosBasicLaunchBrunsTheProgram(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "bin": { "machine": "{{machine}}", "environment": "prodos", "image": { "boot": "basic" } } } }
            """);

        // The Monitor's COUT, which BASIC.SYSTEM's output hook passes on to the screen.
        Write("src/main.s", "START:\n    lda #$C8\n    jsr $FDED\n    lda #$C9\n    jsr $FDED\n    rts\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("bin");
        launch["checkContracts"] = "stop";
        JsonObject? launched = client.TryRequest("launch", launch, out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("ProDOS 2.4.3's disk").And.Contain("was not found by its hash");
            Assert.Inconclusive($"ProDOS 2.4.3's disk was not found: {failure}");
        }

        launched["project"]?["entry"]?.GetValue<int>().Should().Be(0x2000);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$2000");

        SosVolume volume = SosVolume.Read(File.ReadAllBytes(Path.Join(_folder, "artifacts", "bin", "game.po")), proDosOrder: true);
        volume.Files.Select(file => file.Name).Should().Equal("PRODOS", "BASIC.SYSTEM", "STARTUP", "GAME");
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        string Screen() => string.Join("\n", (client.Request("retro/display", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()?.TrimEnd() ?? ""));
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !Screen().Contains("HI\n]", StringComparison.Ordinal); Thread.Sleep(100))
        {
            DateTime.UtcNow.Should().BeBefore(end, $"the program writes HI and BASIC.SYSTEM's prompt follows it:\n{Screen()}");
        }
    }

    /// <summary>
    ///  A target whose entry is a BASIC source boots to that program: DOS 3.3's HELLO, or under ProDOS BASIC.SYSTEM's
    ///  <c>STARTUP</c>, RUNs it, and it <c>BLOAD</c>s the assembled program and <c>CALL</c>s it. The launch stops at
    ///  power-on, and what both programs write shows once it continues. Without ProDOS 2.4.3 the <c>prodos</c> case is
    ///  inconclusive.
    /// </summary>
    /// <param name="environment">The target's environment, with its image where it has one.</param>
    /// <param name="call">The program's load address, in decimal, which the BASIC program calls.</param>
    [TestMethod]
    [DataRow("\"environment\": \"dos33\"", 24576)]
    [DataRow("\"environment\": \"prodos\", \"image\": { \"boot\": \"basic\" }", 8192)]
    public void BasicEntryLaunchRunsTheBasicProgram(string environment, int call)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "entry": "menu.bas",
              "sources": ["src/*.s", { "path": "menu.bas", "kind": "basic" }],
              "targets": { "bin": { "machine": "apple2-iie", {{environment}} } } }
            """);

        Write("src/main.s", "START:\n    lda #$C8\n    jsr $FDED\n    lda #$C9\n    jsr $FDED\n    rts\n");
        Write("menu.bas", $"10 PRINT CHR$(4);\"BLOAD GAME\"\n20 PRINT \"MENU:\";\n30 CALL {call}\n40 PRINT \"!\"\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject? launched = client.TryRequest("launch", Launch("bin"), out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("ProDOS 2.4.3's disk").And.Contain("was not found by its hash");
            Assert.Inconclusive($"ProDOS 2.4.3's disk was not found: {failure}");
        }

        launched["project"]?["basicEntry"]?.GetValue<string>().Should().EndWith("menu.bas");
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        string Screen() => string.Join("\n", (client.Request("retro/display", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()?.TrimEnd() ?? ""));
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !Screen().Contains("MENU:HI!", StringComparison.Ordinal); Thread.Sleep(100))
        {
            DateTime.UtcNow.Should().BeBefore(end, $"MENU writes its line around the program's HI:\n{Screen()}");
        }
    }

    /// <summary>
    ///  A <c>prodos</c> target on the II Plus keeps its language card in slot 0, which ProDOS runs in, and no target or
    ///  launch gives the Disk II's options, as the launch boots its own disk.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="refusal">How the launch's error ends.</param>
    [TestMethod]
    [DataRow("slot0", "\"firmwareCard\"", "ProDOS needs 64K, which the II Plus has with its language card in slot 0, so a prodos target's options and its launch cannot give 'slot0' firmwareCard.")]
    [DataRow("diskImage", "\"x.dsk\"", "a prodos target boots its own disk in slot 6's 16-sector Disk II, so its options and its launch cannot give 'diskImage'.")]
    [DataRow("bootSeconds", "1", "the 'prodos' environment boots its image from power-on, so its options and its launch cannot give 'bootSeconds'.")]
    public void ProdosLaunchRefusesWhatItsDiskDecides(string option, string value, string refusal)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"],
              "targets": { "prodos": { "machine": "apple2-iiplus", "environment": "prodos", "options": { "{{option}}": {{value}} } } } }
            """);

        Write("src/main.s", "rts\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        string failure = client.Fails("launch", Launch("prodos"));

        // Without ProDOS 2.4.3 the launch says so after the options it refuses first.
        if (option == "bootSeconds" && failure.Contains("was not found by its hash", StringComparison.Ordinal))
        {
            Assert.Inconclusive($"ProDOS 2.4.3's disk was not found: {failure}");
        }

        failure.Should().EndWith(refusal);
    }

    /// <summary>
    ///  A <c>solos</c> target's launch builds a 1200-baud CUTS <c>.wav</c> tape, mounts it in Recorder 1, boots SOLOS
    ///  from the SDK's <c>Solos.asm</c> source with no ROM dump, types <c>XEQ</c>, and stops cleanly at the entry on
    ///  both Sol-20 and Sol-10 with source symbols mapped and no memory guard warnings.
    /// </summary>
    /// <param name="machine">The catalog machine (<c>sol20</c> or <c>sol10</c>).</param>
    /// <param name="expectedLoad">The expected default load address.</param>
    /// <param name="expectedModel">The expected model name reported by <c>retro/machine</c>.</param>
    [TestMethod]
    [DataRow("sol20", 0x0100, "Sol-20")]
    [DataRow("sol10", 0xCAB4, "Sol-10")]
    public void SolosLaunchBootsItsTape(string machine, int expectedLoad, string expectedModel)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "solhi", "cpu": "8080", "sources": ["src/main.asm"], "entry": "Main",
              "targets": {
                "tape": { "machine": "{{machine}}", "environment": "solos" },
                "own": { "machine": "{{machine}}", "environment": "solos", "options": { "cassette1": "x.wav" } },
                "alias": { "machine": "{{machine}}", "environment": "solos", "options": { "cassette": "x.wav" } },
                "romOpt": { "machine": "{{machine}}", "environment": "solos", "options": { "rom": "solos.bin" } },
                "consol": { "machine": "{{machine}}", "environment": "solos", "options": { "personality": "consol" } },
                "dpmon": { "machine": "{{machine}}", "environment": "solos", "options": { "personality": "dpmon" } }
              } }
            """);

        string main = Write("src/main.asm", """
            .include <machine.inc>
            .include <environment.inc>
            Main:
                lxi h,Message
            Next:
                mov a,m
                ora a
                jz Done
                mov b,a
                call CharacterOut
                inx h
                jmp Next
            Done:
                jmp Done
            Message:
                .byte "SOLOS OK", 0
            """);

        string bare = Write("src/bare.asm", """
            .include <machine.inc>
            Main:
                lxi h,Message
            Next:
                mov a,m
                ora a
                jz Done
                mov b,a
                call CharacterOut
                inx h
                jmp Next
            Done:
                jmp Done
            Message:
                .byte "BARE OK", 0
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a solos target loads its own tape with XEQ, so its options and its launch cannot give 'cassette1'.");

        client.Fails("launch", Launch("alias")).Should().EndWith(
            "a solos target loads its own tape with XEQ, so its options and its launch cannot give 'cassette'.");

        client.Fails("launch", Launch("romOpt")).Should().Contain("cannot give 'rom'");
        client.Fails("launch", Launch("consol")).Should().Contain("cannot give a 'personality' other than 'solos'");
        client.Fails("launch", Launch("dpmon")).Should().Contain("cannot give a 'personality' other than 'solos'");

        JsonObject launch = Launch("tape");
        launch["roms"] = "sdk";
        launch["memoryGuard"] = "stop";
        JsonObject started = client.Request("launch", launch);
        started["project"]?["entry"]?.GetValue<int>().Should().Be(expectedLoad);
        started["project"]?["model"]?.GetValue<string>().Should().Be(machine);
        client.Request("sol/key", []).String("model").Should().Be(expectedModel);
        client.Request("threads", [])["threads"]?[0]?["name"]?.GetValue<string>().Should().Be($"{expectedModel} 8080A");
        started["mediaSpeedResult"]?.String("kind").Should().Be("tape");
        string entry = "$" + expectedLoad.ToString("X", System.Globalization.CultureInfo.InvariantCulture);
        client.Request("evaluate", new JsonObject { ["expression"] = "PC" })
            .String("result").Should().Be($"{entry} ({expectedLoad})");

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 14 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason")
            .Should().Be("breakpoint", "the program prints its message and stops at Done without tripping memoryGuard");

        JsonObject memory = client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0xCC00",
            ["count"] = 64 * 16
        });

        byte[] screenBytes = Convert.FromBase64String(memory.String("data") ?? "");
        string screen = new([.. screenBytes.Select(value => (char)(value & 0x7F))]);
        screen.Should().Contain("SOLOS OK");

        // Verify bare target (and stopOnEntry: false) works on both models as well, and sanitizes tape names.
        if (machine == "sol10")
        {
            Write("retrocore.json", """
                { "sdk": "1", "name": "---___---", "cpu": "8080", "sources": ["src/bare.asm"], "entry": "Main",
                  "targets": {
                    "bare": { "machine": "sol10", "environment": "bare" },
                    "tape": { "machine": "sol10", "environment": "solos" }
                  } }
                """);

            SolosEnvironment.ProgramName(RetrocoreProject.Load(_folder).Target("tape")).Should().Be("PROG");

            Write("retrocore.json", """
                { "sdk": "1", "name": "sol-10-prog", "cpu": "8080", "sources": ["src/bare.asm"], "entry": "Main",
                  "targets": {
                    "bare": { "machine": "sol10", "environment": "bare" },
                    "tape": { "machine": "sol10", "environment": "solos" }
                  } }
                """);

            SolosEnvironment.ProgramName(RetrocoreProject.Load(_folder).Target("tape")).Should().Be("SOL10");
        }
        else
        {
            Write("retrocore.json", $$"""
                { "sdk": "1", "name": "sol-bare", "cpu": "8080", "sources": ["src/bare.asm"], "entry": "Main",
                  "targets": {
                    "bare": { "machine": "{{machine}}", "environment": "bare" }
                  } }
                """);
        }

        JsonObject bareLaunch = Launch("bare");
        bareLaunch["roms"] = "sdk";
        bareLaunch["memoryGuard"] = "stop";
        bareLaunch["stopOnEntry"] = false;
        JsonObject bareStarted = client.Request("launch", bareLaunch);
        bareStarted["project"]?["model"]?.GetValue<string>().Should().Be(machine);
        bareStarted["project"]?["entry"]?.GetValue<int>().Should().Be(expectedLoad);
        client.Request("sol/key", []).String("model").Should().Be(expectedModel);
        client.Request("threads", [])["threads"]?[0]?["name"]?.GetValue<string>().Should().Be($"{expectedModel} 8080A");
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = bare },
            ["breakpoints"] = new JsonArray { new JsonObject { ["line"] = 13 } }
        });

        client.Request("configurationDone", []);
        _ = client.Event("stopped");
        JsonObject bareMem = client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0xCC00",
            ["count"] = 64 * 16
        });

        string bareScreen = new([.. Convert.FromBase64String(bareMem.String("data") ?? "")
            .Select(value => (char)(value & 0x7F))]);

        bareScreen.Should().Contain("BARE OK");
    }

    /// <summary>
    ///  A <c>level2</c> target's launch puts its SYSTEM tape in the cassette recorder and boots the machine with no
    ///  disk: it answers the ROM's start-up questions, types SYSTEM, the tape's name and then <c>/</c>, and stops at the
    ///  entry, on the Model I with Level II 1.3 and 1.2, whose MEMORY SIZE? differ, and on the Model III, which asks
    ///  Cass? first. The program, 4K, plays for over a minute of the machine's time, which a tapeSpeed of skip passes
    ///  over once the ROM has matched the tape's name. It then shows its line, and a breakpoint in its source stops.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="options">The target's options, as JSON.</param>
    /// <param name="tapeSpeed">The launch's tapeSpeed, skip or fast, which loads the whole tape.</param>
    [TestMethod]
    [DataRow("trs80-model1-level2", "{}", "skip")]
    [DataRow("trs80-model1-level2", "{ \"revision\": \"1.2\" }", "skip")]
    [DataRow("trs80-model3", "{}", "skip")]
    [DataRow("trs80-model1-level2", "{}", "fast")]
    public void Level2LaunchBootsItsTape(string machine, string options, string tapeSpeed)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "z80", "sources": ["src/*.s"], "entry": "START",
              "targets": { "tape": { "machine": "{{machine}}", "environment": "level2", "options": {{options}} },
                           "own": { "machine": "{{machine}}", "environment": "level2", "options": { "cassette": "x.cas" } },
                           "disk": { "machine": "{{machine}}", "environment": "level2", "options": { "diskController": true } } } }
            """);

        string main = Write("src/main.s", """
            .include <machine.inc>
            MESSAGE:
                .byte "LOADED FROM TAPE", RETURN, 0
            START:
                LD HL,MESSAGE
            NEXT:
                LD A,[HL]
                OR A
                JR Z,DONE
                CALL DisplayCharacter
                INC HL
                JR NEXT
            DONE:
                JR DONE

            ; Data after the code, so the tape plays for over a minute of the machine's time.
                .res 4096, $E5
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a level2 target loads its own tape with SYSTEM, so its options and its launch cannot give 'cassette'.");

        client.Fails("launch", Launch("disk")).Should().EndWith(
            "a level2 target boots with no disk controller, for the ROM to start in BASIC, so its options and its launch cannot give 'diskController'.");

        int start = machine == "trs80-model3" ? 0x4400 : 0x4300;
        JsonObject launch = Launch("tape");
        launch["tapeSpeed"] = tapeSpeed;
        JsonObject started = client.Request("launch", launch);
        started["project"]?["entry"]?.GetValue<int>().Should().Be(start + 18);
        started["mediaSpeedResult"]?.String("kind").Should().Be("tape");
        started["mediaSpeedResult"]?.String("effective").Should().Be(tapeSpeed);
        started["mediaSpeedResult"]?["reason"].Should().BeNull();
        string entry = "$" + (start + 18).ToString("X4", System.Globalization.CultureInfo.InvariantCulture);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith(entry);

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 14 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program runs to its loop once it has shown its line");
        Trs80Screen(client).Should().Contain("*? HELLO").And.Contain("LOADED FROM TAPE");
    }

    /// <summary>
    ///  A <c>colorbasic</c> target's launch puts its cassette in the recorder and boots Color BASIC from the SDK's
    ///  ROMs with no disk controller: at OK it types <c>CLOADM"&lt;NAME&gt;"</c>, and once the program is in, <c>EXEC</c>,
    ///  and stops at the entry, on the Color Computer 1, 2 and 3. The program, 2K, plays for over ten of the machine's
    ///  seconds, with <c>$55</c> bytes in its blocks, which are not leaders, and a name with OK in it, which is not
    ///  BASIC's prompt. It then shows its line, and a breakpoint in its source stops. Its target cannot give a disk
    ///  controller, nor, on the CoCo 1 and 2, leave out Extended BASIC.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("coco1")]
    [DataRow("coco2")]
    [DataRow("coco3")]
    public void ColorbasicLaunchBootsItsTape(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "bookshop", "cpu": "6809", "sources": ["src/*.s"], "entry": "START",
              "targets": { "tape": { "machine": "{{machine}}", "environment": "colorbasic" },
                           "disk": { "machine": "{{machine}}", "environment": "colorbasic", "options": { "diskController": true } },
                           "alone": { "machine": "{{machine}}", "environment": "colorbasic", "options": { "extendedBasic": "none" } },
                           "slots": { "machine": "{{machine}}", "environment": "colorbasic", "options": { "multiPak": { "slots": ["game.ccc"] } } } } }
            """);

        string main = Write("src/main.s", """
            .include <machine.inc>
            MESSAGE:
                .byte "LOADED FROM TAPE", RETURN, 0
            START:
                leax MESSAGE,pcr
            NEXT:
                lda ,x+
                beq DONE
                jsr [CharacterOutVector]
                bra NEXT
            DONE:
                bra DONE

            ; Data after the code, so the tape plays for a while: a block's own $55s, which are not a leader, a run of
            ; them, and a $3C after one.
                .res 2048, $E5
                .byte $55, 1, $55, $55, $3C
                .res 64, $55
                .byte "PUMPKIN UNUSUAL", $55
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("disk")).Should().EndWith(
            "a colorbasic target boots Color BASIC with no disk controller, as Disk BASIC is the diskbasic environment, so its options and its launch cannot give 'diskController'.");

        client.Fails("launch", Launch("slots")).Should().EndWith(
            "a colorbasic target keeps ROM packs and the disk controller out of its cartridge port (rs232Pak fits the RS-232 Pak alone), so its options and its launch cannot give 'multiPak'.");

        if (machine != "coco3")
        {
            client.Fails("launch", Launch("alone")).Should().EndWith(
                "a colorbasic target runs under Extended Color BASIC, whose memory its maps give, so its options and its launch cannot give 'extendedBasic' none.");
        }

        JsonObject launch = Launch("tape");
        launch["tapeSpeed"] = "skip";
        JsonObject started = client.Request("launch", launch);
        started["project"]?["entry"]?.GetValue<int>().Should().Be(0x1F12);
        started["mediaSpeedResult"]?.String("kind").Should().Be("tape");
        started["mediaSpeedResult"]?.String("effective").Should().Be("fast");
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$1F12");

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 12 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program runs to its loop once it has shown its line");
        CocoScreen(client).Should().Contain("F BOOKSHOP").And.Contain("LOADED FROM TAPE");
    }

    /// <summary>
    ///  A <c>diskbasic</c> target's launch fits the disk controller with Disk BASIC from the SDK's sources, puts its disk
    ///  in drive 0, types <c>LOADM"&lt;NAME&gt;"</c> at OK and, once the program is in, <c>EXEC</c>, and stops at the
    ///  entry, on the Color Computer 1, 2 and 3. The program then shows its line, and a breakpoint in its source stops.
    ///  Its target cannot give the disks, a cassette or a cartridge.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("coco1")]
    [DataRow("coco2")]
    [DataRow("coco3")]
    public void DiskbasicLaunchBootsItsDisk(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "bookshop", "cpu": "6809", "sources": ["src/*.s"], "entry": "START",
              "targets": { "disk": { "machine": "{{machine}}", "environment": "diskbasic", "files": [{ "path": "data.bin", "name": "DATA.DAT" }] },
                           "own": { "machine": "{{machine}}", "environment": "diskbasic", "options": { "disks": ["x.dsk"] } },
                           "tape": { "machine": "{{machine}}", "environment": "diskbasic", "options": { "cassette": "x.cas" } },
                           "pack": { "machine": "{{machine}}", "environment": "diskbasic", "options": { "cartridge": "x.ccc" } },
                           "slots": { "machine": "{{machine}}", "environment": "diskbasic", "options": { "multiPak": { "slots": ["diskController"] } } } } }
            """);

        File.WriteAllBytes(Path.Join(_folder, "data.bin"), [1, 2, 3]);
        string main = Write("src/main.s", """
            .include <machine.inc>
            MESSAGE:
                .byte "LOADED FROM DISK", RETURN, 0
            START:
                leax MESSAGE,pcr
            NEXT:
                lda ,x+
                beq DONE
                jsr [CharacterOutVector]
                bra NEXT
            DONE:
                bra DONE
                .res 1024, $55
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a diskbasic target boots Disk BASIC with its own disk in drive 0, so its options and its launch cannot give 'disks'.");

        client.Fails("launch", Launch("tape")).Should().EndWith(
            "a diskbasic target loads its program from its disk under Disk BASIC, so its options and its launch cannot give 'cassette'.");

        client.Fails("launch", Launch("pack")).Should().EndWith(
            "a diskbasic target boots Disk BASIC from the cartridge port, which a cartridge would take over, so its options and its launch cannot give 'cartridge'.");

        client.Fails("launch", Launch("slots")).Should().EndWith(
            "a diskbasic target fits the disk controller in the cartridge port itself, without a Multi-Pak, so its options and its launch cannot give 'multiPak'.");

        // At Normal the load is paced to the machine's speed, and reported as Normal.
        JsonObject paced = Launch("disk");
        paced["diskSpeed"] = "normal";
        paced["speed"] = 8;
        JsonNode? normal = client.Request("launch", paced)["mediaSpeedResult"];
        normal?.String("requested").Should().Be("normal");
        normal?.String("effective").Should().Be("normal");
        (normal?["cycles"]?.GetValue<ulong>()).Should().BePositive("LOADM's load ran");

        JsonObject launch = Launch("disk");
        launch["diskSpeed"] = "skip";
        JsonObject started = client.Request("launch", launch);
        started["project"]?["entry"]?.GetValue<int>().Should().Be(0x2712);
        started["mediaSpeedResult"]?.String("kind").Should().Be("disk", "LOADM's load reports its speed");
        started["mediaSpeedResult"]?.String("effective").Should().Be("fast", "Disk BASIC's load has no Skip, so it runs Fast");
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$2712");

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 12 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program runs to its loop once it has shown its line");
        CocoScreen(client).Should().Contain("LOADM\"BOOKSHOP\"").And.Contain("LOADED FROM DISK");
    }

    /// <summary>
    ///  The 6809 sample, <c>sample/6809</c>, boots on each of its targets, from its cassette under Color BASIC and from its
    ///  disk under Disk BASIC, and shows its greeting, then goes back to BASIC's OK.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("coco-colorbasic")]
    [DataRow("coco3-colorbasic")]
    [DataRow("coco-diskbasic")]
    [DataRow("coco3-diskbasic")]
    public void M6809SampleRunsOnEachTarget(string target)
    {
        string sample = Path.Join(RepositoryRoot(), "sample", "6809");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["project"] = sample, ["target"] = target, ["stopOnEntry"] = false });
        client.Request("configurationDone", []);
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !CocoScreen(client).Contains("HELLO, WORLD!\nOK", StringComparison.Ordinal); Thread.Sleep(100))
        {
            DateTime.UtcNow.Should().BeBefore(end, $"{target} shows its greeting and BASIC's OK:\n{CocoScreen(client)}");
        }
    }

    // The Color Computer's text screen, 32 columns by 16 rows from $0400, as rows of text with their trailing spaces
    // left out: each byte's low six bits, $00-$1F as @ to _ and $20-$3F as space to ?.
    private static string CocoScreen(DapTestClient client)
    {
        byte[] bytes = Convert.FromBase64String(client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0x400",
            ["count"] = 512
        }).String("data") ?? "");

        IEnumerable<string> rows = bytes.Chunk(32).Select(row => new string([.. row.Select(value =>
        {
            int character = value & 0x3F;
            return (char)(character < 0x20 ? character + 0x40 : character);
        })]).TrimEnd());

        return string.Join("\n", rows);
    }

    /// <summary>
    ///  A <c>cpm</c> target's launch puts its disk, the Kaypro II's CP/M disk with the program added, in drive A, types
    ///  the program's name at <c>A&gt;</c>, and stops at <c>$0100</c>, where the CCP starts it; the program then writes
    ///  its line through the BDOS. Its target cannot give the disks or the command. Without the system disk the test is
    ///  inconclusive.
    /// </summary>
    [TestMethod]
    public void CpmLaunchBootsItsDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "hello", "cpu": "z80", "sources": ["src/*.s"], "entry": "START",
              "targets": { "cpm": { "machine": "kaypro2", "environment": "cpm" },
                           "own": { "machine": "kaypro2", "environment": "cpm", "options": { "command": "DIR" } } } }
            """);

        string main = Write("src/main.s", """
            START:
                LD DE,MESSAGE
                LD C,9
                CALL 5
            LOOP:
                JR LOOP
            MESSAGE:
                .byte "LOADED FROM CP/M", 13, 10, "$"
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a cpm target boots its own disk in drive A and types its program's name, so its options and its launch cannot give 'command'.");

        // At Normal the boot is paced to the machine's speed, and reported as Normal.
        JsonObject paced = Launch("cpm");
        paced["diskSpeed"] = "normal";
        paced["speed"] = 8;
        JsonObject? first = client.TryRequest("launch", paced, out string? failure);
        if (first is null)
        {
            failure.Should().Contain("the Kaypro II's CP/M 2.2 system disk").And.Contain("was not found by its hash");
            Assert.Inconclusive($"The Kaypro II's CP/M disk was not found: {failure}");
        }

        first["mediaSpeedResult"]?.String("requested").Should().Be("normal");
        first["mediaSpeedResult"]?.String("effective").Should().Be("normal");
        (first["mediaSpeedResult"]?["cycles"]?.GetValue<ulong>()).Should().BePositive("CP/M's boot and load ran");

        JsonObject cpm = Launch("cpm");
        cpm["diskSpeed"] = "skip";
        JsonObject launched = client.Request("launch", cpm);

        (launched["project"]?["entry"]?.GetValue<int>()).Should().Be(0x0100);
        launched["mediaSpeedResult"]?.String("kind").Should().Be("disk", "CP/M's boot and load report their speed");
        launched["mediaSpeedResult"]?.String("effective").Should().Be("fast", "CP/M's load has no Skip, so it runs Fast");
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 6 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program runs to its loop once it has written its line");
        string screen = string.Join("\n", (client.Request("retro/display", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()));
        screen.Should().Contain("A>HELLO").And.Contain("LOADED FROM CP/M");
    }

    /// <summary>
    ///  The Z80 sample, <c>sample/z80</c>, boots on each of its targets and shows its greeting, then goes back to its
    ///  environment: under Level II, to BASIC's READY.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("trs80-level2")]
    [DataRow("trs80-model3-level2")]
    public void Z80SampleRunsOnEachTarget(string target)
    {
        string sample = Path.Join(RepositoryRoot(), "sample", "z80");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject { ["project"] = sample, ["target"] = target, ["stopOnEntry"] = false });
        client.Request("configurationDone", []);
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !Trs80Screen(client).Contains("HELLO, WORLD!\nREADY", StringComparison.Ordinal); Thread.Sleep(100))
        {
            DateTime.UtcNow.Should().BeBefore(end, $"{target} shows its greeting and BASIC's READY:\n{Trs80Screen(client)}");
        }
    }

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }

    /// <summary>
    ///  A <c>cpm</c> target's launch on the Model 4, the Altair and the IMSAI fits the disk controller, puts its disk,
    ///  the machine's CP/M disk with the program added, in drive 0, types the program's name at <c>A&gt;</c>, and stops at
    ///  <c>$0100</c>; the program then writes its line through the BDOS. Its target cannot give the disk controller, nor
    ///  on the Altair its PROMs or its console.
    ///  Without the machine's CP/M disk the test is inconclusive.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="cpu">The project's CPU.</param>
    [TestMethod]
    [DataRow("trs80-model4", "z80")]
    [DataRow("altair", "8080")]
    [DataRow("imsai", "8080")]
    public void CpmLaunchBootsItsDiskOnTheModel4AltairAndImsai(string machine, string cpu)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "{{cpu}}", "sources": ["src/*.s"], "entry": "START",
              "targets": { "cpm": { "machine": "{{machine}}", "environment": "cpm" },
                           "own": { "machine": "{{machine}}", "environment": "cpm", "options": { "diskController": true } } } }
            """);

        // The 8080's MVI, LXI, CALL and JMP: bytes both CPUs take.
        string main = Write("src/main.s", """
            START:
                .byte $11
                .word MESSAGE
                .byte $0E, 9
                .byte $CD
                .word 5
            DONE:
                .byte $C3
                .word 0
            MESSAGE:
                .byte "LOADED FROM CP/M", 13, 10, "$"
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a cpm target boots its own disk in drive A and types its program's name, so its options and its launch cannot give 'diskController'.");

        if (machine == "altair")
        {
            // The Altair's boots through DBL, on CP/M 2.2b's 2SIO console.
            JsonObject proms = Launch("cpm");
            proms["proms"] = new JsonArray("mbl");
            client.Fails("launch", proms).Should().EndWith("so its options and its launch cannot give 'proms'.");
            JsonObject start = Launch("cpm");
            start["startProm"] = "mbl";
            client.Fails("launch", start).Should().EndWith("so its options and its launch cannot give 'startProm'.");
            JsonObject console = Launch("cpm");
            console["console"] = "sio";
            client.Fails("launch", console).Should().EndWith("so its options and its launch cannot give 'console'.");
        }

        JsonObject cpm = Launch("cpm");
        cpm["diskSpeed"] = "skip";
        JsonObject? launched = client.TryRequest("launch", cpm, out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The machine's CP/M disk was not found: {failure}");
        }

        (launched["project"]?["entry"]?.GetValue<int>()).Should().Be(0x0100);
        launched["mediaSpeedResult"]?.String("kind").Should().Be("disk", "CP/M's boot and load report their speed");
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 8 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program goes on to its warm boot once it has written its line");
        string screen = string.Join("\n", (client.Request("retro/display", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()));
        screen.Should().Contain("A>HELLO").And.Contain("LOADED FROM CP/M");

        // The program's warm boot, its jump to 0, is not a reset.
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Request("pause", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("pause");
    }

    /// <summary>
    ///  A <c>cpm</c> target's launch on the Apple II fits the SoftCard in slot 4 and the Disk II in slot 6, puts its disk,
    ///  the SoftCard's CP/M disk with the program added, in drive 1, types the program's name at <c>A&gt;</c>, and stops
    ///  at <c>$0100</c> on the card's Z80, whose thread the stop is on; a breakpoint in the program binds and stops
    ///  there, and the program writes its line through the BDOS. Its target cannot give the card or the disks, nor put
    ///  another card in slot 4, and on the II Plus must keep its language card. Without the SoftCard's CP/M disk the
    ///  test is inconclusive.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("apple2-iiplus")]
    [DataRow("apple2-iie")]
    [DataRow("apple2-iie-enhanced")]
    public void CpmLaunchBootsItsDiskOnTheSoftCard(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "z80", "sources": ["src/*.s"], "entry": "START",
              "targets": { "cpm": { "machine": "{{machine}}", "environment": "cpm" },
                           "own": { "machine": "{{machine}}", "environment": "cpm", "options": { "softCard": 5 } } } }
            """);

        string main = Write("src/main.s", """
            START:
                LD DE,MESSAGE
                LD C,9
                CALL 5
            LOOP:
                JR LOOP
            MESSAGE:
                .byte "LOADED FROM CP/M", 13, 10, "$"
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a cpm target boots its own disk in drive A and types its program's name, so its options and its launch cannot give 'softCard'.");

        JsonObject mockingboard = Launch("cpm");
        mockingboard["sound"] = "mockingboard";
        client.Fails("launch", mockingboard).Should().EndWith("so its options and its launch cannot put the Mockingboard, a mouse, a 3.5-inch controller, a ProFile, a Super Serial Card, a Grappler+ or a SCSI card there.");
        const string slotFour = "cannot put the Mockingboard, a mouse, a 3.5-inch controller, a ProFile, a Super Serial Card, a Grappler+ or a SCSI card there.";
        JsonObject proFile = Launch("cpm");
        proFile["proFiles"] = new JsonArray(new JsonObject { ["slot"] = 4 });
        client.Fails("launch", proFile).Should().EndWith(slotFour);
        JsonObject serial = Launch("cpm");
        serial["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 4 });
        client.Fails("launch", serial).Should().EndWith(slotFour);
        JsonObject grappler = Launch("cpm");
        grappler["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 4 });
        client.Fails("launch", grappler).Should().EndWith(slotFour);
        JsonObject scsi = Launch("cpm");
        scsi["scsiCards"] = new JsonArray(new JsonObject { ["slot"] = 4 });
        client.Fails("launch", scsi).Should().EndWith(slotFour);
        JsonObject disk35 = Launch("cpm");
        disk35["disk35"] = 4;
        client.Fails("launch", disk35).Should().EndWith(slotFour);
        JsonObject mouse = Launch("cpm");
        mouse["mouse"] = 4;
        client.Fails("launch", mouse).Should().EndWith(slotFour);
        JsonObject disks = Launch("cpm");
        disks["disks"] = new JsonArray("other.dsk");
        client.Fails("launch", disks).Should().Contain("cannot give 'disks'");
        if (machine == "apple2-iiplus")
        {
            JsonObject empty = Launch("cpm");
            empty["slot0"] = "empty";
            client.Fails("launch", empty).Should().EndWith(
                "the II Plus boots the SoftCard's CP/M with its language card in slot 0, so a cpm target's options and its launch cannot give 'slot0' empty.");
        }

        JsonObject cpm = Launch("cpm");
        cpm["diskSpeed"] = "skip";
        JsonObject? launched = client.TryRequest("launch", cpm, out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The SoftCard's CP/M disk was not found: {failure}");
        }

        (launched["project"]?["entry"]?.GetValue<int>()).Should().Be(0x0100);
        launched["mediaSpeedResult"]?.String("kind").Should().Be("disk", "CP/M's boot and load report their speed");
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 6 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        JsonObject entry = client.Event("stopped");
        entry.String("reason").Should().Be("entry");
        int thread = entry["threadId"]?.GetValue<int>() ?? 0;
        thread.Should().NotBe(1, "the program runs on the SoftCard's Z80, its own thread");
        client.Request("continue", new JsonObject { ["threadId"] = thread });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program runs to its loop once it has written its line");
        string screen = string.Join("\n", (client.Request("retro/display", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()));
        screen.Should().Contain("A>HELLO").And.Contain("LOADED FROM CP/M");
    }

    /// <summary>
    ///  The Z80 sample's <c>cpm</c> targets boot CP/M, on the Kaypro II, the Model 4 and the enhanced IIe's SoftCard,
    ///  and the program shows its greeting through the BDOS below the prompt it was typed at, and warm boots back to
    ///  <c>A&gt;</c>.
    ///  Without the machine's CP/M disk the test is inconclusive.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("kaypro-cpm")]
    [DataRow("trs80-model4-cpm")]
    [DataRow("apple2-cpm")]
    public void Z80SampleRunsUnderCpm(string target)
    {
        string sample = Path.Join(RepositoryRoot(), "sample", "z80");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = new()
        {
            ["project"] = sample,
            ["target"] = target,
            ["stopOnEntry"] = false,
            ["speed"] = "max"
        };

        if (client.TryRequest("launch", launch, out string? failure) is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The machine's CP/M disk was not found: {failure}");
        }

        // The program's last line, its warm boot, is where it has shown its greeting, before CP/M's warm boot, which
        // may clear the screen.
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = Path.Join(sample, "src", "platform", "cpm", "exit.s") },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 12 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        JsonObject stopped = client.Event("stopped");
        stopped.String("reason").Should().Be("breakpoint", "the program reaches its warm boot");
        JsonArray shown = client.Request("retro/display", [])["rows"] as JsonArray ?? [];
        List<string> rows = shown.Select(row => row?.GetValue<string>()?.TrimEnd() ?? "").Where(row => row.Length != 0).ToList();
        int greeting = rows.IndexOf("HELLO, WORLD!");
        greeting.Should().BeGreaterThan(0, $"the sample shows its greeting below CP/M's prompt:\n{string.Join("\n", rows)}");
        rows[greeting - 1].Should().StartWith("A>", "the greeting follows the program's name, typed at the prompt");

        // The warm boot goes back to CP/M's prompt.
        // The stop's thread is the CPU running the program: the SoftCard's Z80 on the Apple II.
        int thread = stopped["threadId"]?.GetValue<int>() ?? 0;
        thread.Should().NotBe(0, "the stop names its thread");
        client.Request("continue", new JsonObject { ["threadId"] = thread });
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); ; Thread.Sleep(200))
        {
            JsonArray after = client.Request("retro/display", [])["rows"] as JsonArray ?? [];
            string? last = after.Select(row => row?.GetValue<string>()?.TrimEnd() ?? "").LastOrDefault(row => row.Length != 0);
            // The Kaypro and the Model 4 show their cursor after the prompt.
            if (last is not null && last.StartsWith("A>", StringComparison.Ordinal) && last.Length <= 3) { break; }
            DateTime.UtcNow.Should().BeBefore(end, $"CP/M shows its prompt again after the warm boot, not {last}");
        }
    }

    /// <summary>
    ///  A <c>trsdos</c> target's launch fits the disk controller, puts its disk, the DOS's disk with the program added,
    ///  in drive 0, answers the DOS's date and time, types the program's name at its prompt, and stops at the
    ///  program's entry: under LDOS on the Model III at <c>$5200</c>, under TRSDOS 6 on the Model 4 and 4P at
    ///  <c>$3000</c>.
    ///  Its target cannot give the disks. Without the DOS's disk the test is inconclusive.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="entry">Where the program loads and starts.</param>
    [TestMethod]
    [DataRow("trs80-model3", 0x5200)]
    [DataRow("trs80-model4", 0x3000)]
    [DataRow("trs80-model4p", 0x3000)]
    public void TrsdosLaunchBootsItsDisk(string machine, int entry)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "z80", "sources": ["src/*.s"], "entry": "START",
              "targets": { "dos": { "machine": "{{machine}}", "environment": "trsdos" },
                           "own": { "machine": "{{machine}}", "environment": "trsdos", "options": { "disks": ["x.dsk"] } } } }
            """);

        Write("src/main.s", "START:\n    JR START\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("own")).Should().EndWith(
            "a trsdos target boots its own disk in drive 0 and types its program's name, so its options and its launch cannot give 'disks'.");

        JsonObject dos = Launch("dos");
        dos["diskSpeed"] = "skip";
        JsonObject? launched = client.TryRequest("launch", dos, out string? failure);
        if (launched is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The DOS's disk was not found: {failure}");
        }

        (launched["project"]?["entry"]?.GetValue<int>()).Should().Be(entry);
        launched["mediaSpeedResult"]?.String("kind").Should().Be("disk", "the DOS's boot and the program's load report their speed");
        JsonObject pc = new() { ["expression"] = "PC" };
        client.Request("evaluate", pc).String("result").Should().StartWith($"${entry:X4}");
    }

    /// <summary>
    ///  The Z80 sample's <c>trsdos</c> targets boot their DOS, and the program shows its greeting, through the ROM under
    ///  LDOS on the Model III and the display SVC under TRSDOS 6 on the Model 4 and 4P, and goes back to the DOS's
    ///  prompt.
    ///  Without the DOS's disk the test is inconclusive.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("trs80-model3-trsdos")]
    [DataRow("trs80-model4-trsdos")]
    [DataRow("trs80-model4p-trsdos")]
    public void Z80SampleRunsUnderTrsdos(string target)
    {
        string sample = Path.Join(RepositoryRoot(), "sample", "z80");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = new()
        {
            ["project"] = sample,
            ["target"] = target,
            ["stopOnEntry"] = false,
            ["speed"] = "max"
        };

        if (client.TryRequest("launch", launch, out string? failure) is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The DOS's disk was not found: {failure}");
        }

        client.Request("configurationDone", []);

        // The display's rows, those that show something: the greeting, then the DOS's prompt below it.
        List<string> Shown() => [.. (client.Request("retro/display", [])["rows"] as JsonArray ?? [])
            .Select(row => row?.GetValue<string>()?.TrimEnd() ?? "")
            .Where(row => row.Length != 0)];

        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !Done(Shown()); Thread.Sleep(200))
        {
            DateTime.UtcNow.Should().BeBefore(end, $"the sample shows its greeting and the DOS's prompt:\n{string.Join("\n", Shown())}");
        }

        static bool Done(List<string> rows)
        {
            int greeting = rows.IndexOf("HELLO, WORLD!");
            return greeting >= 0 && rows.Skip(greeting + 1).Any(row => row.Contains("Ready", StringComparison.OrdinalIgnoreCase));
        }
    }

    // The TRS-80's screen, 64 columns by 16 rows from $3C00, as rows of text with their trailing spaces left out. A
    // byte below $20 is the capital 64 above it, as the Model I's video RAM has no bit 6.
    private static string Trs80Screen(DapTestClient client)
    {
        byte[] bytes = Convert.FromBase64String(client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0x3C00",
            ["count"] = 1024
        }).String("data") ?? "");

        IEnumerable<string> rows = bytes.Chunk(64).Select(row => new string([.. row.Select(value =>
        {
            int character = value & 0x7F;
            return (char)(character < 0x20 ? character + 0x40 : character);
        })]).TrimEnd());

        return string.Join("\n", rows);
    }

    /// <summary>
    ///  A routine's <c>Keeps:</c> contract is checked only where memory holds the routine's code, as its source lines
    ///  apply only there: a call to its address once the program has written other code over it, as ProDOS fills a
    ///  language card where Integer BASIC's routines were mapped, runs on, and a call to it as built stops.
    /// </summary>
    [TestMethod]
    public void ContractsHoldOnlyWhereTheirCodeIs()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "iiplus": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        const string Keeper = ";; Claims to keep X, and does not.\n;; Keeps: X\nKeeper:\n    inx\n    rts\n";
        Write("src/main.s", $"START:\n    lda #$CA\n    sta Keeper\n    jsr Keeper\nLoop:\n    jmp Loop\n{Keeper}");
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            JsonObject launch = Launch("iiplus");
            (launch["checkContracts"], launch["stopOnEntry"]) = ("stop", false);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            Thread.Sleep(500);
            client.Request("pause", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("pause", "Keeper's inx is now a dex, which is not the routine its contract describes");
        }

        Write("src/main.s", $"START:\n    jsr Keeper\nLoop:\n    jmp Loop\n{Keeper}");
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            JsonObject launch = Launch("iiplus");
            (launch["checkContracts"], launch["stopOnEntry"]) = ("stop", false);
            client.Request("launch", launch);
            client.Request("configurationDone", []);
            JsonObject stopped = client.Event("stopped");
            stopped.String("reason").Should().Be("exception");
            stopped.String("description").Should().Contain("Keeper returned with X changed");
        }
    }

    /// <summary>
    ///  The memory guard reports the program's first write into an area its map keeps, the Apple II's vectors, and not
    ///  its write to the screen, which the map marks writable: a debug console warning by default, a stop with
    ///  <c>memoryGuard: "stop"</c>, from which a continue stops at a breakpoint on the next instruction, nothing with
    ///  <c>"off"</c>. Another value is refused.
    /// </summary>
    [TestMethod]
    public void MemoryGuardReportsWritesToKeptMemory()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "guard", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "iiplus": { "machine": "apple2-iiplus", "environment": "bare" } } }
            """);

        string main = Write("src/main.s", "START:\n    lda #$C1\n    sta $0400\n    sta $03F0\n    nop\nLoop:\n    jmp Loop\n");
        foreach (string mode in (string[])["warn", "stop", "off"])
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("iiplus");
            (launch["memoryGuard"], launch["stopOnEntry"]) = (mode, false);
            client.Request("launch", launch);
            JsonArray lines = [new JsonObject { ["line"] = 7 }];
            if (mode == "stop") { lines.Add(new JsonObject { ["line"] = 5 }); }
            client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = main },
                ["breakpoints"] = lines
            });

            client.Request("configurationDone", []);
            if (mode == "warn")
            {
                string said = "";
                while (!said.StartsWith("The program wrote", StringComparison.Ordinal))
                {
                    said = client.Event("output").String("output") ?? "";
                }

                said.Should().StartWith("The program wrote $C1 to $03F0, in the vectors", "the screen is the program's to write");
                said.Should().Contain("at $6005");
                continue;
            }

            JsonObject stopped = client.Event("stopped");
            if (mode == "stop")
            {
                stopped.String("reason").Should().Be("exception");
                stopped.String("description").Should().StartWith("The program wrote $C1 to $03F0");
                JsonObject pc = client.Request("evaluate", new JsonObject { ["expression"] = "PC" });
                pc.String("result").Should().StartWith("$6008", "the guard stops once the instruction that wrote ends");
                client.Request("continue", new JsonObject { ["threadId"] = 1 });
                client.Event("stopped").String("reason").Should().Be("breakpoint", "the nop's breakpoint is checked as the run resumes");
            }
            else
            {
                stopped.String("reason").Should().Be("breakpoint", "the guard is off");
            }
        }

        // A data breakpoint on the same write that stops is the one stop there; one whose hit count is not yet met
        // leaves the stop to the guard.
        foreach ((string hitCondition, string reason) in (ReadOnlySpan<(string, string)>)[("1", "data breakpoint"), ("2", "exception")])
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("iiplus");
            (launch["memoryGuard"], launch["stopOnEntry"]) = ("stop", false);
            client.Request("launch", launch);
            client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = main },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
            });

            JsonObject watch = new()
            {
                ["dataId"] = "mem:03F0:1",
                ["accessType"] = "write",
                ["hitCondition"] = hitCondition
            };

            client.Request("setDataBreakpoints", new JsonObject { ["breakpoints"] = new JsonArray(watch) });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be(reason);
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint", "the run stopped once at the write");
        }

        using DapTestClient refused = new();
        refused.Request("initialize", []);
        JsonObject loud = Launch("iiplus");
        loud["memoryGuard"] = "loud";
        refused.Fails("launch", loud).Should().Contain("memoryGuard must be warn, stop or off.");
    }

    /// <summary>
    ///  A TI-99/4A target loads in the scratchpad, or at <c>$A000</c> with its <c>memoryExpansion</c>, and launches
    ///  there, in the workspace the console's RESET sets, and runs to a breakpoint in its source.
    /// </summary>
    /// <param name="expanded">Whether the target has the memory expansion.</param>
    /// <param name="address">Where the program loads.</param>
    /// <param name="kilobytes">The RAM its build is told of.</param>
    [TestMethod]
    [DataRow(false, 0x8300, 1)]
    [DataRow(true, 0xA000, 32)]
    public void Ti99TargetsLaunchWhereTheirMapLoadsThem(bool expanded, int address, int kilobytes)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "ti", "cpu": "tms9900", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "ti99-4a", "environment": "bare",
                "options": { "memoryExpansion": {{(expanded ? "true" : "false")}} } } } }
            """);

        string main = Write("main.s", """
            .include <machine.inc>
            Start:
                li   R1, RC_RAM_KB * $100
                movb R1, @Scratchpad + $B0
            Loop:
                jmp  Loop
            """);

        string roms = Ti99DebugTargetTests.RomFolder(subfolder: null);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            JsonObject launched = client.Request("launch", launch);
            ((int?)launched["project"]?["entry"]).Should().Be(address);
            client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result")
                .Should().StartWith($"${address:X4}");

            client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = main },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 6 })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            client.Request("evaluate", new JsonObject { ["expression"] = "WP" }).String("result")
                .Should().StartWith("$83E0");

            client.Request("evaluate", new JsonObject { ["expression"] = "[$83B0]" }).String("result")
                .Should().Be($"${kilobytes:X} ({kilobytes})");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  An 8088 target loads in its map's segment and launches at its entry with every segment register its own, a stack
    ///  and interrupts on, and its breakpoints, labels and lines are at its addresses there.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="kilobytes">Its RAM.</param>
    /// <param name="segment">The segment it runs in.</param>
    [TestMethod]
    [DataRow("ibmpc", 640, 0x1000)]
    [DataRow("ibmpcxt", 256, 0x1000)]
    [DataRow("ibmpcat", 512, 0x1000)]
    [DataRow("clone286", 512, 0x1000)]
    [DataRow("pcjr", 128, 0x0800)]
    [DataRow("tandy1000", 128, 0x0800)]
    [DataRow("tandy1000sx", 640, 0x1000)]
    public void The8088sTargetsLaunchInTheirSegment(string machine, int kilobytes, int segment)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "pc", "cpu": "8088", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare", "options": { "ramKilobytes": {{kilobytes}} } } } }
            """);

        string main = Write("main.s", """
            .include <cpu.inc>
            .include <machine.inc>
            Value:
                .byte 0
            Start:
                call Store
            Loop:
                jmps Loop
            ;; Stores a value.
            ;; Out: Value = the video interrupt's number
            Store:
                mov  BYTE [Value],INT_VIDEO
                ret
            """);

        string roms = PcRomFolder(machine);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            JsonObject launched = client.Request("launch", launch);
            int start = (segment * 16) + 0x0101;
            ((int?)launched["project"]?["entry"]).Should().Be(start);
            Evaluate("IP").Should().Be("$101 (257)");
            foreach (string register in (string[])["CS", "DS", "ES", "SS"])
            {
                Evaluate(register).Should().StartWith($"${segment:X} ", register);
            }

            Evaluate("SP").Should().StartWith("$FFFE");
            client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = main },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 13 })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Evaluate("[Value]").Should().Be("$10 (16)");
            Evaluate("SP").Should().StartWith("$FFFC");

            JsonNode? frame = client.Request("stackTrace", new JsonObject { ["threadId"] = 1 })["stackFrames"]?[1];
            ((int?)frame?["line"]).Should().Be(6, "the caller's frame is at its line");

            JsonNode? frames = client.Request("stackTrace", new JsonObject { ["threadId"] = 1 })["stackFrames"];
            int? id = (int?)frames?[0]?["id"];
            JsonNode? scopes = client.Request("scopes", new JsonObject { ["frameId"] = id })["scopes"];
            JsonNode? scope = (scopes as JsonArray)?.FirstOrDefault(scope => (string?)scope?["name"] == "Store: Stores a value.");
            int? reference = (int?)scope?["variablesReference"];
            JsonObject values = client.Request("variables", new JsonObject { ["variablesReference"] = reference });
            values.ToJsonString().Should().Contain("$10 ", "a label in the segment shows its byte there");

            string? Evaluate(string expression) =>
                client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    // A folder of synthetic ROMs for one of the PC's family.
    private static string PcRomFolder(string machine) => machine switch
    {
        "ibmpc" or "ibmpcxt" or "ibmpcat" or "clone286" => PcDebugTargetTests.RomFolder(),
        "pcjr" => PcjrDebugTargetTests.RomFolder(),
        _ => Tandy1000DebugTargetTests.RomFolder()
    };

    /// <summary>
    ///  A launch that gives the machine less RAM than the target its build was checked for doesn't start a program whose
    ///  stack would have none.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="kilobytes">The launch's RAM.</param>
    [TestMethod]
    [DataRow("ibmpc", 96)]
    [DataRow("tandy1000", 128)]
    public void An8088sLaunchHasRamForItsSegment(string machine, int kilobytes)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "pc", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        Write("main.s", "    ret\n");
        string roms = PcRomFolder(machine);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            launch["ramKilobytes"] = kilobytes;
            client.Fails("launch", launch).Should().Contain("The program has the 64K of segment $1000, which ends past");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  An IBM PC target starts on a machine file's PC AT too, whose machine has the same name, in the same segment.
    /// </summary>
    [TestMethod]
    public void An8088sTargetRunsOnAnAt()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "pc", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "ibmpc", "environment": "bare" } } }
            """);

        Write("main.s", "    ret\n");
        string file = Write("AT" + MachineFile.Extension, """{ "format": 1, "id": "at", "name": "AT", "machine": "ibmpcat" }""");
        string roms = PcDebugTargetTests.RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            launch["machineFile"] = file;
            JsonObject launched = client.Request("launch", launch);
            ((int?)launched["project"]?["entry"]).Should().Be(0x1_0100);
            JsonObject segment = client.Request("evaluate", new JsonObject { ["expression"] = "CS" });
            segment.String("result").Should().StartWith("$1000 ");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    // The page registers, the palette, the sound's source, the keyboard's repeats and its click, and the cassette's motor.
    private const string PcjrServices =
        "$10, $0580, 0, 0, 0; $10, $0581, 0, 0, 0; $10, $1000, $0101, 0, 0; $10, $1001, $0200, 0, 0; $10, $1002, 0, 0, 0; "
            + "$10, 3, 0, 0, 0; $1A, $8000, 0, 0, 0; $16, $0300, 0, 0, 0; $16, $0400, 0, 0, 0; $16, $0401, 0, 0, 0; "
            + "$15, $0200, 0, 0, 0";

    private const string TandyServices =
        "$10, $0580, 0, 0, 0; $10, $1000, $0101, 0, 0; $10, $1001, $0200, 0, 0; $10, $1002, 0, 0, 0; $10, 3, 0, 0, 0; "
            + "$1A, $8000, 0, 0, 0";

    /// <summary>
    ///  The services of a machine's BIOS, and the routines they call, keep the registers that the SDK's source says they
    ///  do, in text and in graphics, and with a serial adapter. So do those of the EGA's and the VGA's.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="options">Its options.</param>
    /// <param name="modes">The video modes to call the video services in.</param>
    /// <param name="own">What the BIOS has that the IBM PC's hasn't.</param>
    [TestMethod]
    [DataRow("ibmpc", "\"serialPort\": \"file\"", new[] { 4, 6, 3 }, "")]
    [DataRow("ibmpc", "\"serialPort\": \"file\", \"displayAdapter\": \"ega\", \"monitor\": \"enhanced\"",
        new[] { 4, 6, 13, 14, 16, 3 }, "")]
    [DataRow("ibmpc", "\"serialPort\": \"file\", \"displayAdapter\": \"ega\", \"monitor\": \"monochrome\"",
        new[] { 15, 7 }, "")]
    [DataRow("ibmpc", "\"displayAdapter\": \"vga\"",
        new[] { 0, 1, 2, 4, 5, 6, 7, 8, 13, 14, 15, 16, 17, 18, 19, 3 }, "")]
    [DataRow("ibmpc", "\"displayAdapter\": \"vga\", \"vgaMonitor\": \"monochrome\"",
        new[] { 0, 5, 15, 18, 19, 2, 7 }, "")]
    [DataRow("pcjr", "", new[] { 4, 6, 8, 9, 10, 3 }, PcjrServices)]
    [DataRow("tandy1000", "\"serialPort\": \"file\"", new[] { 4, 6, 8, 9, 10, 3 }, TandyServices)]
    [DataRow("tandy1000sx", "\"serialPort\": \"file\"", new[] { 4, 6, 8, 9, 10, 3 }, TandyServices)]
    [DataRow("tandy1000sx", "\"displayAdapter\": \"vga\"", new[] { 0, 4, 6, 13, 16, 18, 19, 3 }, "")]
    public void ABiossServicesKeepWhatTheySay(string machine, string options, int[] modes, string own)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "calls", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare", "options": { {{options}} } } } }
            """);

        string adapter = options.Contains("ega") ? "ega" : options.Contains("vga") ? "vga" : "cga";
        string[] others =
        [
            "$10, $0E07, 1, 0, 0", "$11, 0, 0, 0, 0", "$12, 0, 0, 0, 0", "$13, 0, 0, 0, 0", "$13, $0100, 0, 0, 0",
            "$13, $0201, $2000, 1, 4", "$13, $0600, 0, 0, 0", "$13, $0220, $FF00, 1, 0", "$14, $00E3, 0, 0, 0",
            "$14, $0141, 0, 0, 0", "$14, $0300, 0, 0, 0", "$14, $0300, 0, 0, 1", "$15, 0, 0, 0, 0", "$15, $0100, 0, 0, 0",
            "$15, $0900, 0, 0, 0", "$16, $0100, 0, 0, 0", "$16, $0200, 0, 0, 0", "$17, $0041, 0, 0, 0",
            "$17, $0100, 0, 0, 0", "$17, $0200, 0, 0, 0", "$1A, 0, 0, 0, 0", "$1A, $0100, 0, 0, 0"
        ];

        CheckContracts(
            Launch("t"),
            VideoCalls(adapter, modes)
                .Concat(others)
                .Concat(own.Length == 0 ? [] : own.Split("; ")));
    }

    /// <summary>
    ///  The services of the PC AT's BIOS, and of Retrocore's own, keep the registers that the SDK's source says they do,
    ///  with its settings, its diskettes and a fixed disk, in both of the versions that an AT without dumps runs.
    /// </summary>
    /// <param name="megahertz">The machine's speed, which chooses the BIOS: Retrocore's from 12 MHz.</param>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="modes">The video modes to call the display's services in.</param>
    [TestMethod]
    [DataRow(6, "cga", new[] { 4, 6, 3 })]
    [DataRow(6, "ega", new[] { 4, 6, 13, 14, 16, 3 })]
    [DataRow(8, "cga", new[] { 4, 6, 3 })]
    [DataRow(8, "ega", new[] { 4, 6, 13, 14, 16, 3 })]
    [DataRow(8, "vga", new[] { 4, 7, 14, 18, 19, 3 })]
    [DataRow(16, "cga", new[] { 0, 4, 6, 3 })]
    [DataRow(16, "mda", new[] { 7 })]
    [DataRow(16, "vga", new[] { 4, 3 })]
    public void TheAtsServicesKeepWhatTheySay(int megahertz, string adapter, int[] modes)
    {
        string diskette = Path.Join(_folder, "blank.img");
        File.WriteAllBytes(diskette, new byte[80 * 2 * 15 * 512]);
        string hardDisk = Path.Join(_folder, "hard.img");
        File.WriteAllBytes(hardDisk, new byte[615 * 4 * 17 * 512]);

        string[] others =
        [
            "$10, $0E07, 1, 0, 0", "$10, $1300, 7, 3, 0", "$10, $1303, 7, 3, 0", "$11, 0, 0, 0, 0", "$12, 0, 0, 0, 0",
            "$13, 0, 0, 0, 0", "$13, $0100, 0, 0, 0", "$13, $0201, $2000, 1, 0", "$13, $0301, $2000, 1, 0",
            "$13, $0401, $2000, 1, 0", "$13, $0201, $2000, 1, 1", "$13, $0201, $2000, $6001, 0", "$13, $0800, 0, 0, 0",
            "$13, $0800, 0, 0, 1", "$13, $1500, 0, 0, 0", "$13, $1600, 0, 0, 0", "$13, $1703, 0, 0, 0",
            "$13, $1800, 0, $4F0F, 0", "$13, $0220, $FF00, 1, 0", "$13, $0700, 0, 0, 0",
            "$13, 0, 0, 0, $80", "$13, $0100, 0, 0, $80", "$13, $0201, $2000, 1, $80", "$13, $0301, $2000, 1, $80",
            "$13, $0401, 0, 1, $80", "$13, $0800, 0, 0, $80", "$13, $0900, 0, 0, $80", "$13, $0A01, $2000, 1, $80",
            "$13, $0B01, $2000, 1, $80", "$13, $0C00, 0, $0501, $80", "$13, $0D00, 0, 0, $80", "$13, $1000, 0, 0, $80",
            "$13, $1100, 0, 0, $80", "$13, $1400, 0, 0, $80", "$13, $1500, 0, 0, $80", "$13, $0201, $2000, 1, $81",
            "$13, $0201, $2000, 0, $80", "$13, $0600, 0, 0, $80",
            "$14, $00E3, 0, 0, 0", "$14, $0141, 0, 0, 0", "$14, $0300, 0, 0, 0", "$14, $0300, 0, 0, 1",
            "$15, 0, 0, 0, 0", "$15, $8000, 0, 0, 0", "$15, $8100, 0, 0, 0", "$15, $8200, 0, 0, 0",
            "$15, $8300, $3000, 0, 5000", "$15, $8301, 0, 0, 0", "$15, $8400, 0, 0, 0", "$15, $8400, 0, 0, 1",
            "$15, $8500, 0, 0, 0", "$15, $8600, 0, 0, 5000", "$15, $8700, 0, 16, 0", "$15, $8800, 0, 0, 0",
            "$15, $9000, 0, 0, 0", "$15, $9100, 0, 0, 0", "$15, $C000, 0, 0, 0",
            "$16, $0100, 0, 0, 0", "$16, $0200, 0, 0, 0", "$16, $0305, $0101, 0, 0", "$16, $0500, 0, $1E61, 0",
            "$16, $1100, 0, 0, 0", "$16, $1200, 0, 0, 0", "$17, $0041, 0, 0, 0", "$17, $0100, 0, 0, 0",
            "$17, $0200, 0, 0, 0", "$1A, 0, 0, 0, 0", "$1A, $0100, 0, 0, 0", "$1A, $0200, 0, 0, 0",
            "$1A, $0300, 0, $1234, $5600", "$1A, $0400, 0, 0, 0", "$1A, $0500, 0, $1985, $1115",
            "$1A, $0600, 0, $1300, 0", "$1A, $0700, 0, 0, 0", "$1A, $0900, 0, 0, 0"
        ];

        CheckContracts(
            new()
            {
                ["machine"] = "ibmpc",
                ["model"] = megahertz < 12 ? "5170" : "clone286",
                ["source"] = Path.Join(_folder, "main.s"),
                ["processorMegahertz"] = megahertz,
                ["displayAdapter"] = adapter,
                ["extendedKilobytes"] = 512,
                ["disks"] = new JsonArray(diskette),
                ["hardDisks"] = new JsonArray(hardDisk),
                ["controllers"] = false,
                ["sound"] = "off"
            },
            VideoCalls(adapter, modes).Concat(others));
    }

    // Calls of the display's services in each mode, with the EGA's and the VGA's own when it is one.
    private static IEnumerable<string> VideoCalls(string adapter, int[] modes)
    {
        string[] calls =
        [
            "$0100, 0, $0607, 0", "$0200, 0, 0, $1805", "$0300, 0, 0, 0", "$0400, 0, 0, 0", "$0500, 0, 0, 0",
            "$0601, $0700, 0, $184F", "$0702, 0, $0101, $0A0A", "$0800, 0, 0, 0", "$0941, 1, 3, 0", "$0A42, 1, 2, 0",
            "$0B00, 1, 0, 0", "$0B01, $0100, 0, 0", "$0C01, 0, 20, 30", "$0C81, 0, 20, 30", "$0D00, 0, 20, 30",
            "$0E43, 1, 0, 0", "$0E0D, 1, 0, 0", "$0E0A, 1, 0, 0", "$0E08, 1, 0, 0", "$0F00, $0100, 0, 0",
            "$1000, 0, 0, 0"
        ];

        if (adapter == "ega")
        {
            calls =
            [
                .. calls, "$1001, $0100, 0, 0", "$1002, 0, 0, 0", "$1003, 1, 0, 0", "$1130, 0, 0, 0", "$1130, $0200, 0, 0",
                "$1200, $0010, 0, 0", "$1200, $0020, 0, 0", "$1301, 1, 3, 0"
            ];
        }
        else if (adapter == "vga")
        {
            // Blocks are at ES:$8000, and at ES:DI, which is $9000.
            calls =
            [
                .. calls, "$1001, $0100, 0, 0", "$1002, 0, 0, $8000", "$1003, 1, 0, 0", "$1007, 1, 0, 0", "$1008, 0, 0, 0",
                "$1009, 0, 0, $8000", "$1010, 1, $2030, $1000", "$1012, 0, 16, $8000", "$1013, $0100, 0, 0",
                "$1013, $0101, 0, 0", "$1013, 0, 0, 0", "$1015, 1, 0, 0", "$1017, 0, 16, $8000", "$1018, $FF, 0, 0",
                "$1019, 0, 0, 0", "$101A, 0, 0, 0", "$101B, 0, 16, 0", "$1100, $1000, 16, 65", "$1101, 0, 0, 0",
                "$1102, 0, 0, 0", "$1103, 0, 0, 0", "$1104, 0, 0, 0", "$1110, $1000, 16, 65", "$1111, 0, 0, 0",
                "$1112, 0, 0, 0", "$1114, 0, 0, 0", "$1120, 0, 0, 0", "$1121, 0, 16, 25", "$1122, 2, 0, 0",
                "$1123, 3, 0, 0", "$1124, 1, 0, 0", "$1130, 0, 0, 0", "$1130, $0100, 0, 0", "$1130, $0600, 0, 0",
                "$1200, $0010, 0, 0", "$1200, $0020, 0, 0", "$1201, $0030, 0, 0", "$1202, $0030, 0, 0",
                "$1200, $0031, 0, 0", "$1201, $0032, 0, 0", "$1200, $0032, 0, 0", "$1201, $0033, 0, 0",
                "$1200, $0033, 0, 0", "$1201, $0034, 0, 0", "$1200, $0034, 0, 0", "$12FF, $0035, 0, 0",
                "$1201, $0036, 0, 0", "$1200, $0036, 0, 0", "$1300, 1, 3, 0", "$1301, 1, 3, 0", "$1302, 1, 3, 0",
                "$1303, 1, 3, 0", "$1A00, 0, 0, 0", "$1A01, 8, 0, 0", "$1B00, 0, 0, 0", "$1C00, 0, 7, 0",
                "$1C01, $8000, 7, 0", "$1C02, $8000, 7, 0"
            ];
        }

        return modes
            .SelectMany(mode => calls.Prepend($"{mode}, 0, 0, 0").Select(call => $"$10, {call}"));
    }

    /// <summary>
    ///  Runs a program that calls services of the BIOS, on the SDK's build of it, and wants no routine to change a
    ///  register that its source says it keeps.
    /// </summary>
    /// <param name="launch">The machine's launch, of <c>main.s</c>.</param>
    /// <param name="calls">The calls: each its interrupt, and AX, BX, CX and DX.</param>
    private void CheckContracts(JsonObject launch, IEnumerable<string> calls)
    {
        string main = Write("main.s", $$"""
            {{(launch.String("project") is null ? "    .cpu I80286\nBASE = $10000" : "BASE = 0")}}
            Start:
                push cs
                pop  ds
                mov  si,Calls-BASE
            Next:
                cmp  si,End-BASE
                je   Done
                lodsw
                mov  [Call-BASE+1],al
                lodsw
                push ax
                lodsw
                mov  bx,ax
                lodsw
                mov  cx,ax
                lodsw
                mov  dx,ax
                pop  ax
                push si
                push ds
                push cs
                pop  es
                mov  si,Blocks-BASE
                mov  di,$9000
            Call:
                int  0
                pop  ds
                pop  si
                jmps Next
            Done:
                jmps Done
            Calls:
            {{string.Join('\n', calls.Select(call => $"    .word {call}"))}}
            End:

            ; For the AT's function $87: the source, 64K at $020000, and the target, 64K at $030000.
            Blocks:
                .res 16
                .word $FFFF, 0, $9302, 0
                .word $FFFF, 0, $9303, 0
                .res 16
            """);

        int done = Array.IndexOf(File.ReadAllLines(main), "Done:") + 2;
        using DapTestClient client = new();
        client.Request("initialize", []);
        (launch["checkContracts"], launch["stopOnEntry"], launch["roms"], launch["speed"]) = ("stop", true, "sdk", "max");
        client.Request("launch", launch);
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = done })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });

        // It is some seconds of work, several times that beside other tests.
        JsonObject stopped = client.Event("stopped", TimeSpan.FromMinutes(2));
        stopped.String("reason").Should().Be("breakpoint", stopped.ToString());
    }

    /// <summary>
    ///  With the machine's own ROMs, an 8088 target's program calls the BIOS its headers name, reads its data, and gets
    ///  the timer's interrupt, which the BIOS before it left able to come.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>RETROCORE_IBMPC_ROMS</c>, <c>RETROCORE_PCJR_ROMS</c> and <c>RETROCORE_TANDY1000_ROMS</c> name folders with the
    ///   ROMs. Without them the machines run the SDK's build.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="kilobytes">Its RAM.</param>
    /// <param name="roms">The variable that names its ROMs' folder.</param>
    /// <param name="modes">The video modes to set, as the headers name them.</param>
    [TestMethod]
    [DataRow("ibmpc", 640, "RETROCORE_IBMPC_ROMS", "MODE_COLOR_40, MODE_GRAPHICS_320, MODE_GRAPHICS_640")]
    [DataRow("ibmpc", 128, "RETROCORE_IBMPC_ROMS", "MODE_MONO_40, MODE_MONO_80, MODE_GRAPHICS_320_MONO")]
    [DataRow("ibmpcxt", 640, "RETROCORE_IBMPC_ROMS", "MODE_COLOR_40, MODE_GRAPHICS_320, MODE_GRAPHICS_640")]
    [DataRow("ibmpcat", 640, "RETROCORE_IBMPC_ROMS", "MODE_COLOR_40, MODE_GRAPHICS_320, MODE_GRAPHICS_640")]
    [DataRow("pcjr", 128, "RETROCORE_PCJR_ROMS", "MODE_GRAPHICS_160_16, MODE_GRAPHICS_320_16, MODE_GRAPHICS_640_4")]
    [DataRow("tandy1000", 128, "RETROCORE_TANDY1000_ROMS", "MODE_GRAPHICS_160_16, MODE_GRAPHICS_320_16, MODE_GRAPHICS_640_4")]
    [DataRow("tandy1000sx", 640, "RETROCORE_TANDY1000_ROMS", "MODE_GRAPHICS_160_16, MODE_GRAPHICS_320_16, MODE_GRAPHICS_640_4")]
    public void The8088sProgramsCallTheBios(string machine, int kilobytes, string roms, string modes)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "pc", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare", "options": { "ramKilobytes": {{kilobytes}} } } } }
            """);

        string main = Write("main.s", $$"""
            .include <cpu.inc>
            .include <machine.inc>
            Start:
                mov  ax,MODE_COLOR_80
                int  INT_VIDEO
                mov  si,Text
            Print:
                lodsb
                or   al,al
                jz   Hook
                mov  ah,VIDEO_TELETYPE
                xor  bx,bx
                int  INT_VIDEO
                jmps Print
            Hook:
                xor  ax,ax
                mov  es,ax
                es
                mov  WORD [InterruptVectors + INT_TIMER_TICK * 4],Tick
                es
                mov  [InterruptVectors + INT_TIMER_TICK * 4 + 2],cs
            Wait:
                cmp  BYTE [Ticks],3
                jb   Wait
            Printed:
                mov  si,Modes
                mov  di,Results
            Next:
                lodsb
                mov  ah,VIDEO_SET_MODE
                int  INT_VIDEO
                mov  ah,VIDEO_GET_MODE
                int  INT_VIDEO
                es
                mov  ah,[VideoMode]
                mov  [di],ax
                inc  di
                inc  di
                cmp  si,Results
                jb   Next
                int  INT_MEMORY_SIZE
                es
                sub  ax,[MemoryKilobytes]
            Done:
                jmps Done
            Tick:
                cs
                inc  BYTE [Ticks]
                iret
            Text:
                .byte "HELLO, 8088", 13, 10, "SECOND", 0
            Ticks:
                .byte 0
            Modes:
                .byte {{modes}}
            Results:
                .res 6
            """);

        string[] lines = File.ReadAllLines(main);
        int printed = Array.IndexOf(lines, "Printed:") + 2;
        int done = Array.IndexOf(lines, "Done:") + 2;

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("t"));
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = printed }, new JsonObject { ["line"] = done })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        client.Request("retro/text", []).ToJsonString().Should().Contain("HELLO, 8088").And.Contain("SECOND");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        for (int index = 0; index < 3; index++)
        {
            string? mode = Evaluate($"[Modes+{index}]");
            Evaluate($"[Results+{index * 2}]").Should().Be(mode, "the BIOS returns the mode it set");
            Evaluate($"[Results+{(index * 2) + 1}]").Should().Be(mode, "its data holds the mode");
        }

        Evaluate("AX").Should().Be("$0 (0)", "INT 12h returns the memory that the BIOS's data holds");

        string? Evaluate(string expression) =>
            client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result");
    }

    /// <summary>
    ///  With the PCjr's ROMs, a program finds by its header's names the 32K of the largest modes, the sound's source and
    ///  all of the RAM.
    /// </summary>
    [TestMethod]
    public void ThePcjrsHeaderIsItsBios()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "jr", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "pcjr", "environment": "bare" } } }
            """);

        string main = Write("main.s", """
            .include <machine.inc>
            Start:
                mov  ax,MODE_GRAPHICS_320_16
                int  INT_VIDEO
                mov  ax,VIDEO_SEGMENT_32K
                mov  es,ax
                mov  di,0
                mov  al,$01
                es
                mov  [di],al
                mov  ax,CGA_SEGMENT
                mov  es,ax
                es
                mov  al,[di]
                mov  [Seen],al
                xor  ax,ax
                mov  es,ax
                mov  ax,(CLOCK_SET_SOUND_SOURCE << 8) + SOUND_FROM_CHIP
                int  INT_CLOCK
                in   al,SPEAKER_CONTROL
                mov  [Source],al
                es
                mov  ax,[TotalKilobytes]
                mov  [Total],ax
                mov  ah,VIDEO_READ_DOT
                xor  cx,cx
                xor  dx,dx
                int  INT_VIDEO
                mov  [Dot],al
            Done:
                jmps Done
            Seen: .byte 0
            Source: .byte 0
            Total: .word 0
            Dot: .byte $FF
            """);

        int done = Array.IndexOf(File.ReadAllLines(main), "Done:") + 2;
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("t"));
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = done })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Evaluate("[Seen]").Should().Be("$1 (1)", "the BIOS shows the same 16K at both segments");
        Evaluate("[Source] & $60").Should().Be("$60 (96)");
        Evaluate("[Total]").Should().Be("$80 (128)");
        Evaluate("[Dot]").Should().Be("$0 (0)", "the first dot is the high four bits");

        string? Evaluate(string expression) =>
            client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result");
    }

    /// <summary>
    ///  An <c>msdos</c> target boots its DOS, which runs its program: the launch stops at its entry in the segment the DOS
    ///  picked, with its lines and labels there, and the program calls the DOS, reads a file on its disk, and goes back to
    ///  the DOS's prompt.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Without its DOS's disk the test is inconclusive. Without the machine's ROMs it runs the SDK's build.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="options">The target's options.</param>
    [TestMethod]
    [DataRow("ibmpc", "")]
    [DataRow("ibmpc", "\"displayAdapter\": \"ega\", \"ramKilobytes\": 128")]
    [DataRow("ibmpcxt", "")]
    [DataRow("ibmpcat", "")]
    [DataRow("ibmpcat", "\"displayAdapter\": \"vga\", \"processorMegahertz\": 8")]
    [DataRow("clone286", "")]
    [DataRow("pcjr", "")]
    [DataRow("tandy1000", "")]
    [DataRow("tandy1000sx", "\"ramKilobytes\": 256")]
    public void MsdosProgramsRunUnderTheirDos(string machine, string options)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "hello", "cpu": "8088", "sources": ["main.s"],
              "targets": { "t": { "machine": "{{machine}}", "environment": "msdos", "options": { {{options}} },
                                  "files": [{ "path": "data.txt", "name": "DATA.TXT" }] } } }
            """);

        Write("data.txt", "FROM A FILE");
        string main = Write("main.s", """
            .include <environment.inc>
            Start:
                mov  dx,Greeting
                mov  ah,DOS_WRITE_STRING
                int  INT_DOS
                mov  dx,FileName
                mov  ax,DOS_OPEN << 8
                int  INT_DOS
                jc   Exit
                mov  bx,ax
                mov  dx,Buffer
                mov  cx,64
                mov  ah,DOS_READ
                int  INT_DOS
                mov  cx,ax
                mov  bx,STANDARD_OUTPUT
                mov  ah,DOS_WRITE
                int  INT_DOS
            Exit:
                ret
            Greeting:
                .byte "HELLO, DOS", RETURN, LINE_FEED, STRING_END
            FileName:
                .byte "DATA.TXT", 0
            Buffer:
                .res 64
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        if (client.TryRequest("launch", Launch("t"), out string? failure) is not { } launched)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The DOS's disk was not found: {failure}");
            return;
        }

        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 15 })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Evaluate("IP").Should().Be("$100 (256)");
        int segment = Convert.ToInt32((Evaluate("CS") ?? "").Split(' ')[0].TrimStart('$'), 16);
        ((int?)launched["project"]?["entry"]).Should().Be((segment * 16) + 0x0100);
        launched["mediaSpeedResult"]?.String("requested").Should().Be("skip");
        launched["mediaSpeedResult"]?.String("effective").Should().Be("skip", "the disk controller left out its waits");
        JsonNode? frame = client.Request("stackTrace", new JsonObject { ["threadId"] = 1 })["stackFrames"]?[0];
        ((int?)frame?["line"]).Should().Be(3, "the program's lines are in the DOS's segment");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Evaluate("AX").Should().Be("$B (11)", "the DOS read the file");
        Evaluate("[Buffer]").Should().Be("$46 (70)");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        string text = "";
        for (DateTime end = DateTime.UtcNow.AddSeconds(30); !Done(text); Thread.Sleep(200))
        {
            DateTime.UtcNow.Should().BeBefore(end, text);
            JsonArray rows = client.Request("retro/text", [])["rows"] as JsonArray ?? [];
            text = string.Join("\n", rows.Select(row => ((string?)row)?.TrimEnd()));
        }

        string? Evaluate(string expression) =>
            client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result");

        // The DOS's prompt comes after the file's text, which ends without a new line.
        static bool Done(string text) =>
            text.IndexOf("HELLO, DOS", StringComparison.Ordinal) is >= 0 and int greeting
                && text.IndexOf("FROM A FILE", greeting, StringComparison.Ordinal) is >= 0 and int file
                && text.IndexOf("A>", file, StringComparison.Ordinal) >= 0;
    }

    /// <summary>
    ///  <c>rc_cls</c> clears all of the screen's rows, however many the display adapter shows, and no more.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="service">
    ///  The service to call first: one that sets the characters, and so the rows, or a mode that keeps the memory.
    /// </param>
    /// <param name="rows">The rows.</param>
    [TestMethod]
    [DataRow("ibmpc", "cga", "$0F00", 25)]
    [DataRow("ibmpc", "vga", "$1112", 50)]
    [DataRow("ibmpc", "vga", "$0083", 25)]
    [DataRow("ibmpc", "ega", "$1112", 43)]
    [DataRow("ibmpcat", "cga", "$0F00", 25)]
    [DataRow("ibmpcat", "vga", "$1111", 28)]
    public void PortableClearClearsEveryRow(string machine, string adapter, string service, int rows)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "clear", "cpu": "8088", "sources": ["main.s"], "entry": "Main",
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare",
                                  "options": { "displayAdapter": "{{adapter}}" } } } }
            """);

        string main = Write("main.s", $$"""
            .include <rc.inc>
            .section CODE
            Main:
                mov  ax,{{service}}
                mov  bl,0
                int  INT_VIDEO
                mov  ax,CGA_SEGMENT
                mov  es,ax
                xor  di,di
                mov  cx,80 * 60
                mov  ax,$4158
                rep
                stosw
                rc_cls
            Cleared:
                nop
                jmps Cleared
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("t"));
        int cleared = Array.IndexOf(File.ReadAllLines(main), "Cleared:") + 2;
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = cleared })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        byte[] text = Convert.FromBase64String(client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = "0xB8000",
            ["count"] = 80 * 60 * 2
        }).String("data") ?? "");

        text.Chunk(2).TakeWhile(cell => cell[0] == ' ' && cell[1] == 7).Count().Should().Be(80 * rows);
        JsonObject kept = client.Request("evaluate", new JsonObject { ["expression"] = "ES" });
        kept.String("result").Should().StartWith("$B800 ");
    }

    /// <summary>
    ///  The portable macros edit a line, across the screen's rows too, keep to its room, and keep the registers they say
    ///  they do, through the BIOS and through the DOS.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Without its DOS's disk the test is inconclusive, and without the ROMs of a machine other than the IBM PC.
    ///  </para>
    /// </remarks>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="environment">The environment.</param>
    /// <param name="roms">The variable that names its ROMs' folder.</param>
    [TestMethod]
    [DataRow("ibmpc", "bare", "RETROCORE_IBMPC_ROMS")]
    [DataRow("ibmpc", "msdos", "RETROCORE_IBMPC_ROMS")]
    [DataRow("ibmpcxt", "bare", "RETROCORE_IBMPC_ROMS")]
    [DataRow("ibmpcxt", "msdos", "RETROCORE_IBMPC_ROMS")]
    [DataRow("ibmpcat", "bare", "RETROCORE_IBMPC_ROMS")]
    [DataRow("ibmpcat", "msdos", "RETROCORE_IBMPC_ROMS")]
    [DataRow("clone286", "bare", "RETROCORE_IBMPC_ROMS")]
    [DataRow("pcjr", "bare", "RETROCORE_PCJR_ROMS")]
    [DataRow("pcjr", "msdos", "RETROCORE_PCJR_ROMS")]
    [DataRow("tandy1000", "bare", "RETROCORE_TANDY1000_ROMS")]
    [DataRow("tandy1000sx", "msdos", "RETROCORE_TANDY1000_ROMS")]
    public void The8088sPortableMacrosEditLines(string machine, string environment, string roms)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "lines", "cpu": "8088", "sources": ["main.s"], "entry": "Main",
              "targets": { "t": { "machine": "{{machine}}", "environment": "{{environment}}" } } }
            """);

        string main = Write("main.s", """
            .include <rc.inc>
            .section STARTUP
                jmp  Main
            .section CODE
            Main:
                mov  bx,$1111
                mov  cx,$2222
                mov  dx,$3333
                mov  si,$4444
                mov  di,$5555
                mov  bp,$6666
                rc_cls
                call Check
                rc_getkey
                call Check
                rc_putchar
                call Check
                mov  [Key],al
                mov  al,RC_NEWLINE
                rc_putchar
            Again:
                mov  al,'>'
                rc_putchar
                rc_getline Line, 101
                call Check
                mov  [Length],ax
            Read:
                nop
                jmp  Again
            Check:
                cmp  bx,$1111
                jne  Changed
                cmp  cx,$2222
                jne  Changed
                cmp  dx,$3333
                jne  Changed
                cmp  si,$4444
                jne  Changed
                cmp  di,$5555
                jne  Changed
                cmp  bp,$6666
                jne  Changed
                ret
            Changed:
                jmps Changed
            .section BSS
            Key: .res 1
            Length: .res 2
            Line: .res 101
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        if (client.TryRequest("launch", Launch("t"), out string? failure) is null)
        {
            failure.Should().Contain("was not found by its hash");
            Assert.Inconclusive($"The DOS's disk was not found: {failure}");
            return;
        }

        int read = Array.IndexOf(File.ReadAllLines(main), "Read:") + 2;
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = read })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");

        // The PC's up arrow has no character, so the key is the one after it. The line goes past the row's end, and back. The
        // DOS's editor takes the characters out of the line but does not go back to the row above on the screen.
        string wide = new('w', 85);
        Enter($"{(machine == "ibmpc" ? "\u001E" : "")}k{wide}{new string('\b', 10)}x", $"{wide[..75]}x");
        Evaluate("[Key]").Should().Be("$6B (107)");
        if (environment == "bare")
        {
            // The PCjr's BIOS starts its screen in 40 columns.
            string line = $">{wide[..75]}x";
            string[] rows = machine == "pcjr" ? ["k", line[..40], line[40..]] : ["k", line, ""];
            Rows()[..3].Should().Equal(rows);
        }

        Enter("abc\u001Bq", "q");
        Enter("\b\b", "");
        Enter(new string('m', 105), new string('m', 100));

        void Enter(string typed, string expected)
        {
            foreach (char key in typed + '\r')
            {
                client.Request("retro/key", new JsonObject { ["code"] = (int)key }).Int("delivered").Should().Be(1);
            }

            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Evaluate("[Length]").Should().StartWith($"${expected.Length:X} ");
            for (int index = 0; index <= expected.Length; index++)
            {
                int value = index < expected.Length ? expected[index] : 0;
                Evaluate($"[Line+{index}]").Should().Be($"${value:X} ({value})", $"character {index} of '{expected}'");
            }
        }

        string[] Rows()
        {
            JsonArray rows = client.Request("retro/text", [])["rows"] as JsonArray ?? [];
            return [.. rows.Select(row => ((string?)row ?? "").TrimEnd())];
        }

        string? Evaluate(string expression) =>
            client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result");
    }

    /// <summary>
    ///  An Apple IIgs target's cards, a Disk II among them, are in before the firmware runs, with a saved machine's over
    ///  them, so the firmware gives each its slot.
    /// </summary>
    [TestMethod]
    public void AppleIIgsCardsHaveTheirSlots()
    {
        Write("retrocore.json", """
            { "sdk": "1", "cpu": "w65c816", "sources": ["main.s"], "targets": { "t": {
                "machine": "apple2gs", "environment": "bare", "cards": { "4": "diskII16", "5": "mockingboard", "6": "proFile" } } } }
            """);

        Write("main.s", """
            .include <machine.inc>
            .a8
            .i8
            Loop:
                bra  Loop
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("t");
        Apple2gsRoms.GiveOrSkip(launch, Apple2gsRomVersion.Rom01);
        client.Request("launch", launch);
        Cards().Should().Be("""{"1":"empty","2":"empty","3":"empty","4":"diskII16","5":"mockingboard","6":"proFile","7":"empty"}""");
        Evaluate("[$C02D]").Should().StartWith("$F0");

        launch = Launch("t");
        Apple2gsRoms.GiveOrSkip(launch, Apple2gsRomVersion.Rom01);
        launch["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["5"] = "diskII13", ["6"] = "empty" } };
        client.Request("launch", launch);
        Cards().Should().Be("""{"1":"empty","2":"empty","3":"empty","4":"diskII16","5":"diskII13","6":"empty","7":"empty"}""");
        Evaluate("[$C02D]").Should().StartWith("$B0");

        string? Cards() => client.Request("retro/devices", [])["configuration"]?["cards"]?.ToJsonString();
        string Evaluate(string expression) =>
            client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result") ?? "";
    }

    /// <summary>
    ///  An Apple IIgs target launches at <c>$2000</c> in emulation mode, its source steps on into native mode, and the
    ///  memory guard stops at its writes into the Monitor's input buffer, just above the stack, and vectors, but not at
    ///  one into the screen, or into its stack once native mode has it in the input buffer.
    /// </summary>
    [TestMethod]
    public void AppleIIgsTargetsLaunchWithTheirMemoryGuarded()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "gs", "cpu": "w65c816", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "apple2gs", "environment": "bare" } } }
            """);

        Write("main.s", """
            .include <cpu.inc>
            .include <machine.inc>
            .a8
            .i8
            Start:
                sta  InputBuffer
                clc
                xce
                rep  #$30
                .a16
                .i16
                ldx  #$02F0
                txs
                pha
                lda  #$1234
                sta  TextPage1
                sta  SuperHiResPalettes
                sta  UserIrqVector
            Loop:
                bra  Loop
            """);

        string roms = Apple2gsDebugTargetTests.RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            launch["bootSeconds"] = 0.01;
            launch["memoryGuard"] = "stop";
            JsonObject launched = client.Request("launch", launch);
            ((int?)launched["project"]?["entry"]).Should().Be(0x2000);
            ((string?)launched["project"]?["model"]).Should().Be("rom01");
            Evaluate("PC").Should().StartWith("$2000");
            Evaluate("E").Should().StartWith("$1");
            Evaluate("S").Should().StartWith("$1FF");
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("description")
                .Should().MatchRegex(@"^The program wrote \$[0-9A-F]{2} to \$0200, in the Monitor's input buffer");

            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("description")
                .Should().StartWith("The program wrote $34 to $03FE, in the vectors: DOS's and ProDOS's from $03D0,");

            Evaluate("E").Should().StartWith("$0");
            Evaluate("S").Should().StartWith("$2EE");
            Evaluate("[$0400].w").Should().StartWith("$1234");

            string Evaluate(string expression) =>
                client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result") ?? "";
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROMs, the routines the Apple IIgs's <c>&lt;machine.inc&gt;</c> names return to a project's
    ///  program that calls them, and leave the zero page the memory map gives a program alone. The text on the screen,
    ///  the keys read and the Toolbox's version are checked too, but not what the rest do, such as <c>Beep</c>.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    /// <param name="version">Its ROM.</param>
    [TestMethod]
    [DataRow("apple2gs", Apple2gsRomVersion.Rom01)]
    [DataRow("apple2gs-rom03", Apple2gsRomVersion.Rom03)]
    public void AppleIIgsHeaderNamesTheRomsRoutines(string machine, Apple2gsRomVersion version)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "gs", "cpu": "w65c816", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "{{machine}}", "environment": "bare" } } }
            """);

        string main = Write("main.s", """
            .include <cpu.inc>
            .include <machine.inc>
            .a8
            .i8
            Start:
                ldx  #3
            Fill:
                lda  #$A5
                sta  $06, x
                sta  $FA, x
                dex
                bpl  Fill
                jsr  SetKeyboard
                jsr  SetScreen
                jsr  InitDisplay
                jsr  Home
                lda  #'G' | $80
                jsr  CharacterOut
                jsr  SetInverse
                lda  #'S' | $80
                jsr  ScreenOut
                jsr  SetNormal
                lda  #$3C
                jsr  PrintHexByte
                lda  #$0B
                jsr  PrintHexDigit
                jsr  PrintReturn
                lda  #5
                jsr  VerticalTabTo
                jsr  CursorUp
                lda  #'!' | $80
                jsr  CharacterOut
                jsr  ClearToEndOfLine
                jsr  Beep
                lda  #<Keys
                sta  InputHook
                lda  #>Keys
                sta  InputHookHigh
                jsr  ReadKey
                sta  Key
                lda  #'?' | $80
                sta  PromptCharacter
                jsr  GetLineNoPrompt
                stx  a:Lengths
                jsr  GetLine
                stx  a:Lengths + 1
                jsr  GetLineAfterReturn
                stx  a:Lengths + 2
                lda  InputBuffer
                sta  Typed
                lda  #1
                jsr  Delay
                sta  Delayed
                sec
                jsr  IdentifyMachine
                lda  #0
                rol
                sta  IsOlder
                clc
                xce
                rep  #$30
                .a16
                .i16
                pea  0
                ldx  #$0401
                jsl  ToolDispatcher
                sta  ToolError
                pla
                sta  ToolVersion
                sec
                xce
                .a8
                .i8
            Done:
                jmp  Done
            Keys:
                inc  a:Count
                lda  Count
                and  #1
                beq  Return
                lda  #'K' | $80
                rts
            Return:
                lda  #KEY_RETURN
                rts
            Count:
                .byte 0
            Key:
                .byte 0
            Lengths:
                .byte 0, 0, 0
            Typed:
                .byte 0
            Delayed:
                .byte $FF
            IsOlder:
                .byte $FF
            ToolError:
                .word $FFFF
            ToolVersion:
                .word 0
            """);

        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("t");
        Apple2gsRoms.GiveOrSkip(launch, version);
        client.Request("launch", launch);
        client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject
            {
                ["line"] = File.ReadAllLines(main).Index().Single(line => line.Item == "    jmp  Done").Index + 1
            })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");

        // The first line reads GS3CB, its S in inverse, and the fifth has the exclamation mark.
        Bytes("$0400", 6).Should().Equal(0xC7, 0x13, 0xB3, 0xC3, 0xC2, 0xA0);
        Bytes("$0600", 2).Should().Equal(0xA1, 0xA0);

        // The input hook gives K and a return in turn: the key, an empty line, and two lines of a K.
        Bytes("Key", 1).Should().Equal(0xCB);
        Bytes("Lengths", 3).Should().Equal(0, 1, 1);
        Bytes("Typed", 1).Should().Equal(0xCB);
        Bytes("Delayed", 1).Should().Equal(0);
        Bytes("IsOlder", 1).Should().Equal(0);
        Bytes("ToolError", 2).Should().Equal(0, 0);
        Bytes("ToolVersion", 2).Should().NotEqual([0, 0]);
        Bytes("$06", 4).Should().OnlyContain(value => value == 0xA5);
        Bytes("$FA", 4).Should().OnlyContain(value => value == 0xA5);

        byte[] Bytes(string start, int count) =>
        [
            .. Enumerable.Range(0, count).Select(offset =>
            {
                JsonObject arguments = new() { ["expression"] = $"[{start} + {offset}]" };
                string value = client.Request("evaluate", arguments).String("result") ?? "";
                return Convert.ToByte(value.Split(' ')[0].TrimStart('$'), fromBase: 16);
            })
        ];
    }

    /// <summary>
    ///  On the TI-99/4A, whose step runs a whole instruction's memory cycles, a data breakpoint stops at the byte a
    ///  byte instruction writes and not at the other of its word, a frozen byte stays as it was, and the memory guard
    ///  stops at a write into the console's interrupt workspace.
    /// </summary>
    [TestMethod]
    public void Ti99AccessesReachTheDebugger()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "ti", "cpu": "tms9900", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "ti99-4a", "environment": "bare" } } }
            """);

        Write("main.s", """
            Start:
                li   R1, $0741
                movb R1, @$83B0
                movb R1, @$83B1
                mov  R1, @$83B2
                mov  R1, @$83C0
            Loop:
                jmp  Loop
            """);

        string roms = Ti99DebugTargetTests.RomFolder(subfolder: null);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            launch["memoryGuard"] = "stop";
            client.Request("launch", launch);
            JsonObject watch = new() { ["dataId"] = "mem:83B1:1", ["accessType"] = "write" };
            client.Request("setDataBreakpoints", new() { ["breakpoints"] = new JsonArray(watch) });
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("retro/memory/freeze", new()
            {
                ["memoryReference"] = "0x83B2",
                ["freeze"] = new JsonArray(new JsonObject { ["offset"] = 0, ["value"] = 0x55 })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.String("description").Should().Be("Wrote $07 to $83B1.");

            client.Request("continue", new() { ["threadId"] = 1 });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should()
                .StartWith("The program wrote $07 to $83C0, in the console's interrupt workspace");

            string? Value(string expression) =>
                client.Request("evaluate", new() { ["expression"] = expression }).String("result");

            Value("[$83B2]").Should().Be("$55 (85) (frozen)");
            Value("[$83B3]").Should().Be("$41 (65)");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  An interrupt that comes as a TI-99/4A program runs saves its context in the console's interrupt workspace. The
    ///  memory guard does not take that for the program's write, and the program runs on to the handler.
    /// </summary>
    [TestMethod]
    public void Ti99InterruptsPassTheMemoryGuard()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "ti", "cpu": "tms9900", "sources": ["main.s"], "entry": "Start",
              "targets": { "t": { "machine": "ti99-4a", "environment": "bare" } } }
            """);

        // The 9901's INT2 and the VDP's interrupt (register 1 = $E0) are enabled.
        Write("main.s", """
            Start:
                limi 2
                li   R12, 0
                sbo  2
                li   R0, $E081
                movb R0, @$8C02
                swpb R0
                movb R0, @$8C02
            Loop:
                jmp  Loop
            """);

        string roms = Ti99DebugTargetTests.RomFolder(subfolder: null, interrupts: true);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = Launch("t");
            launch["romDirectory"] = roms;
            launch["memoryGuard"] = "stop";
            client.Request("launch", launch);
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject
                {
                    ["instructionReference"] = $"0x{Ti99DebugTargetTests.InterruptEntry:X4}"
                })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            client.Request("evaluate", new() { ["expression"] = "WP" }).String("result").Should().StartWith("$83C0");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    /// <summary>
    ///  A <c>dfs</c> target's launch fits the disk interface, boots its disk holding SHIFT, and stops at its entry once
    ///  !BOOT has run the program, on the model B and on a model A, whose disk interface the launch fits.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("bbcb")]
    [DataRow("bbca")]
    public void DfsLaunchBootsItsDisk(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "dfs": { "machine": "{{machine}}", "environment": "dfs" } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("dfs"))["project"]?["entry"]?.GetValue<int>().Should().Be(0x1901);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$1901");

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  A <c>dfs</c> target, or its launch, cannot give the disks, the boot or the disk interface its launch decides,
    ///  nor <c>bootSeconds</c>, as the machine boots its disk from power-on.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="inTarget">Whether the target's options give it, rather than the launch.</param>
    [TestMethod]
    [DataRow("disks", "[\"x.ssd\"]", true)]
    [DataRow("boot", "false", false)]
    [DataRow("diskInterface", "true", true)]
    [DataRow("bootSeconds", "1", false)]
    [DataRow("bootSeconds", "1", true)]
    public void DfsLaunchRefusesWhatItsDiskDecides(string option, string value, bool inTarget)
    {
        string options = inTarget ? $$""", "options": { "{{option}}": {{value}} }""" : "";
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"],
              "targets": { "dfs": { "machine": "bbcb", "environment": "dfs"{{options}} } } }
            """);

        Write("src/main.s", "rts\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("dfs");
        if (!inTarget) { launch[option] = JsonNode.Parse(value); }
        client.Fails("launch", launch).Should().EndWith(option == "bootSeconds"
            ? "the 'dfs' environment boots its image from power-on, so its options and its launch cannot give 'bootSeconds'."
            : $"a dfs target boots its own disk in drive 0, so its options and its launch cannot give '{option}'.");
    }

    /// <summary>
    ///  A <c>basic</c> target's launch puts its tape in cassette 1 with PLAY down, types LOAD at BASIC's prompt and RUN
    ///  once the program is in, and stops at its entry, on BASIC 4, BASIC 2 and BASIC 1.
    /// </summary>
    /// <param name="machine">The catalog machine.</param>
    [TestMethod]
    [DataRow("pet4032")]
    [DataRow("pet4032-business")]
    [DataRow("pet2001-basic2")]
    [DataRow("pet2001")]
    public void BasicLaunchLoadsItsTape(string machine)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "pet": { "machine": "{{machine}}", "environment": "basic" } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launched = client.Request("launch", Launch("pet"));
        launched["project"]?["entry"]?.GetValue<int>().Should().Be(0x0411);
        launched["mediaSpeedResult"].String("requested").Should().Be("skip");
        launched["mediaSpeedResult"].String("effective").Should().Be(machine == "pet2001" ? "fast" : "skip");
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$411 ");

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  A Commodore 64 <c>basic</c> target's launch puts its tape in the Datasette with PLAY down, or its disk in a
    ///  1541 as device 8, types LOAD, or LOAD"GAME",8, at BASIC's prompt and RUN once the program is in, and stops at
    ///  its entry, behind the BASIC line at <c>$0801</c>.
    /// </summary>
    /// <param name="boot">The image the target boots, <c>tape</c> or <c>disk</c>.</param>
    [TestMethod]
    [DataRow("tape")]
    [DataRow("disk")]
    public void C64BasicLaunchLoadsItsImage(string boot)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "c64": { "machine": "c64", "environment": "basic", "image": { "boot": "{{boot}}" } } } }
            """);

        Write("src/main.s", ".include <machine.inc>\n.include <environment.inc>\nDATA:\n    nop\nSTART:\n    lda #CLEAR_SCREEN\n    jsr KernalCharacterOut\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launched = client.Request("launch", Launch("c64"));
        launched["project"]?["entry"]?.GetValue<int>().Should().Be(0x0811);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$811 ");

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  A VIC-20 <c>basic</c> target's launch puts its tape in the Datasette with PLAY down, or its disk in a 1541 as
    ///  device 8, types LOAD, or LOAD"GAME",8, at BASIC's prompt and RUN once the program is in, and stops at its entry,
    ///  behind the BASIC line at the start its RAM gives BASIC: <c>$1001</c> with no expansion, <c>$1201</c> with 8K.
    /// </summary>
    /// <param name="boot">The image the target boots, <c>tape</c> or <c>disk</c>.</param>
    /// <param name="expansion">The target's <c>ramExpansion</c>.</param>
    /// <param name="entry">The program's entry.</param>
    [TestMethod]
    [DataRow("tape", "none", 0x1011)]
    [DataRow("disk", "8k", 0x1211)]
    public void Vic20BasicLaunchLoadsItsImage(string boot, string expansion, int entry)
    {
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "vic20": { "machine": "vic20", "environment": "basic", "options": { "ramExpansion": "{{expansion}}" }, "image": { "boot": "{{boot}}" } } } }
            """);

        Write("src/main.s", ".include <machine.inc>\n.include <environment.inc>\nDATA:\n    nop\nSTART:\n    lda #CLEAR_SCREEN\n    jsr KernalCharacterOut\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launched = client.Request("launch", Launch("vic20"));
        launched["project"]?["entry"]?.GetValue<int>().Should().Be(entry);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith($"${entry:X} ");

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  Configured watches and beam filters do not prevent Skip during PET project boot.
    /// </summary>
    /// <param name="watch">Whether to install a memory watch rather than a beam observer.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void PetProjectTapeSkipsWithObserversConfigured(bool watch)
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "pet": { "machine": "pet4032", "environment": "basic" } } }
            """);

        Write("src/main.s", "START:\n    nop\n    jmp START\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("pet");
        launch["tapeSpeed"] = "skip";
        launch["ioMode"] = "fast";
        JsonNode? first = client.Request("launch", launch)["mediaSpeedResult"];
        first.String("effective").Should().Be("skip");
        if (watch)
        {
            client.Request("setDataBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "0x0410", ["accessType"] = "write" })
            });
        }
        else
        {
            client.Request("setExceptionBreakpoints", new JsonObject
            {
                ["filters"] = new JsonArray("scanline")
            });
        }

        JsonNode? result = client.Request("launch", launch.DeepClone().AsObject())["mediaSpeedResult"];
        result.String("requested").Should().Be("skip");
        result.String("effective").Should().Be("skip");
        result.Long("cycles").Should().Be(first.Long("cycles"));
    }

    /// <summary>
    ///  A live Skip meets both boundary breakpoints; instruction stepping at the first runs the ROM instead.
    /// </summary>
    /// <param name="model">The PET model.</param>
    /// <param name="step">Whether to step the boundary instead of continuing.</param>
    /// <param name="entry">The data-read entry.</param>
    /// <param name="tapeReturn">The ROM return.</param>
    /// <param name="continuation">The calling continuation.</param>
    /// <param name="port">The cassette port.</param>
    [TestMethod]
    [DataRow("pet4032", false, "F3FE", "F92A", "F418", 1)]
    [DataRow("pet4032", true, "F3FE", "F92A", "F418", 1)]
    [DataRow("pet4032-business", false, "F3FE", "F92A", "F418", 1)]
    [DataRow("pet4032-business", true, "F3FE", "F92A", "F418", 1)]
    [DataRow("pet2001-basic2", false, "F3BF", "F8E5", "F3D9", 1)]
    [DataRow("pet2001-basic2", true, "F3BF", "F8E5", "F3D9", 1)]
    [DataRow("pet4032", false, "F3FE", "F92A", "F418", 2)]
    [DataRow("pet4032", true, "F3FE", "F92A", "F418", 2)]
    [DataRow("pet4032-business", false, "F3FE", "F92A", "F418", 2)]
    [DataRow("pet2001-basic2", false, "F3BF", "F8E5", "F3D9", 2)]
    public void PetLiveTapeSkipRespectsDebuggerBoundaries(
        string model, bool step, string entry, string tapeReturn, string continuation, int port)
    {
        string tape = Path.Join(_folder, "live.prg");
        File.WriteAllBytes(tape, PetSysProgram.Build([0x60]));
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "pet",
            ["model"] = model,
            ["sdkRoms"] = BasicNames.Inputs,
            ["diskUnits"] = new JsonArray(),
            [$"cassette{port}"] = tape,
            ["bootSeconds"] = 3,
            ["ioMode"] = "fast",
            ["speed"] = "max",
            ["stopOnEntry"] = true,
            ["textOnly"] = true,
            ["tapeSpeed"] = "skip"
        });

        JsonObject breakpoints = client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(
                new JsonObject { ["instructionReference"] = $"0x{entry}" })
        });

        ((JsonArray?)breakpoints["breakpoints"]).Should().NotBeNull().And.HaveCount(1);
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("retro/type", new JsonObject { ["text"] = port == 1 ? "LOAD\r" : "LOAD\"\",2\r" });
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped", s_tapeHeaderWait).String("reason").Should().Be("instruction breakpoint");
        Pc().Should().StartWith($"${entry}");

        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(
                new JsonObject { ["instructionReference"] = $"0x{entry}" },
                new JsonObject { ["instructionReference"] = $"0x{tapeReturn}" },
                new JsonObject { ["instructionReference"] = $"0x{continuation}" })
        });

        if (step)
        {
            client.Request("next", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            Pc().Should().NotStartWith($"${tapeReturn}", "single stepping executes the ROM rather than skipping it");
            client.NoEvent("retro/mediaSpeed", TimeSpan.FromMilliseconds(100));
            return;
        }

        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        JsonObject skipped = client.Event("retro/mediaSpeed");
        skipped.String("requested").Should().Be("skip");
        skipped.String("effective").Should().Be("skip");
        skipped.String("device").Should().Be($"cassette{port}");
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        Pc().Should().StartWith($"${tapeReturn}", "the destination boundary is checked after the transfer");

        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        Pc().Should().StartWith($"${continuation}");

        string Pc() => client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result") ?? "";
    }

    /// <summary>
    ///  Frozen memory and automation runs retain their instruction-by-instruction guarantees during a tape load.
    /// </summary>
    /// <param name="mode">The debugger condition requiring real firmware.</param>
    [TestMethod]
    [DataRow("freeze")]
    [DataRow("scripted")]
    [DataRow("live")]
    public void PetLiveTapeSkipFallsBackForDebuggerObservers(string mode)
    {
        string tape = Path.Join(_folder, "live.prg");
        File.WriteAllBytes(tape, PetSysProgram.Build([0x60]));
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "pet",
            ["model"] = "pet4032",
            ["sdkRoms"] = BasicNames.Inputs,
            ["diskUnits"] = new JsonArray(),
            ["cassette1"] = tape,
            ["bootSeconds"] = 3,
            ["ioMode"] = "fast",
            ["speed"] = "max",
            ["stopOnEntry"] = true,
            ["textOnly"] = true,
            ["tapeSpeed"] = "skip"
        });

        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0xF3FE" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("retro/type", new JsonObject { ["text"] = "LOAD\r" });
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped", s_tapeHeaderWait).String("reason").Should().Be("instruction breakpoint");

        byte[] jump = Read("0xF3FE", 3);
        jump[0].Should().Be(0x4C, "the verified ROM enters the tape routine with a JMP");
        int inside = jump[1] | (jump[2] << 8);
        if (mode == "freeze")
        {
            client.Request("retro/memory/freeze", new JsonObject
            {
                ["memoryReference"] = "0x0401",
                ["freeze"] = new JsonArray(new JsonObject { ["offset"] = 0, ["value"] = 0x5A })
            });

            client.Request("setInstructionBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["instructionReference"] = $"0x{inside:X4}" },
                    new JsonObject { ["instructionReference"] = "0xF92A" })
            });

            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Pc().Should().StartWith($"${inside:X4}", "the ROM must execute while memory is frozen");
            client.Request("setInstructionBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0xF92A" })
            });

            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Pc().Should().StartWith("$F92A");
            Read("0x0401", 1).Should().Equal([0x5A], "the loader cannot replace a frozen byte");
        }
        else
        {
            client.Request("setInstructionBreakpoints", new JsonObject { ["breakpoints"] = new JsonArray() });
            client.Request("retro/runUntil", new JsonObject
            {
                ["policy"] = mode,
                ["stopOn"] = new JsonObject { ["kind"] = "instruction", ["address"] = inside },
                ["maxCycles"] = 10_000
            });

            client.Event("retro/run/result").String("outcome").Should().Be("matched",
                "automation must observe instructions inside the eligible transfer");
        }

        client.Request("retro/mediaSpeed", []).String("tape").Should().Be("skip");

        string Pc() => client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result") ?? "";
        byte[] Read(string address, int count) => Convert.FromBase64String(client.Request("readMemory", new JsonObject
        {
            ["memoryReference"] = address,
            ["count"] = count
        }).String("data") ?? "");
    }

    /// <summary>
    ///  An unsupported live tape operation reports Fast without changing the requested Skip preference.
    /// </summary>
    [TestMethod]
    public void PetUnsupportedLiveTapeReportsFast()
    {
        string tape = Path.Join(_folder, "live.prg");
        File.WriteAllBytes(tape, PetSysProgram.Build([0x60]));
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "pet",
            ["model"] = "pet2001",
            ["sdkRoms"] = BasicNames.Inputs,
            ["diskUnits"] = new JsonArray(),
            ["cassette1"] = tape,
            ["bootSeconds"] = 3,
            ["ioMode"] = "fast",
            ["speed"] = "max",
            ["stopOnEntry"] = true,
            ["textOnly"] = true,
            ["tapeSpeed"] = "skip"
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("retro/type", new JsonObject { ["text"] = "LOAD\r" });
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        JsonObject fallback = client.Event("retro/mediaSpeed");
        fallback.String("kind").Should().Be("tape");
        fallback.String("requested").Should().Be("skip");
        fallback.String("effective").Should().Be("fast");
        fallback.String("device").Should().Be("cassette1");
        fallback.String("reason").Should().Be("unsupportedOperation");
        client.Request("retro/mediaSpeed", []).String("tape").Should().Be("skip");
    }

    /// <summary>
    ///  A <c>basic</c> target, or its launch, cannot give the tape, disks or units its launch decides.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="inTarget">Whether the target's options give it, rather than the launch.</param>
    [TestMethod]
    [DataRow("cassette1", "\"x.tap\"", true)]
    [DataRow("cassette1", "\"x.tap\"", false)]
    [DataRow("disks", "[\"x.d64\"]", false)]
    [DataRow("diskUnits", "[8]", true)]
    [DataRow("diskModel", "\"2040\"", false)]
    public void BasicLaunchRefusesWhatItsMediaDecides(string option, string value, bool inTarget)
    {
        string options = inTarget ? $$""", "options": { "{{option}}": {{value}} }""" : "";
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "tape": { "machine": "pet4032", "environment": "basic"{{options}} } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Launch("tape");
        if (!inTarget) { launch[option] = JsonNode.Parse(value); }
        client.Fails("launch", launch).Should().EndWith(
            $"a basic target boots its own tape or disk, so its options and its launch cannot give '{option}'.");
    }

    /// <summary>
    ///  A <c>basic</c> target cannot boot its disk on BASIC 1's PET, whose IEEE-488 routines stop disk drives, nor name
    ///  as its <c>bootImage</c> what is not a folder when it boots the disk; a tape target never reads it.
    /// </summary>
    [TestMethod]
    public void BasicDiskLaunchRefusesBasic1AndAMissingFolder()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"],
              "targets": {
                "basic1": { "machine": "pet2001", "environment": "basic", "image": { "boot": "disk" } },
                "missing": { "machine": "pet4032", "environment": "basic", "image": { "boot": "disk" }, "bootImage": "no-such-folder" },
                "tape": { "machine": "pet4032", "environment": "basic", "bootImage": "no-such-folder" } } }
            """);

        Write("src/main.s", "rts\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("basic1")).Should().EndWith(
            "BASIC 1's IEEE-488 routines have the bug that stops disk drives working, so it cannot boot its 4040 disk; boot the tape, or target a PET with BASIC 2 or 4.");

        client.Fails("launch", Launch("missing")).Should().EndWith(
            $"its 'bootImage', {Path.Join(_folder, "no-such-folder")}, is not a folder of the 4040's ROMs.");

        Action build = () => ProjectBuild.Build(RetrocoreProject.Load(_folder).Target("basic1"));
        build.Should().Throw<ProjectException>("the build refuses it too").WithMessage("*cannot boot its 4040 disk*");
        RetrocoreProject.Load(_folder).Target("tape").RequireSupported();
    }

    /// <summary>
    ///  A <c>basic</c> target whose image boots its disk boots it in unit 8 to its entry: with MAME's c4040 set, found by
    ///  hash, when <c>RETROCORE_PET_ROMS</c> has it, and otherwise with the SDK's build of the 4040's ROMs.
    /// </summary>
    [TestMethod]
    public void BasicDiskLaunchBootsWithTheDrivesRoms()
    {
        string drive = Path.Join(PetMachineTests.RomRoot, "c4040");
        string bootImage = Directory.Exists(drive) ? $", \"bootImage\": \"{drive.Replace('\\', '/')}\"" : "";
        Write("retrocore.json", $$"""
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "disk": { "machine": "pet4032", "environment": "basic", "image": { "boot": "disk" }{{bootImage}} } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("disk"));
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$411 ");
    }

    /// <summary>
    ///  A <c>sos</c> program over 32K, which stays at <c>$2000</c> and whose code runs past <c>$A000</c>, in the fixed
    ///  system RAM above the switched bank SOS gives the interpreter below it, has its lines mapped there too: the
    ///  launch stops at its entry there, and a breakpoint there stops.
    /// </summary>
    [TestMethod]
    public void SosLaunchMapsLinesInEachBankTheProgramSpans()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "sos": { "machine": "apple3", "environment": "sos" } } }
            """);

        string main = Write("src/main.s", "    jmp START\n    .res $8000\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("sos"))["project"]?["entry"]?.GetValue<int>().Should().Be(0xA003, "over 32K, the program stays at $2000");
        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 6 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the line above $A000 is mapped where SOS runs it");
    }

    /// <summary>
    ///  A <c>sos</c> target's launch puts its boot disk in .D1, and the Apple III boots SOS from it, which starts the
    ///  interpreter: the launch stops at its entry, past its first byte's <c>JMP</c>, with its lines mapped where SOS
    ///  runs it, so a breakpoint in its source binds and stops. Its target cannot give the disks.
    /// </summary>
    [TestMethod]
    public void SosLaunchBootsItsDisk()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": {
                "sos": { "machine": "apple3", "environment": "sos" },
                "disks": { "machine": "apple3", "environment": "sos", "options": { "disks": ["x.dsk"] } } } }
            """);

        string main = Write("src/main.s", "    jmp START\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("disks")).Should().EndWith(
            "a sos target boots its own disk in .D1, so its options and its launch cannot give 'disks'.");

        client.Request("launch", Launch("sos"))["project"]?["entry"]?.GetValue<int>().Should().Be(0x9F03, "the program is placed at the top of its bank, at $9F00");
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$9F03");

        JsonObject set = client.Request("setBreakpoints", new JsonObject
        {
            ["source"] = new JsonObject { ["path"] = main },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = 5 })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint", "the program's lines are mapped where SOS runs it");
    }

    /// <summary>
    ///  On the Apple II, HELLO CALLs an entry at <c>$8000</c>, which Integer BASIC cannot write as a number, as
    ///  <c>-32767-1</c>, and the program starts there.
    /// </summary>
    [TestMethod]
    public void Dos33LaunchCallsAnEntryAt8000OnTheII()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"], "entry": "START",
              "targets": { "dos": { "machine": "apple2-ii", "environment": "dos33", "memoryMap": { "load": "$7FFF" } } } }
            """);

        Write("src/main.s", "DATA:\n    nop\nSTART:\n    lda #1\nLoop:\n    jmp Loop\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", Launch("dos"))["project"]?["entry"]?.GetValue<int>().Should().Be(0x8000);
        client.Request("evaluate", new JsonObject
        {
            ["expression"] = "PC"
        }).String("result").Should().StartWith("$8000");
    }

    /// <summary>
    ///  A <c>dos33</c> target, or its launch, cannot give the options of the Disk II its launch boots, nor launch with its
    ///  image off, nor on the Apple II's original Monitor, which boots no disk.
    /// </summary>
    [TestMethod]
    public void Dos33LaunchRefusesWhatItsDiskDecides()
    {
        Write("retrocore.json", """
            { "sdk": "1", "name": "game", "cpu": "6502", "sources": ["src/*.s"],
              "targets": {
                "image": { "machine": "apple2-iiplus", "environment": "dos33", "options": { "diskImage": "x.dsk" } },
                "none": { "machine": "apple2-iiplus", "environment": "dos33", "image": false },
                "original": { "machine": "apple2-ii", "environment": "dos33", "options": { "monitor": "original" } } } }
            """);

        Write("src/main.s", "rts\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Fails("launch", Launch("image")).Should().EndWith(
            "a dos33 target boots its own disk in slot 6's 16-sector Disk II, so its options and its launch cannot give 'diskImage'.");

        JsonObject thirteen = Launch("none");
        thirteen["diskSectors"] = 13;
        client.Fails("launch", thirteen).Should().EndWith(
            "a dos33 target boots its own disk in slot 6's 16-sector Disk II, so its options and its launch cannot give 'diskSectors'.");

        client.Fails("launch", Launch("none")).Should().EndWith("the 'dos33' environment boots its image, so its image cannot be false to launch it.");
        client.Fails("launch", Launch("original")).Should().EndWith(
            "a dos33 target boots its disk as the machine powers on, which the Apple II's original Monitor does not do; leave out 'monitor', or give 'autostart'.");
    }

    // Makes a IIc's launch run the SDK's ROM where the dumps' folder lacks the machine's.
    private static JsonObject WithIIcRoms(JsonObject launch, string machine) => machine switch
    {
        "apple2-iic" => Apple2cRoms.WithRoms(launch, "apple2c4"),
        "apple2-iic-plus" => Apple2cRoms.WithRoms(launch, "apple2cp"),
        _ => launch
    };

    private JsonObject Launch(string target) => new()
    {
        ["project"] = _folder,
        ["target"] = target,
        ["controllers"] = false,
        ["sound"] = "off",
        ["speed"] = "max"
    };

    private string Write(string path, string text)
    {
        string file = Path.GetFullPath(Path.Join(_folder, path));
        Directory.CreateDirectory(Path.GetDirectoryName(file) ?? _folder);
        File.WriteAllText(file, text);
        return file;
    }
}