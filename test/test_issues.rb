# frozen_string_literal: true

require "test_helper"

class TestErrors < Minitest::Test
  def test_issue22
    assert_instance_of(JSONP3::Path::Query, JSONP3.compile("$[? count(@.likes[? @.location]) > 3]"))
  end

  def test_python_jsonpath_issue52
    assert_equal("$[?!(@['a'] == 1)]", JSONP3.compile("$[?!(@.a == 1)]").to_s)
    assert_equal("$[?!(@['a'] != 1)]", JSONP3.compile("$[?!(@.a != 1)]").to_s)
    assert_equal("$[?!(@['a'] < 1)]", JSONP3.compile("$[?!(@.a < 1)]").to_s)
    assert_equal("$[?!(@['a'] <= 1)]", JSONP3.compile("$[?!(@.a <= 1)]").to_s)
    assert_equal("$[?!(@['a'] > 1)]", JSONP3.compile("$[?!(@.a > 1)]").to_s)
    assert_equal("$[?!(@['a'] >= 1)]", JSONP3.compile("$[?(!(@.a >= 1))]").to_s)
  end
end
