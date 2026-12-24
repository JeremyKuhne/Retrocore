// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The microinstructions that start Mesa's byte codes: each picks the code's routine from the table at 1400B, and no
///  other in ROM1 is the same.
/// </summary>
/// <remarks>
///  <para>
///   An Alto without ROM1 gets Mesa's microcode in the control RAM from the program that starts Mesa. Those of Laurel
///   and the Mesa Chess, for the 1K RAM and for the 3K one, have these same four, some at other addresses.
///  </para>
/// </remarks>
/// <param name="Odd"><c>MesaNextByte</c>, which starts the odd byte of the word at MPC, held in IB.</param>
/// <param name="Even"><c>MesaNextWordKeep</c>, which starts the even byte of the word at MPC.</param>
/// <param name="BreakEven">
///  <c>MesaBreakRunEven</c>, which starts the code that a breakpoint took the place of, at an even byte.
/// </param>
/// <param name="BreakOdd"><c>MesaBreakRunOdd</c>, the same at an odd byte.</param>
public sealed record AltoMesaStarts(
    AltoMicroinstruction Odd,
    AltoMicroinstruction Even,
    AltoMicroinstruction BreakEven,
    AltoMicroinstruction BreakOdd);
