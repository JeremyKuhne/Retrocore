// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;
using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The names and parameters of TOS's calls on the Atari ST, and the SDK's names for its system variables.
/// </summary>
[TestClass]
public sealed class StTrapsTests
{
    private const uint Stack = 0x1000;
    private const uint Block = 0x2000;
    private const uint Control = 0x2100;
    private const uint Integers = 0x2200;
    private const uint Addresses = 0x2300;
    private const uint TextAddress = 0x3000;

    /// <summary>
    ///  Each set has a name at the ends of its runs of numbers, which Atari's manuals give, and none between them.
    /// </summary>
    /// <param name="id">The set.</param>
    /// <param name="number">The call's number.</param>
    /// <param name="name">Its name, or null for none.</param>
    [TestMethod]
    [DataRow("gemdos", 0x00, "Pterm0")]
    [DataRow("gemdos", 0x0B, "Cconis")]
    [DataRow("gemdos", 0x0C, null)]
    [DataRow("gemdos", 0x13, "Cauxos")]
    [DataRow("gemdos", 0x1A, "Fsetdta")]
    [DataRow("gemdos", 0x2D, "Tsettime")]
    [DataRow("gemdos", 0x31, "Ptermres")]
    [DataRow("gemdos", 0x36, "Dfree")]
    [DataRow("gemdos", 0x43, "Fattrib")]
    [DataRow("gemdos", 0x44, null)]
    [DataRow("gemdos", 0x4C, "Pterm")]
    [DataRow("gemdos", 0x4F, "Fsnext")]
    [DataRow("gemdos", 0x57, "Fdatime")]
    [DataRow("bios", 0x0B, "Kbshift")]
    [DataRow("bios", 0x0C, null)]
    [DataRow("xbios", 0x0A, "Flopfmt")]
    [DataRow("xbios", 0x0B, null)]
    [DataRow("xbios", 0x17, "Gettime")]
    [DataRow("xbios", 0x23, "Kbrate")]
    [DataRow("xbios", 0x27, "Puntaes")]
    [DataRow("xbios", 0x29, "Floprate")]
    [DataRow("xbios", 0x40, "Blitmode")]
    [DataRow("aes", 15, "appl_trecord")]
    [DataRow("aes", 26, "evnt_dclick")]
    [DataRow("aes", 35, "menu_register")]
    [DataRow("aes", 47, "objc_change")]
    [DataRow("aes", 56, "form_button")]
    [DataRow("aes", 76, "graf_slidebox")]
    [DataRow("aes", 81, "scrp_write")]
    [DataRow("aes", 91, "fsel_exinput")]
    [DataRow("aes", 109, "wind_new")]
    [DataRow("aes", 114, "rsrc_obfix")]
    [DataRow("aes", 125, "shel_envrn")]
    [DataRow("vdi", 4, "v_updwk")]
    [DataRow("vdi", 10, "v_cellarray")]
    [DataRow("vdi", 20, "vsm_color")]
    [DataRow("vdi", 27, "vq_cellarray")]
    [DataRow("vdi", 33, "vsin_mode")]
    [DataRow("vdi", 39, "vst_alignment")]
    [DataRow("vdi", 108, "vsl_ends")]
    [DataRow("vdi", 118, "vex_timv")]
    [DataRow("vdi", 127, "vex_curv")]
    [DataRow("vdi", 131, "vqt_fontinfo")]
    [DataRow("vdi", 0x0A05, "v_eeol")]
    [DataRow("vdi", 0x1305, "v_rmcur")]
    [DataRow("vdi", 0x1705, "v_bit_image")]
    [DataRow("vdi", 0x3C05, "vs_palette")]
    [DataRow("vdi", 0x6005, "vqp_error")]
    [DataRow("vdi", 0x6405, "vm_filename")]
    [DataRow("vdi", 0x0A0B, "v_justified")]
    [DataRow("linea", 0xA007, "BitBlt")]
    [DataRow("linea", 0xA010, null)]
    public void CallsHaveTheirNames(string id, int number, string? name)
    {
        SystemCallSet set = StTraps.Sets.Single(set => set.Id == id);
        set.Name(number).Should().Be(name);
        if (name is not null) { set.Parse(name).Should().Be(number); }
    }

    /// <summary>
    ///  Names are found in any case and without their spaces and underscores, and an input function by either name.
    /// </summary>
    [TestMethod]
    public void NamesAreReadLoosely()
    {
        StTraps.GemDos.Parse("FOPEN").Should().Be(0x3D);
        StTraps.LineA.Parse("showmouse").Should().Be(0xA009);
        StTraps.Vdi.Parse("vsm_choice").Should().Be(StTraps.Vdi.Parse("vrqchoice")).And.Be(0x1E);
        StTraps.Bios.Parse("$1C").Should().Be(0x1C);
        StTraps.Bios.Parse("Fopen").Should().BeNull();
    }

    /// <summary>
    ///  A trap finds its call where its system takes it: from the stack, or through GEM's parameter block; other
    ///  instructions, and <c>TRAP #2</c> with another number in D0, make none.
    /// </summary>
    [TestMethod]
    public void TrapsFindTheirCalls()
    {
        byte[] memory = new byte[0x4000];
        Word(memory, Stack, 0x3D);
        Long(memory, Block, Control);
        Word(memory, Control, 0x0B);
        Word(memory, Control + 10, 2);
        Find(0x4E41).Should().Be(new SystemCall(StTraps.GemDos, 0x3D));
        Find(0x4E4D).Should().Be(new SystemCall(StTraps.Bios, 0x3D));
        Find(0x4E4E).Should().Be(new SystemCall(StTraps.Xbios, 0x3D));
        Find(0x4E42, d0: 0xC8).Should().Be(new SystemCall(StTraps.Aes, 0x0B));
        Find(0x4E42, d0: 0xFFFF_0073).Should().Be(new SystemCall(StTraps.Vdi, 0x020B));
        Find(0x4E42, d0: 0xFFFE).Should().BeNull("it asks whether GDOS is there");
        Find(0xA00A).Should().Be(new SystemCall(StTraps.LineA, 0xA00A));
        Find(0xA010).Should().BeNull();
        Find(0x4E43).Should().BeNull();

        SystemCall? Find(ushort word, uint d0 = 0) => StTraps.Find(word, Stack, d0, Block, Peek(memory));
    }

    /// <summary>
    ///  A listing names the call of a trap by the number that the instruction before it puts on the stack.
    /// </summary>
    /// <param name="code">The code, whose last word is the trap.</param>
    /// <param name="name">The name, or null for none.</param>
    [TestMethod]
    [DataRow("3F3C003D4E41", "Fopen")]
    [DataRow("2F3C00200000" + "4E41", "Super")]
    [DataRow("4E7142674E41", "Pterm0")]
    [DataRow("3F3C00034E4D", "Bconout")]
    [DataRow("3F3C00054E4E", "Setscreen")]
    [DataRow("3F3C7FFF4E41", null)]
    [DataRow("4E714E714E41", null)]
    [DataRow("303C00C84E42", null)]
    [DataRow("3F3C003D4E43", null)]
    public void ListingsNameTheirCalls(string code, string? name)
    {
        byte[] bytes = Convert.FromHexString(code);
        byte[] memory = new byte[0x4000];
        bytes.CopyTo(memory, 0x100);
        StTraps.NameAt((uint)(0x100 + bytes.Length - 2), Peek(memory)).Should().Be(name);
        memory.AsSpan(0, 2).Clear();
        StTraps.NameAt(0, Peek(memory)).Should().BeNull();
    }

    /// <summary>
    ///  The calls that take their parameters from the stack are described with them.
    /// </summary>
    /// <param name="id">The set.</param>
    /// <param name="number">The call's number.</param>
    /// <param name="parameters">The words above it on the stack, where <c>T</c> is the address of a text.</param>
    /// <param name="description">The description.</param>
    [TestMethod]
    [DataRow("gemdos", 0x02, "0041", "Cconout $41")]
    [DataRow("gemdos", 0x09, "T", "Cconws \"A:\\ONE.PRG\"")]
    [DataRow("gemdos", 0x0E, "0002", "Dsetdrv drive C")]
    [DataRow("gemdos", 0x19, "", "Dgetdrv")]
    [DataRow("gemdos", 0x36, "0000 4000 0000", "Dfree the current drive")]
    [DataRow("gemdos", 0x3C, "T 0001", "Fcreate \"A:\\ONE.PRG\", attributes $01")]
    [DataRow("gemdos", 0x3D, "T 0002", "Fopen \"A:\\ONE.PRG\", mode 2")]
    [DataRow("gemdos", 0x3F, "0006 0000 0200 0000 4000", "Fread handle 6, 512 bytes")]
    [DataRow("gemdos", 0x42, "FFFF FFF0 0006 0002", "Fseek handle 6, -16, mode 2")]
    [DataRow("gemdos", 0x43, "T 0000 0000", "Fattrib \"A:\\ONE.PRG\"")]
    [DataRow("gemdos", 0x46, "0001 0006", "Fforce handle 1 to 6")]
    [DataRow("gemdos", 0x47, "0000 4000 0001", "Dgetpath drive A")]
    [DataRow("gemdos", 0x48, "FFFF FFFF", "Malloc the most there is")]
    [DataRow("gemdos", 0x4A, "0000 0001 0000 0000 8000", "Mshrink $010000 to 32768 bytes")]
    [DataRow("gemdos", 0x4B, "0000 T 0000 0000 0000 0000", "Pexec mode 0, \"A:\\ONE.PRG\"")]
    [DataRow("gemdos", 0x4B, "0004 0000 0000 0001 0000 0000 0000", "Pexec mode 4")]
    [DataRow("gemdos", 0x56, "0000 T T", "Frename \"A:\\ONE.PRG\" to \"A:\\ONE.PRG\"")]
    [DataRow("gemdos", 0x99, "", "$99")]
    [DataRow("bios", 0x03, "0002 0041", "Bconout device 2, $41")]
    [DataRow("bios", 0x04, "0003 0001 0000 0002 000B 0000", "Rwabs write 2 from sector 11, drive A")]
    [DataRow("bios", 0x04, "0008 0001 0000 0002 FFFF 0002 0001 0000", "Rwabs read 2 from sector 65536, unit 0")]
    [DataRow("bios", 0x05, "0101 FFFF FFFF", "Setexc $101")]
    [DataRow("bios", 0x05, "0101 0001 2340", "Setexc $101 to $012340")]
    [DataRow("xbios", 0x05, "FFFF FFFF 0007 8000 FFFF", "Setscreen shown at $078000")]
    [DataRow("xbios", 0x05, "FFFF FFFF FFFF FFFF FFFF", "Setscreen")]
    [DataRow("xbios", 0x07, "0001 0777", "Setcolor 1 to $777")]
    [DataRow("xbios", 0x07, "0001 FFFF", "Setcolor 1")]
    [DataRow("xbios", 0x08, "0001 0000 0000 0000 0001 0003 004F 0001 0009",
        "Floprd drive B, track 79, side 1, sector 3, 9 of them")]
    [DataRow("xbios", 0x1C, "003F 0087", "Giaccess $3F to register 7")]
    [DataRow("xbios", 0x1C, "0000 000E", "Giaccess read register 14")]
    [DataRow("xbios", 0x1F, "0001 0008 0001 0001 0000", "Xbtimer timer B")]
    public void StackCallsAreDescribed(string id, int number, string parameters, string description)
    {
        byte[] memory = new byte[0x4000];
        Encoding.ASCII.GetBytes("A:\\ONE.PRG\0").CopyTo(memory.AsSpan((int)TextAddress));
        uint at = Stack + 2;
        foreach (string word in parameters.Replace("T", "0000 3000", StringComparison.Ordinal)
            .Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            Word(memory, at, Convert.ToUInt16(word, 16));
            at += 2;
        }

        SystemCall call = new(StTraps.Sets.Single(set => set.Id == id), number);
        StTraps.Describe(call, Stack, d1: 0, Peek(memory)).Should().Be(description);
    }

    /// <summary>
    ///  GEM's calls are described with what their arrays hold, a long text cut short.
    /// </summary>
    [TestMethod]
    public void GemCallsAreDescribed()
    {
        byte[] memory = new byte[0x4000];
        Long(memory, Block, Control);
        Long(memory, Block + 4, Integers);
        Long(memory, Block + 8, Integers);
        Long(memory, Block + 16, Addresses);
        Long(memory, Addresses, TextAddress);
        Encoding.ASCII.GetBytes(new string('x', 70)).CopyTo(memory.AsSpan((int)TextAddress));
        Word(memory, Integers, 'O');
        Word(memory, Integers + 2, 'K');
        Word(memory, Control + 2, 5);
        Word(memory, Control + 6, 2);
        Describe(StTraps.Aes, 52).Should().Be($"form_alert \"{new string('x', 64)}...\"");
        Describe(StTraps.Aes, 105).Should().Be($"wind_set window {(int)'O'}, field {(int)'K'}");
        Describe(StTraps.Aes, 10).Should().Be("appl_init");
        Describe(StTraps.Vdi, 8).Should().Be("v_gtext \"OK\"");
        Describe(StTraps.Vdi, 6).Should().Be("v_pline 5 points");
        Describe(StTraps.LineA, 0xA009).Should().Be("Show Mouse");

        string Describe(SystemCallSet set, int number) =>
            StTraps.Describe(new SystemCall(set, number), Stack, Block, Peek(memory));
    }

    /// <summary>
    ///  Each of the SDK's names of a system variable has an address of its own in low memory, and a description.
    /// </summary>
    [TestMethod]
    public void SystemVariablesAreDocumented()
    {
        string source = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "AtariST", "SystemVariables.asm");
        AssemblyResult result = StDebugTarget.AssembleVariables(source);
        result.Success.Should().BeTrue();
        AssemblySymbol[] symbols = [.. result.SymbolDefinitions];
        symbols.Should().HaveCount(73);
        symbols.Select(symbol => symbol.Value).Should().OnlyHaveUniqueItems().And.BeInAscendingOrder();
        symbols.Should().OnlyContain(symbol => symbol.IsConstant && symbol.Value >= 0x380 && symbol.Value < 0x5B4);
        SourceMapModule module = new(result, area: null, equates: M68000Isa.Description);
        module.AddressConstants.Should().HaveCount(symbols.Length);
        symbols.Where(symbol => string.IsNullOrEmpty(module.Documentation.Find(symbol.Name)?.Summary))
            .Should().BeEmpty();

        module.TryResolve("_hz_200", out long value).Should().BeTrue();
        value.Should().Be(0x4BA);
    }

    private static void Word(byte[] memory, uint address, int value) =>
        BinaryPrimitives.WriteUInt16BigEndian(memory.AsSpan((int)address), (ushort)value);

    private static void Long(byte[] memory, uint address, uint value) =>
        BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan((int)address), value);

    private static Func<uint, byte> Peek(byte[] memory) => address => memory[address];
}
