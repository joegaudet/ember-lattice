# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The IronCalc engine refused an op, a formula or a name.
      class EngineError < StandardError; end

      # One IronCalc workbook in its own wasmtime instance of the WASI module in
      # wasm/ironcalc-wasi (ADR 0007, ADR 0020). The workbook stays in the instance between calls.
      class WasmBook
        # The module. Set LATTICE_IRONCALC_WASM, or `WasmBook.path =`, to use another file. The gem
        # build puts the file that CI builds at this path.
        DEFAULT_PATH = File.expand_path("../../../../wasm/ironcalc_wasi.wasm", __dir__)
        LOCK = Mutex.new

        class << self
          attr_writer :path

          def path = @path || ENV.fetch("LATTICE_IRONCALC_WASM", DEFAULT_PATH)

          # The compiled module, once for each process: a compile takes 0.7 s to 12 s.
          def compiled
            LOCK.synchronize do
              require "wasmtime"
              @engine ||= Wasmtime::Engine.new
              @compiled ||= Wasmtime::Module.from_file(@engine, path)
              [@engine, @compiled]
            end
          end
        end

        def initialize
          engine, mod = self.class.compiled
          linker = Wasmtime::Linker.new(engine)
          Wasmtime::WASI::P1.add_to_linker_sync(linker)
          @store = Wasmtime::Store.new(engine, wasi_p1_config: Wasmtime::WasiConfig.new)
          @instance = linker.instantiate(@store, mod)
          @memory = @instance.export("memory").to_memory
          @handle = open
        end

        # Frees the workbook and starts a new, empty one in the same instance.
        def reset
          close
          @handle = open
        end

        def close
          call("ic_close", @handle) if @handle
          @handle = nil
        end

        # Applies a JSON batch of module ops and gives the changed cells as JSON (see book.rs).
        def apply_batch(json)
          packed = with_str(json) { |p, n| call("ic_apply_batch", @handle, p, n) }
          raise EngineError, last_error if packed.zero?

          take_str(packed)
        end

        private

        def open
          handle = call("ic_new")
          raise EngineError, last_error if handle.negative?

          handle
        end

        def call(name, *) = @instance.export(name).to_func.call(*)

        def last_error = take_str(call("ic_last_error"))

        def with_str(text)
          bytes = text.encode("UTF-8").b
          ptr = call("ic_alloc", bytes.bytesize)
          @memory.write(ptr, bytes)
          yield ptr, bytes.bytesize
        ensure
          call("ic_free", ptr, bytes.bytesize) if ptr
        end

        def take_str(packed)
          packed &= 0xFFFF_FFFF_FFFF_FFFF
          return "" if packed.zero?

          ptr = packed >> 32
          len = packed & 0xFFFF_FFFF
          text = @memory.read(ptr, len).force_encoding("UTF-8")
          call("ic_free", ptr, len)
          text
        end
      end
    end
  end
end
