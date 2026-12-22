// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's keyboard and mouse through the keyboard microcontroller's own firmware.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsAdbTests
{
    // Starts Applesoft as a person does without a disk: Control-Reset at "Check startup device!".
    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        Press(machine, AdbKeyboard.Control, AdbKeyboard.ResetKey);
        machine.RunUntil("\n]");
        return machine;
    }

    private static AdbKeyboard Keyboard(Apple2gsMachine machine) =>
        machine.Keyboard ?? throw new InvalidOperationException("The firmware is loaded.");

    // Presses keys in order for a tenth of a second, and lets them go in the opposite order.
    private static void Press(Apple2gsMachine machine, params byte[] keys)
    {
        foreach (byte key in keys) { Keyboard(machine).SetKey(key, down: true); }
        machine.Run(seconds: 0.1);
        for (int i = keys.Length - 1; i >= 0; i--) { Keyboard(machine).SetKey(keys[i], down: false); }
        machine.Run(seconds: 0.1);
    }

    /// <summary>
    ///  Control-Reset starts Applesoft, and each character typed arrives as itself, in the ROM's own time.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void KeysAreTyped(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        machine.Type("PRINT 355/113\r");
        machine.Screen().Should().NotContain("PRINT");
        for (int i = 0; i < 20_000_000 && ((IKeyboard)machine).Pending != 0; i++) { machine.StepCycle(); }
        ((IKeyboard)machine).Pending.Should().Be(0);
        machine.Screen().Should().Contain("PRINT 355/113", "the program has taken every key");
        machine.RunUntil("3.14159292");
        ((IKeyboard)machine).Pending.Should().Be(0);
    }

    /// <summary>
    ///  Every character code can be typed: the firmware makes each from the keys pressed for it.
    /// </summary>
    /// <param name="version">The ROM whose microcontroller it is.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void EveryCodeIsTyped(Apple2gsRomVersion version)
    {
        // The 65C816 jumps to itself, and the test reads the keyboard in its place.
        byte[] rom = new byte[version == Apple2gsRomVersion.Rom03 ? 0x4_0000 : 0x2_0000];
        ReadOnlySpan<byte> program = [0x4C, 0x00, 0xFF];
        program.CopyTo(rom.AsSpan(rom.Length - 0x100));
        rom[^3] = 0xFF;
        Apple2gsMachine machine = new(version, rom, adbFirmware: Apple2gsRoms.LoadAdbFirmwareOrSkip(version));
        machine.Run(seconds: 3);
        for (int code = 0; code < 0x80; code++) { ((IKeyboard)machine).Type(code).Should().BeTrue(); }

        AdbGlu glu = machine.Bus.MegaII.Adb;
        List<int> codes = [];
        for (int i = 0; i < 2000 && codes.Count < 0x80; i++)
        {
            machine.Run(seconds: 0.01);
            if (!glu.KeyWaiting) { continue; }
            codes.Add(glu.Peek(0xC000) & 0x7F);
            glu.ClearStrobe();
        }

        codes.Should().Equal(Enumerable.Range(0, 0x80));
    }

    /// <summary>
    ///  A key held repeats after its delay, and reads as down until it is let go; the modifiers read in their register,
    ///  and the Apple keys as buttons.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void HeldKeysRepeat(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Keyboard(machine).SetKey(0x00, down: true);
        machine.Run(seconds: 0.2);
        machine.Screen().Should().Contain("]a").And.NotContain("]aa");
        machine.Bus.MegaII.Adb.AnyKeyDown.Should().BeTrue();
        machine.RunUntil("]aaaaaaaa");
        Keyboard(machine).SetKey(0x00, down: false);
        machine.Run(seconds: 0.2);
        int typed = machine.Screen().Count(character => character == 'a');
        machine.Run(seconds: 1);
        machine.Screen().Count(character => character == 'a').Should().Be(typed);
        machine.Bus.MegaII.Adb.AnyKeyDown.Should().BeFalse();

        // The Apple keys hold the buttons whatever else is down, and their register follows with no key down.
        machine.Bus.Peek(0x00_C061).Should().BeLessThan(0x80);
        Keyboard(machine).SetKey(AdbKeyboard.LeftArrow, down: true);
        machine.Run(seconds: 0.1);
        Keyboard(machine).SetKey(AdbKeyboard.Option, down: true);
        machine.Run(seconds: 0.05);
        machine.Bus.Peek(0x00_C062).Should().BeGreaterThanOrEqualTo(0x80);
        Keyboard(machine).SetKey(AdbKeyboard.Option, down: false);
        Keyboard(machine).SetKey(AdbKeyboard.LeftArrow, down: false);
        machine.Run(seconds: 0.1);
        machine.Bus.Peek(0x00_C062).Should().BeLessThan(0x80);
        Keyboard(machine).SetKey(AdbKeyboard.Command, down: true);
        Keyboard(machine).SetKey(AdbKeyboard.Shift, down: true);
        machine.Run(seconds: 0.1);
        (machine.Bus.Peek(0x00_C025) & 0xC7).Should().Be(0x81);
        machine.Bus.Peek(0x00_C061).Should().BeGreaterThanOrEqualTo(0x80);
        Keyboard(machine).SetKey(AdbKeyboard.Command, down: false);
        Keyboard(machine).SetKey(AdbKeyboard.Shift, down: false);
        machine.Run(seconds: 0.1);
        (machine.Bus.Peek(0x00_C025) & 0xC7).Should().Be(0x00);
    }

    /// <summary>
    ///  Control-Command-Escape opens the Desk Accessories menu [2 ch. 8], and its Control Panel.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TheDeskManagerOpens(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Press(machine, AdbKeyboard.Control, AdbKeyboard.Command, AdbKeyboard.Escape);
        machine.RunUntil("Alternate Display Mode");
        machine.Run(seconds: 0.5);

        // ROM 00 and 01 start at Quit, from which the down arrow goes round to the first item.
        if (version != Apple2gsRomVersion.Rom03) { Press(machine, AdbKeyboard.DownArrow); }
        Press(machine, AdbKeyboard.Return);
        machine.RunUntil("System Speed");
    }

    /// <summary>
    ///  The mouse's movement and button come in the two halves that the ROM's own driver takes: X, then Y.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TheMouseMoves(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        AdbGlu glu = machine.Bus.MegaII.Adb;
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");

        // The firmware fills the registers as it starts.
        for (int i = 0; i < 2; i++) { glu.Read(0xC024); }
        glu.MouseFull.Should().BeFalse();
        mouse.Move(10, -5);
        machine.Run(seconds: 0.05);
        glu.MouseFull.Should().BeTrue();
        glu.Read(0xC024).Should().Be(0x80 | 10);
        glu.Read(0xC024).Should().Be(0x80 | (-5 & 0x7F));
        mouse.Button = true;
        machine.Run(seconds: 0.05);
        (glu.Read(0xC024), glu.Read(0xC024)).Should().Be(((byte)0x80, (byte)0x00));
    }
}
