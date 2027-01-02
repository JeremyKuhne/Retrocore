// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  Marks a field whose part has no saved state yet. A machine that has one cannot be saved, and says which it is.
/// </summary>
[AttributeUsage(AttributeTargets.Field | AttributeTargets.Property)]
public sealed class NotStateYetAttribute : Attribute;
