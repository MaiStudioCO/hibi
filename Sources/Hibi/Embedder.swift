import Foundation
import os
import llama

/// Runs EmbeddingGemma (a GGUF file) through llama.cpp and turns text into
/// normalised vectors. Calls are serialised by a lock and are meant to run off the main thread.
///
/// `close()` must run before the process exits: llama.cpp's Metal backend asserts
/// at exit if buffers are still alive. It waits for an embedding in progress (well under a second).
final class Embedder: @unchecked Sendable {
    enum Kind { case query, document(title: String?) }

    /// Matryoshka truncation: EmbeddingGemma's first 256 dims are nearly as good as all 768.
    static let dimensions = 256
    /// Entries are split into chunks well under this, but cap the tokens anyway.
    private static let maxTokens: Int32 = 2048

    private let lock = NSLock()
    /// Set first by close() so a busy indexing loop can't keep re-taking the lock.
    private let closing = OSAllocatedUnfairLock(initialState: false)
    private var model: OpaquePointer?
    private var ctx: OpaquePointer?
    private let vocab: OpaquePointer
    private let nEmbd: Int
    private let useEncode: Bool

    private static let backendOnce: Void = {
        llama_log_set({ _, _, _ in }, nil)
        llama_backend_init()
    }()

    init(modelPath: String) throws {
        _ = Self.backendOnce
        let mp = llama_model_default_params()
        guard let model = llama_model_load_from_file(modelPath, mp) else { throw EmbedderError.load }
        var cp = llama_context_default_params()
        cp.n_ctx = UInt32(Self.maxTokens)
        cp.n_batch = UInt32(Self.maxTokens)
        cp.n_ubatch = UInt32(Self.maxTokens)   // non-causal: a whole input must fit in one ubatch
        cp.n_seq_max = 1
        cp.embeddings = true
        cp.pooling_type = LLAMA_POOLING_TYPE_MEAN
        let threads = Int32(max(1, min(8, ProcessInfo.processInfo.activeProcessorCount - 1)))
        cp.n_threads = threads
        cp.n_threads_batch = threads
        guard let ctx = llama_init_from_model(model, cp) else {
            llama_model_free(model)
            throw EmbedderError.load
        }
        self.model = model
        self.ctx = ctx
        self.vocab = llama_model_get_vocab(model)
        self.nEmbd = Int(llama_model_n_embd_out(model))
        self.useEncode = llama_model_has_encoder(model) && !llama_model_has_decoder(model)
    }

    deinit { close() }

    /// Frees the model. Safe to call more than once; later `embed` calls throw.
    func close() {
        closing.withLock { $0 = true }
        lock.lock()
        defer { lock.unlock() }
        if let ctx { llama_free(ctx) }
        if let model { llama_model_free(model) }
        ctx = nil
        model = nil
    }

    /// The text exactly as EmbeddingGemma expects it for retrieval.
    static func prompt(_ text: String, as kind: Kind) -> String {
        switch kind {
        case .query:
            return "task: search result | query: \(text)"
        case .document(let title):
            let t = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return "title: \(t.isEmpty ? "none" : t) | text: \(text)"
        }
    }

    func embed(_ text: String, as kind: Kind) throws -> [Float] {
        if closing.withLock({ $0 }) { throw EmbedderError.closed }
        lock.lock()
        defer { lock.unlock() }
        guard let ctx else { throw EmbedderError.closed }

        let input = Self.prompt(text, as: kind)
        var tokens = [llama_token](repeating: 0, count: Int(Self.maxTokens))
        let utf8 = Array(input.utf8CString)
        var n = llama_tokenize(vocab, utf8, Int32(utf8.count - 1), &tokens, Self.maxTokens, true, false)
        if n < 0 { n = Self.maxTokens } // too long: the buffer holds the first maxTokens
        guard n > 0 else { throw EmbedderError.empty }

        llama_memory_clear(llama_get_memory(ctx), true)
        guard let batch = llama_batch_ext_init(ctx) else { throw EmbedderError.run(-100) }
        defer { llama_batch_ext_free(batch) }
        for i in 0..<Int(n) {
            let idx = llama_batch_ext_add_token(batch, 0, tokens[i])
            guard idx >= 0 else { throw EmbedderError.run(idx) }
            var pos = llama_pos(i)
            _ = llama_batch_ext_set_pos(batch, idx, &pos)
            _ = llama_batch_ext_set_output_embd(batch, idx, true)
        }
        let rc = llama_process(ctx, useEncode ? LLAMA_PROCESS_TYPE_ENCODE : LLAMA_PROCESS_TYPE_DECODE, batch)
        guard rc == 0 else { throw EmbedderError.run(rc) }
        guard let out = llama_get_embeddings_seq(ctx, 0) else { throw EmbedderError.run(-101) }
        let full = Array(UnsafeBufferPointer(start: out, count: nEmbd))
        return Vectors.normalized(Array(full.prefix(Self.dimensions)))
    }
}

enum EmbedderError: LocalizedError {
    case load, empty, closed, run(Int32)
    var errorDescription: String? {
        switch self {
        case .load: return "The search model couldn’t be loaded."
        case .empty: return "Nothing to read."
        case .closed: return "The search model was closed."
        case .run(let c): return "The search model failed (\(c))."
        }
    }
}

enum Vectors {
    static func normalized(_ v: [Float]) -> [Float] {
        let n = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
        return n > 0 ? v.map { $0 / n } : v
    }

    /// Dot product of two normalised vectors = cosine similarity.
    static func dot(_ a: [Float], _ b: [Float]) -> Float {
        var s: Float = 0
        for i in 0..<min(a.count, b.count) { s += a[i] * b[i] }
        return s
    }
}
