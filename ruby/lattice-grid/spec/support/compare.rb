# frozen_string_literal: true

# A port of compareResponse in packages/protocol/src/conformance/index.ts.
module Compare
  module_function

  def response(actual, expected)
    out = diff(actual["rows"], expected["rows"], "rows")
    %w[count total pivotColumns].each { |k| out.concat(diff(actual[k], expected[k], k)) }
    out << "cursor: expected #{presence(expected)}, got #{presence(actual)}" if presence(actual) != presence(expected)
    out
  end

  def presence(res)
    cursor = res["cursor"]
    cursor.nil? ? "none" : "next:#{cursor.key?('next')} prev:#{cursor.key?('prev')}"
  end

  def diff(act, exp, path)
    return diff_numbers(act, exp, path) if both?(act, exp, Numeric)
    return diff_arrays(act, exp, path) if both?(act, exp, Array)
    return diff_hashes(act, exp, path) if both?(act, exp, Hash)

    act == exp ? [] : ["#{path}: expected #{exp.inspect}, got #{act.inspect}"]
  end

  def both?(act, exp, klass)
    act.is_a?(klass) && exp.is_a?(klass)
  end

  # Numbers match within 1e-9, relative to the larger value.
  def diff_numbers(act, exp, path)
    (act - exp).abs <= 1e-9 * [1, act.abs, exp.abs].max ? [] : ["#{path}: expected #{exp}, got #{act}"]
  end

  def diff_arrays(act, exp, path)
    return ["#{path}: expected #{exp.size} items, got #{act.size}"] if act.size != exp.size

    act.each_with_index.flat_map { |x, i| diff(x, exp[i], "#{path}[#{i}]") }
  end

  def diff_hashes(act, exp, path)
    return ["#{path}: expected keys #{exp.keys.sort}, got #{act.keys.sort}"] if act.keys.sort != exp.keys.sort

    exp.keys.flat_map { |k| diff(act[k], exp[k], "#{path}.#{k}") }
  end

  # Runs one conformance case with a handler (request -> JSON response). Returns the differences.
  def check(test_case, &handler)
    return error_case(test_case, &handler) if test_case.key?("error")
    return response(handler.call(test_case["request"]), test_case["expected"]) if test_case.key?("expected")

    walk(test_case, &handler)
  end

  def error_case(test_case, &handler)
    res = handler.call(test_case["request"])
    return ["the server must reject the request"] unless res.key?("errors")

    res["errors"].any? { |e| e["code"] == test_case["error"] } ? [] : ["no error with code #{test_case['error']}"]
  end

  def walk(test_case, &handler)
    walk_from(test_case, handler.call(test_case["request"]), 0, &handler)
  end

  # Compares one page, then follows `cursor.next`.
  def walk_from(test_case, res, index, &handler)
    return ["unexpected errors on page #{index}"] if res.key?("errors")
    return ["more pages than expected"] if index >= test_case["pages"].size

    out = diff(res["rows"], test_case["pages"][index], "page #{index}")
    after = res.dig("cursor", "next")
    return out + last_page(res, test_case, index) unless after

    out + walk_from(test_case, handler.call(next_request(test_case["request"], after)), index + 1, &handler)
  end

  def next_request(request, after)
    request.merge("range" => { "after" => after, "limit" => request["range"]["limit"] })
  end

  def last_page(res, test_case, index)
    out = []
    out << "#{test_case['pages'].size} pages expected, got #{index + 1}" if index != test_case["pages"].size - 1
    out << "the last page must have count #{test_case['count']}" if res["count"] != test_case["count"]
    out
  end
end
