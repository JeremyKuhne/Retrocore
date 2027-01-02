// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  Has the build write a partial class's <see cref="IStateful"/> from its fields.
/// </summary>
/// <remarks>
///  <para>
///   Every field that can change is saved: numbers, strings, arrays, queues, lists, and the other stateful objects it
///   holds. A readonly number is how the object was made, so it is not. A field the build cannot save is an error until
///   it has <see cref="NotStateAttribute"/>, so that none is forgotten. The class may have a <c>void StateRead()</c>,
///   which is called once its values are in.
///  </para>
/// </remarks>
[AttributeUsage(AttributeTargets.Class)]
public sealed class StatefulAttribute : Attribute;
