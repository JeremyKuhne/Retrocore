// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A machine's characters, by the codes that its screen keeps and by those that a Commodore prints.
/// </summary>
[TestClass]
public sealed class MachineCharactersTests
{
    /// <summary>
    ///  Each code of PETSCII has the character that printing it puts on the screen: letters from $40, the graphics that
    ///  SHIFT gives from $C0 and $60 alike, pi at the end, and control codes reversed.
    /// </summary>
    [TestMethod]
    public void PetsciiIsWhatPrintingShows()
    {
        MachineCharacters screen = new(new NumberedCharacterSet());
        MachineCharacters petscii = screen.InPetscii;
        screen.InPetscii.Should().BeSameAs(petscii);
        foreach ((int code, int shown) in new[]
        {
            (0x00, 0x80), (0x1F, 0x9F), (0x20, 0x20), (0x3F, 0x3F), (0x40, 0x00), (0x41, 0x01), (0x5F, 0x1F), (0x60, 0x40),
            (0x7F, 0x5F), (0x80, 0xC0), (0x9F, 0xDF), (0xA0, 0x60), (0xBF, 0x7F), (0xC0, 0x40), (0xDE, 0x5E), (0xFE, 0x7E), (0xFF, 0x5E)
        })
        {
            petscii.Glyphs[code].Should().Be((byte)shown, $"${code:X2}");
        }

        petscii.Text[0x41].Should().Be('A');
        petscii.Text[0x01].Should().Be('\0');
    }

    /// <summary>
    ///  A character typed over any byte of a Commodore's file is the one that prints it, and never a control code.
    /// </summary>
    [TestMethod]
    public void TypingInPetsciiGivesWhatPrints()
    {
        MachineCharacters petscii = new MachineCharacters(new NumberedCharacterSet()).InPetscii;
        foreach (int old in new[] { 0x00, 0x20, 0x41, 0x81, 0xA0, 0xC1, 0xFF })
        {
            petscii.Typed('A', (byte)old).Should().Be(0x41, $"over ${old:X2}");
            petscii.Typed('1', (byte)old).Should().Be(0x31, $"over ${old:X2}");
        }

        petscii.Typed('a', 0).Should().BeNull();
    }

    /// <summary>
    ///  On the screen, a character typed over a reversed one is reversed.
    /// </summary>
    [TestMethod]
    public void TypingKeepsReversedText()
    {
        MachineCharacters screen = new(new NumberedCharacterSet());
        screen.Typed('A', 0x05).Should().Be(0x01);
        screen.Typed('A', 0x85).Should().Be(0x81);
        screen.Typed('\0', 0x05).Should().BeNull();
    }
}
