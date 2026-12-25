// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Typing on a machine's keyboard, in the machine's own character codes.
/// </summary>
public interface IKeyboard
{
    /// <summary>
    ///  Gets the largest code <see cref="Type"/> takes: 127, ASCII, on most machines; 255 where keys send codes with
    ///  bit 7 set, as the PET's graphics keys, the Kaypro's cursor keys and the Model II's keys with CAPS or CTRL do;
    ///  143 on the Model 100, whose codes from 128 are its function and command keys, 144 on the MSX, whose are F1 to
    ///  F10, STOP and more, with one more for the FS-A1ST's PAUSE, and 198 on the TI-99/4A, whose are FCTN and CTRL keys.
    /// </summary>
    int MaximumCode { get; }

    /// <summary>
    ///  Types a key: queues it for the machine's program to take.
    /// </summary>
    /// <param name="code">The code, from 0 to <see cref="MaximumCode"/>.</param>
    /// <returns>Whether the keyboard has a key for it; one it has none for is left out.</returns>
    bool Type(int code);

    /// <summary>
    ///  Gets the keys typed that the program has not yet taken, or null where the keyboard cannot tell.
    /// </summary>
    int? Pending { get; }
}
