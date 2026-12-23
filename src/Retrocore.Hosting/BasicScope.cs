// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  The variables of a program or subprogram that is running, in a BASIC whose subprograms have their own.
/// </summary>
/// <param name="Table">The address of its symbol table, which no other's is.</param>
/// <param name="Frame">
///  The first frame of the BASIC call stack that has these variables: 0 for the running statement's, and n for the
///  statement that made the nth of <see cref="IBasicRuntime.Calls"/>.
/// </param>
/// <param name="Stack">The address of its most recent entry on BASIC's stack.</param>
/// <param name="Memory">The memory in which the variables are the current ones.</param>
internal sealed record BasicScope(int Table, int Frame, int Stack, IBasicMemory Memory);
