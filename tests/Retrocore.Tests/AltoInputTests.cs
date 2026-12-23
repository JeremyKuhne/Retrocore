// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoKeyboard"/>, <see cref="AltoMouse"/> and <see cref="AltoMouseProm"/> against the <i>Alto Hardware
///  Manual</i>'s sections 5.1-5.4, the memory address module's schematic and its dump, and ROM0's memory refresh task.
/// </summary>
[TestClass]
public class AltoInputTests
{
    private const string MouseSha256 = "3565762e34251125b14df1bdd871858d504cc80e42c6c8559c7c14276d2dce9c";

    // MOUSEX and MOUSEY (appendix B).
    private const int MouseX = 0x114;
    private const int MouseY = 0x115;

    /// <summary>
    ///  The built mouse PROM is the dump, bit for bit.
    /// </summary>
    [TestMethod]
    public void MousePromMatchesTheDumpsHash()
    {
        Convert.ToHexStringLower(SHA256.HashData(AltoMouseProm.Build())).Should().Be(MouseSha256);
    }

    /// <summary>
    ///  The built mouse PROM is the dumped file.
    /// </summary>
    [TestMethod]
    public void MousePromMatchesTheDump()
    {
        string directory = AltoPromsTests.RomDirectory();
        AltoMouseProm.Build().Should().Equal(File.ReadAllBytes(Path.Join(directory, AltoMouseProm.File)));
    }

    /// <summary>
    ///  The PROM gives ROM0's codes for a step of each axis, and 0 for no step or two.
    /// </summary>
    [TestMethod]
    public void MousePromGivesTheStepCodes()
    {
        byte[] prom = AltoMouseProm.Build();

        // MX's step, MY's step: ROM0's MrtMouse1-8.
        int[,] codes = { { 4, 1, 7 }, { 3, 0, 6 }, { 5, 2, 8 } };
        for (int start = 0; start < 4; start++)
        {
            for (int mx = -2; mx <= 2; mx++)
            {
                for (int my = -2; my <= 2; my++)
                {
                    int previous = (AltoMouseProm.Lines(start) << 2) | AltoMouseProm.Lines(start);
                    int sample = (AltoMouseProm.Lines(start + mx) << 2) | AltoMouseProm.Lines(start + my);
                    int code = AltoMouseProm.BusCode(prom[AltoMouseProm.Address(previous, sample)]);
                    int expected = codes[Single(mx) + 1, Single(my) + 1];
                    code.Should().Be(expected, $"MX {mx}, MY {my} from phase {start}");
                }
            }
        }

        // A jump of two steps can't be told forward from back.
        static int Single(int step) => Math.Abs(step) == 2 ? 0 : step;
    }

    /// <summary>
    ///  Keys held for a boot from the disk are down until the microcode has read them, and give the sector's address.
    /// </summary>
    [TestMethod]
    public void BootKeysGiveTheDisksAddress()
    {
        DiabloPack pack = new(DiabloModel.Model31);
        AltoMachine alto = new() { BootKeys = [AltoKey.D, AltoKey.U] };
        alto.Disk.Drives[0].Insert(pack, "blank", DiabloPackCodec.Name);
        alto.Boot();
        alto.Keyboard.IsDown(AltoKey.D).Should().BeTrue();
        alto.Keyboard.IsDown(AltoKey.U).Should().BeTrue();
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles + 2_000);
        Enumerable.Range(0, AltoKeyboard.Words).Select(alto.Keyboard.Read).Should().AllBeEquivalentTo((ushort)0xFFFF);

        // D is bit 5 of the word and U bit 6: cylinder 192 (bits 4-12) of the disk address.
        AltoDisplayTests.RunFor(alto, 3_000_000);
        alto.Disk.Drives[0].Cylinder.Should().Be(192);
    }

    /// <summary>
    ///  Keys held for a boot from the Ethernet stay down until the loader that comes reads KBDAD's second word.
    /// </summary>
    [TestMethod]
    public void BootKeysWaitForTheEthernetsLoader()
    {
        AltoMachine alto = new(hostAddress: 34) { BootKeys = [AltoKey.Backspace, AltoKey.Quote] };
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 5_000_000);
        alto.Keyboard.IsDown(AltoKey.Backspace).Should().BeTrue();

        // The debugger's look at the word isn't the loader's.
        alto.Peek((AltoKeyboard.Address + 1) * 2).Should().Be(0xFF);
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles * 2);
        alto.Keyboard.IsDown(AltoKey.Quote).Should().BeTrue();

        alto.ReadMemory(AltoTasks.Emulator, AltoKeyboard.Address + 1, extended: false).Should().Be(0xFFF7);
        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles - 10);
        alto.Keyboard.IsDown(AltoKey.Quote).Should().BeTrue();
        AltoDisplayTests.RunFor(alto, 20);
        alto.Keyboard.IsDown(AltoKey.Quote).Should().BeFalse();
        alto.Keyboard.IsDown(AltoKey.Backspace).Should().BeFalse();
    }

    /// <summary>
    ///  Keys read as 0 in their bit of KBDAD's words, and the rest as 1, through the memory and an emulator program.
    /// </summary>
    [TestMethod]
    public void KeysReadInKbdad()
    {
        AltoMachine alto = AltoDisplayTests.StartIdle();
        alto.Keyboard.Press(AltoKey.Five);
        alto.Keyboard.Press(AltoKey.Return);
        alto.Keyboard.Press(AltoKey.Backspace);

        Kbdad(alto, 0).Should().Be(0x7FFE, "5 is word 0 bit 0, BS bit 15");
        Kbdad(alto, 1).Should().Be(0xFFFF);
        Kbdad(alto, 2).Should().Be(0xFFF7, "RETURN is word 2 bit 12");
        Kbdad(alto, 3).Should().Be(0xFFFF);
        alto.Keyboard.IsDown(AltoKey.Return).Should().BeTrue();

        alto.Keyboard.Release(AltoKey.Five);
        Kbdad(alto, 0).Should().Be(0xFFFE);
        alto.Keyboard.ReleaseAll();
        Kbdad(alto, 0).Should().Be(0xFFFF);

        // An emulator program reads KBDAD+3 with SPACE down: LDA 0 @pointer; STA 0 result.
        alto.Keyboard.Press(AltoKey.Space);
        const string Source = """
            .LOC 1000
            start:  LDA 0 @pointer
                    STA 0 result
            halt:   JMP halt
            pointer: 177037
            result: 0
            """;

        AltoEmulatorAssembly assembly = AltoEmulatorAssembler.Assemble(Source, "keys.asm");
        assembly.Succeeded.Should().BeTrue(string.Join("\n", assembly.Diagnostics));
        Span<ushort> memory = alto.Memory.Bank(0);
        for (int address = 0x200; address < 0x210; address++)
        {
            memory[address] = assembly.Words[address];
        }

        alto.Engine.R[6] = (ushort)assembly.Labels["start"];
        AltoDisplayTests.RunFor(alto, 2000);
        memory[assembly.Labels["result"]].Should().Be(0xFFBF, "SPACE is word 3 bit 9");
    }

    /// <summary>
    ///  UTILIN gives the keyset's keys in bits 8-12 and the buttons in 13-15, 0 while down, the memory switch's bit 6
    ///  as 0, the rest 1, at all four addresses; UTILOUT keeps what is stored.
    /// </summary>
    [TestMethod]
    public void ButtonsAndKeysetReadInUtilin()
    {
        AltoMachine alto = new();
        Utilin(alto, 0).Should().Be(0xFDFF);

        alto.Mouse.SetButtons(AltoMouseButtons.Red | AltoMouseButtons.Yellow, down: true);
        alto.Mouse.SetKeyset(0, down: true);
        alto.Mouse.SetKeyset(4, down: true);
        for (int address = 0; address < 4; address++)
        {
            Utilin(alto, address).Should().Be(0xFD72, "keys 0 and 4 are bits 8 and 12, red and yellow 13 and 15");
        }

        alto.Mouse.Buttons.Should().Be(AltoMouseButtons.Red | AltoMouseButtons.Yellow);
        alto.Mouse.IsKeysetDown(4).Should().BeTrue();
        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
        alto.Mouse.SetKeyset(0, down: false);
        Utilin(alto, 0).Should().Be(0xFDF6);

        alto.Memory.Write(0, AltoMouse.UtilityOutAddress, extended: false, 0x1234);
        alto.Mouse.UtilityOut.Should().Be(0x1234);
    }

    /// <summary>
    ///  ROM0's memory refresh task moves MOUSEX and MOUSEY (424B, 425B) a step a scan line as the mouse moves: right
    ///  and down are positive.
    /// </summary>
    [TestMethod]
    public void MouseMovesMousexAndMousey()
    {
        AltoMachine alto = AltoDisplayTests.StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);

        alto.Mouse.Move(7, 0);
        RunLines(alto, 3);
        ((short)memory[MouseX]).Should().Be(3, "a step a scan line");
        RunLines(alto, 7);
        ((short)memory[MouseX]).Should().Be(7);
        ((short)memory[MouseY]).Should().Be(0);

        alto.Mouse.Move(0, -4);
        RunLines(alto, 10);
        ((short)memory[MouseX]).Should().Be(7);
        ((short)memory[MouseY]).Should().Be(-4);

        alto.Mouse.Move(-3, -3);
        RunLines(alto, 10);
        ((short)memory[MouseX]).Should().Be(4);
        ((short)memory[MouseY]).Should().Be(-7);

        alto.Mouse.Move(2, 2);
        RunLines(alto, 10);
        ((short)memory[MouseX]).Should().Be(6);
        ((short)memory[MouseY]).Should().Be(-5);
        alto.Mouse.PendingMotion.Should().Be((0, 0));
    }

    /// <summary>
    ///  A step left and down at once is code 5, which ROM0's <c>MrtMouse5</c> adds as MOUSEX - 1 and MOUSEY + 2: ROM0
    ///  adds L + 1 to MOUSEY, and <c>L&lt;- 177777 XOR T</c>, with T 177776, leaves L 1 rather than 0.
    /// </summary>
    [TestMethod]
    public void LeftAndDownAddsTwoToMousey()
    {
        AltoMachine alto = AltoDisplayTests.StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);

        alto.Mouse.Move(-1, 1);
        RunLines(alto, 4);
        ((short)memory[MouseX]).Should().Be(-1);
        ((short)memory[MouseY]).Should().Be(2);
    }

    private static ushort Kbdad(AltoMachine alto, int word) =>
        alto.Memory.Read(0, (ushort)(AltoKeyboard.Address + word), extended: false);

    private static ushort Utilin(AltoMachine alto, int word) =>
        alto.Memory.Read(0, (ushort)(AltoMouse.UtilityInAddress + word), extended: false);

    private static void RunLines(AltoMachine alto, int lines) =>
        AltoDisplayTests.RunFor(alto, lines * AltoDisplay.CyclesPerLine);
}
