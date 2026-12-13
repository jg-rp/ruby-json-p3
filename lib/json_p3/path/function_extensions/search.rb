# frozen_string_literal: true

module JSONP3
  module Path
    # The standard `search` function.
    class Search < FunctionExtension
      ARG_TYPES = %i[value_expression value_expression].freeze
      RETURN_TYPE = :logical_expression

      # @param cache_size [Integer] the maximum size of the regexp cache. Set it to
      #   zero or negative to disable the cache.
      # @param raise_errors [Boolean] if _false_ (the default), return _false_ when this
      #   function causes a RegexpError instead of raising the exception.
      # @iregexp [bool] when _true_, check regular expression patterns conform to the
      #   I-Regexp specification and escape anchors. The default is _false_.
      def initialize(cache_size = 128, raise_errors: false, iregexp: false)
        super()
        @cache_size = cache_size
        @raise_errors = raise_errors
        @iregexp = iregexp
        @cache = LRUCache.new(cache_size)
      end

      # @param value [String]
      # @param pattern [String]
      # @return Boolean
      def call(value, pattern)
        return false unless pattern.is_a?(String) && value.is_a?(String)

        re = @cache[pattern] if @cache_size.positive?

        unless re
          if @iregexp && !JSONP3::Path.check_iregexp(pattern)
            raise IRegexpError, "pattern failed I-Regexp validation '#{pattern}'" if @raise_errors

            return false
          end

          re = Regexp.new(JSONP3::Path.map_iregexp(pattern, escape_anchors: @iregexp, wrap: false))
        end

        @cache[pattern] = re if @cache_size.positive?

        re.match?(value)
      rescue RegexpError
        raise if @raise_errors

        false
      end
    end
  end
end
