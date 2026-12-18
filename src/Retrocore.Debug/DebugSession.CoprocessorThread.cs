// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    /// <summary>
    ///  A coprocessor's thread: one of the machine's processors other than its own CPU.
    /// </summary>
    /// <param name="Id">The thread's id, the same while the machine has the processor.</param>
    /// <param name="View">The view the session runs the processor through.</param>
    private readonly record struct CoprocessorThread(int Id, IDebugTarget View);
}
