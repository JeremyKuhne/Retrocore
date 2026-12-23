// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's sound tools, tool set 8 of its Toolbox, called as a program does.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSoundToolTests
{
    // The functions.
    private const byte SoundStartUp = 0x02, SoundShutDown = 0x03, SoundVersion = 0x04, SoundToolStatus = 0x06;
    private const byte WriteRamBlock = 0x09, ReadRamBlock = 0x0A, GetSoundVolume = 0x0C;
    private const byte SetSoundVolume = 0x0D, FFStartSound = 0x0E, FFStopSound = 0x0F, FFSoundStatus = 0x10;
    private const byte FFGeneratorStatus = 0x11, SetSoundMIRQV = 0x12, SetUserSoundIRQV = 0x13, FFSoundDoneStatus = 0x14;

    // The sound chip's registers for the first oscillator.
    private const byte Pitch = 0x00, PitchHigh = 0x20, Volume = 0x40, Wave = 0x80, Control = 0xA0, Size = 0xC0;

    // The errors.
    private const ushort BadRange = 0x0811, NotStarted = 0x0812, BadGenerator = 0x0813, BadMode = 0x0814;
    private const ushort InUse = 0x0815, AlreadyStarted = 0x0818;

    // The tools' page, and the memory for the waves and their parameter blocks.
    private const ushort Page = 0x1000, Blocks = 0x1800, Waves = 0x4000;
    private const int BlockSize = 32;
    private const ushort Buffer = 0x2000, Error = 0x2100, Result = 0x2102;

    /// <summary>
    ///  A generator plays a wave longer than its buffer: its two oscillators take turns, and the interrupts bring the
    ///  next pages. When the wave has ended the generator is still in use until it is stopped.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void WavePlaysToItsEnd(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithTools(version);
        Es5503 chip = machine.Bus.MegaII.Sound.Doc;
        SetBlock(machine, 0, pages: 7, buffer: 0x4000);

        // Generator 1 has oscillators 16 and 17. Its channel is 2.
        Call(machine, FFStartSound, 0, 0x2101, 0, Blocks).Error.Should().Be(0);
        Registers(chip, 16).Should().Equal(0x34, 0x02, 0x80, 0x40, 0x2E, 0x00);
        Registers(chip, 17).Should().Equal(0x34, 0x02, 0x80, 0x41, 0x2F, 0x00);
        chip.Memory[0x4000].Should().Be(1);
        chip.Memory[0x4100].Should().Be(2);
        Get(machine, FFSoundStatus).Should().Be(1 << 1);
        Get(machine, FFGeneratorStatus, 1).Should().Be(0x0121);
        Get(machine, FFSoundDoneStatus, 1).Should().Be(0);

        // Each half gets the next page when it has been played, and the last one ends without an interrupt.
        List<byte> played = [];
        for (int i = 0; i < 80_000; i++)
        {
            machine.StepInstruction();
            foreach (ushort half in (ReadOnlySpan<ushort>)[0x4000, 0x4100])
            {
                byte page = chip.Memory[half + 0xFF];
                if (!played.Contains(page))
                {
                    played.Add(page);
                }
            }
        }

        played.Should().Equal(1, 2, 3, 4, 5, 6, 7);
        Get(machine, FFSoundDoneStatus, 1).Should().Be(0xFFFF);
        Get(machine, FFSoundStatus).Should().Be(1 << 1);
        Call(machine, FFStartSound, 0, 0x2101, 0, Blocks).Error.Should().Be(InUse);

        Call(machine, FFStopSound, 0, 1 << 1).Error.Should().Be(0);
        Get(machine, FFSoundStatus).Should().Be(0);
        Get(machine, FFGeneratorStatus, 1).Should().Be(0);
        Call(machine, FFStartSound, 0, 0x2101, 0, Blocks).Error.Should().Be(0);
    }

    /// <summary>
    ///  A wave that fits in half the buffer has one oscillator. For one that ends in the second half, no ROM sets up the
    ///  second oscillator, which keeps the pitch it had: 0 here, so that half is never over.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ShortWaves(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithTools(version);
        Es5503 chip = machine.Bus.MegaII.Sound.Doc;

        SetBlock(machine, 0, pages: 1, buffer: 0x4000);
        Call(machine, FFStartSound, 0, 0x0001, 0, Blocks).Error.Should().Be(0);
        Registers(chip, 0).Should().Equal(0x34, 0x02, 0x80, 0x40, 0x0A, 0x00);
        Registers(chip, 1).Should().Equal(0x00, 0x00, 0x00, 0x00, 0x01, 0x00);

        SetBlock(machine, 0, pages: 2, buffer: 0x5000);
        Call(machine, FFStartSound, 0, 0x0101, 0, Blocks).Error.Should().Be(0);
        Registers(chip, 16).Should().Equal(0x34, 0x02, 0x80, 0x50, 0x0E, 0x00);
        Registers(chip, 17).Should().Equal(0x00, 0x00, 0x00, 0x00, 0x03, 0x00);
        chip.Memory[0x5100].Should().Be(2);

        for (int i = 0; i < 40_000; i++)
        {
            machine.StepInstruction();
        }

        Get(machine, FFSoundDoneStatus, 0).Should().Be(0xFFFF);
        Get(machine, FFSoundDoneStatus, 1).Should().Be(0);
        Registers(chip, 16)[4].Should().Be(0x01);
        Registers(chip, 17)[4].Should().Be(0x02);
    }

    /// <summary>
    ///  A parameter block leads to the next one. When a wave with one oscillator was started before, ROMs 00 and 01
    ///  start the first of two short waves as if it had one oscillator too, and the second wave is never played. ROM 03
    ///  has that right.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void WavesFollowEachOther(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithTools(version);
        Es5503 chip = machine.Bus.MegaII.Sound.Doc;
        SetBlock(machine, 0, pages: 1, buffer: 0x4000, next: Blocks + BlockSize);
        SetBlock(machine, 1, pages: 1, buffer: 0x4000, wave: Waves + 0x300);

        // Generator 2 has oscillators 8 and 9.
        Call(machine, FFStartSound, 0, 0x0201, 0, Blocks).Error.Should().Be(0);
        Registers(chip, 8).Should().Equal(0x34, 0x02, 0x80, 0x40, 0x0E, 0x00);
        Registers(chip, 9).Should().Equal(0x34, 0x02, 0x80, 0x41, 0x03, 0x00);
        chip.Memory[0x4000].Should().Be(1);
        chip.Memory[0x4100].Should().Be(4);

        // The first oscillator plays, and then the second.
        int turn = 0;
        for (int i = 0; i < 20_000; i++)
        {
            machine.StepInstruction();
            if (turn < 2 && (chip.Peek((byte)(Control + 8 + turn)) & 1) == 0)
            {
                turn++;
            }
        }

        turn.Should().Be(2);
        Get(machine, FFSoundDoneStatus, 2).Should().Be(0xFFFF);

        SetBlock(machine, 2, pages: 1, buffer: 0x5000);
        Call(machine, FFStartSound, 0, 0x0001, 0, Blocks + 2 * BlockSize).Error.Should().Be(0);
        Call(machine, FFStartSound, 0, 0x0301, 0, Blocks).Error.Should().Be(0);
        Registers(chip, 24)[4].Should().Be((byte)(version == Apple2gsRomVersion.Rom03 ? 0x0E : 0x0A));
    }

    /// <summary>
    ///  Stopping several generators at once works in ROM 03 alone. ROM 01 silences them all, but frees only the last one
    ///  that it stops, which is generator 0 here: the rest stay in use. ROM 00 loses count after the first one, which
    ///  is generator 2, and frees none. In both the second oscillator of a pair, stopped in swap mode, starts the first again.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void StoppingSeveralGenerators(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithTools(version);
        Es5503 chip = machine.Bus.MegaII.Sound.Doc;
        SetBlock(machine, 0, pages: 7, buffer: 0x4000);
        for (ushort generator = 0; generator < 3; generator++)
        {
            Call(machine, FFStartSound, 0, (ushort)(generator << 8 | 1), 0, Blocks).Error.Should().Be(0);
        }

        Get(machine, FFSoundStatus).Should().Be(0b111);
        Call(machine, FFStopSound, 0, 0b111).Error.Should().Be(0);
        Get(machine, FFSoundStatus).Should().Be(0);
        for (ushort generator = 0; generator < 3; generator++)
        {
            int oscillator = generator switch { 0 => 0, 1 => 16, _ => 8 };
            if (version != Apple2gsRomVersion.Rom00)
            {
                Registers(chip, oscillator)[2].Should().Be(0);
                Registers(chip, oscillator + 1)[2].Should().Be(0);
            }

            Get(machine, FFSoundDoneStatus, generator).Should().Be(version == Apple2gsRomVersion.Rom03 ? 0xFFFFu : 0u);
            bool isFree = version switch
            {
                Apple2gsRomVersion.Rom00 => false,
                Apple2gsRomVersion.Rom01 => generator == 0,
                _ => true
            };

            Get(machine, FFGeneratorStatus, generator).Should().Be(isFree ? 0u : 0x0100u | generator);
        }
    }

    /// <summary>
    ///  The functions check that the tools are started, the generator and the mode.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MistakesGiveErrors(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineAtPrompt(version);
        SetBlock(machine, 0, pages: 7, buffer: 0x4000);
        Get(machine, SoundVersion).Should().Be(version switch
        {
            Apple2gsRomVersion.Rom00 => 0x0100u,
            Apple2gsRomVersion.Rom01 => 0x0200u,
            _ => 0x0300u
        });

        Get(machine, SoundToolStatus).Should().Be(0);
        Call(machine, FFStartSound, 0, 0x0001, 0, Blocks).Error.Should().Be(NotStarted);
        Call(machine, FFGeneratorStatus, 1, 0).Error.Should().Be(NotStarted);
        Call(machine, SetSoundMIRQV, 0, 0, 0).Error.Should().Be(NotStarted);
        Call(machine, SetUserSoundIRQV, 2, 0, 0).Error.Should().Be(NotStarted);

        Call(machine, SoundStartUp, 0, Page).Error.Should().Be(0);
        Call(machine, SoundStartUp, 0, Page).Error.Should().Be(AlreadyStarted);
        Get(machine, SoundToolStatus).Should().Be(0xFFFF);
        Call(machine, FFStartSound, 0, 0x0F01, 0, Blocks).Error.Should().Be(BadGenerator);
        Call(machine, FFGeneratorStatus, 1, 15).Error.Should().Be(BadGenerator);
        Call(machine, FFSoundDoneStatus, 1, 15).Error.Should().Be(BadGenerator);
        Call(machine, FFStartSound, 0, 0x0002, 0, Blocks).Error.Should().Be(BadMode);

        // The handler of other modes is one that a program can set, and gets the one before it.
        Call(machine, SetUserSoundIRQV, 2, 0x0012, 0x3456).Error.Should().Be(0);
        Call(machine, SetUserSoundIRQV, 2, 0x0012, 0x3456).Result.Should().Be(0x12_3456);

        Call(machine, SoundShutDown, 0).Error.Should().Be(0);
        Get(machine, SoundToolStatus).Should().Be(0);
    }

    /// <summary>
    ///  Blocks go to the sound RAM and back, up to its last byte, and the volumes are those of both oscillators or of the
    ///  machine.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void MemoryAndVolumes(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithTools(version);
        SoundGlu sound = machine.Bus.MegaII.Sound;
        SetBlock(machine, 0, pages: 7, buffer: 0x4000);

        Call(machine, WriteRamBlock, 0, 0, Waves, 0xFF00, 0x0100).Error.Should().Be(0);
        sound.Doc.Memory[0xFF00..].ToArray().Should().Equal(Bytes(machine, Waves, 0x100));
        Call(machine, WriteRamBlock, 0, 0, Waves, 0xFF00, 0x0101).Error.Should().Be(BadRange);
        Poke(machine, Buffer, [0, 0, 0, 0]);
        Call(machine, ReadRamBlock, 0, 0, Buffer, 0xFFFD, 3).Error.Should().Be(0);
        Bytes(machine, Buffer, 4).Should().Equal(1, 1, 1, 0);
        Call(machine, ReadRamBlock, 0, 0, Buffer, 0xFFFD, 4).Error.Should().Be(BadRange);

        // Generator 3 has oscillators 24 and 25.
        Call(machine, SetSoundVolume, 0, 0x55, 3).Error.Should().Be(0);
        Get(machine, GetSoundVolume, 3).Should().Be(0x55);
        Registers(sound.Doc, 24)[2].Should().Be(0x55);
        Registers(sound.Doc, 25)[2].Should().Be(0x55);

        Call(machine, SetSoundVolume, 0, 0x90, 15).Error.Should().Be(0);
        Get(machine, GetSoundVolume, 15).Should().Be(0x90);
        sound.Volume.Should().Be(9);
    }

    /// <summary>
    ///  The start of the machine fills the sound RAM with silence. ROMs 01 and 03 leave the last <c>$0108</c> bytes: the
    ///  function counts with X, which has its own number then.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void StartOfTheMachineFillsTheSoundMemory(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineAtPrompt(version);
        Span<byte> memory = machine.Bus.MegaII.Sound.Doc.Memory;
        int end = version == Apple2gsRomVersion.Rom00 ? Es5503.MemorySize : Es5503.MemorySize - 0x0108;
        memory[..end].ContainsAnyExcept((byte)0x80).Should().BeFalse();
        memory[end..].Contains((byte)0x80).Should().BeFalse();
    }

    // The registers of an oscillator: the pitch, the volume, the wave's page, the control and the size.
    private static byte[] Registers(Es5503 chip, int oscillator)
    {
        byte[] registers = [Pitch, PitchHigh, Volume, Wave, Control, Size];
        for (int i = 0; i < registers.Length; i++)
        {
            registers[i] = chip.Peek((byte)(registers[i] + oscillator));
        }

        return registers;
    }

    // Makes a parameter block, by its number, for a wave whose pages have the numbers from 1 as their samples. The
    // halves of its buffer are pages.
    private static void SetBlock(
        Apple2gsMachine machine,
        int index,
        ushort pages,
        ushort buffer,
        ushort next = 0,
        ushort wave = Waves)
    {
        byte[] block = new byte[18];
        BinaryPrimitives.WriteUInt16LittleEndian(block, wave);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(4), pages);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(6), 0x0234);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(8), buffer);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(12), next);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(16), 0x80);
        Poke(machine, (uint)(Blocks + index * BlockSize), block);

        byte[] page = new byte[0x100];
        for (byte i = 0; i < 8; i++)
        {
            page.AsSpan().Fill((byte)(i + 1));
            Poke(machine, (uint)(Waves + i * page.Length), page);
        }
    }

    // Control-Reset leaves the sound chip with one oscillator, and SoundStartUp does not change that. The start of the
    // machine turns them all on.
    private static Apple2gsMachine MachineWithTools(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineAtPrompt(version);
        machine.Bus.MegaII.Sound.Doc.Write(0xE1, 2 * 31);
        Call(machine, SoundStartUp, 0, Page).Error.Should().Be(0);
        return machine;
    }

    private static Apple2gsMachine MachineAtPrompt(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    private static uint Get(Apple2gsMachine machine, byte function, params ReadOnlySpan<ushort> arguments)
    {
        (ushort error, uint result) = Call(machine, function, resultWords: 1, arguments);
        error.Should().Be(0);
        return result;
    }

    // Calls a function through the Toolbox's dispatcher, in native mode with 16-bit registers.
    private static (ushort Error, uint Result) Call(
        Apple2gsMachine machine,
        byte function,
        int resultWords,
        params ReadOnlySpan<ushort> arguments)
    {
        List<byte> program = [0x18, 0xFB, 0xC2, 0x30, 0x9C, Result & 0xFF, Result >> 8, 0x9C, (Result + 2) & 0xFF, Result >> 8];
        for (int i = 0; i < resultWords; i++) { program.AddRange([0xF4, 0x00, 0x00]); }
        foreach (ushort argument in arguments) { program.AddRange([0xF4, (byte)argument, (byte)(argument >> 8)]); }
        program.AddRange([0xA2, 0x08, function, 0x22, 0x00, 0x00, 0xE1, 0x8D, Error & 0xFF, Error >> 8]);
        for (int i = 0; i < resultWords; i++) { program.AddRange([0x68, 0x8D, (byte)(Result + i * 2), Result >> 8]); }
        program.AddRange([0x38, 0xFB]);
        Run(machine, [.. program]);
        byte[] results = Bytes(machine, Error, 6);
        return (BinaryPrimitives.ReadUInt16LittleEndian(results), BinaryPrimitives.ReadUInt32LittleEndian(results.AsSpan(2)));
    }

    private static byte[] Bytes(Apple2gsMachine machine, uint address, int count)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = machine.Bus.Peek(address + (uint)i); }
        return bytes;
    }
}
