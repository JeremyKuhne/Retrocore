// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Altair;
using Retrocore.Machines.Sol;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  What buses lend of their memory: a machine's ROM is its own.
/// </summary>
[TestClass]
public class BusCollectionTests
{
    /// <summary>
    ///  The Model 100's ROMs are copies of those they're given, so changing the array afterwards changes neither them nor
    ///  what the machine reads; an option ROM left out is empty.
    /// </summary>
    [TestMethod]
    public void Model100RomIsTheMachinesOwn()
    {
        byte[] rom = new byte[Trs80Model100Roms.RomSize];
        rom[0] = 0x12;
        byte[] option = [0x56];
        Trs80Model100Roms roms = new(rom, option);
        Trs80Model100Machine machine = new(new Trs80Model100Configuration(), roms);
        rom[0] = 0x34;

        machine.Bus.Read(0).Should().Be(0x12);
        roms.Main.Span[0].Should().Be(0x12);
        roms.Option.Length.Should().Be(1);
        new Trs80Model100Roms(rom).Option.IsEmpty.Should().BeTrue();
    }

    /// <summary>
    ///  The Altair's PROMs are copies of those they're given, and one left out is empty.
    /// </summary>
    [TestMethod]
    public void AltairPromsAreCopies()
    {
        byte[] dbl = new byte[AltairRoms.PromSize];
        dbl[0] = 0x12;
        AltairRoms roms = new() { Dbl = dbl };
        dbl[0] = 0x34;

        roms.Dbl.Span[0].Should().Be(0x12);
        roms.Mbl.IsEmpty.Should().BeTrue();

        // An empty PROM is one left out, and a PROM of another size is refused.
        new AltairRoms { Dbl = Array.Empty<byte>() }.Should().Be(new AltairRoms());
        Action wrongSize = () => _ = new AltairRoms { Mbl = new byte[100] };
        wrongSize.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The Sol's personality module and character generator ROMs are copies of those they're given, leaving the
    ///  character generator unset uses the built-in patterns, and invalid sizes or an empty personality ROM are
    ///  refused.
    /// </summary>
    [TestMethod]
    public void SolRomsAreCopies()
    {
        byte[] personality = new byte[SolRoms.MaximumPersonalitySize];
        personality[0] = 0x12;
        byte[] characterGenerator = new byte[SolRoms.CharacterGeneratorSize];
        characterGenerator[0] = 0x56;
        SolRoms roms = new() { Personality = personality, CharacterGenerator = characterGenerator };
        SolMachine machine = new(new SolConfiguration(), roms);
        personality[0] = 0x34;
        characterGenerator[0] = 0x78;

        roms.Personality.Span[0].Should().Be(0x12);
        roms.CharacterGenerator.Span[0].Should().Be(0x56);
        machine.Bus.Peek(0x0000).Should().Be(0x12, "PHANTOM maps the personality ROM at $0000 for the first four reads");
        for (int read = 0; read < 4; read++) { machine.Bus.Read(0x0000); }
        machine.Bus.Read(0xC000).Should().Be(0x12);

        new SolRoms { Personality = personality }.CharacterGenerator.IsEmpty.Should().BeTrue();
        new SolRoms { Personality = new byte[1019] }.IsOneKilobytePersonality.Should().BeTrue();
        new SolRoms { Personality = new byte[1024] }.IsOneKilobytePersonality.Should().BeTrue();
        new SolRoms { Personality = new byte[2048] }.IsOneKilobytePersonality.Should().BeFalse();

        Action tooLarge = () => _ = new SolRoms { Personality = new byte[SolRoms.MaximumPersonalitySize + 1] };
        tooLarge.Should().Throw<ArgumentException>();
        Action wrongCharacterRom = () => _ = new SolRoms { CharacterGenerator = new byte[100] };
        wrongCharacterRom.Should().Throw<ArgumentException>();
        Action missingPersonality = () => new SolRoms().Validate();
        missingPersonality.Should().Throw<ArgumentException>();
    }
}
