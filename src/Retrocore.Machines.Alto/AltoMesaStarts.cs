// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The words of ROM1 that start Mesa's byte codes: each picks the code's routine from the table at 1400B, and nothing
///  else in ROM1 does.
/// </summary>
/// <param name="Odd"><c>MesaNextByte</c>, which starts the odd byte of the word at MPC, held in IB.</param>
/// <param name="Even"><c>MesaNextWordKeep</c>, which starts the even byte of the word at MPC.</param>
/// <param name="BreakEven">
///  <c>MesaBreakRunEven</c>, which starts the code that a breakpoint took the place of, at an even byte.
/// </param>
/// <param name="BreakOdd"><c>MesaBreakRunOdd</c>, the same at an odd byte.</param>
public sealed record AltoMesaStarts(int Odd, int Even, int BreakEven, int BreakOdd);
