require "json"

module Elasticsearch
  module Types
    # :nodoc:
    # Reads response JSON into a type. Errors name the types and attributes involved
    # and what was expected, in the same form on every Crystal version.
    module Decoding
      # Parts of the stdlib messages that are kept, as they come from the declared type.
      REASONS = {
        /\AExpected \w+ but was \w+/,
        /\AMissing JSON attribute: [^\n]+?(?= at line \d|\n|\z)/i,
        /\ACouldn't parse [^\n"]+?(?= from )/,
      }

      def self.decode(type : T.class, json : String) : T forall T
        T.from_json(json)
      rescue ex : JSON::ParseException | Time::Format::Error
        raise error(ex)
      end

      private def self.error(ex : Exception) : Exception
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
