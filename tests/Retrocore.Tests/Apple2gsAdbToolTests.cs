// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Apple2gs;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's Apple Desktop Bus tools, tool set 9 of its Toolbox, called as a program does.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsAdbToolTests
{
    // The functions.
    private const byte Version = 0x04, Status = 0x06, SendInfo = 0x09, ReadMicroData = 0x0A, ReadMicroMemory = 0x0B;
    private const byte AsyncReceive = 0x0D, SyncReceive = 0x0E, AbsoluteOn = 0x0F, AbsoluteOff = 0x10, ReadAbsolute = 0x11;
    private const byte SetScale = 0x12, GetScale = 0x13, PollDevice = 0x14, RemoveDevice = 0x15, ClearDevices = 0x16;

    // The microcontroller's commands. TalkRegister3 is for the device in its low four bits.
    private const ushort SetModes = 0x04, ClearModes = 0x05, ReadMemory = 0x09, ReadModes = 0x0A;
    private const ushort ReceiveBytes = 0x48, TalkRegister3 = 0xF0;

    // The bus's own command for the keyboard: the address is in the high four bits.
    private const ushort BusTalkRegister3 = 0x2F;

    private const ushort Keyboard = 2, NoDevice = 9;

    // The errors.
    private const ushort Incomplete = 0x0910, NotAtAddress = 0x0983, ListFull = 0x0984;

    private const ushort Buffer = 0x2000, Error = 0x2100, Result = 0x2102, Answer = 0x2110, Completion = 0x2200;

    /// <summary>
    ///  The tools give their version, say that they are there, and keep an absolute device's state and scale.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void StateIsKept(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        ushort number = version switch
        {
            Apple2gsRomVersion.Rom00 => 0x8100,
            Apple2gsRomVersion.Rom01 => 0x0200,
            _ => 0x0300
        };

        CallWithResult(machine, Version).Should().Be((0, number));
        CallWithResult(machine, Status).Error.Should().Be(0);
        CallWithResult(machine, Status).Result.Should().NotBe(0);

        Call(machine, AbsoluteOn).Should().Be(0);
        CallWithResult(machine, ReadAbsolute).Should().Be((0, 1));
        Call(machine, AbsoluteOff).Should().Be(0);

        // ROM 00 does not say that it is off.
        CallWithResult(machine, ReadAbsolute).Should().Be((0, version == Apple2gsRomVersion.Rom00 ? (ushort)1 : (ushort)0));

        byte[] scale = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
        Poke(machine, Buffer, scale);
        Call(machine, SetScale, 0, Buffer).Should().Be(0);
        Call(machine, GetScale, 0, Buffer + 0x10).Should().Be(0);
        Bytes(machine, Buffer + 0x10, 13).Should().Equal([.. scale, 0]);
    }

    /// <summary>
    ///  The microcontroller takes modes and gives them back, and reads its memory: ROMs 00 and 01 leave a mark there that
    ///  tells a reset from a start.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MicrocontrollerTakesCommands(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Poke(machine, Buffer, [0x0C]);
        Call(machine, SendInfo, 1, 0, Buffer, SetModes).Should().Be(0);
        Modes().Should().Be(0x0C);
        Poke(machine, Buffer, [0x04]);
        Call(machine, SendInfo, 1, 0, Buffer, ClearModes).Should().Be(0);
        Modes().Should().Be(0x08);

        Poke(machine, Buffer, [0x51, 0x00]);
        Poke(machine, Buffer + 0x10, [0xFF]);
        Call(machine, ReadMicroMemory, 0, Buffer + 0x10, 0, Buffer, ReadMemory).Should().Be(0);
        Bytes(machine, Buffer + 0x10, 1).Should().Equal(version == Apple2gsRomVersion.Rom03 ? (byte)0 : (byte)0xA5);

        byte Modes()
        {
            Poke(machine, Buffer + 0x20, [0xFF]);
            Call(machine, ReadMicroData, 1, 0, Buffer + 0x20, ReadModes).Should().Be(0);
            return Bytes(machine, Buffer + 0x20, 1)[0];
        }
    }

    /// <summary>
    ///  A device's answer comes to a completion routine by an interrupt, after the count less one: here
    ///  the keyboard's register 3. An address without a device has the count 0.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void AnswerComesLater(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        PokeCompletion(machine);
        Call(machine, AsyncReceive, 0, Completion, TalkRegister3 | Keyboard).Should().Be(0);
        machine.Run(seconds: 0.1);
        byte[] answer = Bytes(machine, Answer, 3);
        answer[0].Should().Be(1);
        (answer[1] & 0x0F).Should().Be(Keyboard);

        Call(machine, AsyncReceive, 0, Completion, TalkRegister3 | NoDevice).Should().Be(0);
        machine.Run(seconds: 0.1);
        Bytes(machine, Answer, 1).Should().Equal(0);

        // The completion routine's address has 24 bits. ROM 00 gives the error's low byte alone.
        Call(machine, AsyncReceive, 0x0100, Completion, TalkRegister3 | NoDevice)
            .Should().Be(version == Apple2gsRomVersion.Rom00 ? (ushort)(Incomplete & 0xFF) : Incomplete);
    }

    /// <summary>
    ///  The list of devices that ask for service has 16 places, for devices that answer.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void DevicesGoInTheList(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        PokeCompletion(machine);
        Call(machine, PollDevice, 0, Completion, NoDevice).Should().Be(NotAtAddress);
        for (int i = 0; i < 16; i++) { Call(machine, PollDevice, 0, Completion, Keyboard).Should().Be(0); }
        Call(machine, PollDevice, 0, Completion, Keyboard).Should().Be(ListFull);

        Call(machine, RemoveDevice, NoDevice).Should().Be(Incomplete);
        Call(machine, RemoveDevice, Keyboard).Should().Be(0);
        Call(machine, PollDevice, 0, Completion, Keyboard).Should().Be(0);
        Call(machine, ClearDevices).Should().Be(0);
        Call(machine, RemoveDevice, Keyboard).Should().Be(Incomplete);
    }

    /// <summary>
    ///  <c>SyncADBReceive</c> fails in ROMs 00 and 01, which wait for an answer before they send the command. ROM 03
    ///  sends it, and the completion routine gets the answer later: here the keyboard's register 3.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SynchronousReceiveWorksInRom03Alone(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        PokeCompletion(machine);
        Poke(machine, Answer, [0xFF]);
        bool works = version == Apple2gsRomVersion.Rom03;
        Call(machine, SyncReceive, BusTalkRegister3, 0, Completion, ReceiveBytes).Should().Be(works ? (ushort)0 : Incomplete);
        machine.Run(seconds: 0.1);
        Bytes(machine, Answer, 1).Should().Equal(works ? (byte)0x01 : (byte)0xFF);
    }

    // Copies the answer, whose address in bank $00 the routine gets on the stack, to Answer.
    private static void PokeCompletion(Apple2gsMachine machine) => Poke(machine, Completion, [
        0x8B, 0xA9, 0x00, 0x48, 0xAB,
        0xA0, 0x00, 0xB3, 0x05, 0x99, Answer & 0xFF, Answer >> 8, 0xC8, 0xC0, 0x09, 0xD0, 0xF6,
        0xAB, 0x18, 0x6B]);

    private static ushort Call(Apple2gsMachine machine, byte function, params ReadOnlySpan<ushort> arguments) =>
        Call(machine, function, hasResult: false, arguments).Error;

    private static (ushort Error, ushort Result) CallWithResult(Apple2gsMachine machine, byte function) =>
        Call(machine, function, hasResult: true, []);

    // Calls a function through the Toolbox's dispatcher, in native mode with 16-bit registers.
    private static (ushort Error, ushort Result) Call(
        Apple2gsMachine machine,
        byte function,
        bool hasResult,
        ReadOnlySpan<ushort> arguments)
    {
        List<byte> program = [0x18, 0xFB, 0xC2, 0x30];
        if (hasResult) { program.AddRange([0xF4, 0x00, 0x00]); }
        foreach (ushort argument in arguments) { program.AddRange([0xF4, (byte)argument, (byte)(argument >> 8)]); }
        program.AddRange([0xA2, 0x09, function, 0x22, 0x00, 0x00, 0xE1, 0x8D, Error & 0xFF, Error >> 8]);
        if (hasResult) { program.AddRange([0x68, 0x8D, Result & 0xFF, Result >> 8]); }
        program.AddRange([0x38, 0xFB]);
        Run(machine, [.. program]);
        byte[] results = Bytes(machine, Error, 4);
        return (BinaryPrimitives.ReadUInt16LittleEndian(results), BinaryPrimitives.ReadUInt16LittleEndian(results.AsSpan(2)));
    }

    private static byte[] Bytes(Apple2gsMachine machine, uint address, int count)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = machine.Bus.Peek(address + (uint)i); }
        return bytes;
    }
}
