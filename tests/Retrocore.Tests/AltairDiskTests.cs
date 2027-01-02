// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Altair;

namespace Retrocore.Tests;

/// <summary>
///  The Altair's 88-DCDD floppy controller and FD-400 drives: the status, sector position and data ports at the cycles
///  MITS's timing and schematics give, stepping and head loading, reading and writing sectors; the disk images; the DBL and MBL
///  PROMs from their SDK sources; and CP/M 2.2 booting through DBL. <see cref="AltairDiskSessionTests"/> work the disks.
/// </summary>
/// <remarks>
///  <para>
///   The PROM dumps and disks are in <c>RETROCORE_ALTAIR_DISK</c>, or the dumps in the external test data's
///   <c>altair-disk</c> folder and the disks in <see cref="TestMedia"/>'s folder of that name:
///   <c>dbl.bin</c> and <c>mbl.bin</c> (from deramp.com's DBL.HEX and MBL.HEX; <c>RETROCORE_ALTAIR_ROMS</c>, where the
///   debug host also looks, names another folder for them) and <c>cpm22b-56k.dsk</c> (Mike Douglas's CP/M 2.2b). The
///   tests that need them are inconclusive without them; the timing tests need nothing.
///  </para>
/// </remarks>
[TestClass]
public sealed class AltairDiskTests
{
    private const string DblHash = "9BC8CF7E8C3A26818C8C2DD56B0AC4A0B47DA54862AD518804F030BF4B6D7BD1";
    private const string MblHash = "041E7316EBD945F4F31534E2D332BC5338FA6CD20E44484EDC7FB506FB218B3B";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Altair");

    private static string DiskFile(string name) => TestMedia.PathIn("RETROCORE_ALTAIR_DISK", "altair-disk", name);

    /// <summary>
    ///  DBL's and MBL's sources assemble to the PROMs' bytes.
    /// </summary>
    [TestMethod]
    public void PromSourcesMatchThePromDigests()
    {
        Hash(AltairProm.Dbl.Assemble(Path.Join(Inputs, AltairSdkModules.DblSource))).Should().Be(DblHash);
        Hash(AltairProm.Mbl.Assemble(Path.Join(Inputs, AltairSdkModules.MblSource))).Should().Be(MblHash);
    }

    /// <summary>
    ///  With the dumps present, each source is byte for byte its PROM.
    /// </summary>
    /// <param name="source">The source's file name.</param>
    /// <param name="dump">The dump's file name.</param>
    [TestMethod]
    [DataRow(AltairSdkModules.DblSource, "dbl.bin")]
    [DataRow(AltairSdkModules.MblSource, "mbl.bin")]
    public void PromSourcesMatchTheDumps(string source, string dump)
    {
        byte[] prom = Dump(dump);
        AssemblyResult result = source == AltairSdkModules.DblSource
            ? AltairProm.Dbl.Assemble(Path.Join(Inputs, source))
            : AltairProm.Mbl.Assemble(Path.Join(Inputs, source));

        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        built.CommonPrefixLength(prom).Should().Be(prom.Length, "the source should assemble to the PROM");
        built.Length.Should().Be(prom.Length);
    }

    /// <summary>
    ///  A launch fits the PROMs its proms option lists, building only those when roms is sdk, DBL by default with the
    ///  88-DCDD and none without, and refuses anything else.
    /// </summary>
    [TestMethod]
    public void LaunchesFitThePromsTheyList()
    {
        string directory = JsonSerializer.Serialize(Inputs);

        AltairRoms mbl = Roms($$"""{ "proms": ["mbl"], "roms": "sdk", "sdkRoms": {{directory}} }""");
        mbl.Dbl.IsEmpty.Should().BeTrue();
        mbl.Mbl.Length.Should().Be(AltairRoms.PromSize);
        AltairRoms fitted = Roms($$"""{ "diskController": true, "roms": "sdk", "sdkRoms": {{directory}} }""");
        fitted.Dbl.Length.Should().Be(AltairRoms.PromSize);
        fitted.Mbl.IsEmpty.Should().BeTrue();
        AltairRoms named = Roms($$"""{ "diskController": true, "startProm": "mbl", "roms": "sdk", "sdkRoms": {{directory}} }""");
        named.Dbl.Length.Should().Be(AltairRoms.PromSize, "startProm's PROM is fitted beside the others");
        named.Mbl.Length.Should().Be(AltairRoms.PromSize);
        AltairRoms none = Roms("{}");
        none.Dbl.IsEmpty.Should().BeTrue();
        none.Mbl.IsEmpty.Should().BeTrue();

        Action text = () => Roms("""{ "proms": "dbl" }""");
        text.Should().Throw<ArgumentException>("proms is a list");
        Action other = () => Roms("""{ "proms": ["turmon"] }""");
        other.Should().Throw<ArgumentException>().WithMessage("proms lists dbl, mdbl, dbl33, mbl and hdbl.");
        Action number = () => Roms("""{ "proms": [1] }""");
        number.Should().Throw<ArgumentException>();
        Action boot = () => Roms("""{ "startProm": "turmon" }""");
        boot.Should().Throw<ArgumentException>().WithMessage("startProm must be auto, dbl, mdbl, dbl33, mbl or hdbl.");
    }

    /// <summary>
    ///  A launch starts at the PROM for what it starts with: DBL with the 88-DCDD, and MBL for a cassette alone, or
    ///  the one <c>startProm</c> names. MBL sets the switches for the 88-ACR and the terminal's board unless the launch
    ///  gives them, and a program that loads leaves the PROMs out of it.
    /// </summary>
    /// <param name="options">The launch's options, where TAPE is a tape and EARLY one from before BASIC 4.0.</param>
    /// <param name="programCounter">Where it starts.</param>
    /// <param name="switches">The front panel's switches.</param>
    /// <param name="loads">Whether a program loads.</param>
    [TestMethod]
    [DataRow("", 0x0000, 0)]
    [DataRow("\"diskController\": true", 0xFF00, 0)]
    [DataRow("\"proms\": [\"mbl\"]", 0xFE00, 0x0300)]
    [DataRow("\"proms\": [\"mbl\", \"dbl\"]", 0xFF00, 0)]
    [DataRow("\"startProm\": \"mbl\"", 0xFE00, 0x0300)]
    [DataRow("\"startProm\": \"mbl\", \"diskController\": true", 0xFE00, 0x0300)]
    [DataRow("\"startProm\": \"dbl\", \"cassette\": TAPE", 0xFF00, 0)]
    [DataRow("\"cassette\": TAPE", 0xFE00, 0x0300)]
    [DataRow("\"cassette\": TAPE, \"console\": \"sio\"", 0xFE00, 0x2300)]
    [DataRow("\"cassette\": EARLY, \"console\": \"sio\"", 0xFE00, 0x0300)]
    [DataRow("\"cassette\": TAPE, \"switches\": 0", 0xFE00, 0)]
    [DataRow("\"cassette\": TAPE, \"diskController\": true", 0xFF00, 0)]
    [DataRow("\"cassette\": TAPE, \"proms\": []", 0x0000, 0)]
    [DataRow("\"cassette\": TAPE, \"disks\": [DISK]", 0xFF00, 0)]
    [DataRow("\"cassette\": TAPE", 0x0000, 0, true)]
    [DataRow("\"diskController\": true", 0x0000, 0, true)]
    public void LaunchesStartAtTheirProm(string options, int programCounter, int switches, bool loads = false)
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}");
        Directory.CreateDirectory(root);
        try
        {
            string json = $$"""{ "roms": "sdk", "sdkRoms": {{JsonSerializer.Serialize(Inputs)}}, {{options}} }"""
                .Replace(",  }", " }", StringComparison.Ordinal)
                .Replace("TAPE", File("new.tap", Tape(0xC2)), StringComparison.Ordinal)
                .Replace("EARLY", File("early.tap", Tape(0xAE)), StringComparison.Ordinal)
                .Replace("DISK", File("disk.dsk", new byte[AltairDisk.ImageBytes]), StringComparison.Ordinal);

            JsonObject args = JsonNode.Parse(json)?.AsObject() ?? throw new InvalidOperationException("Not an object.");
            AltairDebugTarget target = AltairDebugTarget.Launch(args, loads);
            target.ProgramCounter.Should().Be((uint)programCounter);
            target.Machine.FrontPanel.Switches.Should().Be((ushort)switches);
            if (loads) { target.Machine.Roms.Mbl.IsEmpty.Should().BeTrue("a program with a tape finds RAM at $FE00"); }
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }

        string File(string name, byte[] bytes)
        {
            string path = Path.Join(root, name);
            System.IO.File.WriteAllBytes(path, bytes);
            return JsonSerializer.Serialize(path);
        }
    }

    /// <summary>
    ///  An Altair that is off shows the PROMs and switches it has when it runs: none for a program with a tape.
    /// </summary>
    [TestMethod]
    public void AnOffMachineWithAProgramHasNoMbl()
    {
        JsonObject args = new()
        {
            ["machine"] = "altair",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        };

        string tape = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}.tap");
        File.WriteAllBytes(tape, Tape(0xC2));
        args["cassette"] = tape;
        try
        {
            Rows()["proms"].Should().StartWith("MBL at $FE00");
            args["program"] = "program.bin";
            Rows()["proms"].Should().Be("none");
            Rows()["panel"].Should().Be("Switches $0000");
        }
        finally
        {
            File.Delete(tape);
        }

        Dictionary<string, string> Rows() =>
            OffMachine.Build(args).Devices.Hardware().ToDictionary(row => row.Id, row => row.Value);
    }

    /// <summary>
    ///  A launch with only a tape loads it through MBL from the 88-ACR and runs its program.
    /// </summary>
    [TestMethod]
    public void ATapeLoadsThroughMbl()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}.tap");
        File.WriteAllBytes(path, Tape(0xC2));
        try
        {
            AltairDebugTarget target = AltairDebugTarget.Launch(new JsonObject
            {
                ["cassette"] = path,
                ["roms"] = "sdk",
                ["sdkRoms"] = Inputs
            });

            // The tape has 285 bytes, and its leader plays on through the RAM scan that MBL starts with.
            target.Machine.Run((ulong)(300 * AltairTiming.CyclesPerCharacter(AltairBus.CassetteBaudRate)));
            target.Machine.Processor.IsWaiting.Should().BeTrue("the program on the tape halts");
            target.ProgramCounter.Should().Be(0x0103);
            target.Machine.Bus.Read(0x0100).Should().Be(0x3E);
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  A folder of edited sources can lack one: the SDK's is built and mapped in its place. A folder that is not there is
    ///  an error.
    /// </summary>
    [TestMethod]
    public void AMissingPromSourceIsTheSdks()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}");
        JsonObject Args() => new() { ["proms"] = new JsonArray("dbl", "mbl"), ["roms"] = "sdk", ["sdkRoms"] = folder };
        Action gone = () => AltairDebugTarget.Launch(Args());
        gone.Should().Throw<IOException>();
        Directory.CreateDirectory(folder);
        try
        {
            string own = Path.Join(folder, AltairSdkModules.DblSource);
            File.Copy(Path.Join(Inputs, AltairSdkModules.DblSource), own);
            AltairProm.Dbl.SourceIn(folder).Should().Be(own);
            AltairProm.Mbl.SourceIn(folder).Should().Be(Path.Join(AltairSdkModules.RomDirectory, AltairSdkModules.MblSource));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // A tape in the format MITS's loaders read: a leader of the checksum loader's length, that many bytes of it, a load
    // record of MVI A,$42 and HLT to $0100, and the end record.
    private static byte[] Tape(byte leader) =>
    [
        .. Enumerable.Repeat(leader, 80), .. new byte[leader],
        0x3C, 0x03, 0x00, 0x01, 0x3E, 0x42, 0x76, 0xF7,
        0x78, 0x00, 0x01
    ];

    /// <summary>
    ///  The fitted PROMs are MITS's dumps or the SDK's build by the launch's ROM rule: <c>roms</c> <c>sdk</c> builds them
    ///  whatever <c>romDirectory</c> holds, a <c>romDirectory</c> must hold every fitted PROM, a cache's folder holding
    ///  only some falls back to the SDK's build, which <c>dumps</c> refuses, and only a dump the source assembles to
    ///  maps to the source.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void LaunchesTakeThePromsByTheRomRule()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-altair-{Guid.NewGuid():N}");
        string named = Path.Join(root, "named");
        string cached = Path.Join(root, "cache", "altair-disk");
        Directory.CreateDirectory(named);
        string? cache = Environment.GetEnvironmentVariable("RETROCORE_CACHE");
        string? variable = Environment.GetEnvironmentVariable(AltairDebugTarget.RomVariable);
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", Path.Join(root, "cache"));
        Environment.SetEnvironmentVariable(AltairDebugTarget.RomVariable, value: null);
        try
        {
            Refuses(Args("dbl", named), "dbl.bin is missing; romDirectory needs MITS's PROMs as dbl.bin.");
            AltairDebugTarget built = Launch(Args("dbl", named, "sdk"));
            built.SdkProms.Should().BeTrue();
            Hash(built.Machine.Roms.Dbl.Span).Should().Be(DblHash);
            Proms(built).Should().Be("DBL at $FF00, from the SDK's sources");
            Modules(built).Should().Be(2, "the SDK's build maps to its source, in the PROM and in RAM");

            // A dump of MITS's DBL, the bytes DblHash names, which the SDK's build is, maps to its source.
            File.WriteAllBytes(Path.Join(named, "dbl.bin"), built.Machine.Roms.Dbl.ToArray());
            AltairDebugTarget mits = Launch(Args("dbl", named));
            mits.SdkProms.Should().BeFalse();
            Hash(mits.Machine.Roms.Dbl.Span).Should().Be(DblHash);
            Proms(mits).Should().Be("DBL at $FF00");
            Modules(mits).Should().Be(2, "the source assembles to MITS's dump");

            // A dump of the right size is the PROM, mapped to the source only if the source assembles to it.
            byte[] halts = [.. Enumerable.Repeat((byte)0x76, AltairRoms.PromSize)];
            File.WriteAllBytes(Path.Join(named, "dbl.bin"), halts);
            AltairDebugTarget dumped = Launch(Args("dbl", named));
            dumped.SdkProms.Should().BeFalse();
            dumped.Machine.Roms.Dbl.ToArray().Should().Equal(halts);
            Proms(dumped).Should().Be("DBL at $FF00");
            Modules(dumped).Should().Be(0, "the source does not assemble to this dump");
            Refuses(Args("dbl, mbl", named), "mbl.bin is missing*");
            File.WriteAllBytes(Path.Join(named, "dbl.bin"), new byte[3]);
            Refuses(Args("dbl", named), "*dbl.bin is 3 bytes, not 256*");
            File.WriteAllBytes(Path.Join(named, "dbl.bin"), []);
            Refuses(Args("dbl", named), "*dbl.bin is 0 bytes, not 256*");

            // The cache's folder: its dumps when every fitted PROM loads from it, else the SDK's build.
            Refuses(Args("dbl", roms: "dumps"), "roms is dumps, but there are none: set romDirectory or RETROCORE_ALTAIR_ROMS, *");
            Directory.CreateDirectory(cached);
            File.WriteAllBytes(Path.Join(cached, "dbl.bin"), halts);
            Launch(Args("dbl", roms: "auto")).SdkProms.Should().BeFalse();
            Launch(Args("dbl, mbl", roms: "auto")).SdkProms.Should().BeTrue("the cache holds no mbl.bin");
            Refuses(Args("dbl, mbl", roms: "dumps"), "mbl.bin is missing*");
            Launch(Args("dbl", roms: "sdk")).SdkProms.Should().BeTrue();

            // With no PROMs fitted there is nothing to load, but roms is still one of its values.
            Proms(Launch(new JsonObject { ["roms"] = "dumps", ["romDirectory"] = named })).Should().Be("none");
            Refuses(new JsonObject { ["roms"] = "mame" }, "roms must be auto, sdk or dumps.");
        }
        finally
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
            Environment.SetEnvironmentVariable(AltairDebugTarget.RomVariable, variable);
            Directory.Delete(root, recursive: true);
        }

        JsonObject Args(string proms, string? romDirectory = null, string? roms = null)
        {
            JsonObject args = new()
            {
                ["proms"] = new JsonArray([.. proms.Split(", ").Select(prom => (JsonNode?)prom)]),
                ["sdkRoms"] = Inputs
            };

            if (romDirectory is not null) { args["romDirectory"] = romDirectory; }
            if (roms is not null) { args["roms"] = roms; }
            return args;
        }

        static AltairDebugTarget Launch(JsonObject args) => AltairDebugTarget.Launch(args);

        static void Refuses(JsonObject args, string message)
        {
            Action launch = () => AltairDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }

        static string Proms(AltairDebugTarget target) => target.Hardware().Single(row => row.Id == "proms").Value;

        static int Modules(AltairDebugTarget target)
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            return debug.Modules.Count;
        }
    }

    // The names of DBL's disassembly (DBL41) with its values, but for the 20 that Dbl.asm's comment says it leaves out.
    private const string DblListing = """
        DMAADR=0000 RUNLOC=2C00 RETRIES=0010 SENSE=00FF SIO2C0=0010 SIO2T0=0011 SIO2RST=0003 SIOTXD=0001 PIOTXD=0005
        PIO4CB0=0022 PIO4DB0=0023 DSTAT=0008 MOVEOK=0002 ENABLD=0008 TRACK0=0040 DSECTR=0009 SECTRU=0001 DDATA=000A
        DSLCT=0008 DISABL=0080 DCTRL=0009 STEPIN=0001 STEPOT=0002 HDLOAD=0004 MLUP=FF08 RCODE=FF13 WAITEN=FF2F SEEK00=FF40
        CHK00=FF4B NXTRAC=FF55 NXTSEC=FF57 RDSECT=FF59 WSECT=FF63 DWAIT=FF6F SECDON=FF85 MOVLUP=FF8C RDDONE=FFA3
        WAITHD=FFC0 DONE=FFCE BADSEC=FFD5 SECERR=FFDB MEMERR=FFDE ERHANG=FFED CMP16=FFF8 BUFFER=FFFE STSP=0084
        STACK=008C
        """;

    // The labels of MBL's disassembly (MBLGH).
    private const string MblListing = """
        SCANRAM=FE2C LEADINSKIP=FE80 STAGE2SKIP=FE88 FINDTOKEN=FE8F EOF=FE9C LINK=FEA5 LOADRECORD=FEA6 LOADREC2=FEB4
        MERROR=FEC1 IERROR=FED7 ERREXIT=FED9 FOREVER=FEE0 TABLE1=FEEB
        """;

    /// <summary>
    ///  Each name in the PROMs' disassemblies reaches its value in the sources. DBL's gives its loader's labels where
    ///  the PROM holds them, $D313 above where they run, which is what the source gives.
    /// </summary>
    [TestMethod]
    public void ListingNamesKeepTheirValues()
    {
        Check(AltairProm.Dbl, AltairSdkModules.DblSource, DblListing, 47);
        Check(AltairProm.Mbl, AltairSdkModules.MblSource, MblListing, 13);

        static void Check(AltairProm prom, string source, string listing, int count)
        {
            IReadOnlyDictionary<string, long> names = prom.Assemble(Path.Join(Inputs, source)).SymbolsWithHistoricalNames;
            string[] entries = listing.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
            entries.Length.Should().Be(count);
            foreach (string entry in entries)
            {
                string[] parts = entry.Split('=');
                long value = long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                bool relocated = prom == AltairProm.Dbl && (value > 0xFF13 || parts[0] is "STSP" or "STACK");
                names.Should().ContainKey(parts[0]);
                names[parts[0]].Should().Be(relocated ? (value - 0xD313) & 0xFFFF : value, parts[0]);
            }
        }
    }

    /// <summary>
    ///  DBL's loader maps to its source in RAM once the PROM has copied it there, and not before, and its copy loop does
    ///  in the PROM.
    /// </summary>
    [TestMethod]
    public void DblsLoaderMapsToItsSourceInRam()
    {
        using AltairDebugTarget target = AltairDebugTarget.Launch(new JsonObject
        {
            ["diskController"] = true,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        string[] lines = File.ReadAllLines(Path.Join(Inputs, AltairSdkModules.DblSource));
        Line(AltairBus.DblAddress).Should().Be("lxi h,LoaderImage");
        Line(0x2C00).Should().BeNull("nothing is copied yet");

        // The copy takes under 12,000 cycles, and with no disk the loader waits for the drive.
        target.Machine.Run(20_000);
        target.ProgramCounter.Should().BeInRange(0x2C1C, 0x2C25);
        Line(0x2C00).Should().StartWith("di ");
        Line((uint)debug.Resolve("WaitForDrive", target)).Should().Be("xra a");
        Line(target.ProgramCounter).Should().NotBeNull();
        debug.Label(target, 0x2CE5).Should().Be("Compare");

        // A program that is loaded over it is not the loader.
        target.Machine.Bus.Write(0x2C00, 0x76);
        Line(0x2C00).Should().BeNull();

        string? Line(uint address) => debug.Position(target, address) is { } position
            ? lines[position.Chain[0].Line - 1].Trim()
            : null;
    }

    /// <summary>
    ///  With no drive selected, or a drive with no disk, the status and sector position read $FF; selecting a drive
    ///  with a disk shows it enabled, on track 0, with its head unloaded and free to step, and deselecting it disables
    ///  the controller's interrupts.
    /// </summary>
    [TestMethod]
    public void SelectingADriveEnablesTheController()
    {
        AltairMachine machine = Machine();
        machine.Bus.In(Status).Should().Be(0xFF);
        machine.Bus.In(Sector).Should().Be(0xFF);
        machine.Bus.Out(Status, 1);
        machine.Bus.In(Status).Should().Be(0xFF, "drive 1 is empty, so it is not ready");
        machine.Bus.In(Sector).Should().Be(0xFF);
        machine.Bus.Out(Status, 0);
        machine.Bus.In(Status).Should().Be(0xA5, "NRDA, INTE and head status off; track 0 and move-head on; bits 3 and 4 zero");
        machine.Bus.In(Sector).Should().Be(0xFF, "the head is not loaded");
        machine.Bus.Out(Control, 0x10);
        machine.Bus.Disk?.InterruptEnabled.Should().BeTrue();
        machine.Bus.Out(Status, 0x80);
        machine.Bus.In(Status).Should().Be(0xFF, "bit 7 deselects");
        machine.Bus.Disk?.InterruptEnabled.Should().BeFalse("deselecting disables the controller's interrupts");
    }

    /// <summary>
    ///  A loaded head does not keep the host unthrottled after disk accesses stop.
    /// </summary>
    [TestMethod]
    public void DiskActivityExpiresWithTheHeadStillLoaded()
    {
        AltairMachine machine = Machine();
        AltairFloppyController disk = machine.Bus.Disk ?? throw new AssertFailedException("No disk controller.");
        MediaSpeedPolicy speed = new(new AltairDebugTarget(machine));
        speed.Accelerated.Should().BeFalse();
        machine.Bus.Out(Status, 0);
        machine.Bus.Out(Control, 4);
        disk.IsBusy.Should().BeTrue();
        speed.Active(tape: false).Should().BeSameAs(Drives(machine)[0]);
        speed.Accelerated.Should().BeTrue("the default Fast mode unpaces a busy controller");
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue("unsupported Skip still runs at Fast");
        machine.Run((ulong)(AltairDiskTiming.SectorCycles * AltairDisk.SectorsPerTrack));
        Drives(machine)[0].HeadLoaded.Should().BeTrue();
        disk.IsBusy.Should().BeFalse();
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse("the loaded head alone is not an active operation");
        machine.Bus.In(Sector);
        disk.IsBusy.Should().BeTrue();
        speed.Accelerated.Should().BeTrue();
    }

    /// <summary>
    ///  The status shows the 8080's INTE, as the controller reads it from the bus.
    /// </summary>
    [TestMethod]
    public void StatusShowsTheProcessorsInterruptEnable()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        I8080Registers registers = machine.Processor.Registers;
        registers.InterruptEnable = true;
        machine.Processor.Registers = registers;
        (machine.Bus.In(Status) & 0x20).Should().Be(0);
    }

    /// <summary>
    ///  A loaded head settles after 50 ms, and the sector position then waits for the index: it shows from the first
    ///  sector 0 to begin with the head settled, Sector True for its first 30 µs, then the sector number alone.
    /// </summary>
    [TestMethod]
    public void TheSectorPositionWaitsForTheIndexAfterASelect()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        ulong loaded = machine.Processor.CycleCount;
        machine.Bus.Out(Control, 0x04);
        RunTo(machine, loaded + AltairDiskTiming.HeadLoadCycles - 1);
        (machine.Bus.In(Status) & 0x04).Should().Be(0x04, "the head is still settling");
        RunTo(machine, loaded + AltairDiskTiming.HeadLoadCycles);
        (machine.Bus.In(Status) & 0x04).Should().Be(0, "the head has settled");

        ulong index = NextRevolution(machine.Processor.CycleCount);
        RunTo(machine, index - 1);
        machine.Bus.In(Sector).Should().Be(0xFF, "sector 0 has not begun with the head settled");
        RunTo(machine, index);
        machine.Bus.In(Sector).Should().Be(0xC0, "Sector True is low, in sector 0");
        RunTo(machine, index + AltairDiskTiming.SectorTrueCycles);
        machine.Bus.In(Sector).Should().Be(0xC1);
        RunTo(machine, index + (5 * AltairDiskTiming.SectorCycles));
        machine.Bus.In(Sector).Should().Be(0xC0 | (5 << 1));
    }

    /// <summary>
    ///  With the index verified, the position follows the head's status alone: it goes while a step or a load settles
    ///  and comes back mid-sector. Selecting the same drive again changes nothing. Selecting another in its place
    ///  only disables the controller, and one selected after that waits for the index again.
    /// </summary>
    [TestMethod]
    public void TheSectorPositionFollowsTheHeadOnceTheIndexIsVerified()
    {
        AltairMachine machine = LoadedOnTrack0();
        Drives(machine)[1].Insert(Disk(), "other.dsk", AltairDiskCodec.Name);
        machine.Bus.Out(Status, 0);
        machine.Bus.In(Sector).Should().NotBe(0xFF, "the drive was selected already");

        ulong stepped = NextSector(machine.Processor.CycleCount) + 3_000;
        RunTo(machine, stepped);
        machine.Bus.Out(Control, 0x01);
        machine.Bus.In(Sector).Should().Be(0xFF);
        RunTo(machine, stepped + AltairDiskTiming.HeadLoadCycles - 1);
        machine.Bus.In(Sector).Should().Be(0xFF);
        RunTo(machine, stepped + AltairDiskTiming.HeadLoadCycles);
        machine.Bus.In(Sector).Should().Be(Position(machine), "the head has settled, in mid-sector");

        machine.Bus.Out(Control, 0x08);
        machine.Bus.In(Sector).Should().Be(0xFF, "the head is unloaded");
        machine.Bus.Out(Control, 0x04);
        RunTo(machine, machine.Processor.CycleCount + AltairDiskTiming.HeadLoadCycles);
        machine.Bus.In(Sector).Should().Be(Position(machine));

        machine.Bus.Out(Status, 1);
        Drives(machine)[0].HeadLoaded.Should().BeFalse("selecting another drive unloads the head");
        machine.Bus.In(Status).Should().Be(0xFF, "the first drive's letting go disables the controller");
        machine.Bus.Out(Status, 1);
        machine.Bus.In(Status).Should().NotBe(0xFF, "with none selected, the drive is");
        machine.Bus.Out(Control, 0x04);
        ulong settled = machine.Processor.CycleCount + AltairDiskTiming.HeadLoadCycles;
        RunTo(machine, NextRevolution(settled) - 1);
        machine.Bus.In(Sector).Should().Be(0xFF, "the index has not been verified since the select");
        RunTo(machine, NextRevolution(settled));
        machine.Bus.In(Sector).Should().Be(0xC0);
    }

    /// <summary>
    ///  With its interrupts enabled the controller requests one as each sector starts, whether or not the head is
    ///  loaded, until the 8080 acknowledges an interrupt; disabling them, or deselecting the drive, clears a request.
    /// </summary>
    [TestMethod]
    public void SectorsInterruptWhenEnabled()
    {
        AltairMachine machine = Machine();
        AltairFloppyController disk = machine.Bus.Disk ?? throw new AssertFailedException("No disk controller.");

        // LXI SP,$2000, then EI / HLT / JMP $0003.
        byte[] program = [0x31, 0x00, 0x20, 0xFB, 0x76, 0xC3, 0x03, 0x00];

        // LXI H,$1000 / INR M / RET
        byte[] handler = [0x21, 0x00, 0x10, 0x34, 0xC9];
        Put(0, program);
        Put(0x38, handler);

        machine.Bus.Out(Status, 0);
        ulong start = NextSector(machine.Processor.CycleCount);
        RunTo(machine, start + 100);
        disk.Interrupt.Should().BeFalse("they are not enabled");
        machine.Bus.Out(Control, 0x10);
        RunTo(machine, start + AltairDiskTiming.SectorCycles - 1);
        disk.Interrupt.Should().BeFalse("enabling them requests nothing for a sector that has begun");
        RunTo(machine, start + AltairDiskTiming.SectorCycles);
        disk.Interrupt.Should().BeTrue();
        RunTo(machine, start + AltairDiskTiming.SectorCycles + 200);
        disk.Interrupt.Should().BeFalse("the acknowledge cleared it");
        machine.Bus.Peek(0x1000).Should().Be(1);
        RunTo(machine, start + (4 * AltairDiskTiming.SectorCycles) + 200);
        machine.Bus.Peek(0x1000).Should().Be(4, "one a sector");

        I8080Registers registers = machine.Processor.Registers;
        registers.InterruptEnable = false;
        machine.Processor.Registers = registers;
        RunTo(machine, start + (5 * AltairDiskTiming.SectorCycles));
        disk.Interrupt.Should().BeTrue();
        machine.Bus.Out(Control, 0x20);
        disk.Interrupt.Should().BeFalse("disabling them clears the request");
        machine.Bus.Out(Control, 0x10);
        RunTo(machine, start + (6 * AltairDiskTiming.SectorCycles));
        disk.Interrupt.Should().BeTrue();
        machine.Bus.Out(Status, 0x80);
        disk.Interrupt.Should().BeFalse("deselecting clears it too");
        RunTo(machine, start + (7 * AltairDiskTiming.SectorCycles));
        disk.Interrupt.Should().BeFalse();

        void Put(ushort address, byte[] bytes)
        {
            foreach (byte value in bytes) { machine.Bus.Write(address++, value); }
        }
    }

    /// <summary>
    ///  RESET and CLR leave the controller alone, as only the bus's power-on clear resets it.
    /// </summary>
    [TestMethod]
    public void ResetLeavesTheDriveSelected()
    {
        AltairMachine machine = LoadedOnTrack0();
        machine.Reset();
        machine.ExternalClear();
        machine.Bus.Disk?.Selected.Should().BeSameAs(Drives(machine)[0]);
        Drives(machine)[0].HeadLoaded.Should().BeTrue();
        machine.Bus.In(Sector).Should().NotBe(0xFF);
    }

    /// <summary>
    ///  A step holds off head movement for 10.5 ms, when track 0 also follows it, allows another step for 1 ms, then
    ///  holds off movement again, until 43.5 ms after the step.
    /// </summary>
    [TestMethod]
    public void SteppingFollowsTheDrivesTiming()
    {
        AltairMachine machine = Machine();
        AltairDiskDrive drive = Drives(machine)[0];
        machine.Bus.Out(Status, 0);
        ulong stepped = machine.Processor.CycleCount;
        machine.Bus.Out(Control, 0x01);
        drive.Track.Should().Be(1);
        int status = machine.Bus.In(Status);
        (status & 0x02).Should().Be(0x02, "movement is held off");
        (status & 0x40).Should().Be(0, "track 0 shows until the first period ends");
        RunTo(machine, stepped + AltairDiskTiming.StepCycles);
        status = machine.Bus.In(Status);
        (status & 0x02).Should().Be(0, "another step is allowed");
        (status & 0x40).Should().Be(0x40, "the head has left track 0");
        RunTo(machine, stepped + AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "the head is settling");
        RunTo(machine, stepped + AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles + AltairDiskTiming.SettleStepCycles - 1);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "until 43.5 ms after the step");
        RunTo(machine, stepped + AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles + AltairDiskTiming.SettleStepCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0);

        machine.Bus.Out(Control, 0x02);
        machine.Bus.Out(Control, 0x02);
        drive.Track.Should().Be(0, "stepping out stops at track 0");
    }

    /// <summary>
    ///  A step late in an earlier step's settling does not end that step's hold-off, so the step's own window opens
    ///  only once both allow it, and a head loaded in a step's first hold-off settles with the step.
    /// </summary>
    [TestMethod]
    public void AStepKeepsAnEarlierStepsHoldOff()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        ulong first = machine.Processor.CycleCount;
        machine.Bus.Out(Control, 0x01);
        RunTo(machine, first + AltairDiskTiming.StepCycles - 1);
        machine.Bus.Out(Control, 0x04);
        RunTo(machine, first + AltairDiskTiming.HeadLoadCycles - 1);
        (machine.Bus.In(Status) & 0x04).Should().Be(0x04);
        RunTo(machine, first + AltairDiskTiming.HeadLoadCycles);
        (machine.Bus.In(Status) & 0x04).Should().Be(0, "the load did not start the settling again");

        ulong second = machine.Processor.CycleCount;
        machine.Bus.Out(Control, 0x01);
        ulong third = second + 30_000;
        RunTo(machine, third);
        machine.Bus.Out(Control, 0x01);
        RunTo(machine, third + AltairDiskTiming.StepCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "the second step is still settling");
        RunTo(machine, second + AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles + AltairDiskTiming.SettleStepCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "and then the third is");
        RunTo(machine, third + AltairDiskTiming.StepCycles + AltairDiskTiming.StepWindowCycles + AltairDiskTiming.SettleStepCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0);
    }

    /// <summary>
    ///  A sector's bytes come one a byte time from 449 µs into it, each asserting NRDA, which reading the data port
    ///  clears, and each holding the port until the next replaces it, as MITS's two-bytes-a-pass loop, which reads
    ///  the second without waiting for NRDA, relies on; a read a byte time late misses one. Zeros follow the 137 until
    ///  the next sector starts, which clears NRDA.
    /// </summary>
    [TestMethod]
    public void BytesComeOneAByteTime()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        byte[] expected = SectorBytes(0, sector);

        RunTo(machine, start + AltairDiskTiming.FirstByteCycles - 1);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "no byte has come yet");
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "NRDA: the first byte has come");
        machine.Bus.In(Data).Should().Be(expected[0]);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "reading it clears NRDA");

        // The second byte, read 66 cycles after the first's NRDA, as DBL reads it.
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles + 66);
        machine.Bus.In(Data).Should().Be(expected[1]);

        // The fourth byte holds the port from its arrival until the fifth comes.
        ulong fourth = start + AltairDiskTiming.FirstByteCycles + (3 * AltairDiskTiming.ByteCycles);
        RunTo(machine, fourth + AltairDiskTiming.ByteCycles - 1);
        machine.Bus.In(Data).Should().Be(expected[3], "a read late in its byte time still gets it");
        RunTo(machine, fourth + AltairDiskTiming.ByteCycles);
        machine.Bus.In(Data).Should().Be(expected[4], "the fifth has replaced it");

        // The last byte, then zeros until the next sector starts.
        ulong last = start + AltairDiskTiming.FirstByteCycles + (136 * AltairDiskTiming.ByteCycles);
        RunTo(machine, last);
        machine.Bus.In(Data).Should().Be(expected[136]);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80);
        RunTo(machine, last + AltairDiskTiming.ByteCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "a zero has come from after the sector's bytes");
        machine.Bus.In(Data).Should().Be(0);
        RunTo(machine, start + AltairDiskTiming.SectorCycles - 1);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "a zero waits");
        RunTo(machine, start + AltairDiskTiming.SectorCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "the next sector has started");
        machine.Bus.In(Data).Should().Be(0, "the port keeps the last byte");
    }

    /// <summary>
    ///  A sector whose first byte lacks bit 7, as a blank one's does, reads from its first one bit, as the controller
    ///  assembles bytes from there.
    /// </summary>
    [TestMethod]
    public void ASectorReadsFromItsFirstOneBit()
    {
        AltairDisk disk = Disk();
        byte[] shifted = new byte[AltairDisk.SectorBytes];
        shifted[0] = 0x01;
        shifted[1] = 0x23;
        for (int sector = 0; sector < AltairDisk.SectorsPerTrack; sector++) { disk.WriteSector(0, sector, shifted); }

        AltairMachine machine = LoadedOnTrack0(disk);
        ulong start = NextSector(machine.Processor.CycleCount);
        ulong first = start + AltairDiskTiming.FirstByteCycles + (7 * AltairDiskTiming.BitCycles);
        RunTo(machine, first - 1);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "the bytes come seven bit times late");
        RunTo(machine, first);
        (machine.Bus.In(Status) & 0x80).Should().Be(0);
        machine.Bus.In(Data).Should().Be(0x91, "$01 $23 from bit 7 of the first byte is 1001 0001 ...");
        RunTo(machine, first + AltairDiskTiming.ByteCycles);
        machine.Bus.In(Data).Should().Be(0x80);
    }

    /// <summary>
    ///  A head command does not give back a byte already read: NRDA comes again only with the next byte.
    /// </summary>
    [TestMethod]
    public void AHeadCommandKeepsAByteRead()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles);
        machine.Bus.In(Data);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "reading the port cleared NRDA");
        machine.Bus.Out(Control, 0x04);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "the head load gives nothing back");
        machine.Bus.Out(Control, 0x01);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "nor does a step");
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles + AltairDiskTiming.ByteCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "the next byte has come");
    }

    /// <summary>
    ///  The data register holds the last byte to arrive whether or not anything reads it: before a sector's first byte
    ///  it still has the zero that ended the sector before, and a peek at the port changes nothing.
    /// </summary>
    [TestMethod]
    public void TheDataRegisterFollowsTheDiskAlone()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles);
        machine.Bus.In(Data).Should().Be(SectorBytes(0, sector)[0]);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles + (60 * AltairDiskTiming.ByteCycles));
        machine.Bus.PeekPort((byte)Data).Should().Be(SectorBytes(0, sector)[60], "a peek sees the byte arriving");
        RunTo(machine, start + AltairDiskTiming.SectorCycles + 100);
        machine.Bus.PeekPort((byte)Data).Should().Be(0, "the zeros after the sector before");
        machine.Bus.In(Data).Should().Be(0, "the peeks changed nothing");

        ulong next = start + AltairDiskTiming.SectorCycles;
        byte tenth = SectorBytes(0, (sector + 1) % AltairDisk.SectorsPerTrack)[10];
        RunTo(machine, next + AltairDiskTiming.FirstByteCycles + (10 * AltairDiskTiming.ByteCycles));
        machine.Bus.Out(Control, 0x08);
        RunTo(machine, next + AltairDiskTiming.SectorCycles + AltairDiskTiming.FirstByteCycles);
        machine.Bus.In(Data).Should().Be(tenth, "an unloaded head keeps the byte it had");
    }

    /// <summary>
    ///  A disk put in mid-sector gives its own bytes as they are assembled; until then, and while the head is
    ///  loaded or stepped between them, the port keeps the byte it had, from the last disk.
    /// </summary>
    [TestMethod]
    public void ANewDiskGivesItsOwnBytes()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        int before = (sector + AltairDisk.SectorsPerTrack - 1) % AltairDisk.SectorsPerTrack;
        const byte Held = 0;
        RunTo(machine, start + 100);
        machine.Bus.PeekPort((byte)Data).Should().Be(Held);

        AltairDisk other = Disk();
        byte[] marked = new byte[AltairDisk.SectorBytes];
        Array.Fill(marked, (byte)0x99);
        other.WriteSector(0, sector, marked);
        other.WriteSector(1, before, marked);
        byte[] earlier = new byte[AltairDisk.SectorBytes];
        Array.Fill(earlier, (byte)0x88);
        other.WriteSector(0, before, earlier);
        Drives(machine)[0].Insert(other, "other.dsk", AltairDiskCodec.Name);
        machine.Bus.Out(Status, 0);
        machine.Bus.Out(Control, 0x04);
        machine.Bus.PeekPort((byte)Data).Should().Be(Held, "nothing has been assembled from the new disk");
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80);
        machine.Bus.Out(Control, 0x01);
        machine.Bus.PeekPort((byte)Data).Should().Be(Held, "nor from the track it stepped to");
        machine.Bus.Out(Control, 0x02);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "a byte has come");
        machine.Bus.In(Data).Should().Be(0x99, "from the new disk");
    }

    /// <summary>
    ///  A head loaded mid-sector reads from the next byte to be assembled: NRDA waits for it.
    /// </summary>
    [TestMethod]
    public void AHeadLoadedMidSectorWaitsForTheNextByte()
    {
        AltairMachine machine = Machine();
        machine.Bus.Out(Status, 0);
        ulong start = NextSector(machine.Processor.CycleCount + AltairDiskTiming.HeadLoadCycles);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        ulong fifth = start + AltairDiskTiming.FirstByteCycles + (5 * AltairDiskTiming.ByteCycles);
        RunTo(machine, fifth + 10);
        machine.Bus.Out(Control, 0x04);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "nothing has been assembled since the load");
        RunTo(machine, fifth + AltairDiskTiming.ByteCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0);
        machine.Bus.In(Data).Should().Be(SectorBytes(0, sector)[6]);
    }

    /// <summary>
    ///  A step mid-sector keeps a byte waiting to be read, with NRDA, and the new track's bytes come from the next;
    ///  a step out at track 0, which cannot move the head, leaves the waiting byte and what the head reads alone.
    /// </summary>
    [TestMethod]
    public void AStepKeepsAWaitingByte()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        ulong fifth = start + AltairDiskTiming.FirstByteCycles + (5 * AltairDiskTiming.ByteCycles);
        RunTo(machine, fifth + 10);
        machine.Bus.Out(Control, 0x02);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "a step out at track 0 leaves byte 5 waiting");
        machine.Bus.Out(Control, 0x01);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "the step in leaves byte 5 waiting");
        machine.Bus.In(Data).Should().Be(SectorBytes(0, sector)[5]);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80);
        RunTo(machine, fifth + AltairDiskTiming.ByteCycles);
        machine.Bus.In(Data).Should().Be(SectorBytes(1, sector)[6], "the next byte is track 1's");
    }

    /// <summary>
    ///  After a step, a byte the new track assembles is new even when a byte at the same place on the old track was
    ///  read: the new track's sector here reads three bits late, so its byte 5 comes just after the step.
    /// </summary>
    [TestMethod]
    public void ANewTracksByteIsNewWhereverItFalls()
    {
        AltairDisk disk = Disk();
        byte[] shifted = new byte[AltairDisk.SectorBytes];
        Array.Fill(shifted, (byte)0x11);
        for (int sector = 0; sector < AltairDisk.SectorsPerTrack; sector++) { disk.WriteSector(1, sector, shifted); }

        AltairMachine machine = LoadedOnTrack0(disk);
        ulong start = NextSector(machine.Processor.CycleCount);
        ulong fifth = start + AltairDiskTiming.FirstByteCycles + (5 * AltairDiskTiming.ByteCycles);
        RunTo(machine, fifth + 10);
        machine.Bus.In(Data);
        machine.Bus.Out(Control, 0x01);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "track 1's byte 5 has not come");
        RunTo(machine, fifth + (3 * AltairDiskTiming.BitCycles));
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "track 1's byte 5 is new");
        machine.Bus.In(Data).Should().Be(0x88, "$11 from its first one bit");
    }

    /// <summary>
    ///  An unload leaves a byte waiting, with NRDA, through a reload, until it is read or its sector ends.
    /// </summary>
    [TestMethod]
    public void AnUnloadLeavesAByteWaiting()
    {
        AltairMachine machine = LoadedOnTrack0();
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles + (5 * AltairDiskTiming.ByteCycles) + 10);
        machine.Bus.Out(Control, 0x08);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "byte 5 still waits");
        machine.Bus.Out(Control, 0x04);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "and through the reload");
        machine.Bus.In(Data).Should().Be(SectorBytes(0, sector)[5]);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "reading it clears NRDA");

        // Unread, it waits until the next sector starts.
        ulong next = start + AltairDiskTiming.SectorCycles;
        RunTo(machine, next + AltairDiskTiming.FirstByteCycles + (5 * AltairDiskTiming.ByteCycles) + 10);
        machine.Bus.Out(Control, 0x08);
        RunTo(machine, next + AltairDiskTiming.SectorCycles - 1);
        (machine.Bus.In(Status) & 0x80).Should().Be(0, "it waits to the sector's end");
        RunTo(machine, next + AltairDiskTiming.SectorCycles);
        (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "the next sector's start clears NRDA");
    }

    /// <summary>
    ///  A blank sector has no one bit to assemble bytes from, so it never gives one, and the register keeps the
    ///  byte it had from the track before.
    /// </summary>
    [TestMethod]
    public void ABlankSectorGivesNoBytes()
    {
        AltairDisk disk = Disk();
        byte[] blank = new byte[AltairDisk.SectorBytes];
        for (int sector = 0; sector < AltairDisk.SectorsPerTrack; sector++) { disk.WriteSector(1, sector, blank); }

        AltairMachine machine = LoadedOnTrack0(disk);
        ulong start = NextSector(machine.Processor.CycleCount);
        int first = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + AltairDiskTiming.FirstByteCycles + (10 * AltairDiskTiming.ByteCycles));
        byte held = machine.Bus.In(Data);
        held.Should().Be(SectorBytes(0, first)[10]);
        machine.Bus.Out(Control, 0x01);
        ulong next = start + AltairDiskTiming.SectorCycles;
        for (ulong offset = 0; offset < 2 * AltairDiskTiming.SectorCycles; offset += AltairDiskTiming.ByteCycles / 2)
        {
            RunTo(machine, next + offset);
            (machine.Bus.In(Status) & 0x80).Should().Be(0x80, "no byte at {0} cycles", offset);
        }

        machine.Bus.In(Data).Should().Be(held, "the register keeps the byte it had");
    }

    /// <summary>
    ///  A write runs to the next sector's start: ENWD asks for each byte a byte time apart, at times that run from
    ///  the write enable, but not in the sector's first 389 µs; the 137 bytes taken become the sector, and the disk is
    ///  changed. Head movement waits for the trim erase, 475 µs into the next sector.
    /// </summary>
    [TestMethod]
    public void WritingTakesAByteEachHandshake()
    {
        AltairMachine machine = LoadedOnTrack0();
        AltairDisk disk = Drives(machine)[0].Disk ?? throw new InvalidOperationException("The disk is missing.");
        long version = disk.Version;
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + 100);
        machine.Bus.Out(Control, 0x80);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "no step while writing");

        byte[] written = new byte[AltairDisk.SectorBytes];
        for (int index = 0; index < written.Length; index++) { written[index] = (byte)(0x80 ^ (index * 3)); }

        // From an enable 100 cycles in, byte times end 235 cycles in and every 64 after, so 811 is the first past 778.
        ulong first = start + 811;
        RunTo(machine, first - 1);
        (machine.Bus.In(Status) & 0x01).Should().Be(0x01, "ENWD waits for the write clear time");
        for (int index = 0; index < written.Length; index++)
        {
            // The byte is taken 56 cycles after ENWD asks for it, so one sent just before that is in time.
            ulong handshake = first + ((ulong)index * AltairDiskTiming.ByteCycles);
            RunTo(machine, handshake);
            (machine.Bus.In(Status) & 0x01).Should().Be(0, "ENWD asks for byte {0}", index);
            if (index % 2 == 0) { RunTo(machine, handshake + 55); }
            machine.Bus.Out(Data, written[index]);
            (machine.Bus.In(Status) & 0x01).Should().Be(0x01, "writing the port clears ENWD");
        }

        RunTo(machine, first + (137 * AltairDiskTiming.ByteCycles));
        machine.Bus.Out(Data, 0);
        ulong end = start + AltairDiskTiming.SectorCycles;
        RunTo(machine, end - 1);
        (machine.Bus.In(Status) & 0x01).Should().Be(0, "ENWD goes on asking to the sector's end");
        machine.Bus.Disk?.Writing.Should().BeTrue();
        RunTo(machine, end);
        machine.Bus.Disk?.Writing.Should().BeFalse("the next sector's start ends the write");
        (machine.Bus.In(Status) & 0x01).Should().Be(0x01);
        byte[] read = new byte[AltairDisk.SectorBytes];
        disk.ReadSector(0, sector, read);
        read.Should().Equal(written);
        disk.IsDirty.Should().BeTrue();
        disk.Version.Should().BeGreaterThan(version);
        RunTo(machine, end + AltairDiskTiming.TrimEraseCycles - 1);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02, "the trim erase holds off a step");
        RunTo(machine, end + AltairDiskTiming.TrimEraseCycles);
        (machine.Bus.In(Status) & 0x02).Should().Be(0);
    }

    /// <summary>
    ///  The write circuit takes nothing until the 8080 sends a byte, so a write enabled with none sent blanks its
    ///  sector; and once one is sent it is taken again at every byte time.
    /// </summary>
    [TestMethod]
    public void AWriteWithNoByteSentBlanksItsSector()
    {
        AltairMachine machine = LoadedOnTrack0();
        AltairDisk disk = Drives(machine)[0].Disk ?? throw new InvalidOperationException("The disk is missing.");
        machine.Bus.Out(Data, 0x81);
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + 50);
        machine.Bus.Out(Control, 0x80);
        RunTo(machine, start + AltairDiskTiming.SectorCycles + 50);
        machine.Bus.Out(Control, 0x80);
        RunTo(machine, start + AltairDiskTiming.SectorCycles + 900);
        machine.Bus.Out(Data, 0x91);
        RunTo(machine, start + (2 * AltairDiskTiming.SectorCycles));

        byte[] read = new byte[AltairDisk.SectorBytes];
        disk.ReadSector(0, sector, read);
        read.Should().AllBeEquivalentTo((byte)0, "the byte sent before the write enable is not taken");
        disk.ReadSector(0, (sector + 1) % AltairDisk.SectorsPerTrack, read);
        read.Should().AllBeEquivalentTo((byte)0x91);
    }

    /// <summary>
    ///  A write enabled in the middle of a sector writes from there to its end, over the bytes that pass; one enabled
    ///  under 200 µs before the sector's end has no trim erase.
    /// </summary>
    [TestMethod]
    public void AWriteEnabledMidSectorKeepsTheBytesBeforeIt()
    {
        AltairMachine machine = LoadedOnTrack0();
        AltairDisk disk = Drives(machine)[0].Disk ?? throw new InvalidOperationException("The disk is missing.");
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);

        // Enabled as byte 40 begins, the write takes its first byte 127 cycles later, just before byte 42 begins.
        RunTo(machine, start + AltairDiskTiming.DataCycles + (40 * AltairDiskTiming.ByteCycles));
        machine.Bus.Out(Control, 0x80);
        machine.Bus.Out(Data, 0x55);
        RunTo(machine, start + AltairDiskTiming.SectorCycles);
        byte[] expected = SectorBytes(0, sector);
        expected.AsSpan(40).Fill(0x55);
        expected.AsSpan(40, 2).Clear();
        byte[] read = new byte[AltairDisk.SectorBytes];
        disk.ReadSector(0, sector, read);
        read.Should().Equal(expected);

        ulong end = start + (2 * AltairDiskTiming.SectorCycles);
        RunTo(machine, end - AltairDiskTiming.TrimEraseStartCycles + 1);
        machine.Bus.Out(Control, 0x80);
        (machine.Bus.In(Status) & 0x02).Should().Be(0x02);
        RunTo(machine, end);
        (machine.Bus.In(Status) & 0x02).Should().Be(0, "the trim erase had not started");
        disk.ReadSector(0, (sector + 1) % AltairDisk.SectorsPerTrack, read);
        read.Should().Equal(SectorBytes(0, (sector + 1) % AltairDisk.SectorsPerTrack), "its bytes had all passed");
    }

    /// <summary>
    ///  Unloading the head during a write shows in the status at once, while the write goes on to its sector's end and
    ///  the head stays down until the trim erase after it ends; deselecting the drive ends both at once, keeping the
    ///  sector's bytes the write had not reached.
    /// </summary>
    [TestMethod]
    public void AnUnloadWaitsForTheWriteAndItsTrimErase()
    {
        AltairMachine machine = LoadedOnTrack0();
        AltairDiskDrive drive = Drives(machine)[0];
        AltairDisk disk = drive.Disk ?? throw new InvalidOperationException("The disk is missing.");
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + 100);
        machine.Bus.Out(Control, 0x80);
        machine.Bus.Out(Data, 0x42);
        RunTo(machine, start + 1_000);
        machine.Bus.Out(Control, 0x08);
        (machine.Bus.In(Status) & 0x04).Should().Be(0x04, "the head's status is false");
        machine.Bus.In(Sector).Should().Be(0xFF);
        drive.HeadLoaded.Should().BeTrue("the write keeps the head down");
        ulong end = start + AltairDiskTiming.SectorCycles;
        RunTo(machine, end + AltairDiskTiming.TrimEraseCycles - 1);
        drive.HeadLoaded.Should().BeTrue("and so does its trim erase");
        RunTo(machine, end + AltairDiskTiming.TrimEraseCycles);
        drive.HeadLoaded.Should().BeFalse();
        byte[] read = new byte[AltairDisk.SectorBytes];
        disk.ReadSector(0, sector, read);
        read.Should().AllBeEquivalentTo((byte)0x42, "the write went on to the sector's end");

        ulong cut = NextSector(machine.Processor.CycleCount);
        int cutSector = (int)(cut / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, cut + 100);
        machine.Bus.Out(Control, 0x84);
        machine.Bus.Out(Data, 0x24);
        RunTo(machine, cut + AltairDiskTiming.DataCycles + (20 * AltairDiskTiming.ByteCycles));
        machine.Bus.Out(Status, 0x80);
        drive.HeadLoaded.Should().BeFalse("deselecting drops the head at once");
        byte[] expected = SectorBytes(0, cutSector);
        expected.AsSpan(0, 20).Fill(0x24);
        disk.ReadSector(0, cutSector, read);
        read.Should().Equal(expected);
    }

    /// <summary>
    ///  Writes to a write-protected disk are lost.
    /// </summary>
    [TestMethod]
    public void AProtectedDiskKeepsItsSectors()
    {
        AltairMachine machine = LoadedOnTrack0();
        AltairDiskDrive drive = Drives(machine)[0];
        drive.SetWriteProtected(writeProtected: true);
        ulong start = NextSector(machine.Processor.CycleCount);
        int sector = (int)(start / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack);
        RunTo(machine, start + 100);
        machine.Bus.Out(Control, 0x80);
        machine.Bus.Out(Data, 0x55);
        RunTo(machine, start + AltairDiskTiming.SectorCycles);
        byte[] read = new byte[AltairDisk.SectorBytes];
        drive.Disk?.ReadSector(0, sector, read);
        read.Should().Equal(SectorBytes(0, sector));
        drive.Disk?.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  An image is 337,568 bytes, or 337,664 with the trailer many archive images have, which saves back as it was.
    /// </summary>
    [TestMethod]
    public void ImagesKeepTheirTrailer()
    {
        byte[] image = new byte[AltairDisk.ImageBytes + AltairDisk.TrailerBytes];
        image[^1] = 0xAA;
        image[0] = 0x80;
        (AltairDisk disk, AltairDiskCodec codec) = AltairDiskCodec.Load(image);
        disk.HasTrailer.Should().BeTrue();
        disk.IsDirty.Should().BeFalse();
        EncodedImage encoded = codec.Encode(disk.Snapshot());
        encoded.IsLossless.Should().BeTrue();
        encoded.Bytes.Should().Equal(image);
        Action wrong = () => AltairDisk.Load(new byte[76_721]);
        wrong.Should().Throw<InvalidDataException>().WithMessage("An Altair disk image is 337,568 bytes for * trailer, not 76,721.");
        Action foreign = () => codec.Encode(new MediumSnapshot("woz2", 0, WriteProtected: false, Array.Empty<byte>()));
        foreign.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A drive takes a new mount generation for each disk in and out, and a save takes the label and format it was
    ///  saved under.
    /// </summary>
    [TestMethod]
    public void DrivesHoldDisks()
    {
        AltairMachine machine = Machine();
        AltairDiskDrive drive = Drives(machine)[1];
        drive.Media.Should().BeNull();
        int empty = drive.MountGeneration;
        drive.Insert(Disk(), "/disks/a.dsk", AltairDiskCodec.Name);
        drive.MountGeneration.Should().NotBe(empty);
        drive.Media.Should().Be(new MediaState("/disks/a.dsk", "DSK", WriteProtected: false, Changed: false));
        drive.Info.SaveFormats.Should().Equal("dsk");
        int mounted = drive.MountGeneration;
        drive.Saved("/disks/b.dsk", "DSK", whole: true);
        drive.MountGeneration.Should().Be(mounted, "a save is not a new mount");
        drive.Media.Should().Be(new MediaState("/disks/b.dsk", "DSK", WriteProtected: false, Changed: false));
        drive.Eject().Should().NotBeNull();
        drive.MountGeneration.Should().NotBe(mounted);
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  CP/M 2.2b lists its disk, saves a file, which changes the disk, and STAT and ERA see the file.
    /// </summary>
    [TestMethod]
    public void CpmWritesAndReadsFiles()
    {
        AltairMachine machine = Booted("cpm22b-56k.dsk");
        Type(machine, "DIR");
        Screen(machine).Should().Contain("A: MBASIC   COM : PIP      COM : STAT     COM : DDT      COM");
        CpmVolumeTests.ListsWhatDirDoes(Screen(machine), Fixture("cpm22b-56k.dsk"), "dsk");
        Type(machine, "SAVE 4 TEST.COM");
        Type(machine, "STAT TEST.COM");
        Screen(machine).Should().Contain("    8     2k    1 R/W A:TEST.COM");
        Drives(machine)[0].Disk?.IsDirty.Should().BeTrue();
        Type(machine, "ERA TEST.COM");
        Type(machine, "DIR TEST.COM");
        Screen(machine).Should().Contain("No file");
    }

    // The PROMs a launch with these arguments fits.
    private static AltairRoms Roms(string json)
    {
        JsonObject args = JsonNode.Parse(json) as JsonObject ?? throw new InvalidOperationException("Not an object.");
        return AltairDebugTarget.Launch(args).Machine.Roms;
    }

    private const ushort Status = AltairDiskController.Port;
    private const ushort Sector = AltairDiskController.Port + 1;
    private const ushort Control = AltairDiskController.Port + 1;
    private const ushort Data = AltairDiskController.Port + 2;

    private static AltairMachine Machine(AltairDisk? disk = null)
    {
        AltairMachine machine = new(new AltairConfiguration { DiskDrives = 2 });
        Drives(machine)[0].Insert(disk ?? Disk(), "test.dsk", AltairDiskCodec.Name);
        return machine;
    }

    private static IReadOnlyList<AltairDiskDrive> Drives(AltairMachine machine) =>
        (machine.Bus.Disk ?? throw new InvalidOperationException("The 88-DCDD is missing.")).Drives;

    // Drive 0 selected, on track 0, its head loaded and settled, and the index verified.
    private static AltairMachine LoadedOnTrack0(AltairDisk? disk = null)
    {
        AltairMachine machine = Machine(disk);
        machine.Bus.Out(Status, 0);
        machine.Bus.Out(Control, 0x04);
        RunTo(machine, NextRevolution(machine.Processor.CycleCount + AltairDiskTiming.HeadLoadCycles));
        return machine;
    }

    // A disk whose every sector starts with its track and bit 7, then bytes that differ by track, sector and place.
    private static AltairDisk Disk()
    {
        AltairDisk disk = AltairDisk.Blank();
        for (int track = 0; track < AltairDisk.Tracks; track++)
        {
            for (int sector = 0; sector < AltairDisk.SectorsPerTrack; sector++)
            {
                disk.WriteSector(track, sector, SectorBytes(track, sector));
            }
        }

        disk.MarkSaved();
        return disk;
    }

    private static byte[] SectorBytes(int track, int sector)
    {
        byte[] bytes = new byte[AltairDisk.SectorBytes];
        bytes[0] = (byte)(0x80 | track);
        for (int index = 1; index < bytes.Length; index++)
        {
            bytes[index] = (byte)((track * 7) + (sector * 13) + index);
        }

        return bytes;
    }

    private static ulong NextSector(ulong cycle) =>
        ((cycle / AltairDiskTiming.SectorCycles) + 1) * AltairDiskTiming.SectorCycles;

    private static ulong NextRevolution(ulong cycle) =>
        ((cycle / AltairDiskTiming.RevolutionCycles) + 1) * AltairDiskTiming.RevolutionCycles;

    // What the sector position reads now, past Sector True.
    private static byte Position(AltairMachine machine) =>
        (byte)(0xC1 | ((int)(machine.Processor.CycleCount / AltairDiskTiming.SectorCycles % AltairDisk.SectorsPerTrack) << 1));

    private static void RunTo(AltairMachine machine, ulong cycle)
    {
        ulong now = machine.Processor.CycleCount;
        if (cycle > now) { machine.Run(cycle - now); }
    }

    // Boots an image in drive 0 through DBL from the SDK's source, with the terminal on the 88-2SIO.
    private static AltairMachine Booted(string image) => Booted(Fixture(image), image);

    /// <summary>
    ///  Gets an Altair disk file, or makes the test inconclusive without it.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its bytes.</returns>
    internal static byte[] Fixture(string name) => Read(DiskFile(name), "RETROCORE_ALTAIR_DISK");

    /// <summary>
    ///  Boots a disk in drive 0 through DBL, from the SDK's source, with the terminal in capitals.
    /// </summary>
    /// <param name="bytes">The disk's image.</param>
    /// <param name="image">Its label.</param>
    /// <param name="linePrinter">Whether the machine has the 88-C700 printer interface.</param>
    /// <returns>The machine, four seconds on.</returns>
    internal static AltairMachine Booted(byte[] bytes, string image, bool linePrinter = false)
    {
        AssemblyResult dbl = AltairProm.Dbl.Assemble(Path.Join(Inputs, AltairSdkModules.DblSource));
        AltairRoms roms = new() { Dbl = dbl.Sections[0].Bytes.ToArray() };
        AltairConfiguration configuration = new() { DiskDrives = 4, LinePrinter = linePrinter, UpperCase = true };
        AltairMachine machine = new(configuration, roms);
        Drives(machine)[0].Insert(AltairDisk.Load(bytes), image, AltairDiskCodec.Name);
        I8080Registers registers = machine.Processor.Registers;
        registers.PC = AltairBus.DblAddress;
        machine.Processor.Registers = registers;
        machine.Run(4 * AltairTiming.ClockHertz);
        return machine;
    }

    /// <summary>
    ///  Types a line and Return on the terminal, and runs three seconds.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="line">The line.</param>
    internal static void Type(AltairMachine machine, string line)
    {
        foreach (char key in line) { machine.Terminal.Type((byte)key); }
        machine.Terminal.Type(13);
        machine.Run(3 * AltairTiming.ClockHertz);
    }

    /// <summary>
    ///  Gets the terminal's lines.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The lines, their trailing spaces left out.</returns>
    internal static string Screen(AltairMachine machine) =>
        string.Join("\n", Enumerable.Range(0, AltairTerminal.Rows).Select(row => machine.Terminal.Line(row).TrimEnd()));

    /// <summary>
    ///  Gets a PROM's dump, or makes the test inconclusive without it.
    /// </summary>
    /// <param name="name">The dump's file name.</param>
    /// <returns>Its bytes.</returns>
    /// <remarks>
    ///  <para>
    ///   It's in <c>RETROCORE_ALTAIR_ROMS</c>, or with the disks in <c>RETROCORE_ALTAIR_DISK</c>, or where the debug host
    ///   looks, the external files' <c>altair-disk</c>.
    ///  </para>
    /// </remarks>
    internal static byte[] Dump(string name)
    {
        string? folder = Environment.GetEnvironmentVariable(AltairDebugTarget.RomVariable);
        string path = Path.Join(folder, name);
        if (string.IsNullOrWhiteSpace(folder) || !File.Exists(path))
        {
            path = ExternalTestData.RomPath("RETROCORE_ALTAIR_DISK", "altair-disk", name);
        }

        return Read(path, AltairDebugTarget.RomVariable);
    }

    private static byte[] Read(string path, string variable)
    {
        if (!File.Exists(path)) { Assert.Inconclusive($"Set {variable} to the folder with {Path.GetFileName(path)}."); }
        return File.ReadAllBytes(path);
    }

    private static string Hash(AssemblyResult result) => Hash(result.Sections[0].Bytes.Span);

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
