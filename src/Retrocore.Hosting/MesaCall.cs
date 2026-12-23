// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A Mesa call in progress.
/// </summary>
/// <param name="Identity">Its number, in the order calls were made.</param>
/// <param name="Caller">The caller's registers at the call.</param>
/// <param name="CallerFrame">The caller's local frame.</param>
internal readonly record struct MesaCall(ulong Identity, DebugFrame Caller, ushort CallerFrame);
