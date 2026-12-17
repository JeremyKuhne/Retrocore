// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A language a machine hosts, such as its BASIC: what the debugger's language threads share about it.
/// </summary>
/// <remarks>
///  <para>
///   A machine lists the runtimes it can host in <see cref="IDebugTarget.Runtimes"/>, whether the language lives in
///   ROM, on a card or cartridge, or on disk. The interfaces that extend this one, such as
///   <see cref="IBasicRuntime"/>, hold what only that language has.
///  </para>
/// </remarks>
internal interface ILanguageRuntime
{
    /// <summary>
    ///  Gets the language's kind, such as <c>basic</c>.
    /// </summary>
    string Language { get; }

    /// <summary>
    ///  Gets the name of the language's version on this machine now, such as "AppleSoft".
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Gets the processor whose code is the language's interpreter.
    /// </summary>
    IDebugProcessor Host { get; }

    /// <summary>
    ///  Gets the address spaces the language keeps its program and state in, its host's memory first.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   These are the spaces as the debugger names them. A language may read past what they show now, as the
    ///   Kaypro's MBASIC reads the RAM its ROM is banked over, so <see cref="IBasicRuntime.Memory"/> is what reads as
    ///   the language does.
    ///  </para>
    /// </remarks>
    IReadOnlyList<IAddressSpace> Reads { get; }

    /// <summary>
    ///  Gets whether the language's interpreter is in memory now, as far as the machine reports it, so its addresses
    ///  are the language's: false while the machine has paged it out or sees it is not loaded. A machine that does not
    ///  report it counts it in, as the Kaypro does for MBASIC.
    /// </summary>
    bool Active { get; }
}
