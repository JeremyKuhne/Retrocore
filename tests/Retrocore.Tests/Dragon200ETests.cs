// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Coco;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  What the Dragon 200-E has that the Dragon 200 has not: characters from its own ROM, and a Spanish keyboard.
/// </summary>
/// <remarks>
///  <para>
///   They run on MAME's <c>dragon200e</c> dumps, or the SDK's build of the same bytes.
///  </para>
/// </remarks>
[TestClass]
public class Dragon200ETests
{
    private const ushort Screen = 0x0400;
    private const ushort CaseFlag = 0x0149;
    private const ushort VideoPort = 0xFF22;
    private const byte InternalExternal = 0x10;
    private const uint Green = 0xFF00D230;
    private const uint DarkGreen = 0xFF007C00;
    private const uint Black = 0xFF000000;

    private static CocoMachine Booted()
    {
        CocoMachine machine = new(new() { Model = CocoModel.Dragon200E }, CocoTestRoms.Dragon(CocoModel.Dragon200E));
        Seconds(machine, 2);
        return machine;
    }

    private static void Seconds(CocoMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * machine.Configuration.Board.ClockHertz));

    private static void Type(CocoMachine machine, string text)
    {
        foreach (char character in text) { ((IKeyboard)machine).Type(character).Should().BeTrue(); }
        while (machine.Bus.Keyboard.IsTyping) { Seconds(machine, 0.05); }
        Seconds(machine, 0.5);
    }

    private static CocoVideo Video(CocoMachine machine) => (CocoVideo)machine.Bus.VideoOutput;

    /// <summary>
    ///  The screen shows each code as the ROM's set for it, dark where a bit is 1, with GM0 picking the set.
    ///  Semigraphics are four blocks with either.
    /// </summary>
    /// <param name="second">Whether GM0 is set.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CharactersComeFromTheRom(bool second)
    {
        byte[] rom = CocoTestRoms.Dragon(CocoModel.Dragon200E).CharacterRom.ToArray();
        CocoMachine machine = Booted();
        machine.Bus.Write(VideoPort, second ? InternalExternal : (byte)0);
        for (int code = 0; code < 0x100; code++) { machine.Bus.Write((ushort)(Screen + code), (byte)code); }
        CocoVideo video = Video(machine);
        uint[] pixels = new uint[video.Width * video.Height];
        video.Render(MemoryMarshal.AsBytes(pixels.AsSpan()), scanned: false);
        for (int code = 0; code < 0x80; code++)
        {
            for (int row = 0; row < 12; row++)
            {
                byte dots = rom[(row << 8) | (second ? 0x80 : 0) | code];
                for (int dot = 0; dot < 8; dot++)
                {
                    bool ink = (dots & (0x80 >> dot)) != 0;
                    At(code, row, dot).Should().Be(ink ? DarkGreen : Green);
                    video.IsLit((byte)code, row, dot, flashed: false).Should().Be(ink);
                }
            }
        }

        // Yellow, a block at the bottom right.
        At(0x91, 11, 7).Should().Be(0xFF00E5C1);
        At(0x91, 5, 7).Should().Be(Black, "the blocks are six rows high");
        video.IsLit(0x91, 6, 7, flashed: false).Should().BeTrue();
        video.IsLit(0x91, 5, 7, flashed: false).Should().BeFalse();

        // The borders are 24 lines and 32 dots.
        uint At(int code, int row, int dot) =>
            pixels[((24 + (code / 32 * 12) + row) * video.Width) + 32 + (code % 32 * 8) + dot];
    }

    /// <summary>
    ///  The codes read back as the characters each set shows.
    /// </summary>
    [TestMethod]
    public void CodesNameTheirCharacters()
    {
        CocoMachine machine = Booted();
        ICharacterSet characters = Video(machine);
        machine.Bus.Write(VideoPort, 0);
        Row(0x00).Should().Be("`abcdefghijklmnopqrstuvwxyzüñç~Ü");
        Row(0x20).Should().Be("[]ßπαäëö©ïã\\◊◊âêîôû§°µáéíóúàèìòù");
        Row(0x40).Should().Be("@ABCDEFGHIJKLMNOPQRSTUVWXYZ¡Ñ¿^_");
        Row(0x60).Should().Be(" !\"#$%&'()*+,-./0123456789:;<=>?");
        characters.Character(0x80).Should().Be('\0');
        machine.Bus.Write(VideoPort, InternalExternal);
        Row(0x00).Should().Be("@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_");

        string Row(int first) => new([.. Enumerable.Range(first, 32).Select(code => characters.Character((byte)code))]);
    }

    /// <summary>
    ///  Its BASIC signs on, reads every character this keyboard types, in capitals and then in lowercase, and shows them.
    ///  In the 64K mode an accent leaves the keyboard dead to all but vowels, a fault of the ROM's, so none is typed.
    /// </summary>
    /// <param name="ram">Whether it runs the 64K mode's BASIC.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TypesSpanish(bool ram)
    {
        CocoMachine machine = Booted();
        machine.Bus.TextRows()[0].Trim().Should().Be("BASIC V1.4");
        if (ram)
        {
            Type(machine, "EXEC 48000\r");
            Seconds(machine, 2);
            machine.Bus.Sam.MapType1.Should().BeTrue();
        }

        string apostrophe = ram ? "" : "'";
        Type(machine, $"!aZñÑçü¡¿^_@;+:*{apostrophe}\r");
        Line().Should().Be($"!AZÑÑçü¡¿^_@;+:*{apostrophe}");

        // An accent takes no vowel in capitals, so the letters go without, and the keys after them still count.
        Type(machine, "!áéíóú.\r");
        Line().Should().Be("!AEIOU.");

        // SHIFT with ENTER, for lowercase.
        machine.Bus.Peek(CaseFlag).Should().Be(0xFF);
        Type(machine, "\u0012");
        machine.Bus.Peek(CaseFlag).Should().Be(0);
        string accented = ram ? "" : "áéíóú'";
        Type(machine, $"!aZñÑçü¡¿{accented}\r");
        Line().Should().Be($"!aZñÑçü¡¿{accented}");
        Type(machine, "!\"#$%&()0123456789<=>,-./?\r");
        Line().Should().Be("!\"#$%&()0123456789<=>,-./?");

        // The last line that starts as typed, above the reply to it.
        string Line() => machine.Bus.TextRows()
            .Select(row => row.TrimEnd())
            .Last(row => row.StartsWith('!'));
    }

    /// <summary>
    ///  Pasted text keeps the letters the keyboard has, and leaves out the others.
    /// </summary>
    [TestMethod]
    public void PastesItsLetters()
    {
        TypedText.Codes("año à", out int skipped, letters: CocoKeyboard.SpanishLetters).Should().Equal('a', 'ñ', 'o', ' ');
        skipped.Should().Be(1);
        TypedText.Codes("año", out skipped).Should().Equal('a', 'o');
        skipped.Should().Be(1);

        CocoMachine machine = new(new() { Model = CocoModel.Dragon64 }, CocoTestRoms.Dragon(CocoModel.Dragon64));
        IKeyboard dragon = machine;
        dragon.MaximumCode.Should().Be(0xFF);
        dragon.Type('ñ').Should().BeFalse();
        IKeyboard spanish = Booted();
        spanish.Type('à').Should().BeFalse();
        spanish.Type('Ç').Should().BeFalse("it has ç alone");
    }
}
