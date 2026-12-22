// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple Desktop Bus's keyboard and mouse against the <em>Apple IIGS Hardware Reference</em>, second edition
///  (1989), chapter 6, and the <em>Guide to the Macintosh Family Hardware</em>, second edition (1990), chapter 8.
/// </summary>
[TestClass]
public class AdbDeviceTests
{
    /// <summary>
    ///  A keyboard gives its transitions two at a time in register 0, bit 7 for a release, and nothing without one; it
    ///  answers at its address alone.
    /// </summary>
    [TestMethod]
    public void TheKeyboardSendsTransitions()
    {
        AdbKeyboard keyboard = new();
        AdbTestHost host = new(keyboard);
        host.Talk(0x2C).Should().BeEmpty();
        keyboard.SetKey(AdbKeyboard.Return, down: true);
        keyboard.SetKey(AdbKeyboard.Return, down: true);
        keyboard.SetKey(0x00, down: true);
        keyboard.SetKey(AdbKeyboard.Return, down: false);
        host.Talk(0x3C).Should().BeEmpty();
        host.Talk(0x2C).Should().Be("2400");
        host.Talk(0x2C).Should().Be("A4FF");
        host.Talk(0x2C).Should().BeEmpty();
    }

    /// <summary>
    ///  The Reset key fills register 0 alone, and is an exceptional event in register 3; the modifiers' bits in
    ///  register 2 are clear while they are down.
    /// </summary>
    [TestMethod]
    public void TheKeyboardHasResetAndModifiers()
    {
        AdbKeyboard keyboard = new();
        AdbTestHost host = new(keyboard);
        keyboard.SetKey(AdbKeyboard.Control, down: true);
        keyboard.SetKey(AdbKeyboard.ResetKey, down: true);
        keyboard.SetKey(AdbKeyboard.ResetKey, down: false);
        host.Talk(0x2E).Should().Be("F7FF");
        host.Talk(0x2C).Should().Be("36FF");
        host.Talk(0x2C).Should().Be("7F7F");
        host.Talk(0x2C).Should().Be("FFFF");
        byte[] modifiers = [AdbKeyboard.Command, AdbKeyboard.Option, AdbKeyboard.Shift, AdbKeyboard.Control];
        modifiers = [.. modifiers, AdbKeyboard.ResetKey, AdbKeyboard.CapsLock, AdbKeyboard.Delete];
        keyboard.SetKey(AdbKeyboard.Control, down: false);
        for (int i = 0; i < modifiers.Length; i++)
        {
            keyboard.SetKey(modifiers[i], down: true);
            host.Talk(0x2E).Should().Be($"{0xFF & ~(1 << i):X2}FF");
            int exceptional = Convert.FromHexString(host.Talk(0x2F))[0] & 0x40;
            exceptional.Should().Be(modifiers[i] == AdbKeyboard.ResetKey ? 0x40 : 0);
            keyboard.SetKey(modifiers[i], down: false);
        }
    }

    /// <summary>
    ///  The mouse gives its movement since the last answer, 64 counts at most at a time, and its button, 0 for down.
    /// </summary>
    [TestMethod]
    public void TheMouseSendsMovement()
    {
        AdbMouse mouse = new();
        AdbTestHost host = new(mouse);
        host.Talk(0x3C).Should().BeEmpty();
        mouse.Move(5, -3);
        host.Talk(0x3C).Should().Be("FD85");
        host.Talk(0x3C).Should().BeEmpty();
        mouse.Button = true;
        mouse.Move(-100, 70);
        host.Talk(0x3C).Should().Be("3FC0");
        host.Talk(0x3C).Should().Be("07DC");
        mouse.Button = false;
        host.Talk(0x3C).Should().Be("8080");
        host.Talk(0x3C).Should().BeEmpty();
    }

    /// <summary>
    ///  A device with data lengthens the stop bit of commands to others until it is asked for the data, unless the host
    ///  has disabled it in register 3.
    /// </summary>
    [TestMethod]
    public void DevicesRequestService()
    {
        AdbKeyboard keyboard = new();
        AdbTestHost host = new(keyboard, new AdbMouse());
        host.Talk(0x3C);
        host.StopTime.Should().BeLessThan(70);
        keyboard.SetKey(0x00, down: true);
        host.Talk(0x3C);
        host.StopTime.Should().BeInRange(100 + 140, 100 + 260);
        host.Talk(0x2C).Should().Be("00FF");
        host.StopTime.Should().BeLessThan(70);
        host.Talk(0x3C);
        host.StopTime.Should().BeLessThan(70);

        host.Listen(0x2B, 0x0200);
        keyboard.ServiceRequestEnabled.Should().BeFalse();
        keyboard.SetKey(0x00, down: false);
        host.Talk(0x3C);
        host.StopTime.Should().BeLessThan(70);
        host.Talk(0x2C).Should().Be("80FF");
    }

    /// <summary>
    ///  The host moves a device and picks its handler through register 3 [Table 6-13], and gets both back to what they
    ///  were with SendReset or by holding the line low.
    /// </summary>
    [TestMethod]
    public void RegisterThreeMovesDevices()
    {
        AdbMouse mouse = new();
        AdbTestHost host = new(mouse);
        host.Talk(0x3F).Should().MatchRegex("^6.01$");
        host.Listen(0x3B, 0x2302);
        mouse.Handler.Should().Be(2);
        host.Listen(0x3B, 0x0833);
        (mouse.Address, mouse.Handler).Should().Be(((byte)3, (byte)2), "it has no such handler");
        host.Listen(0x3B, 0x0302);
        mouse.ServiceRequestEnabled.Should().BeFalse("the rest of the register changes with the handler");

        host.Listen(0x3B, 0x08FD);
        mouse.Address.Should().Be(3, "its button is up");
        mouse.Button = true;
        host.Listen(0x3B, 0x08FD);
        mouse.Address.Should().Be(8);
        host.Talk(0x3F).Should().BeEmpty();
        host.Talk(0x8F).Should().MatchRegex("^4.02$");
        host.Listen(0x8B, 0x0900, pause: 20);
        host.Send(0x01);
        mouse.Address.Should().Be(9, "an Attention ends the data as well as a pause does");
        mouse.ServiceRequestEnabled.Should().BeFalse();

        host.Send(0x00);
        (mouse.Address, mouse.Handler, mouse.ServiceRequestEnabled).Should().Be(((byte)3, (byte)1, true));
        host.Listen(0x3B, 0x0900);
        mouse.Address.Should().Be(9);
        host.Pull(3000);
        host.Wait(10);
        mouse.Address.Should().Be(3);
    }

    /// <summary>
    ///  Two mice at one address answer at once: the one that loses the line keeps its data and its place when the host
    ///  moves the other [ch. 6, "Collision detection"].
    /// </summary>
    [TestMethod]
    public void CollisionsAreFound()
    {
        AdbMouse first = new();
        AdbMouse second = new();
        AdbTestHost host = new(first, second);
        first.Move(1, 0);
        second.Move(2, 0);
        host.Talk(0x3C).Should().Be("8081");
        host.Listen(0x3B, 0x29FE);
        (first.Address, second.Address).Should().Be(((byte)9, (byte)3), "the second lost the line");
        host.Listen(0x9B, 0x23FE);
        host.Talk(0x3C).Should().Be("8082");
        host.Listen(0x3B, 0x29FE);
        (first.Address, second.Address).Should().Be(((byte)9, (byte)9), "an answer sent whole clears the collision");
        host.Pull(3000);
        host.Wait(10);

        host.Talk(0x3F).Should().NotBeEmpty();
        host.Listen(0x3B, 0x28FE);
        (first.Address + second.Address).Should().Be(3 + 8, "one of them moved");
        host.Talk(0x3F).Should().NotBeEmpty();
        host.Listen(0x3B, 0x29FE);
        (first.Address + second.Address).Should().Be(9 + 8, "the other did");
    }

    /// <summary>
    ///  Flush drops a keyboard's waiting transitions, and sends the keys that are still down again, the modifiers
    ///  first.
    /// </summary>
    [TestMethod]
    public void FlushEmptiesTheKeyboard()
    {
        AdbKeyboard keyboard = new();
        AdbTestHost host = new(keyboard);
        keyboard.SetKey(0x00, down: true);
        keyboard.SetKey(0x00, down: false);
        host.Send(0x31);
        host.Talk(0x2C).Should().Be("0080", "another address was flushed");
        keyboard.SetKey(0x00, down: true);
        keyboard.SetKey(0x01, down: true);
        keyboard.SetKey(0x01, down: false);
        host.Send(0x21);
        host.Talk(0x2C).Should().Be("00FF");
        keyboard.SetKey(AdbKeyboard.Shift, down: true);
        host.Talk(0x2C).Should().Be("38FF");
        host.Send(0x21);
        host.Talk(0x2C).Should().Be("3800");
        keyboard.SetKey(0x00, down: false);
        keyboard.SetKey(AdbKeyboard.Shift, down: false);
        host.Send(0x21);
        host.Talk(0x2C).Should().BeEmpty();
    }

    /// <summary>
    ///  The keyboard's activator is Open Apple, and a line held low after its answer's start bit stops it, with the
    ///  data kept.
    /// </summary>
    [TestMethod]
    public void TheKeyboardHasAnActivatorAndYields()
    {
        AdbKeyboard keyboard = new();
        AdbTestHost host = new(keyboard);
        host.Listen(0x2B, 0x08FD);
        keyboard.Address.Should().Be(2);
        keyboard.SetKey(AdbKeyboard.Command, down: true);
        host.Listen(0x2B, 0x08FD);
        keyboard.Address.Should().Be(8);

        host.Send(0x8C);
        host.Wait(210);
        host.Bus.Line.Should().BeFalse("the start bit has begun");
        host.Pull(2500);
        host.Wait(200);
        host.Talk(0x8C).Should().Be("37FF");
    }
}
