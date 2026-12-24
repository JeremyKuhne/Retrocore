// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's TI-99/4A ROM sources assemble to the console's ROM and GROMs, the disk controllers' ROMs, the RS232
///  card's, the Speech Synthesizer's and the TI Extended BASIC cartridge's, and the debugger shows the ROMs' where the machine runs them.
/// </summary>
[TestClass]
public sealed class Ti99RomSourceTests
{
    // Of MAME's 994a_rom_hb.u610 and 994a_rom_lb.u611, a byte of each in turn.
    private const string ConsoleHash = "599DA51E9E1968A806871D681F17B5ACBB617ACCF07191891265AEE44EBEC2B6";

    // Of MAME's rs232pio_dsr.u1.
    private const string Rs232Hash = "3305ABAD8D39F44F02FADD771C08C51B505A526657CD07BC5DD0D1398319E1C7";

    // Of MAME's fdc_dsr.u26 and then fdc_dsr.u27.
    private const string DiskHash = "F8C8F2C2946C04CB83E63211FC1E8E96125B831C631CC525E27128CCF0E7F00A";

    // Of MAME's 994a_grom0.u500.
    private const string MonitorHash = "55A65EBBB33F7F3B41D14C97C807F8706A2BB21470D28CC9C6E00EE2531872B5";

    // Of MAME's 994qi_grom0.u29.
    private const string QiMonitorHash = "CC101FF5C8F1F6D7DF597493215B04C80CAA5308934A554567FDD0D8EE4B1686";

    // Of MAME's 994a_grom1.u501.
    private const string BasicHash = "727FAEBB577CA3FFF4C907965B9DF9676F5AA15327C66ABF3DD37502D94B2F97";

    // Of MAME's 994a_grom2.u502.
    private const string BasicSecondHash = "D3D499B1EC1A1ECF8DC48B5D95387F743ED952578404C72BB3529E909C19842A";

    // Of MAME's 994_rom_hb.u610 and 994_rom_lb.u611, a byte of each in turn.
    private const string OriginalConsoleHash = "A830F476FD7C32FB11A31AF967311C9A5B6E2BC4837AC27A27A0EEEF474DB3F4";

    // Of MAME's 994_grom0.u500.
    private const string OriginalMonitorHash = "690861168A72A105E64A58EF2CB2626991A95AC214F92023D4C632662299EA84";

    // Of MAME's 994_grom1.u501.
    private const string OriginalBasicHash = "8D6A8354E484F64EBB5174030A55243C07165FC88A0903A9FF7CB187FD9520FC";

    // Of MAME's 994_grom2.u502.
    private const string OriginalBasicSecondHash = "84FBF94DD443DAF98B3F190BBDE067DAC57ED9B2A667B509F33A6DEF41B0C029";

    // Of MAME's cd2325a.u2a and then cd2326a.u2b.
    private const string SpeechHash = "AE133FF9C238A3D26C68FE875925C5FDD132B0138DF0BBDA55798336289441D0";

    // Of MAME's ccdcc_v89.u3 and then ccdcc_v89.u4.
    private const string CorComp1989Hash = "A196F1B76CF06B9B3EC95523303F660AE1BA6A423EE2C0C39456A5052CE2092D";

    // Of MAME's ccfdc_v89mg.u1 and then ccfdc_v89mg.u2.
    private const string CorComp1986Hash = "5BD5D9C2FFB92970654B912291BC31BA747FE245EE1DA33A54CC0532F186E257";

    // Of MAME's ddcc1.u3.
    private const string MyarcHash = "125F84A721C270C7C068A32E1D372070461DF0A80E2336A886BD9BD0AE725613";

    // Of MAME's hfdc_dsr.u34.
    private const string HfdcHash = "140A8890F566BF5C555AF5342CEEF77EC3B57F48F276368BACD09E395D7DBC43";

    // Of the cartridge's ROM, as the SDK's source assembles to it: the 4K both banks have, the first's 4K and the second's.
    private const string ExtendedBasicRomHash = "8F6F356279D1019715F2A0AE46EED1429A49FA03D2972B998D6709241A0B4302";

    // Of the 6K of each of the cartridge's four GROMs, one after the other.
    private const string ExtendedBasicHash = "07F64D9D479A480A21DBDBAAF6E802B43DED727DE4C9A32FA4BF4A3CA35F739D";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99");

    /// <summary>
    ///  The source assembles to the ROM's 8K, the 99/4A's and the 99/4's.
    /// </summary>
    /// <param name="model">The console.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(nameof(Ti99Model.Ti994A), ConsoleHash)]
    [DataRow(nameof(Ti99Model.Ti994), OriginalConsoleHash)]
    public void ConsoleSourceMatchesTheRom(string model, string hash)
    {
        ReadOnlySpan<byte> rom = Console(Enum.Parse<Ti99Model>(model)).Sections[0].Bytes.Span;
        rom.Length.Should().Be(Ti99Bus.RomSize);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(hash);
    }

    /// <summary>
    ///  The debugger adds the source for the ROM it assembles to, and not for another, and names the code the console
    ///  starts in.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheSource()
    {
        AssemblyResult console = Console();
        byte[] rom = console.Sections[0].Bytes.ToArray();
        DebugInfo debug = Modules(rom, out Ti99DebugTarget target);
        using (target)
        {
            debug.Modules.Should().ContainSingle();
            debug.Modules[0].Position(target, (uint)console.Symbols["PowerUp"]).Should().NotBeNull();
            debug.Modules[0].Position(target, 0xA000).Should().BeNull("the source is the ROM's only");
        }

        rom[^1] ^= 0xFF;
        debug = Modules(rom, out target);
        using (target) { debug.Modules.Should().BeEmpty("the ROM isn't the one the source assembles to"); }
    }

    /// <summary>
    ///  The RS232 card's source assembles to its ROM's 4K.
    /// </summary>
    [TestMethod]
    public void Rs232SourceMatchesTheRom()
    {
        ReadOnlySpan<byte> rom = Rs232().Sections[0].Bytes.Span;
        rom.Length.Should().Be(Ti99Rs232Card.DsrRomSize);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(Rs232Hash);
    }

    /// <summary>
    ///  The disk controller's source assembles to its two ROMs' 8K.
    /// </summary>
    [TestMethod]
    public void DiskSourceMatchesTheRoms()
    {
        ReadOnlySpan<byte> rom = Disk().Sections[0].Bytes.Span;
        rom.Length.Should().Be(Ti99PeripheralCard.DsrSpace);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(DiskHash);
    }

    /// <summary>
    ///  The other makers' disk controllers' sources assemble to their ROMs, CorComp's to both of its versions, and the
    ///  debugger adds them for a card with that ROM.
    /// </summary>
    /// <param name="name">The card.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow("corcomp-1989", CorComp1989Hash)]
    [DataRow("corcomp-1986", CorComp1986Hash)]
    [DataRow("myarc", MyarcHash)]
    [DataRow("myarc-hfdc", HfdcHash)]
    public void OtherMakersDiskSourcesMatchTheRoms(string name, string hash)
    {
        AssemblyResult source = name switch
        {
            "corcomp-1989" => Ti99SdkModules.AssembleCorComp(Path.Join(Inputs, Ti99SdkModules.CorCompSource)),
            "corcomp-1986" => Ti99SdkModules.AssembleCorComp(Path.Join(Inputs, Ti99SdkModules.CorCompSource), 1986),
            "myarc" => Ti99SdkModules.AssembleMyarc(Path.Join(Inputs, Ti99SdkModules.MyarcSource)),
            _ => Ti99SdkModules.AssembleHfdc(Path.Join(Inputs, Ti99SdkModules.HfdcSource))
        };

        byte[] rom = source.Sections[0].Bytes.ToArray();
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(hash);

        Ti99DiskCard card = name switch
        {
            "myarc" => new Ti99MyarcController(rom),
            "myarc-hfdc" => new Ti99HfdcController(rom),
            _ => new Ti99CorCompController(rom)
        };

        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        Ti99ExpansionBox box = new(card);
        machine.Attach(box);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle();
        uint powerUp = (uint)source.Symbols["PowerUp"];
        debug.Modules[0].Position(target, powerUp).Should().BeNull("the card isn't paged in");
        box.WriteCru(Ti99DiskCard.CruAddress >> 1, value: true);
        debug.Modules[0].Position(target, powerUp).Should().NotBeNull();

        rom[^1] ^= 0xFF;
        debug = new();
        Ti99SdkModules.AddDisk(debug, Inputs, card);
        debug.Modules.Should().BeEmpty("the ROM isn't one a source assembles to");
    }

    /// <summary>
    ///  The Speech Synthesizer's vocabulary assembles to its two ROMs' 32K.
    /// </summary>
    [TestMethod]
    public void SpeechSourceMatchesTheRoms()
    {
        AssemblyResult speech = Ti99SdkModules.AssembleSpeech(Path.Join(Inputs, Ti99SdkModules.SpeechSource));
        ReadOnlySpan<byte> roms = speech.Sections[0].Bytes.Span;
        roms.Length.Should().Be(2 * Ti99SpeechSynthesizer.RomSize);
        Convert.ToHexString(SHA256.HashData(roms)).Should().Be(SpeechHash);
    }

    /// <summary>
    ///  The TI Extended BASIC cartridge's sources assemble to its ROM's two banks and its four GROMs, and the debugger
    ///  adds them for that cartridge, finding an address in the bank that is selected.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicSourcesMatchTheCartridge()
    {
        AssemblyResult rom = Ti99SdkModules.AssembleExtendedBasicRom(
            Path.Join(Inputs, Ti99SdkModules.ExtendedBasicRomSource));

        Convert.ToHexString(SHA256.HashData(rom.Sections[0].Bytes.Span)).Should().Be(ExtendedBasicRomHash);
        Ti99Cartridge cartridge = Ti99SdkModules.BuildExtendedBasic(Inputs);
        cartridge.Rom2.Span[..0x1000].SequenceEqual(cartridge.Rom.Span[..0x1000]).Should().BeTrue();
        cartridge.Rom2.Span[0x1000..].SequenceEqual(rom.Sections[0].Bytes.Span[0x2000..]).Should().BeTrue();
        cartridge.Groms.Should().HaveCount(4);
        byte[] groms = [.. cartridge.Groms.SelectMany(grom => grom.Contents.ToArray())];
        Convert.ToHexString(SHA256.HashData(groms)).Should().Be(ExtendedBasicHash);

        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        machine.Insert(cartridge);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle("GPL's sources need the console's ROM");
        uint statement = (uint)rom.Symbols["Execute::NoClear"];
        uint second = (uint)rom.Symbols["SquareRoot"];
        IDebugModule module = debug.Modules[0];
        module.Position(target, statement).Should().NotBeNull();
        DebugPosition? inFirst = module.Position(target, second);
        cartridge.Write(0x6002, 0);
        module.Position(target, statement).Should().NotBeNull("both banks have it");
        DebugPosition? inSecond = module.Position(target, second);
        inSecond.Should().NotBeNull().And.NotBe(inFirst, "each bank has its own code there");

        debug = new();
        Ti99SdkModules.AddExtendedBasic(debug, Inputs, cartridge).Should().NotBeNull();
        debug.Modules.Should().ContainSingle();

        byte[] changed = cartridge.Rom.ToArray();
        changed[^1] ^= 0xFF;
        Ti99Cartridge other = new(changed, cartridge.Rom2.Span, new byte[4 * 0x2000]);
        debug = new();
        Ti99SdkModules.AddExtendedBasicRom(debug, Inputs, other).Should().BeNull();
        Ti99SdkModules.AddExtendedBasic(debug, Inputs, other).Should().BeNull();
        debug.Modules.Should().BeEmpty("the sources assemble to another cartridge");
    }

    /// <summary>
    ///  Of two cards with their own ROMs at the same addresses, the debugger finds each address in the source of the
    ///  one paged in.
    /// </summary>
    [TestMethod]
    public void DebuggerTellsTheCardsSourcesApart()
    {
        AssemblyResult disk = Disk();
        AssemblyResult rs232 = Rs232();
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        Ti99ExpansionBox box = new(
            new Ti99DiskController(disk.Sections[0].Bytes.ToArray()),
            new Ti99Rs232Card(rs232.Sections[0].Bytes.ToArray()));

        machine.Attach(box);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2);
        uint powerUp = (uint)disk.Symbols["PowerUp"];
        uint save = (uint)rs232.Symbols["Save"];

        box.WriteCru(Ti99DiskController.CruAddress >> 1, value: true);
        debug.Modules[0].Position(target, powerUp).Should().NotBeNull();
        debug.Modules[1].Position(target, save).Should().BeNull("the disk controller is paged in");
        IMemoryInspection memory = machine;
        memory.ReadArea(powerUp).Should().Be(Ti99MemoryArea.DiskDsr);
        memory.KindOf(Ti99MemoryArea.DiskDsr).Should().Be(MemoryKind.Rom);
        box.WriteCru(Ti99DiskController.CruAddress >> 1, value: false);
        box.WriteCru(Ti99Rs232Card.FirstCruBase >> 1, value: true);
        debug.Modules[0].Position(target, powerUp).Should().BeNull("the RS232 card is paged in");
        debug.Modules[1].Position(target, save).Should().NotBeNull();
        memory.KindOf(Ti99MemoryArea.DiskDsr).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  The debugger adds the card's source for a card with that ROM, and finds a place in it only while the card is
    ///  the one paged in.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheCardsSource()
    {
        AssemblyResult source = Rs232();
        uint save = (uint)source.Symbols["Save"];
        byte[] rom = source.Sections[0].Bytes.ToArray();
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[0x4800]));
        Ti99Rs232Card card = new(rom);
        Ti99ExpansionBox box = new(new Ti99DiskController(new byte[0x2000]), card);
        machine.Attach(box);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle("the console's ROM isn't the one its source assembles to");

        debug.Modules[0].Position(target, save).Should().BeNull("no card is paged in");
        box.WriteCru(0x1100 >> 1, value: true);
        debug.Modules[0].Position(target, save).Should().BeNull("the disk controller is paged in");
        box.WriteCru(0x1100 >> 1, value: false);
        box.WriteCru(Ti99Rs232Card.FirstCruBase >> 1, value: true);
        debug.Modules[0].Position(target, save).Should().NotBeNull();
        IMemoryInspection memory = machine;
        memory.ReadArea(save).Should().Be(Ti99MemoryArea.Rs232Dsr);
        memory.KindOf(Ti99MemoryArea.Rs232Dsr).Should().Be(MemoryKind.Rom);

        rom[^1] ^= 0xFF;
        debug = new();
        Ti99SdkModules.AddRs232(debug, Inputs, rom);
        debug.Modules.Should().BeEmpty("the ROM isn't the one the source assembles to");
    }

    /// <summary>
    ///  The first GROM's source, in GPL, assembles to its 6K, the 99/4A's, the 99/4QI's and the 99/4's, and
    ///  the debugger shows it for each.
    /// </summary>
    /// <param name="model">The console.</param>
    /// <param name="hash">The GROM's SHA-256.</param>
    [TestMethod]
    [DataRow(nameof(Ti99Model.Ti994A), MonitorHash)]
    [DataRow(nameof(Ti99Model.Ti994QI), QiMonitorHash)]
    [DataRow(nameof(Ti99Model.Ti994), OriginalMonitorHash)]
    public void MonitorSourceMatchesTheGrom(string model, string hash)
    {
        string source = Path.Join(Inputs, Ti99SdkModules.MonitorSource);
        AssemblyResult monitor = Ti99SdkModules.AssembleMonitor(source, Enum.Parse<Ti99Model>(model));
        ReadOnlySpan<byte> grom = monitor.Sections[0].Bytes.Span;
        grom.Length.Should().Be(Ti99SdkModules.GromSize);
        Convert.ToHexString(SHA256.HashData(grom)).Should().Be(hash);
        DebugInfo debug = new();
        Ti99SdkModules.AddMonitor(debug, Inputs, grom, Enum.Parse<Ti99Model>(model));
        debug.Modules.Should().ContainSingle();
    }

    /// <summary>
    ///  TI BASIC's source, in GPL, assembles to its two GROMs, the 99/4A's and the 99/4's, with zeros between them.
    /// </summary>
    /// <param name="model">The console.</param>
    /// <param name="firstHash">The first GROM's SHA-256.</param>
    /// <param name="secondHash">The second's.</param>
    [TestMethod]
    [DataRow(nameof(Ti99Model.Ti994A), BasicHash, BasicSecondHash)]
    [DataRow(nameof(Ti99Model.Ti994), OriginalBasicHash, OriginalBasicSecondHash)]
    public void BasicSourceMatchesTheGroms(string model, string firstHash, string secondHash)
    {
        AssemblyResult basic = Ti99SdkModules.AssembleBasic(Path.Join(Inputs, Ti99SdkModules.BasicSource), Enum.Parse<Ti99Model>(model));
        ReadOnlySpan<byte> groms = basic.Sections[0].Bytes.Span;
        const int Second = Ti99SdkModules.BasicSecondStart - Ti99SdkModules.BasicStart;
        groms.Length.Should().Be(Second + Ti99SdkModules.GromSize);
        Convert.ToHexString(SHA256.HashData(groms[..Ti99SdkModules.GromSize])).Should().Be(firstHash);
        groms[Ti99SdkModules.GromSize..Second].ContainsAnyExcept((byte)0).Should().BeFalse();
        Convert.ToHexString(SHA256.HashData(groms[Second..])).Should().Be(secondHash);
    }

    private static DebugInfo Modules(byte[] rom, out Ti99DebugTarget target)
    {
        target = new(new Ti99Machine(new Ti99Roms(rom, new byte[0x4800])));
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        return debug;
    }

    private static AssemblyResult Disk() =>
        Ti99SdkModules.AssembleDisk(Path.Join(Inputs, Ti99SdkModules.DiskSource));

    private static AssemblyResult Rs232() =>
        Ti99SdkModules.AssembleRs232(Path.Join(Inputs, Ti99SdkModules.Rs232Source));

    private static AssemblyResult Console(Ti99Model model = Ti99Model.Ti994A) =>
        Ti99SdkModules.AssembleConsole(Path.Join(Inputs, Ti99SdkModules.ConsoleSource), model);
}
