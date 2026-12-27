// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Language;

/// <summary>
///  The Language Server Protocol's JSON-RPC 2.0 over <see cref="MessageFraming"/>: the server side of requests and
///  notifications, and the lifecycle from <c>initialize</c> to <c>exit</c>.
/// </summary>
/// <remarks>
///  <para>
///   Notifications, such as a document opening or changing, are handled in the order they arrive, before anything
///   read after them. Requests run concurrently, as a document's outline may wait for its analysis while hovers go
///   on; each answers when it finishes. A request whose handler throws answers with JSON-RPC's internal error and the
///   exception's message; an unknown request answers method not found. Cancellable handlers receive
///   <c>$/cancelRequest</c>; unknown notifications are ignored.
///  </para>
/// </remarks>
/// <param name="input">Where messages arrive, such as standard input.</param>
/// <param name="output">Where messages go, such as standard output.</param>
internal sealed class JsonRpcServer(Stream input, Stream output) : ILanguageClient
{
    private const int MethodNotFound = -32601;
    private const int InternalError = -32603;
    private const int RequestCancelled = -32800;
    private readonly MessageFraming _wire = new(input, output);
    private readonly Dictionary<string, (Func<JsonObject?, CancellationToken, Task<JsonNode?>> Handler, bool Cancellable)>
        _requests = [with(StringComparer.Ordinal)];
    private readonly Dictionary<string, Action<JsonObject?>> _notifications = [with(StringComparer.Ordinal)];
    private readonly List<Task> _running = [];
    private readonly Dictionary<string, CancellationTokenSource> _cancellations = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Registers the handler for a request.
    /// </summary>
    /// <param name="method">The method, such as <c>textDocument/hover</c>.</param>
    /// <param name="handler">Takes the request's params and returns its result, which may be null.</param>
    internal void OnRequest(string method, Func<JsonObject?, Task<JsonNode?>> handler) =>
        _requests.Add(method, ((parameters, _) => handler(parameters), false));

    /// <summary>
    ///  Registers a request that can stop waiting when the client cancels it.
    /// </summary>
    /// <param name="method">The method.</param>
    /// <param name="handler">Takes the params and cancellation token and returns the result.</param>
    internal void OnRequest(string method, Func<JsonObject?, CancellationToken, Task<JsonNode?>> handler) =>
        _requests.Add(method, (handler, true));

    /// <summary>
    ///  Registers the handler for a request that answers at once.
    /// </summary>
    /// <param name="method">The method.</param>
    /// <param name="handler">Takes the request's params and returns its result.</param>
    internal void OnRequest(string method, Func<JsonObject?, JsonNode?> handler) =>
        OnRequest(method, parameters => Task.FromResult(handler(parameters)));

    /// <summary>
    ///  Registers the handler for a notification.
    /// </summary>
    /// <param name="method">The method, such as <c>textDocument/didOpen</c>.</param>
    /// <param name="handler">Takes the notification's params.</param>
    internal void OnNotification(string method, Action<JsonObject?> handler) => _notifications.Add(method, handler);

    /// <summary>
    ///  Sends a notification, from any thread.
    /// </summary>
    /// <param name="method">The method.</param>
    /// <param name="parameters">Its params.</param>
    internal void Notify(string method, JsonNode? parameters) =>
        _wire.Write(new JsonObject { ["jsonrpc"] = "2.0", ["method"] = method, ["params"] = parameters });

    /// <inheritdoc/>
    public void PublishDiagnostics(DocumentUri uri, IEnumerable<Diagnostic> diagnostics) => Notify(
        "textDocument/publishDiagnostics",
        new JsonObject
        {
            ["uri"] = uri.Text,
            ["diagnostics"] = diagnostics.Select(diagnostic => (JsonNode?)diagnostic.ToJson()).ToJsonArray()
        });

    /// <summary>
    ///  Serves until the client sends <c>exit</c> or the input ends, then cancels cancellable requests and drains replies.
    /// </summary>
    /// <returns>The task.</returns>
    internal async Task Run()
    {
        while (true)
        {
            JsonObject? message;
            try
            {
                message = _wire.Read();
            }
            catch (JsonException exception)
            {
                Console.Error.WriteLine($"Ignored an LSP message that is not JSON: {exception.Message}");
                continue;
            }

            if (message is null || message.String("method") == "exit") { break; }
            if (message.String("method") is not { } method) { continue; }
            JsonObject? parameters = message["params"] as JsonObject;
            if (message["id"] is { } id)
            {
                lock (_running)
                {
                    _running.RemoveAll(task => task.IsCompleted);
                    _running.Add(Answer(id.DeepClone(), method, parameters));
                }
            }
            else if (method == "$/cancelRequest" && parameters?["id"] is { } cancelled)
            {
                lock (_cancellations)
                {
                    if (_cancellations.TryGetValue(cancelled.ToJsonString(), out CancellationTokenSource? source))
                    {
                        source.Cancel();
                    }
                }
            }
            else if (_notifications.TryGetValue(method, out Action<JsonObject?>? handler))
            {
                Handle(method, handler, parameters);
            }
        }

        lock (_cancellations)
        {
            foreach (CancellationTokenSource source in _cancellations.Values.ToArray()) { source.Cancel(); }
        }

        Task[] running;
        lock (_running) { running = [.. _running]; }
        await Task.WhenAll(running).ConfigureAwait(continueOnCapturedContext: false);
    }

    private static void Handle(string method, Action<JsonObject?> handler, JsonObject? parameters)
    {
        try
        {
            handler(parameters);
        }
#pragma warning disable CA1031 // A notification has no answer to fail; the server goes on.
        catch (Exception exception)
#pragma warning restore CA1031
        {
            Console.Error.WriteLine($"The {method} notification failed: {exception}");
        }
    }

    private async Task Answer(JsonNode id, string method, JsonObject? parameters)
    {
        JsonObject response = new() { ["jsonrpc"] = "2.0", ["id"] = id };
        if (!_requests.TryGetValue(method, out var request))
        {
            response["error"] = new JsonObject
            {
                ["code"] = MethodNotFound,
                ["message"] = $"There is no {method} method."
            };

            _wire.Write(response);
            return;
        }

        string? key = request.Cancellable ? id.ToJsonString() : null;
        using CancellationTokenSource? source = request.Cancellable ? new() : null;
        if (key is not null && source is not null)
        {
            lock (_cancellations) { _cancellations[key] = source; }
        }

        CancellationToken cancellation = source?.Token ?? CancellationToken.None;
        try
        {
            // Off the reading thread, so a request that waits does not hold up the messages after it.
            response["result"] = await Task.Run(() => request.Handler(parameters, cancellation))
                .ConfigureAwait(continueOnCapturedContext: false);
        }
        catch (OperationCanceledException) when (cancellation.IsCancellationRequested)
        {
            response["error"] = new JsonObject { ["code"] = RequestCancelled, ["message"] = "Request cancelled." };
        }
#pragma warning disable CA1031 // Any failure in a handler is the request's failure, reported to the client.
        catch (Exception exception)
#pragma warning restore CA1031
        {
            response.Remove("result");
            response["error"] = new JsonObject
            {
                ["code"] = InternalError,
                ["message"] = MediaCommand.Message(exception)
            };
        }
        finally
        {
            if (key is not null)
            {
                lock (_cancellations)
                {
                    if (_cancellations.TryGetValue(key, out CancellationTokenSource? active) && ReferenceEquals(active, source))
                    {
                        _cancellations.Remove(key);
                    }
                }
            }
        }

        _wire.Write(response);
    }
}
