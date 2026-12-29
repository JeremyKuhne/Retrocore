// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A call that <see cref="JupiterAceForthCallStack"/> follows: a word that has a list of its own.
/// </summary>
/// <param name="Identity">The frame's identity for the session's life.</param>
/// <param name="Caller">The registers as the list that has the word came to it.</param>
/// <param name="Slot">The address on the return stack of the place where that list goes on.</param>
/// <param name="Place">That place.</param>
internal readonly record struct JupiterAceForthCall(ulong Identity, DebugFrame Caller, int Slot, ushort Place);
