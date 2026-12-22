// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Bus
{
    /// <summary>
    ///  The bus's captured state, from <see cref="CaptureState"/>: its scalars, copies of its memory, keys and
    ///  buttons, and the state of its video, game port, Disk II cards, Mockingboard and Retrocore Block Controller.
    /// </summary>
    /// <param name="State">The scalars.</param>
    /// <param name="Main">A copy of main memory.</param>
    /// <param name="Auxiliary">A copy of auxiliary memory.</param>
    /// <param name="MainBank1">A copy of main memory's language card bank 1.</param>
    /// <param name="AuxiliaryBank1">A copy of auxiliary memory's language card bank 1.</param>
    /// <param name="Keys">The keys still to type, in order.</param>
    /// <param name="Buttons">A copy of the buttons the keyboard holds.</param>
    /// <param name="HeldAtReset">A copy of the buttons held at the last reset.</param>
    /// <param name="Video">The video's state.</param>
    /// <param name="GamePort">The game port's state.</param>
    /// <param name="DiskCards">Each slot's Disk II card's state, by slot.</param>
    /// <param name="Mockingboard">The Mockingboard's state.</param>
    /// <param name="BlockController">The Retrocore Block Controller's state, or null without one.</param>
    internal readonly record struct Snapshot(
        State State,
        byte[] Main,
        byte[] Auxiliary,
        byte[] MainBank1,
        byte[] AuxiliaryBank1,
        byte[] Keys,
        bool[] Buttons,
        bool[] HeldAtReset,
        Apple2Video.Snapshot Video,
        Apple2GamePort.Snapshot GamePort,
        DiskIIController.Snapshot?[] DiskCards,
        Mockingboard.Snapshot Mockingboard,
        RetrocoreBlockController.Snapshot? BlockController);
}
