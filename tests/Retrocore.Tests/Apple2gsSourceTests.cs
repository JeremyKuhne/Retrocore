// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources of the Apple IIgs's Monitor and 80-column firmware, the serial firmware,
///  SmartPort's, the 3.5-inch disk firmware, the self-test, the functions the Monitor calls, AppleTalk, the Apple
///  Desktop Bus tools, the Memory Manager with the RAM disk, the sound tools, slots 4 to 7's pages and the rest of the
///  Toolbox in bank $FE, for each ROM. <see cref="AppleSoftTests"/> has its AppleSoft, and
///  <see cref="Apple2gsToolSetSourceTests"/> what only ROM 03 has in a source of its own.
/// </summary>
[TestClass]
public sealed class Apple2gsSourceTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private const string Monitor = "Apple2gsMonitor";
    private const string Firmware = "Apple2gsFirmware";
    private const string Functions = "Apple2gsFunctions";
    private const string Serial = "Apple2gsSerial";
    private const string Disk35 = "Apple2gsDisk35";
    private const string SmartPort = "Apple2gsSmartPort";
    private const string SelfTest = "Apple2gsSelfTest";
    private const string Memory = "Apple2gsMemory";
    private const string AppleTalk = "Apple2gsAppleTalk";
    private const string Sound = "Apple2gsSound";
    private const string Toolbox = "Apple2gsToolbox";
    private const string Adb = "Apple2gsAdb";
    private const string Slots = "Apple2gsSlots";

    // The address after the ROM's last byte.
    private const int RomEnd = 0x100_0000;

    // The entries whose callers have pushed a byte: a character, a status or X.
    private static readonly string[] s_pushedEntries =
    [
        "ScreenOutNoInverse::Pushed",
        "RestoreRegisters::ExceptA",
        "Screen::WriteCharacter::Pushed",
        "Fill80::Aux",
        "Columns::Finish"
    ];

    /// <summary>
    ///  Each source builds byte-identically to each ROM, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The ROM.</param>
    /// <param name="expectedHash">
    ///  The SHA-256 of the source's part of the ROM. In bank $FF of ROM 01: $F800-$FFFF, $C300-$C3FF and
    ///  $C800-$CFFF, $86BB-$C0FF, $4800-$55FF and $C100-$C2FF, $5600-$653F, $6540-$713F, $7140-$7FFF,
    ///  $0000-$1BFF, $1C00-$3DFF, $3E00-$47FF, all of bank $FE, $8000-$86BA, or $C400-$C7FF.
    ///  <see cref="Parts"/> has the other ROMs'.
    /// </param>
    [TestMethod]
    [DataRow(Monitor, Apple2gsRomVersion.Rom00, "E31E71CCDF8172EDBFA0FF9E9C76AB1501E2B8D07F99D748EC124C654A36373D")]
    [DataRow(Monitor, Apple2gsRomVersion.Rom01, "02422F97AF3B7513D001C7FB812179D1BA40083CA12B1737F1F61294AB202ED0")]
    [DataRow(Monitor, Apple2gsRomVersion.Rom03, "7F6152E17034D6263F6423112DBC6A49192DCB31EB5E4293EC8029805CC145E6")]
    [DataRow(Firmware, Apple2gsRomVersion.Rom00, "7105E7B07F460375EE958D32F2DDF860BCBE474290C2B25BDDE74BC47A57C154")]
    [DataRow(Firmware, Apple2gsRomVersion.Rom01, "7105E7B07F460375EE958D32F2DDF860BCBE474290C2B25BDDE74BC47A57C154")]
    [DataRow(Firmware, Apple2gsRomVersion.Rom03, "A0E22832007D34FF0EB8945545BCE5FEEC049720D0B3E37DCD88522BFE2769DF")]
    [DataRow(Functions, Apple2gsRomVersion.Rom00, "CDACC24E23DE43B3267DF0FFCEE617A665714CFEC6DC63D2E7F5D8B101CAC34D")]
    [DataRow(Functions, Apple2gsRomVersion.Rom01, "EDF39D5755831E043C00265219996601D05E924060D960758E67893CED12BDDE")]
    [DataRow(Functions, Apple2gsRomVersion.Rom03, "9AA4BBD351766D224E70BE6979DFEC0B8B1726AF1A65FF38F3C4C9E1B25E235F")]
    [DataRow(Serial, Apple2gsRomVersion.Rom00, "C0F3589228F9A98551513872C7917AEBF5465E3FB443E2EF810FDA456E606892")]
    [DataRow(Serial, Apple2gsRomVersion.Rom01, "CF8E7465C3E360DE9B92021B3B7B8E40A55EF1E680F1425F7B63254C7F2F286E")]
    [DataRow(Serial, Apple2gsRomVersion.Rom03, "09CABFF5E64633D94924EFC086E2E60984288BCCA94D5F99BC0096536F4FBC62")]
    [DataRow(Disk35, Apple2gsRomVersion.Rom00, "5DE9D2B1E51DE0F6F9D32065171D6D4E2E2816379E95F1AEFC5B453CA358409A")]
    [DataRow(Disk35, Apple2gsRomVersion.Rom01, "ED1F3F6DED4A1EE8B4CC8041B76DE72971798BBC6874F57A1A79C07F25298680")]
    [DataRow(Disk35, Apple2gsRomVersion.Rom03, "6ED858C6CDBE3401A604DFBC4DE2576CCD745C5437687E4604491D8CE7D1A121")]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom00, "8EF3304328AC62EA6640A379DA0C5B8CE7233B6EE5E2B7874FAECA4898CA6584")]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom01, "687A664D68BE635E92588756D974A8A829B9BDA96BB3D937A1AA768255B81549")]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom03, "8DB0BD32520C84A65B4F492B0BFFB5FC71E2F1FB1DBD5618470E48F59316B623")]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom00, "09662902BC08EC133730791DBEC111A0B4B774EE481B37A0588420BDB62921FB")]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom01, "FF9766DECB8D8FBDB4CD323695236F2715EF7058EF4D83F5C7E5B6BBABD30BC6")]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom03, "57E4C30DC1CFB6E93EE0E743B5520508E8E0D344964DF26D245AEBBF9A7DE936")]
    [DataRow(Memory, Apple2gsRomVersion.Rom00, "B9BA1F34709C79A5E9ABCD4A99EFE80852388F889FAD3E22C12DF52962FD59DB")]
    [DataRow(Memory, Apple2gsRomVersion.Rom01, "19BC48F7E143EB0524F3A43A5AA9CF0D117B0F0D5B18BF1923D8178D23040E30")]
    [DataRow(Memory, Apple2gsRomVersion.Rom03, "30EAB654A75A6CEE51811BDB19DD7B727A5D75F9DC2F19BFD67E761B5330CE8B")]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom00, "F8E0B50739FEA1C9C4D04A50EA277849704F7D34354BC91CF69304116D465601")]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom01, "82D9709C229A906F7FA30FDFBB69574BD69E0607D3E98D2F155C7DA0A1142AC8")]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom03, "5BC79462D5E2B1BDADAE49C6A3F7ECF41F0177C278C58E2ACB21A8D14CB54C53")]
    [DataRow(Sound, Apple2gsRomVersion.Rom00, "443CE86DA8C70294D04622FFE766D78BC9FE8C535619A39947D170E04699443B")]
    [DataRow(Sound, Apple2gsRomVersion.Rom01, "C7F00A6A0A942FD5AF4B76A718A8FD920FC049446EE4844F07353F361EAAA0EA")]
    [DataRow(Sound, Apple2gsRomVersion.Rom03, "9E02BB5C48621EC7F07A1E5404B8A5B00A7BF041D56FA68F7160D9C9901817BE")]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom00, "C2BEAFBE80B36CDE1E565B815FBEFBFEC3BEF3B8D9312BE0256A5D8CFC40199C")]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom01, "F0D79536988345C74190E0C178DF1FEF18CEA0C2605C1AC78A0122CB4CF7C9E1")]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom03, "2E4381D4C31244ED8B7080EFA2691C5E42E65122C0621734B2B700BF21234E18")]
    [DataRow(Adb, Apple2gsRomVersion.Rom00, "574B6A5EE5520A70BB7ED1A6AC997FDD88065FC17A8F71A6A9308221C3FFF897")]
    [DataRow(Adb, Apple2gsRomVersion.Rom01, "31E58837C06D040C2228F735E840D40FFBD53D2EAACFC3FE78B6ED57ACEE78F7")]
    [DataRow(Adb, Apple2gsRomVersion.Rom03, "01F137CAE08CA2660BF78D7C5F92892AD89A8F8AD8A87EF6C1D9EA7611982239")]
    [DataRow(Slots, Apple2gsRomVersion.Rom00, "679CA7376ACB9DC01D844CAE085DB5EB270858FF7FD45335B34357CECEA30B83")]
    [DataRow(Slots, Apple2gsRomVersion.Rom01, "35A1BFB6DF5C46B05C1DF38D6C15AF1867DE6589A779FD19E8A42BDCC1C7A111")]
    [DataRow(Slots, Apple2gsRomVersion.Rom03, "86649DD8E50D052FFB808D817A9BF31C4C049ADEC70CE6FEBA720C85C08B0BFD")]
    public void SourceMatchesTheRom(string module, Apple2gsRomVersion version, string expectedHash)
    {
        AssemblyResult result = Assemble(module, version);

        result.Diagnostics.Should().BeEmpty();
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        foreach ((_, ReadOnlyMemory<byte> bytes) in Parts(module, version, result)) { hash.AppendData(bytes.Span); }
        Convert.ToHexString(hash.GetHashAndReset()).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dumps, each source also compares byte for byte, which names the first difference.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Monitor, Apple2gsRomVersion.Rom00)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom01)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom03)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom00)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom01)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom03)]
    [DataRow(Functions, Apple2gsRomVersion.Rom00)]
    [DataRow(Functions, Apple2gsRomVersion.Rom01)]
    [DataRow(Functions, Apple2gsRomVersion.Rom03)]
    [DataRow(Serial, Apple2gsRomVersion.Rom00)]
    [DataRow(Serial, Apple2gsRomVersion.Rom01)]
    [DataRow(Serial, Apple2gsRomVersion.Rom03)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom00)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom01)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom03)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom00)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom01)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom03)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom00)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom01)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom03)]
    [DataRow(Memory, Apple2gsRomVersion.Rom00)]
    [DataRow(Memory, Apple2gsRomVersion.Rom01)]
    [DataRow(Memory, Apple2gsRomVersion.Rom03)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom00)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom01)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom03)]
    [DataRow(Sound, Apple2gsRomVersion.Rom00)]
    [DataRow(Sound, Apple2gsRomVersion.Rom01)]
    [DataRow(Sound, Apple2gsRomVersion.Rom03)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom00)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom01)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom03)]
    [DataRow(Adb, Apple2gsRomVersion.Rom00)]
    [DataRow(Adb, Apple2gsRomVersion.Rom01)]
    [DataRow(Adb, Apple2gsRomVersion.Rom03)]
    [DataRow(Slots, Apple2gsRomVersion.Rom00)]
    [DataRow(Slots, Apple2gsRomVersion.Rom01)]
    [DataRow(Slots, Apple2gsRomVersion.Rom03)]
    public void SourceMatchesTheDumps(string module, Apple2gsRomVersion version)
    {
        byte[] rom = Apple2gsRoms.LoadDumpOrSkip(version);
        foreach ((int address, ReadOnlyMemory<byte> bytes) in Parts(module, version, Assemble(module, version)))
        {
            int first = bytes.Span.CommonPrefixLength(rom.AsSpan()[^(RomEnd - address)..]);
            first.Should().Be(bytes.Length, $"the first difference is at ${address + first:X6}");
        }
    }

    /// <summary>
    ///  Each source refuses a <c>ROM_VERSION</c> that no digest checks.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The value given for <c>ROM_VERSION</c>.</param>
    [TestMethod]
    [DataRow(Monitor, 2)]
    [DataRow(Monitor, 4)]
    [DataRow(Firmware, 2)]
    [DataRow(Firmware, 4)]
    [DataRow(Functions, 2)]
    [DataRow(Functions, 4)]
    [DataRow(Serial, 2)]
    [DataRow(Serial, 4)]
    [DataRow(Disk35, 2)]
    [DataRow(Disk35, 4)]
    [DataRow(SmartPort, 2)]
    [DataRow(SmartPort, 4)]
    [DataRow(SelfTest, 2)]
    [DataRow(SelfTest, 4)]
    [DataRow(Memory, 2)]
    [DataRow(Memory, 4)]
    [DataRow(AppleTalk, 2)]
    [DataRow(AppleTalk, 4)]
    [DataRow(Sound, 2)]
    [DataRow(Sound, 4)]
    [DataRow(Toolbox, 2)]
    [DataRow(Toolbox, 4)]
    [DataRow(Adb, 2)]
    [DataRow(Adb, 4)]
    [DataRow(Slots, 2)]
    [DataRow(Slots, 4)]
    public void UncheckedBuildIsRefused(string module, int version)
    {
        string path = SourcePath(module);
        int origin = module switch
        {
            Functions => 0x86BB,
            Serial => 0x4800,
            Disk35 => 0x5600,
            SmartPort => 0x6540,
            SelfTest => 0x7140,
            Memory => 0x0000,
            AppleTalk => 0x1C00,
            Sound => 0x3E00,
            Toolbox => 0x0000,
            Adb => 0x8000,
            Slots => 0xC400,
            _ => 0xC300
        };

        int size = module switch
        {
            Serial => 0x7B00,
            Disk35 => 0xF40,
            SmartPort => 0xC00,
            SelfTest => 0xEC0,
            Memory => 0x1C00,
            AppleTalk => 0x2200,
            Sound => 0xA00,
            Toolbox => 0x10000,
            Adb => 0x6BB,
            Slots => 0x400,
            _ => 0x3D00
        };

        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["ROM_VERSION"] = version }
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);

        result.Success.Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic =>
            diagnostic.Message.Contains("ROM_VERSION is 0, 1 or 3.", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Each build's links reach what it assembles.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Monitor, Apple2gsRomVersion.Rom00)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom01)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom03)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom00)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom01)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom03)]
    [DataRow(Functions, Apple2gsRomVersion.Rom00)]
    [DataRow(Functions, Apple2gsRomVersion.Rom01)]
    [DataRow(Functions, Apple2gsRomVersion.Rom03)]
    [DataRow(Serial, Apple2gsRomVersion.Rom00)]
    [DataRow(Serial, Apple2gsRomVersion.Rom01)]
    [DataRow(Serial, Apple2gsRomVersion.Rom03)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom00)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom01)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom03)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom00)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom01)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom03)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom00)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom01)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom03)]
    [DataRow(Memory, Apple2gsRomVersion.Rom00)]
    [DataRow(Memory, Apple2gsRomVersion.Rom01)]
    [DataRow(Memory, Apple2gsRomVersion.Rom03)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom00)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom01)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom03)]
    [DataRow(Sound, Apple2gsRomVersion.Rom00)]
    [DataRow(Sound, Apple2gsRomVersion.Rom01)]
    [DataRow(Sound, Apple2gsRomVersion.Rom03)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom00)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom01)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom03)]
    [DataRow(Adb, Apple2gsRomVersion.Rom00)]
    [DataRow(Adb, Apple2gsRomVersion.Rom01)]
    [DataRow(Adb, Apple2gsRomVersion.Rom03)]
    [DataRow(Slots, Apple2gsRomVersion.Rom00)]
    [DataRow(Slots, Apple2gsRomVersion.Rom01)]
    [DataRow(Slots, Apple2gsRomVersion.Rom03)]
    public void LinksOnlyWhatItsBuildAssembles(string module, Apple2gsRomVersion version)
    {
        AssemblyResult result = Assemble(module, version);
        BuildLinkTests.AssertLinksAssembled(result, module, sdkBuild: version == Apple2gsRomVersion.Rom01);
    }

    /// <summary>
    ///  ROM 00's and ROM 03's builds pass the documentation lint, as <see cref="SdkDocumentationTests"/> checks that
    ///  ROM 01's, the source's default, does in the editor.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Monitor, Apple2gsRomVersion.Rom00)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom03)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom00)]
    [DataRow(Functions, Apple2gsRomVersion.Rom00)]
    [DataRow(Functions, Apple2gsRomVersion.Rom03)]
    [DataRow(Serial, Apple2gsRomVersion.Rom00)]
    [DataRow(Serial, Apple2gsRomVersion.Rom03)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom00)]
    [DataRow(Disk35, Apple2gsRomVersion.Rom03)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom00)]
    [DataRow(SmartPort, Apple2gsRomVersion.Rom03)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom00)]
    [DataRow(SelfTest, Apple2gsRomVersion.Rom03)]
    [DataRow(Memory, Apple2gsRomVersion.Rom00)]
    [DataRow(Memory, Apple2gsRomVersion.Rom03)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom00)]
    [DataRow(AppleTalk, Apple2gsRomVersion.Rom03)]
    [DataRow(Sound, Apple2gsRomVersion.Rom00)]
    [DataRow(Sound, Apple2gsRomVersion.Rom03)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom00)]
    [DataRow(Toolbox, Apple2gsRomVersion.Rom03)]
    [DataRow(Adb, Apple2gsRomVersion.Rom00)]
    [DataRow(Adb, Apple2gsRomVersion.Rom03)]
    [DataRow(Slots, Apple2gsRomVersion.Rom00)]
    [DataRow(Slots, Apple2gsRomVersion.Rom03)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom03)]
    public void DocumentationIsClean(string module, Apple2gsRomVersion version)
    {
        AssemblyResult result = Assemble(module, version);
        DocumentationResolver resolver = new(
            SdkDocumentationTests.Set(result, module),
            [.. SdkDocumentationTests.Sets().Where(set => set.Module != module)],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        string folder = Path.ChangeExtension(SourcePath(module), extension: null);
        List<string> problems = [.. resolver.Lint()
            .Where(problem => problem.Path.StartsWith(folder, StringComparison.Ordinal))
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  The sources debug in bank $00 and, where the firmware runs them, in bank $FF, only while the bank shows the
    ///  ROM; their names are bank $00's addresses. The slots' pages debug in both, and the rest of the serial
    ///  firmware, SmartPort's, the 3.5-inch disk firmware, the self-test and the functions in bank $FF. The Memory
    ///  Manager, AppleTalk, sound tools and Apple Desktop Bus tools of ROMs 00 and 01 debug in bank $FF; ROM 03's
    ///  AppleTalk debugs in bank $FD, and the others in bank $FC. The rest of the Toolbox debugs in bank $FE. The ROM
    ///  here is the SDK's own, so no dump is needed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SourcesDebugInBothBanks(Apple2gsRomVersion version)
    {
        byte[] rom = new byte[(version == Apple2gsRomVersion.Rom03 ? 4 : 2) * Apple2gsBus.BankSize];
        rom.AsSpan().Fill(0xEA);
        ReadOnlySpan<string> modules =
            [Monitor, Firmware, Serial, Disk35, SmartPort, SelfTest, Memory, AppleTalk, Sound, Toolbox, Adb, Slots, Functions];

        foreach (string module in modules)
        {
            foreach ((int address, ReadOnlyMemory<byte> bytes) in Parts(module, version, Assemble(module, version)))
            {
                bytes.Span.CopyTo(rom.AsSpan()[^(RomEnd - address)..]);
            }
        }

        using Apple2gsDebugTarget target = new(new Apple2gsMachine(version, rom), version);
        DebugInfo debug = new() { AddressMask = target.InstructionSet.AddressMask };
        target.AddSdkModules(debug, s_inputs);

        debug.Resolve("COUT", target).Should().Be(0xFDED);
        debug.Resolve("CharacterOut", target).Should().Be(0xFDED);
        debug.Resolve("GETNUM", target).Should().Be(0xFFA7);
        foreach (uint address in (ReadOnlySpan<uint>)[0x00_FDED, 0xFF_FDED])
        {
            SourceLine line = debug.Position(target, address)?.Chain[0] ?? throw new AssertFailedException($"No source at ${address:X6}.");
            Path.GetFileName(line.Path).Should().Be("Commands.asm");
            string[] lines = File.ReadAllLines(line.Path);
            lines[line.Line - 3].Should().Be(".proc CharacterOut");
            debug.Label(target, address).Should().Be("CharacterOut");
        }

        debug.Resolve("BasicOutput", target).Should().Be(0xC307);
        debug.Label(target, 0x00_C307).Should().Be("BasicOutput");
        debug.Label(target, 0xFF_C307).Should().Be("BasicOutput");
        Path.GetFileName(debug.Position(target, 0xFF_CDAD)?.Chain[0].Path).Should().Be("Screen.asm");

        // The slots' pages are in both banks.
        debug.Label(target, 0x00_C107).Should().Be("PrinterSlot::OutputEntry");
        debug.Label(target, 0xFF_C207).Should().Be("ModemSlot::OutputEntry");
        debug.Resolve("ModemSlot::OutputEntry", target).Should().Be(0xC207);
        debug.Label(target, 0x00_C50D).Should().Be("SmartPortSlot::SmartPortEntry");
        debug.Label(target, version == Apple2gsRomVersion.Rom03 ? 0xFF_C460u : 0xFF_C459u).Should().Be("MouseSlot::SetMouse");
        debug.Position(target, 0xFF_C65C).Should().NotBeNull();

        // The rest is in one bank only.
        ReadOnlySpan<(uint Address, string Name)> routines = version switch
        {
            Apple2gsRomVersion.Rom00 =>
            [
                (0xFF_53B8, "PortInterrupt"),
                (0xFF_9F62, "DispatchFunction"),
                (0xFF_9268, "ControlPanel"),
                (0xFF_9C33, "MouseCall"),
                (0xFF_A8AA, "CallBank0"),
                (0xFF_6500, "CallDrives"),
                (0xFF_5E75, "SmartPortCall"),
                (0xFF_776C, "MemoryTest"),
                (0xFF_850B, "ResetAdb"),
                (0xFF_04D2, "MakeBlock"),
                (0xFF_3439, "SendDatagram"),
                (0xFF_4359, "StartGenerator"),
                (0xFE_0203, "TLBootInit"),
                (0xFE_4B0D, "RectRgn")
            ],
            Apple2gsRomVersion.Rom01 =>
            [
                (0xFF_50C6, "PortInterrupt"),
                (0xFF_9F88, "DispatchFunction"),
                (0xFF_9283, "ControlPanel"),
                (0xFF_9C51, "MouseCall"),
                (0xFF_A932, "CallBank0"),
                (0xFF_5600, "CallDrives"),
                (0xFF_6AB5, "SmartPortCall"),
                (0xFF_74AC, "MemoryTest"),
                (0xFF_84FC, "ResetAdb"),
                (0xFF_0507, "MakeBlock"),
                (0xFF_343C, "SendDatagram"),
                (0xFF_43F2, "StartGenerator"),
                (0xFE_01F3, "TLBootInit"),
                (0xFE_4483, "RectRgn")
            ],
            _ =>
            [
                (0xFF_08C8, "PortInterrupt"),
                (0xFF_7629, "DispatchFunction"),
                (0xFF_8FAC, "ControlPanel"),
                (0xFF_B561, "MoveInfo"),
                (0xFF_3C00, "CallDrives"),
                (0xFF_4397, "GetFormatOptions"),
                (0xFF_5BAD, "SmartPortCall"),
                (0xFF_6782, "MemoryTest"),
                (0xFC_0523, "MakeBlock"),
                (0xFC_1250, "AskRoomRoutines"),
                (0xFC_D169, "StartGenerator"),
                (0xFC_D7AC, "PollDevice"),
                (0xFD_D8F0, "SendDatagram"),
                (0xFD_E31A, "CancelLookup"),
                (0xFE_026D, "TLBootInit"),
                (0xFE_5932, "RectRgn")
            ]
        };

        foreach ((uint address, string name) in routines)
        {
            debug.Label(target, address).Should().Be(name);
            debug.Resolve(name, target).Should().Be(address);
            debug.Label(target, address & 0xFFFF).Should().BeNull();
        }

        if (version == Apple2gsRomVersion.Rom01)
        {
            Path.GetFileName(debug.Position(target, 0xFF_AA52)?.Chain[0].Path).Should().Be("Examine.asm");
        }

        debug.Label(target, 0xFF_4483).Should().NotBe("RectRgn");

        // No source has bank $00's $C800 while nothing has selected the ROM there.
        debug.Position(target, 0x00_CDAD).Should().BeNull();

        // RAM in bank $00's language card area is someone else's code; bank $FF is always the ROM.
        target.Machine.Bus.Read(0xC080, W65C816BusAccess.Data, out _);
        debug.Position(target, 0x00_FDED).Should().BeNull();
        debug.Position(target, 0xFF_FDED).Should().NotBeNull();
    }

    /// <summary>
    ///  With the user's ROMs, each routine whose comment says it keeps A, X or Y does, called as a program calls it, in
    ///  40 columns and in 80: much of the work is in the rest of the ROM.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Monitor, Apple2gsRomVersion.Rom00)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom01)]
    [DataRow(Monitor, Apple2gsRomVersion.Rom03)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom01)]
    [DataRow(Firmware, Apple2gsRomVersion.Rom03)]
    public void RoutinesKeepTheRegistersTheySay(string module, Apple2gsRomVersion version)
    {
        const ushort Return = 0x0300;
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("startup device");
        AssemblyResult monitor = Assemble(Monitor, version);
        AssemblyResult result = Assemble(module, version);
        SourceMapModule source = new(result, Apple2gsMemoryArea.Rom);
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(
            new DocumentationResolver(source.Documentation),
            module,
            new DebugRegisters(W65C816Isa.Description),
            name => source.TryResolve(name, out long value) ? value : null);

        List<string> broken = [];
        int called = 0;
        foreach (string setUp in (ReadOnlySpan<string>)["InitDisplay", "TurnOn80"])
        {
            Call(setUp, (uint)monitor.Symbols[setUp]);
            foreach ((uint address, DebugContract contract) in contracts.OrderBy(entry => entry.Key))
            {
                string name = source.Label(address) ?? "";
                bool assembled = result.SourceMap.Any(entry => entry.Size > 0 && entry.RunRanges.First.Address == address);
                if (!assembled || contract.Registers.Count == 0) { continue; }

                // Two wait for a paddle's timer to run, and nothing starts it. RunCommand goes to a command's routine.
                if (name is "ReadPaddle::Waiting" or "WaitForPaddle" or "Commands::RunCommand") { continue; }
                if (name is "ReadKey" or "ReadKey::NoCursor" or "ReadKeyFromHook" or "KeyboardIn" or "ReadCharacter" or "WaitForKey")
                {
                    machine.QueueKey((byte)'A');
                }

                called++;
                W65C816Registers after = Call(name, address);
                foreach (string register in contract.Registers)
                {
                    (int expected, int actual) = register switch
                    {
                        "A" => (5, after.Accumulator & 0xFF),
                        "X" => (2, after.X),
                        "Y" => (3, after.Y),
                        _ => (0, 0)
                    };

                    if (actual == expected) { continue; }
                    broken.Add($"{setUp}: {name} ${address:X4} {register} is ${actual:X2}, not ${expected:X2}");
                }
            }
        }

        string.Join('\n', broken).Should().BeEmpty();
        called.Should().BeGreaterThan(80);

        W65C816Registers Call(string name, uint address)
        {
            // The built-in ROM at $C100-$CFFF, which the slot 3 entries select before they go to $C800.
            machine.Bus.Write(0xC007, W65C816BusAccess.Data, 0);

            // A1 to A4: the copies move the byte at $2000 to $2000.
            for (int pointer = 0x3C; pointer < 0x44; pointer += 2)
            {
                machine.Bus.Write((uint)pointer, W65C816BusAccess.Data, 0);
                machine.Bus.Write((uint)pointer + 1, W65C816BusAccess.Data, 0x20);
            }

            machine.Bus.Write(0x01FE, W65C816BusAccess.Data, unchecked((byte)(Return - 1)));
            machine.Bus.Write(0x01FF, W65C816BusAccess.Data, (Return - 1) >> 8);
            machine.Bus.Write(Return, W65C816BusAccess.Data, 0xEA);

            bool pushed = s_pushedEntries.Contains(name);
            if (pushed) { machine.Bus.Write(0x01FD, W65C816BusAccess.Data, 0xB1); }
            while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
            machine.Processor.Registers = new(
                Accumulator: 5,
                X: 2,
                Y: 3,
                StackPointer: (ushort)(pushed ? 0x01FC : 0x01FD),
                DirectPage: 0,
                DataBank: 0,
                ProgramBank: 0,
                (ushort)address,
                Status: 0x30,
                Emulation: true);

            for (int clock = 0; clock < 5_000_000; clock++)
            {
                machine.StepCycle();
                if (machine.Processor.IsInstructionBoundary
                    && machine.Processor.Registers is { ProgramBank: 0, ProgramCounter: Return } registers)
                {
                    return registers;
                }
            }

            broken.Add($"{name} did not return");
            return machine.Processor.Registers;
        }
    }

    private static string SourcePath(string module) => Path.GetFullPath(module switch
    {
        Monitor => SdkModules.Apple2gsMonitorPath(s_inputs),
        Firmware => SdkModules.Apple2gsFirmwarePath(s_inputs),
        Functions => SdkModules.Apple2gsFunctionsPath(s_inputs),
        Serial => SdkModules.Apple2gsSerialPath(s_inputs),
        Disk35 => SdkModules.Apple2gsDisk35Path(s_inputs),
        SmartPort => SdkModules.Apple2gsSmartPortPath(s_inputs),
        SelfTest => SdkModules.Apple2gsSelfTestPath(s_inputs),
        Memory => SdkModules.Apple2gsMemoryPath(s_inputs),
        AppleTalk => SdkModules.Apple2gsAppleTalkPath(s_inputs),
        Sound => SdkModules.Apple2gsSoundPath(s_inputs),
        Toolbox => SdkModules.Apple2gsToolboxPath(s_inputs),
        Adb => SdkModules.Apple2gsAdbPath(s_inputs),
        _ => SdkModules.Apple2gsSlotsPath(s_inputs)
    });

    private static AssemblyResult Assemble(string module, Apple2gsRomVersion version) => module switch
    {
        Monitor => SdkModules.AssembleApple2gsMonitor(SourcePath(module), version),
        Firmware => SdkModules.AssembleApple2gsFirmware(SourcePath(module), version),
        Functions => SdkModules.AssembleApple2gsFunctions(SourcePath(module), version),
        Serial => SdkModules.AssembleApple2gsSerial(SourcePath(module), version),
        Disk35 => SdkModules.AssembleApple2gsDisk35(SourcePath(module), version),
        SmartPort => SdkModules.AssembleApple2gsSmartPort(SourcePath(module), version),
        SelfTest => SdkModules.AssembleApple2gsSelfTest(SourcePath(module), version),
        Memory => SdkModules.AssembleApple2gsMemory(SourcePath(module), version),
        AppleTalk => SdkModules.AssembleApple2gsAppleTalk(SourcePath(module), version),
        Sound => SdkModules.AssembleApple2gsSound(SourcePath(module), version),
        Toolbox => SdkModules.AssembleApple2gsToolbox(SourcePath(module), version),
        Adb => SdkModules.AssembleApple2gsAdb(SourcePath(module), version),
        _ => SdkModules.AssembleApple2gsSlots(SourcePath(module), version)
    };

    // The source's parts of the ROM, by address. The 80-column firmware's one section has zeros from $C400 to $C7FF, and
    // the serial firmware's up to $C0FF.
    private static (int Address, ReadOnlyMemory<byte> Bytes)[] Parts(string module, Apple2gsRomVersion version, AssemblyResult result)
    {
        ReadOnlyMemory<byte> bytes = result.Sections[0].Bytes;
        bool isRom03 = version == Apple2gsRomVersion.Rom03;
        bool isRom00 = version == Apple2gsRomVersion.Rom00;
        return module switch
        {
            Monitor => [(0xFF_0000 + SdkModules.MonitorOrigin, bytes)],
            Firmware => [(0xFF_C300, bytes[..0x100]), (0xFF_C800, bytes[0x500..])],
            Functions => [(isRom03 ? 0xFF_7600 : isRom00 ? 0xFF_86CC : 0xFF_86BB, bytes)],
            Serial when isRom03 => [(0xFF_0000, bytes[..0xF13]), (0xFF_C100, bytes[0xC100..])],
            Serial when isRom00 => [(0xFF_4B00, bytes[..0xE00]), (0xFF_C100, bytes[0x7600..])],
            Serial => [(0xFF_4800, bytes[..0xE00]), (0xFF_C100, bytes[0x7900..])],
            Disk35 => [(isRom03 ? 0xFF_3C00 : isRom00 ? 0xFF_6500 : 0xFF_5600, bytes)],
            SmartPort => [(isRom03 ? 0xFF_5600 : isRom00 ? 0xFF_5900 : 0xFF_6540, bytes)],
            SelfTest => [(isRom03 ? 0xFF_6400 : isRom00 ? 0xFF_7400 : 0xFF_7140, bytes)],
            Memory => [(isRom03 ? 0xFC_0000 : 0xFF_0000, bytes)],
            AppleTalk => [(isRom03 ? 0xFD_D8F0 : 0xFF_1C00, bytes)],
            Sound => [(isRom03 ? 0xFC_CB53 : 0xFF_3E00, bytes)],
            Toolbox => [(0xFE_0000, bytes)],
            Adb => [(isRom03 ? 0xFC_D6B2 : 0xFF_8000, bytes)],
            _ => [(0xFF_C400, bytes)]
        };
    }
}
