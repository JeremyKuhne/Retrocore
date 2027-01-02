// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  Keeps a field out of a save state: a connection made as the machine is built, something worked out from other
///  fields, or the host's.
/// </summary>
/// <param name="why">Why it is not state.</param>
[AttributeUsage(AttributeTargets.Field | AttributeTargets.Property)]
public sealed class NotStateAttribute(string why) : Attribute
{
    /// <summary>
    ///  Gets why it is not state.
    /// </summary>
    public string Why { get; } = why;
}
