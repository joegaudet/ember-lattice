# S6: run the shared fixture on the WASI shim with the wasmtime gem.
# Run: bundle exec ruby s6/ruby_run.rb
require "digest"
require "json"
require "wasmtime"

here = __dir__
fx = JSON.parse(File.read(File.join(here, "fixture.json")))

t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
engine = Wasmtime::Engine.new
mod = Wasmtime::Module.from_file(engine, File.join(here, "../../../wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm"))
linker = Wasmtime::Linker.new(engine)
Wasmtime::WASI::P1.add_to_linker_sync(linker)
store = Wasmtime::Store.new(engine, wasi_p1_config: Wasmtime::WasiConfig.new)
inst = linker.instantiate(store, mod)
load_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0) * 1000
fn = ->(name) { inst.export(name).to_func }
mem = inst.export("memory").to_memory
alloc, free = fn.("ic_alloc"), fn.("ic_free")

with_str = lambda do |s, &blk|
  b = s.encode("UTF-8").b
  p = alloc.call(b.bytesize)
  mem.write(p, b)
  begin
    blk.call(p, b.bytesize)
  ensure
    free.call(p, b.bytesize)
  end
end
take_str = lambda do |packed|
  packed &= 0xFFFF_FFFF_FFFF_FFFF
  ptr, n = packed >> 32, packed & 0xFFFF_FFFF
  s = mem.read(ptr, n).force_encoding("UTF-8")
  free.call(ptr, n)
  s
end
ok = ->(rc, what) { raise "#{what}: rc=#{rc} #{take_str.(fn.('ic_last_error').call)}" unless rc.zero? }

h = fn.("ic_new").call
ic_set = fn.("ic_set")
set_cell = ->(s, r, c, v) { ok.(with_str.(v) { |p, n| ic_set.call(h, s + 1, r, c, p, n) }, "set #{s},#{r},#{c}") }
fx["sheets"].each { |s| ok.(with_str.(s) { |p, n| fn.("ic_add_sheet").call(h, p, n) }, "add #{s}") }
fx["names"].each do |name, f|
  ok.(with_str.(name) { |np, nl| with_str.(f) { |fp, fl| fn.("ic_define_name").call(h, np, nl, fp, fl) } }, "name #{name}")
end
fx["cells"].each { |s, r, c, v| set_cell.(s, r, c, v) }
g = fx["generated"]
(1..g["rows"]).each { |r| set_cell.(g["sheet"], r, g["col"], g["formula"]) }
t1 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
ok.(fn.("ic_evaluate").call(h), "eval")
eval_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t1) * 1000
get, get_raw = fn.("ic_get"), fn.("ic_get_raw")
read = ->(cells) { cells.map { |s, r, c, _| [s, r, c, take_str.(get.call(h, s + 1, r, c)), take_str.(get_raw.call(h, s + 1, r, c))] } }
before = read.(fx["expect"])
raws = (1..g["rows"]).map { |r| take_str.(get_raw.call(h, g["sheet"] + 1, r, g["col"])) }
sha = Digest::SHA256.hexdigest(raws.join("\n"))
es, er, ec, ev = fx["edit"]
set_cell.(es, er, ec, ev)
ok.(fn.("ic_evaluate").call(h), "eval2")
after = read.(fx["expectAfterEdit"])
out = { host: "ruby #{RUBY_VERSION} wasmtime-rb #{Wasmtime::VERSION}", loadMs: load_ms.round(1), evalMs: eval_ms.round(1),
        generatedSha256: sha, before: before, after: after }
File.write(File.join(here, "../results/s6-ruby.json"), JSON.pretty_generate(out))
puts JSON.generate(out.merge(before: before.size, after: after.size))
