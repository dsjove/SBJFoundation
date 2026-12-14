# Model and session lifecycle

Model selection and preparation are independent of application data. `prepare()` loads or prepares the selected provider, coalescing concurrent requests, without creating a session. `contextCapacity()` and `tokenCount(for:)` use actual provider measurements; nil means unsupported. Disabled and unsupported selections do not fall back. URL loading remains unsupported because CoreAI's deployment requirements are incompatible with the package's earlier deployment targets.

```mermaid
classDiagram
    SBJAssistant *-- SBJModelLifecycle
    SBJAssistant *-- SBJSessionLifecycle
    SBJSessionLifecycle --> SBJModelLifecycle
    SBJModelLifecycle --> SBJAIProvider
    SBJSessionLifecycle --> SBJAIProviderSession
    SBJAIProvider ..> SBJAIProviderSession : creates
```

The provider session is created lazily with explicit instructions, prewarmed once and retained across successful text exchanges. Native sessions retain their native transcript. An inference failure, cancellation or reset discards the session; a reset clears displayed messages but preserves prepared model resources and historical audit observations. After a failed or cancelled exchange, a replacement session receives only completed prior user/assistant turns as explicit historical context. Failed or cancelled turns and the audit journal are excluded. All replacement sessions restore a bounded suffix of whole completed turns, with explicit omission notices; structural sessions also re-establish static context. Runtime evidence is reacquired on demand. The resource policy deliberately omits complete older turns instead of inventing a summary of authoritative facts. Session reuse compares instructions, session-scoped tool definitions, connected capabilities, catalog namespace and initial context identity within the owning model lifecycle; document revision alone does not invalidate a session. Cancellation is cooperative; a late result from an invalidated session cannot be published into the current conversation. A provider that ignores cancellation may continue its old session independently. A cancelled preparation must unwind before a new preparation can start.

```mermaid
sequenceDiagram
    participant U as User
    participant A as Assistant
    participant M as Model lifecycle
    participant S as Session lifecycle
    participant P as Provider
    U->>A: prepare()
    A->>M: prepare
    M->>P: prepare (once)
    U->>A: send(text)
    A->>S: respond with instructions
    S->>M: make session
    M->>P: create session
    S->>P: prewarm and respond
    P-->>S: text
    S-->>A: text
    A-->>U: message event
    U->>A: send(next text)
    A->>S: reuse session
    S->>P: respond
```

`SBJAIProvider.contextCapacity()` is asynchronous. Session prewarming is an asynchronous throwing operation with a default no-op for providers without it. `SBJLanguageModelPreparing` and `SBJLanguageModelMetrics` allow native injected models to supply preparation and real metrics. Native system availability is classified directly; PCC and injected model availability are handled at the native adapter. External providers are independent of Apple inference availability.

The assistant supports general conversation and capability-gated structural communication. The native adapter handles initial static context, completed historical turns, native tool callbacks in autonomous mode and guided decisions through the same canonical request path. Explicit provider tool calls are processed through a bounded loop. A read-only structural context-limit failure can trigger one fresh session with reduced automatic disclosure and bounded completed history. Text-only context exhaustion permits one fresh attempt with minimal history. Effect-capable turns never replay automatically. No provider fallback is performed; external commands use their independent host-authorized dispatch lifecycle. Audit correlates actual neutral input, provider observations, actor exchanges, encoded evidence and measured resources; it is not hidden model reasoning.

The `SBJStructuredAIPlaygrounds` library target provides a macOS SwiftUI system-model assistant preview in `Playgrounds/AssistantPlayground.swift`. Select the playground scheme and open the live preview in Xcode. It prepares the system model and supports text conversation without a host document.

Apple guided sessions do not register autonomous native tools. Instead they construct a session-specific native generation schema from a union of a User-response branch and the available operation branches, reusing the autonomous tools' `@Generable` argument types. Only completed, exclusive decisions are dispatched through the canonical bridge. A malformed completed decision may receive up to two correction attempts within the same session; correction never replays an executed operation. Provider generation failures remain failures. The adapter audits the serialized native guided schema and submitted prompts separately from the neutral tool definitions, and measures registration overhead using the same generated schema when native metrics are available. `SBJLanguageModelMetrics` optionally measures `GenerationSchema` directly; missing measurements remain unknown. Streaming is provisional and never dispatches a structural operation.
