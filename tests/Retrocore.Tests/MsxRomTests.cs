// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The SVI-728 running its own ROM: MSX BASIC, the keyboard, tapes and joysticks.
/// </summary>
[TestClass]
public class MsxRomTests
{
    /// <summary>
    ///  BASIC starts with the 28,815 bytes MAME's has, and takes every printable character as typed.
    /// </summary>
    [TestMethod]
    public void BasicTakesEveryCharacter()
    {
        MsxMachine machine = Basic();
        Screen(machine).Should().Contain("MSX BASIC version 1.0").And.Contain("28815 Bytes free");
        string characters = new([.. Enumerable.Range(0x21, 0x5E).Select(code => (char)code)]);
        Type(machine, "cls\rrem " + characters + "\r");
        Screen(machine).Replace("\n", "").Replace(" ", "").Should().Contain("rem" + characters);
    }

    /// <summary>
    ///  The keypad's four keys of its own type their characters, and CAPS LOCK turns its light on and makes every
    ///  letter a capital.
    /// </summary>
    [TestMethod]
    public void OtherKeys()
    {
        MsxMachine machine = Basic();
        machine.Bus.CapsLight.Should().BeFalse();
        Type(machine, "cls\r");
        MsxKey[] keys =
        [
            MsxKey.KeypadPlus, MsxKey.KeypadMinus, MsxKey.KeypadMultiply, MsxKey.KeypadDivide, MsxKey.Caps, MsxKey.A
        ];

        foreach (MsxKey key in keys)
        {
            machine.Bus.Keyboard.SetKey(key, down: true);
            machine.Run(MsxTiming.ClockHertz / 10);
            machine.Bus.Keyboard.SetKey(key, down: false);
            machine.Run(MsxTiming.ClockHertz / 10);
        }

        machine.Bus.CapsLight.Should().BeTrue();
        Type(machine, "bC");
        Screen(machine).Should().Contain("+-*/ABC");
    }

    /// <summary>
    ///  A program saved at either rate loads again.
    /// </summary>
    /// <param name="rate">CSAVE's rate, 1 for 1200 baud or 2 for 2400.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void ProgramsSaveAndLoad(int rate)
    {
        MsxMachine machine = Basic();
        CassetteImage tape = new();
        machine.Bus.CassetteDrive.Record(tape, "tape.cas");
        Type(machine, $"10 print 6*7\rcsave\"answer\",{rate}\r", seconds: 14);
        tape.Bytes.Count.Should().BeGreaterThan(40);
        tape.ToArray().AsSpan(8, 16).ToArray().Should().Equal([.. Enumerable.Repeat((byte)0xD3, 10), .. "answer"u8]);

        machine = Basic();
        machine.Bus.CassetteDrive.Play(tape, "tape.cas");
        Type(machine, "cload\r", seconds: 14);
        Type(machine, "run\r");
        Screen(machine).Should().Contain("Found:answer").And.Contain("\n 42");
        machine.Bus.CassetteMotor.Should().BeFalse();
    }

    /// <summary>
    ///  A machine language program from a sold tape's image loads.
    /// </summary>
    [TestMethod]
    public void TapeImageLoads()
    {
        MsxMachine machine = Basic();
        byte[] image = MsxMameTraces.LoadMediaOrSkip("msx1_cass", "scrdump");
        machine.Bus.CassetteDrive.Play(new CassetteImage(image), "scrdump.cas");
        Type(machine, "bload\"cas:\"\r", seconds: 30);
        Screen(machine).Should().Contain("Found:C&RMSX").And.Contain("\nOk");

        // The image's bytes from after its second block's three addresses, loaded at the first, $C000.
        machine.Bus.Ram[0xC000..0xC600].ToArray().Should().Equal(image.AsSpan(0x26, 0x600).ToArray());
    }

    /// <summary>
    ///  BASIC reads the joysticks and their triggers.
    /// </summary>
    [TestMethod]
    public void JoysticksRead()
    {
        MsxMachine machine = Basic();
        machine.Bus.SetJoystick(0, MsxJoystick.Up | MsxJoystick.Right | MsxJoystick.TriggerA);
        machine.Bus.SetJoystick(1, MsxJoystick.Left | MsxJoystick.TriggerB);
        Type(machine, "cls\rprint stick(1);stick(2);strig(1);strig(2);strig(3);strig(4)\r");
        Screen(machine).Should().Contain(" 2  7 -1  0  0 -1");
    }

    /// <summary>
    ///  BASIC prints on the parallel port, with a line feed after each carriage return.
    /// </summary>
    [TestMethod]
    public void BasicPrints()
    {
        MsxMachine machine = Basic();
        Type(machine, "lprint \"hi\"\r");
        Encoding.Latin1.GetString(machine.Bus.PrinterPort.Device.Held).Should().Be("hi\r\n");
    }

    /// <summary>
    ///  BASIC is at its prompt after the six seconds a launch gives it, at 60 Hz and at 50.
    /// </summary>
    /// <param name="video">The video display processor.</param>
    [TestMethod]
    [DataRow(Tms9918Model.Tms9918A)]
    [DataRow(Tms9918Model.Tms9929A)]
    public void BasicIsReadyInSixSeconds(Tms9918Model video)
    {
        MsxMachine machine = Basic(video);
        Screen(machine).Should().Contain("\nOk");
    }

    // A machine at BASIC's prompt.
    private static MsxMachine Basic(Tms9918Model video = Tms9918Model.Tms9918A)
    {
        MsxMachine machine = new(MsxMameTraces.LoadRoms(), video);
        machine.Run(6UL * MsxTiming.ClockHertz);
        return machine;
    }

    // Types on the keyboard, then runs on.
    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
    }

    // The text screen's lines, without their margins. BASIC keeps the name table's address at TXTNAM, $F3B3.
    private static string Screen(MsxMachine machine)
    {
        int names = machine.Bus.Ram[0xF3B3] | (machine.Bus.Ram[0xF3B4] << 8);
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            // The first column is left of what BASIC uses.
            ReadOnlySpan<byte> line = MsxMameTraces.VideoMemory(machine.Bus).Slice(names + (row * 40) + 1, 39);
            lines[row] = Encoding.Latin1.GetString(line).TrimEnd();
        }

        return string.Join('\n', lines);
    }
}
