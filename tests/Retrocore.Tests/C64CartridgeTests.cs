// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Xml.Linq;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The 64's cartridges: VICE's <c>.crt</c> files and MAME's chips, ROML and ROMH by EXROM and GAME, and the
///  bank-switching types.
/// </summary>
/// <remarks>
///  <para>
///   The tests that start cartridges need MAME's <c>c64</c> set and its <c>c64_cart</c> list, with the list's
///   <c>c64_cart.xml</c> from MAME 0.202 in <c>c64-media\hash</c>, which names each cartridge's board, EXROM and GAME;
///   they are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class C64CartridgeTests
{
    /// <summary>
    ///  Each kind of cartridge goes through VICE's <c>.crt</c> and back with the same type, lines and banks: an 8K, a
    ///  16K and an Ultimax cartridge, a 256K Ocean cartridge, whose second chip loads at <c>$A000</c> as banks 16-31, and
    ///  a 512K Magic Desk one.
    /// </summary>
    [TestMethod]
    public void CrtRoundTrips()
    {
        C64Cartridge[] cartridges =
        [
            new(C64CartridgeType.Normal, exrom: false, game: true, [Bank(1)], [], "EIGHT"),
            new(C64CartridgeType.Normal, exrom: false, game: false, [Bank(1)], [Bank(2)], "SIXTEEN"),
            new(C64CartridgeType.Normal, exrom: true, game: false, [], [Bank(3)], "ULTIMAX"),
            new(C64CartridgeType.Ocean, exrom: false, game: false, Banks(16, 0), Banks(16, 16), "OCEAN"),
            new(C64CartridgeType.MagicDesk, exrom: false, game: true, Banks(64, 0), [], "MAGIC DESK"),
            new(C64CartridgeType.FunPlay, exrom: false, game: false, Banks(16, 0), [], "FUN PLAY"),
            new(C64CartridgeType.System3, exrom: false, game: true, Banks(64, 0), [], "SYSTEM 3"),
            new(C64CartridgeType.Dinamic, exrom: false, game: true, Banks(16, 0), [], "DINAMIC"),
        ];

        foreach (C64Cartridge cartridge in cartridges)
        {
            C64Cartridge read = C64Cartridge.Load(cartridge.ToCrt());
            read.Type.Should().Be(cartridge.Type);
            read.Name.Should().Be(cartridge.Name);
            read.Lines.Should().Be(cartridge.Lines, cartridge.Name);
            for (int bank = 0; bank < 64; bank++)
            {
                Select(cartridge, bank);
                Select(read, bank);
                read.ReadRomL(0x8123).Should().Be(cartridge.ReadRomL(0x8123), $"{cartridge.Name} bank {bank}'s ROML");
                read.ReadRomH(0xA123).Should().Be(cartridge.ReadRomH(0xA123), $"{cartridge.Name} bank {bank}'s ROMH");
            }
        }

        // The 256K Ocean cartridge's banks are one run: bank 18 is its second chip's third bank, at $8000 and $A000.
        C64Cartridge ocean = C64Cartridge.Load(cartridges[3].ToCrt());
        ocean.WriteIo1(0xDE00, 0x80 | 18);
        ocean.ReadRomL(0x8000).Should().Be(18);
        ocean.ReadRomH(0xA000).Should().Be(18);

        static void Select(C64Cartridge cartridge, int bank)
        {
            switch (cartridge.Type)
            {
                case C64CartridgeType.Dinamic:
                    cartridge.ReadIo1(0xDE00 + (bank & 0x0F), sideEffects: true);
                    break;
                case C64CartridgeType.System3:
                    cartridge.WriteIo1(0xDE00 + bank, 0);
                    break;
                case C64CartridgeType.FunPlay:
                    cartridge.WriteIo1(0xDE00, (byte)(((bank & 7) << 3) | ((bank >> 3) & 1)));
                    break;
                default:
                    cartridge.WriteIo1(0xDE00, (byte)(bank & 0x3F));
                    break;
            }
        }
    }

    /// <summary>
    ///  A <c>.crt</c> file that is not one is refused: a hardware type the 64 does not run, a header too short, a
    ///  packet that is not a CHIP or runs past the file, RAM, and a chip where no cartridge ROM goes; and a raw image
    ///  that is no cartridge's size.
    /// </summary>
    [TestMethod]
    public void CrtRefusesWhatIsNotACartridge()
    {
        byte[] good = new C64Cartridge(C64CartridgeType.Normal, exrom: false, game: true, [Bank(1)], []).ToCrt();
        Refused(good[..0x30], "header");
        Refused(With(good, 0x17, 1), "type 1");
        Refused(With(good, 0x40, (byte)'X'), "no CHIP");
        Refused(good[..^1], "past");
        Refused(With(good, 0x49, 1), "RAM");
        Refused(With(good, 0x4C, 0x90), "$9000");
        FluentActions.Invoking(() => C64Cartridge.Load(new byte[0x3000], "odd.bin"))
            .Should().Throw<InvalidDataException>();

        static byte[] With(byte[] bytes, int offset, byte value)
        {
            byte[] copy = [.. bytes];
            copy[offset] = value;
            return copy;
        }

        static void Refused(byte[] crt, string why)
        {
            FluentActions.Invoking(() => C64Cartridge.Load(crt))
                .Should().Throw<InvalidDataException>()
                .Which.Message.Should().Contain(why);
        }
    }

    /// <summary>
    ///  The bus maps the cartridge as the PLA does: an 8K cartridge's ROML at <c>$8000</c>, a 16K one's ROMH at
    ///  <c>$A000</c> in BASIC's place, an Ultimax one's ROMH at <c>$E000</c> for the processor and at <c>$3000</c> of each
    ///  of the VIC-II's banks; and each type switches its banks through I/O 1 as it should, Magic Desk's bit 7 and Fun
    ///  Play's <c>$86</c> taking the cartridge out of the map, until a reset brings bank 0 back.
    /// </summary>
    [TestMethod]
    public void BusMapsAndSwitchesTheCartridge()
    {
        C64Bus bus = Bus(new(C64CartridgeType.Normal, exrom: false, game: true, [Bank(0x11)], []));
        bus.Peek(0x8000).Should().Be(0x11);
        bus.Area(0x8000).Should().Be(C64MemoryArea.Cartridge);
        bus.Area(0xA000).Should().Be(C64MemoryArea.Basic);

        bus = Bus(new(C64CartridgeType.Normal, exrom: false, game: false, [Bank(0x11)], [Bank(0x22)]));
        bus.Peek(0xA000).Should().Be(0x22);

        bus = Bus(new(C64CartridgeType.Normal, exrom: true, game: false, [], [Bank(0x33)]));
        bus.Peek(0xFFFC).Should().Be(0x33);
        ((IVicIIMemory)bus).Fetch(0x3000).Should().Be(0x33, "the VIC-II sees ROMH's last 4K at $3000");

        bus = Bus(new(C64CartridgeType.Ocean, exrom: false, game: true, Banks(32, 0), []));
        bus.Write(0xDE00, 0x80 | 21);
        bus.Peek(0x8000).Should().Be(21);

        bus = Bus(new(C64CartridgeType.MagicDesk, exrom: false, game: true, Banks(16, 0), []));
        bus.Write(0xDE00, 5);
        bus.Peek(0x8000).Should().Be(5);
        bus.Write(0xDE00, 0x80);
        bus.Area(0x8000).Should().Be(C64MemoryArea.Ram, "bit 7 lets EXROM go high");
        bus.Write(0xDE00, 3);
        bus.Peek(0x8000).Should().Be(3, "a bank without bit 7 brings the cartridge back");

        bus = Bus(new(C64CartridgeType.FunPlay, exrom: false, game: false, Banks(16, 0), []));
        bus.Write(0xDE00, (byte)((5 << 3) | 1));
        bus.Peek(0x8000).Should().Be(13, "bits 3-5 are the bank's low bits and bit 0 its fourth");
        bus.Write(0xDE00, 0x86);
        bus.Area(0x8000).Should().Be(C64MemoryArea.Ram, "$86 switches the cartridge off");

        bus = Bus(new(C64CartridgeType.System3, exrom: false, game: true, Banks(64, 0), []));
        bus.Write(0xDE00 + 42, 0);
        bus.Peek(0x8000).Should().Be(42);

        bus = Bus(new(C64CartridgeType.Dinamic, exrom: false, game: true, Banks(16, 0), []));
        bus.Peek(0xDE07);
        bus.Peek(0x8000).Should().Be(0, "a debugger's peek switches no bank");
        bus.Read(0xDE07);
        bus.Peek(0x8000).Should().Be(7);
        bus.ResetDevices();
        bus.Peek(0x8000).Should().Be(0, "a reset shows bank 0");

        static C64Bus Bus(C64Cartridge cartridge) =>
            new(new C64Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]), VicIIModel.Mos6567R8,
                SidModel.Mos6581, cartridge: cartridge);
    }

    /// <summary>
    ///  A sample of each type from MAME's <c>c64_cart</c> list, written as a <c>.crt</c> and read back, starts on the
    ///  64 and shows its screen.
    /// </summary>
    /// <param name="software">The list's name for the cartridge.</param>
    /// <param name="text">Text the cartridge's screen shows.</param>
    [TestMethod]
    [DataRow("deadtest", "DEAD TEST")]
    [DataRow("pthelp", "PRINT TECHNIK-HELP")]
    [DataRow("blokcopy", "COSINE")]
    [DataRow("magicdsk", "MAGIC DESK I")]
    [DataRow("megafun", "M E N U")]
    [DataRow("chasehq2", "CONTROL  OPTIONS")]
    [DataRow("funplay", "F A S T   F O O D")]
    [DataRow("c64gs", "FIENDISH FREDDY")]
    [DataRow("afterwar", "AFTER THE WAR")]
    public void MameCartridgeStarts(string software, string text)
    {
        C64Cartridge cartridge = C64Cartridge.Load(FromList(software).ToCrt(), software);
        C64MachineTests.Machine();
        C64Machine machine = new(C64Roms.LoadFromDirectory(C64MachineTests.RomDirectory, 3), cartridge: cartridge);
        for (int tenth = 0; tenth < 300 && !Screen(machine).Contains(text, StringComparison.Ordinal); tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }

        Screen(machine).Should().Contain(text);
    }

    private static string Screen(C64Machine machine) => string.Join('\n', machine.ReadTextScreen());

    // An 8K bank filled with one value.
    private static byte[] Bank(int value) => Enumerable.Repeat((byte)value, 0x2000).ToArray();

    // Banks numbered from a first value, each filled with its number.
    private static byte[]?[] Banks(int count, int first) => [.. Enumerable.Range(first, count).Select(Bank)];

    /// <summary>
    ///  Builds a cartridge from MAME's <c>c64_cart</c> list: its chips by data area and offset, its board from the
    ///  hash file's <c>slot</c> feature and its lines from <c>exrom</c> and <c>game</c>.
    /// </summary>
    /// <param name="software">The list's name for the cartridge.</param>
    /// <returns>The cartridge.</returns>
    internal static C64Cartridge FromList(string software)
    {
        string media = Path.Join(ExternalTestData.Root, "c64-media");
        string xml = Path.Join(media, "hash", "c64_cart.xml");
        string zip = Path.Join(media, "extract", "c64_cart", "c64_cart", software + ".zip");
        if (!File.Exists(xml) || !File.Exists(zip))
        {
            Assert.Inconclusive("MAME's c64_cart list or its c64_cart.xml is missing; see c64-media's README.");
        }

        XElement list = XDocument.Load(xml).Root ?? throw new InvalidDataException("c64_cart.xml is empty.");
        XElement entry = list.Elements("software").Single(e => Text(e, "name") == software);
        Dictionary<string, string> features = [];
        foreach (XElement feature in entry.Descendants("feature"))
        {
            features[Text(feature, "name")] = Text(feature, "value");
        }

        C64CartridgeType type = features.GetValueOrDefault("slot") switch
        {
            null => C64CartridgeType.Normal,
            "ocean" => C64CartridgeType.Ocean,
            "magic_desk" => C64CartridgeType.MagicDesk,
            "fun_play" => C64CartridgeType.FunPlay,
            "system3" => C64CartridgeType.System3,
            "dinamic" => C64CartridgeType.Dinamic,
            string other => throw new InvalidOperationException($"{software} is a {other} board.")
        };

        using ZipArchive archive = ZipFile.OpenRead(zip);
        byte[]? Area(string name)
        {
            XElement? area = entry.Descendants("dataarea").FirstOrDefault(a => (string?)a.Attribute("name") == name);
            if (area is null)
            {
                return null;
            }

            byte[] image = new byte[Number(Text(area, "size"))];
            foreach (XElement rom in area.Elements("rom"))
            {
                string file = Text(rom, "name");
                ZipArchiveEntry? chip = archive.Entries.FirstOrDefault(e => e.FullName.EndsWith(file, StringComparison.Ordinal));
                if (chip is null)
                {
                    Assert.Inconclusive($"{file} is missing from {software}.zip.");
                }

                using Stream stream = chip.Open();
                using MemoryStream bytes = new();
                stream.CopyTo(bytes);
                bytes.ToArray().CopyTo(image, Number((string?)rom.Attribute("offset") ?? "0"));
            }

            return image;
        }

        return C64Cartridge.FromImages(
            type,
            exrom: features.GetValueOrDefault("exrom") != "0",
            game: features.GetValueOrDefault("game") != "0",
            Area("roml"),
            Area("romh"),
            software);

        static string Text(XElement element, string attribute) => (string?)element.Attribute(attribute) ?? "";

        static int Number(string text) => text.StartsWith("0x", StringComparison.OrdinalIgnoreCase)
            ? Convert.ToInt32(text[2..], 16)
            : int.Parse(text, System.Globalization.CultureInfo.InvariantCulture);
    }
}
