# frozen_string_literal: true

require "json"
require "test_helper"

class TestCompliance < Minitest::Spec
  make_my_diffs_pretty!

  env = JSONP3::Path::Environment.new
  env.function_extensions["match"] = JSONP3::Path::Match.new(iregexp: true, raise_errors: false)
  env.function_extensions["search"] = JSONP3::Path::Search.new(iregexp: true, raise_errors: false)

  cts = JSON.parse(File.read("test/cts/cts.json"))

  describe "compliance" do
    cts["tests"].each do |test_case|
      it test_case["name"] do
        if test_case.key? "result"
          nodes = env.find(test_case["selector"], test_case["document"])
          _(nodes.map(&:value)).must_equal(test_case["result"])
          _(nodes.map(&:path)).must_equal(test_case["result_paths"])
        elsif test_case.key? "results"
          nodes = env.find(test_case["selector"], test_case["document"])
          _(test_case["results"]).must_include(nodes.map(&:value))
          _(test_case["results_paths"]).must_include(nodes.map(&:path))
        elsif test_case.key? "invalid_selector"
          assert_raises JSONP3::Path::Error do
            env.compile(test_case["selector"])
          end
        end
      end
    end
  end

  describe "compliance enum" do
    cts["tests"].each do |test_case|
      it test_case["name"] do
        if test_case.key? "result"
          enum = env.find_enum(test_case["selector"], test_case["document"])
          nodes = enum.to_a
          _(nodes.map(&:value)).must_equal(test_case["result"])
          _(nodes.map(&:path)).must_equal(test_case["result_paths"])
        elsif test_case.key? "results"
          enum = env.find_enum(test_case["selector"], test_case["document"])
          nodes = enum.to_a
          _(test_case["results"]).must_include(nodes.map(&:value))
          _(test_case["results_paths"]).must_include(nodes.map(&:path))
        elsif test_case.key? "invalid_selector"
          assert_raises JSONP3::Path::Error do
            env.compile(test_case["selector"])
          end
        end
      end
    end
  end
end
