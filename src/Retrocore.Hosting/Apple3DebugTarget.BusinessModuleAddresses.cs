// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

internal sealed partial class Apple3DebugTarget
{
    /// <summary>
    ///  Where a version of Business BASIC has what finds its invokable modules; an address below <c>$100</c> is in its
    ///  zero page.
    /// </summary>
    /// <param name="Call">The routine that calls a module's procedure, Modules::CallModule.</param>
    /// <param name="Segment">The number of the modules' segment, 0 for none, Segments::ModulesSegment.</param>
    /// <param name="Records">The pointer to the records of their procedures, ModulesStart.</param>
    /// <param name="Bank">Their bank, ModulesXByte.</param>
    private sealed record BusinessModuleAddresses(int Call, int Segment, int Records, int Bank);
}
