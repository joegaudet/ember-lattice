# S6: server cold start with a precompiled module (Module#serialize / Module.deserialize).
# Run: bundle exec ruby s6/ruby_cached_load.rb
require "wasmtime"
t = ->(&b) { s = Process.clock_gettime(Process::CLOCK_MONOTONIC); r = b.call; [r, ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - s) * 1000).round(1)] }
engine = Wasmtime::Engine.new
path = File.join(__dir__, "../../../wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm")
mod, compile_ms = t.() { Wasmtime::Module.from_file(engine, path) }
bytes, ser_ms = t.() { mod.serialize }
_, de_ms = t.() { Wasmtime::Module.deserialize(engine, bytes) }
puts({ compileMs: compile_ms, serializeMs: ser_ms, serializedBytes: bytes.bytesize, deserializeMs: de_ms }.inspect)
