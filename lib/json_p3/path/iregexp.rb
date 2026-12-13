# frozen_string_literal: true

module JSONP3
  # JSONPath query expressions.
  module Path
    IREGEXP_UNICODE_CATEGORIES = Set[
      "L", "M", "N", "P", "S", "Z", "C", "Lu", "Ll", "Lt", "Lm", "Lo", "Mn",
      "Mc", "Me", "Nd", "Nl", "No", "Pc", "Pd", "Ps", "Pe", "Pi", "Pf", "Po",
      "Sm", "Sc", "Sk", "So", "Zs", "Zl", "Zp", "Cc", "Cf", "Cn", "Co", "Cs"
    ]

    IREGEXP_SINGLE_CHAR_ESCAPES = Set[
      "(", ")", "*", "+", "-", ".", "?", "[", "\\", "]", "^", "n", "r", "t",
      "{", "|", "}"]

    #: (String) -> bool
    def self.check_iregexp(pattern)
      pos = 0
      length = pattern.bytesize
      group_depth = 0
      expect_atom = true

      while pos < length
        byte = pattern.getbyte(pos)

        case byte
        when 40 # (
          group_depth += 1
          pos += 1
          expect_atom = true
        when 41 # )
          return false if group_depth.zero?

          group_depth -= 1
          pos += 1
          expect_atom = false
        when 124 # |
          pos += 1
          expect_atom = true
        when 42, 43, 63 # *, +, ?
          return false if expect_atom

          pos += 1
          expect_atom = true
        when 123 # {
          return false if expect_atom

          pos = check_range_quantifier(pattern, pos + 1, length)
          return false if pos == -1

          expect_atom = true
        when 91 # [
          pos = check_char_class(pattern, pos + 1, length)
          return false if pos == -1

          expect_atom = false
        when 92 # \
          pos = check_escape(pattern, pos + 1, length)
          return false if pos == -1

          expect_atom = false
        when 93, 125 # ], }
          return false
        else
          pos += 1
          expect_atom = false
        end
      end

      group_depth.zero?
    end

    #: (String, Integer, Integer) -> Integer
    def self.check_char_class(pattern, pos, length)
      return -1 if pos >= length

      has_item = false
      pos += 1 if pattern.getbyte(pos) == 94 # ^

      if pattern.getbyte(pos) == 45 # -
        has_item = true
        pos += 1
      end

      while pos < length
        byte = pattern.getbyte(pos)

        return has_item ? pos + 1 : -1 if byte == 93 # ]

        # Trailing '-' before ']'?
        return pos + 2 if byte == 45 && pattern.getbyte(pos + 1) == 93 # -]

        pos, is_cc = parse_cc_atom(pattern, pos, length)
        return -1 if pos == -1

        has_item = true

        next unless is_cc && pattern.getbyte(pos) == 45 # -
        return pos + 2 if pattern.getbyte(pos + 1) == 93 # ]

        pos += 1 # skip range '-'
        pos, is_cc = parse_cc_atom(pattern, pos, length)
        return -1 if pos == -1 || !is_cc
      end

      -1
    end

    #: (String, Integer, Integer) -> [Integer, bool]
    def self.parse_cc_atom(pattern, pos, length)
      return [-1, false] if pos >= length

      byte = pattern.getbyte(pos)

      case byte
      when 92 # \
        esc = pattern.getbyte(pos + 1)
        return [pos + 2, true] if !esc.nil? && IREGEXP_SINGLE_CHAR_ESCAPES.member?(esc.chr)

        if [80, 112].include?(esc) # p or P
          return [-1, false] if pattern.getbyte(pos + 2) != 123 # {

          close_brace = pattern.byteindex("}", pos + 3)

          return [-1, false] if close_brace.nil?
          return [-1, false] unless IREGEXP_UNICODE_CATEGORIES.member?(pattern.byteslice((pos + 3)...close_brace))

          return [close_brace + 1, false]
        end

        [-1, false]
      when 45, 91, 93 # -, [, ]
        # Unescaped '-', '[', and ']' are excluded from CCchar
        [-1, false]
      else
        [pos + 1, true]
      end
    end

    #: (String, Integer, Integer) -> Integer
    def self.check_escape(pattern, pos, length)
      return -1 if pos >= length

      esc = pattern.getbyte(pos)
      return pos + 1 if !esc.nil? && IREGEXP_SINGLE_CHAR_ESCAPES.member?(esc.chr)
      return -1 unless [80, 112].include?(esc) # p or P

      pos += 1
      return -1 unless pattern.getbyte(pos) == 123 # {

      pos += 1
      close_brace = pattern.byteindex("}", pos)
      return -1 if close_brace.nil?

      prop_name = pattern.byteslice(pos...close_brace)
      return -1 unless IREGEXP_UNICODE_CATEGORIES.member?(prop_name)

      close_brace + 1
    end

    #: (String, Integer, Integer) -> Integer
    def self.check_range_quantifier(pattern, pos, length)
      has_initial_digits = false
      comma_found = false

      while pos < length
        byte = pattern.getbyte(pos)
        return -1 if byte.nil?

        if byte >= 48 && byte <= 57 # 0 - 9
          has_initial_digits = true unless comma_found
          pos += 1
        elsif byte == 44 # ,
          return -1 if comma_found || !has_initial_digits

          comma_found = true
          pos += 1
        elsif byte == 125 # }
          return -1 unless has_initial_digits

          return pos + 1
        else
          return -1
        end
      end

      -1
    end

    #: (String, ?escape_anchors: bool, ?wrap: bool) -> String
    def self.map_iregexp(pattern, escape_anchors: true, wrap: true)
      out = [] #: Array[String]
      out.push("\\A(?:") if wrap

      pos = 0
      length = pattern.bytesize

      while pos < length
        byte = pattern.getbyte(pos)

        case byte
        when 46 # .
          out.push("[^\\n\\r]")
          pos += 1
        when 91 # [
          out.push("[")
          pos += 1

          while pos < length
            c_byte = pattern.getbyte(pos)
            out.push(c_byte.chr) if c_byte
            pos += 1
            if c_byte == 92 # \
              e_byte = pattern.getbyte(pos)
              if e_byte # rubocop:disable Metrics/BlockNesting
                out.push(e_byte.chr)
                pos += 1
              end
            elsif c_byte == 93 # ]
              break
            end
          end
        when 92 # \
          out.push("\\")
          pos += 1
          e_byte = pattern.getbyte(pos)
          if e_byte
            out.push(e_byte.chr)
            pos += 1
          end
        when 36, 94 # $, ^
          out.push("\\") if escape_anchors
          out.append(byte.chr)
          pos += 1
        else
          out.append(byte.chr) if byte
          pos += 1
        end
      end

      out.push(")\\z") if wrap
      out.join
    end
  end
end
