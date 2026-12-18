// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A machine's keyboard and console as the debugger and hosts use them: typing keys, the pace pasted text goes at,
///  what the guest is waiting for, watching what the console takes in, and fast text I/O.
/// </summary>
internal interface IInputService
{
    /// <summary>
    ///  Types a key.
    /// </summary>
    /// <param name="code">
    ///  The ASCII code, 0-127, or above it a machine's own code for a key that types no character, as the BBC Micro's
    ///  cursor, COPY and function keys, or the Atari's console keys.
    /// </param>
    /// <returns>Whether the keyboard has a key for it; a character it has none for is left out.</returns>
    bool Key(int code);

    /// <summary>
    ///  Gets the largest code <see cref="Key"/> takes: 127, ASCII, on most machines; 255 where keys send codes with
    ///  bit 7 set, as the Kaypro's cursor keys do.
    /// </summary>
    int MaximumKey { get; }

    /// <summary>
    ///  Gets how far apart pasted keys go, in cycles at the target's <see cref="IDebugTarget.ClockHertz"/>: between
    ///  keys, and after a RETURN; hosts convert them to machine ticks. Null queues them all at once, as the keyboard
    ///  holds them until a program takes each.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A program that keeps its own type-ahead, as Apple Pascal's Editor does, can lose keys that come faster than
    ///   it empties it, such as while it scrolls after a line.
    ///  </para>
    /// </remarks>
    (ulong Key, ulong Line)? TypingPace { get; }

    /// <summary>
    ///  Gets whether this target has a guest-demand profile, independent of the currently executing code.
    /// </summary>
    bool SupportsGuestInput { get; }

    /// <summary>
    ///  Gets the verified, currently blocking keyboard operation, or null when it is unknown. The caller must
    ///  already be at a boundary of the machine CPU.
    /// </summary>
    /// <returns>The current input path, if verified.</returns>
    GuestInputPath? WaitingForInput();

    /// <summary>
    ///  Gets the count of queued or latched physical keys, when the device can report it.
    /// </summary>
    int? PendingKeys { get; }

    /// <summary>
    ///  Observes bytes accepted by the named native console sink.
    /// </summary>
    /// <param name="name">The sink to observe.</param>
    /// <param name="sink">Receives bytes, or null to stop observing.</param>
    /// <returns>Whether the named sink is available.</returns>
    bool SetConsoleSink(string name, Action<byte>? sink);

    /// <summary>
    ///  Enables accelerated, non-human-paced text I/O when this target supports it.
    /// </summary>
    /// <param name="enabled">Whether to use fast I/O.</param>
    /// <returns>Whether the requested mode is supported.</returns>
    bool SetFastIo(bool enabled);
}
