// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

public sealed partial class W65C816DisassemblyTests
{
    /// <summary>
    ///  A target that is its own processor, as every <see cref="DebugTargetBase"/> is, for the test proxy.
    /// </summary>
    internal interface IProcessorTarget : IDebugTarget, IDebugProcessor;
}
