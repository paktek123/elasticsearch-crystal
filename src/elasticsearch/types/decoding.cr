require "json"

module Elasticsearch
  module Types
    # :nodoc:
    # Reads response JSON into a type. Errors name the types and attributes involved
    # and what was expected, in the same form on every Crystal version.
    module Decoding
      # The names of `JSON::PullParser::Kind`.
      KINDS = "Null|Bool|Int|Float|String|BeginArray|EndArray|BeginObject|EndObject|EOF"

      # Parts of the stdlib messages that are kept, as they come from the declared type.
      REASONS = {
        /\AExpected (?:#{KINDS}) but was (?:#{KINDS})\b/,
        /\AMissing JSON attribute: [^\n]+?(?= at line \d|\n|\z)/i,
        /\ACouldn't parse \([^\n"]+?\)(?= from )/,
      }

      def self.decode(type : T.class, json : String) : T forall T
        T.from_json(json)
      rescue ex
        # Not only JSON::ParseException: `BigDecimal` and custom converters raise their own types
        raise error(ex, T.to_s)
      end

      private def self.error(ex : Exception, type : String) : Exception
        # The error of the outermost type comes first, its causes are those of nested types
        chain = [ex] of Exception
        while cause = chain.last.cause
          chain << cause
        end

        message = String.build do |io|
          io << reason(chain.last)
          chain.reverse_each do |error|
            next if error.same?(ex) || !error.is_a?(JSON::SerializableError)
            io << "\n  parsing " << error.klass
            error.attribute.try { |attribute| io << '#' << attribute }
          end
          io << "\n  parsing " << type unless ex.is_a?(JSON::SerializableError)
        end

        case ex
        when JSON::SerializableError
          JSON::SerializableError.new(message, ex.klass, ex.attribute, ex.line_number, ex.column_number, nil)
        when JSON::ParseException
          JSON::ParseException.new(message, ex.line_number, ex.column_number)
        else
          JSON::ParseException.new(message, 1, 1)
        end
      end

      private def self.reason(ex : Exception) : String
        message = ex.message.to_s
        REASONS.each do |pattern|
          if match = pattern.match(message)
            return match[0]
          end
        end
        "Value does not fit the declared type"
      end
    end
  end
end
