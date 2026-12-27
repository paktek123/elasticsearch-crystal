require "html"
require "uri"

module Elasticsearch
  module API
    # Generic utility methods
    #
    module Utils
      # URL-escape a string
      #
      # @example
      #     __escape('foo/bar') # => 'foo%2Fbar'
      #     __escape('bar^bam') # => 'bar%5Ebam'
      #
      # Raises ArgumentError for `.` and `..`, which are not valid names or ids.
      #
      # @api private
      def __escape(string)
        return string if string == '*'
        if string.to_s == "." || string.to_s == ".."
          raise ArgumentError.new("Invalid value: '.' and '..' are not allowed")
        end
        URI.encode_www_form(string.to_s, space_to_plus: false)
      end

      # Percent-encode a data stream name or a comma-separated list of names for use in a
      # URL path. Commas separate names and `*` stays literal (wildcards), but `/`, `?`, `#`
      # and `%` are encoded, and `.` and `..` are rejected.
      #
      # @api private
      def __encode_name_list(value)
        names = value.is_a?(Array) ? value.map(&.to_s) : value.to_s.split(',')
        names.map do |name|
          if name == "." || name == ".."
            raise ArgumentError.new("Invalid name: '.' and '..' are not allowed")
          end
          URI.encode_www_form(name, space_to_plus: false).gsub("%2A", "*")
        end.join(",")
      end

      # Like `__encode_name_list` for a required argument: raises ArgumentError when it
      # is missing, an empty Array, or has a blank name.
      #
      # @api private
      def __required_name_list(value, argument : String) : String
        names = value.is_a?(Array) ? value.map(&.to_s) : value.to_s.split(',')
        if names.empty? || names.any?(&.blank?)
          raise ArgumentError.new("Required argument '#{argument}' missing or blank")
        end
        __encode_name_list(names)
      end

      # Encode the one application name of the get and delete privileges APIs. Raises
      # ArgumentError when it is missing, blank, an Array or contains a comma.
      #
      # @api private
      def __required_application(value) : String
        if value.is_a?(Array) || value.to_s.includes?(',')
          raise ArgumentError.new("Argument 'application' must be a single application name, not a list")
        end
        __required_name_list(value, "application")
      end

      # Percent-encode a single URL path segment (`/`, `?`, `#`, `%` and spaces included).
      # `*` is kept literal so index patterns still work.
      #
      # @example
      #     __encode_segment("a/b?c") # => "a%2Fb%3Fc"
      #
      # @api private
      def __encode_segment(string)
        if string.to_s == "." || string.to_s == ".."
          raise ArgumentError.new("Invalid name: '.' and '..' are not allowed")
        end
        URI.encode_www_form(string.to_s, space_to_plus: false).gsub("%2A", "*")
      end

      # Like `__encode_segment` for a name or an array of names; returns a comma-separated list.
      #
      # @api private
      def __encode_segment_list(value)
        case value
        when Array then value.map { |v| __encode_segment(v) }.join(",")
        else            __encode_segment(value)
        end
      end

      # Encode a single index or target name for use in the URL path. Raises
      # ArgumentError for empty names, lists and wildcards (`,`, `*`, `_all`).
      #
      # @api private
      def __single_name(value, argument : String) : String
        name = value.to_s
        if name.empty? || name == "_all" || name.includes?(',') || name.includes?('*')
          raise ArgumentError.new("Argument '#{argument}' must be a single concrete name, not a list or wildcard")
        end
        __path_segment(name)
      end

      # Encode a comma-separated string or an array of names, one path segment
      # per name. With `wildcards: false`, `*` and `_all` raise ArgumentError.
      #
      # @api private
      def __name_list(value, argument : String, wildcards : Bool = true) : String
        names = value.is_a?(Array) ? value.map(&.to_s) : value.to_s.split(',')
        names = names.map(&.strip).reject(&.empty?)
        raise ArgumentError.new("Argument '#{argument}' must not be empty") if names.empty?
        if !wildcards && names.any? { |n| n == "_all" || n.includes?('*') }
          raise ArgumentError.new("Argument '#{argument}' must list concrete names, not wildcards or _all")
        end
        names.map { |n| __path_segment(n) }.join(',')
      end

      # Validate and join a required URL path list (a String, a comma-separated
      # String or an Array of Strings). Raises ArgumentError when the value is
      # missing, blank, or contains characters that would change the request
      # target (`/ ? # %`) or a `.`/`..` segment, so a request can never fall
      # through to a different endpoint.
      #
      # @api private
      def __required_path_list(value, name : String)
        items = [] of String
        case value
        when Array
          value.each { |e| items.concat(e.to_s.split(',')) }
        when Nil
        else
          items.concat(value.to_s.split(','))
        end
        items = items.map(&.strip)
        if items.empty? || items.any?(&.empty?)
          raise ArgumentError.new("Required argument '#{name}' missing")
        end
        if items.any? { |e| e == "." || e == ".." || e.each_char.any? { |c| "/?#%".includes?(c) } }
          raise ArgumentError.new("Invalid value for '#{name}': must not contain / ? # % or be . or ..")
        end
        items.map { |e| __escape(e) }.join(',')
      end

      # Percent-encode a single path segment (a script or template id), so that
      # characters such as `/`, `?`, `#` and spaces cannot change the request path.
      # `.` and `..` are rejected because they would be resolved as path traversal.
      #
      # @example
      #     __path_segment('foo/bar') # => 'foo%2Fbar'
      #
      # @api private
      def __path_segment(string)
        if string.to_s == "." || string.to_s == ".."
          raise ArgumentError.new("Invalid id: '.' and '..' are not allowed")
        end
        URI.encode_www_form(string.to_s, space_to_plus: false)
      end

      # Raises ArgumentError when one of the named arguments is given but is nil, blank,
      # an empty Array or an Array with a blank name. Arguments that are left out are not checked.
      #
      # @api private
      def __check_path_arguments(arguments, *names : Symbol) : Nil
        names.each do |name|
          next unless arguments.has_key?(name)
          value = arguments[name]
          blank = if value.is_a?(Array)
                    value.empty? || value.any?(&.to_s.split(',').all?(&.blank?))
                  else
                    value.to_s.split(',').all?(&.blank?)
                  end
          raise ArgumentError.new("Argument '#{name}' must not be nil or blank") if blank
        end
      end

      # Path of a document API: `<index>/<endpoint>[/<id>]`, each segment escaped.
      # A nil `id` is left out. Raises ArgumentError for a nil, blank, `.` or `..`
      # index, and for a blank, `.` or `..` id.
      #
      # @api private
      def __document_path(index, endpoint : String, id = nil) : String
        path = "#{__path_segment(index, "index")}/#{endpoint}"
        id.nil? ? path : "#{path}/#{__path_segment(id, "id")}"
      end

      # Mapping types were removed in Elasticsearch 8: warns that a given `:type` is ignored.
      #
      # @api private
      def __ignore_type(arguments) : Nil
        return unless arguments.has_key?(:type)
        Elasticsearch::Log.warn { "The :type argument is ignored: Elasticsearch 8 and 9 have no mapping types" }
      end

      # For APIs where leaving `:index` out means all indices: raises ArgumentError
      # when the key is given but is not a non-blank String or an Array of non-blank names.
      #
      # @api private
      def __check_optional_index(arguments)
        return unless arguments.has_key?(:index)
        value = arguments[:index]
        names = case value
                when String then value.split(',')
                when Array  then value.flat_map(&.to_s.split(','))
                end
        if names.nil? || names.empty? || names.any?(&.strip.empty?)
          raise ArgumentError.new("Argument 'index' must not be nil or blank")
        end
      end

      # Create a "list" of values from arguments, ignoring nil values and encoding special characters.
      #
      # @example Create a list from array
      #     __listify(['A','B']) # => 'A,B'
      #
      # @example Create a list from arguments
      #     __listify('A','B') # => 'A,B'
      #
      # @example Escape values
      #     __listify('foo','bar^bam') # => 'foo,bar%5Ebam'
      #
      # @example Do not escape the values
      #     __listify('foo','bar^bam', escape: false) # => 'foo,bar^bam'
      #
      # @api private
      def __listify(*tuple)
        list = [] of String | Array(String) # | Hash(Symbol, Bool)
        if tuple.last.is_a?(Hash)
          options = {:escape => false}
        else
          options = {:escape => true}
        end
        # tuple.delete(:escape)
        tuple.each { |e| list << e if e.is_a?(String) || e.is_a?(Array(String)) }

        Array.new(1, list).first.flatten
          .map { |e| e.responds_to?(:split) ? e.split(',') : e }
          .flatten
          .compact
          .map { |e| options[:escape] == false ? e : __escape(e) }
          .join(',')
      end

      # URL-encode a single path segment (escaping `/`, `?`, `#` and so on).
      # Note: `URI.encode_www_form` also escapes `~` and `*`, which RFC 3986
      # leaves unreserved; Elasticsearch decodes both correctly.
      # Raises ArgumentError for blank, `.` and `..` values, which would
      # change the request path.
      #
      # @api private
      def __path_segment(value, name : String)
        string = value.to_s
        if string.strip.empty? || string == "." || string == ".."
          raise ArgumentError.new("Invalid value for '#{name}'")
        end
        URI.encode_www_form(string, space_to_plus: false)
      end

      # Copies the arguments, keeping their value types and also allowing the ones
      # that actions assign to the copy afterwards (e.g. a listified `:h`).
      #
      # @api private
      def __sort_booleans(arg_hash : Hash(Symbol, V)) forall V
        new_hash = {} of Symbol => V | String | Bool | Int32 | Array(String) | Array(Int32)
        arg_hash.each do |k, v|
          new_hash[k] = v
        end
        new_hash
      end

      # Create a path (URL part) from arguments, ignoring nil values and empty strings.
      #
      # @example Create a path from array
      #     __pathify(['foo', '', nil, 'bar']) # => 'foo/bar'
      #
      # @example Create a path from arguments
      #     __pathify('foo', '', nil, 'bar') # => 'foo/bar'
      #
      # # @example Encode special characters
      #     __pathify(['foo', 'bar^bam']) # => 'foo/bar%5Ebam'
      #
      # @api private
      def __pathify(*segments)
        list = [] of String
        segments.each { |e| list << e.as(String) }
        Array.new(1, list).first.flatten
          .compact
          .reject { |s| s.to_s =~ /^\s*$/ }
          .join('/')
          .squeeze('/')
      end

      # Turn a list-like argument (a String, or an Array of Strings) into a
      # comma-separated String; anything else (e.g. a missing value) is "".
      #
      # @api private
      def __list_argument(value) : String
        case value
        when String then value
        when Array  then value.join(",")
        else             ""
        end
      end

      # The comma-separated form of a list argument such as `:index`, given as a
      # String or an Array of names. Raises ArgumentError for an empty Array, a blank
      # name in an Array, another type, or a missing or blank value when `required`.
      #
      # @api private
      def __list_names(value, argument : String, required : Bool = false) : String
        case value
        when String
          if required && value.split(',').any?(&.blank?)
            raise ArgumentError.new("Required argument '#{argument}' missing or blank")
          end
          value
        when Array
          names = value.map(&.to_s)
          if names.empty? || names.any?(&.split(',').any?(&.blank?))
            raise ArgumentError.new("Argument '#{argument}' must not be empty or contain blank names")
          end
          names.join(",")
        when Nil
          raise ArgumentError.new("Required argument '#{argument}' missing") if required
          ""
        else
          raise ArgumentError.new("Argument '#{argument}' must be a String or an Array of Strings")
        end
      end

      # Convert an array of payloads into Elasticsearch `header\ndata` format
      BULK_OPERATIONS = %w(index create delete update)

      # Convert a bulk payload into the newline-delimited JSON (NDJSON) format
      # expected by the `_bulk` endpoint: one JSON document per line, terminated by "\n".
      #
      # Supports three input shapes:
      #
      # * a pre-serialised `String`, sent unchanged (a trailing newline is appended if missing)
      # * an `Array` of action and source items; each item is JSON-encoded onto its own line
      #   (items that are `String`s must be single-line JSON; they are re-serialised, and embedded
      #   newlines raise `ArgumentError`, so pretty-printed JSON must be compacted first; number formatting may change,
      #   e.g. `1e2` becomes `100.0`).
      #   The item following an action line is always treated as its source document.
      # * the "combined" format, where the source is passed along with the action
      #   in a `data` key, and is split onto its own line
      #
      #     Elasticsearch::API::Utils.__bulkify [
      #       { "index" =>  { "_index" => "myindexA", "_id" => "1", "data" => { "title" => "Test" } } },
      #       { "update" => { "_index" => "myindexB", "_id" => "2", "data" => { "doc" => { "title" => "Update" } } } },
      #     ]
      #
      #     # => {"index":{"_index":"myindexA","_id":"1"}}
      #     # => {"title":"Test"}
      #     # => {"update":{"_index":"myindexB","_id":"2"}}
      #     # => {"doc":{"title":"Update"}}
      #
      def __bulkify(payload : String) : String
        return payload if payload.empty? || payload.ends_with?('\n')
        payload + "\n"
      end

      def __bulkify(payload : Array) : String
        lines = [] of String
        # Position tracking: the item that follows a plain action line is always
        # a source document and is never interpreted as an action.
        expect_source = false

        payload.each do |item|
          any = if item.is_a?(String)
                  line = item.chomp
                  if line.includes?('\n') || line.includes?('\r')
                    raise ArgumentError.new("bulk items given as Strings must be single-line JSON (no embedded newlines)")
                  end
                  JSON.parse(line)
                else
                  JSON.parse(item.to_json)
                end

          if expect_source
            lines << any.to_json
            expect_source = false
            next
          end

          operation = any.as_h?.try(&.first?)

          if operation && BULK_OPERATIONS.includes?(operation[0]) &&
             (meta = operation[1].as_h?) && meta.has_key?("data")
            meta = meta.dup
            data = meta.delete("data")
            lines << {operation[0] => JSON::Any.new(meta)}.to_json
            # A null source would leave the action line without a document, so the next
            # action would be read as its source (bulk injection). Reject it instead.
            if data.nil? || data.raw.nil?
              raise ArgumentError.new("bulk source for #{operation[0]} must not be null")
            end
            lines << data.to_json
          else
            lines << any.to_json
            expect_source = !!(operation && BULK_OPERATIONS.includes?(operation[0]) && operation[0] != "delete")
          end
        end

        lines.empty? ? "" : lines.join("\n") + "\n"
      end

      # Serialise a list of header/body items into an NDJSON string (one JSON document
      # per line, terminated by a trailing newline), as required by `_msearch`.
      # Items that are already Strings are assumed to be serialised and used as is.
      #
      # @api private
      def __ndjson(payload)
        return (payload.ends_with?("\n") ? payload : payload + "\n") if payload.is_a?(String)
        lines = payload.map do |item|
          next item.to_json unless item.is_a?(String)
          # A String item is one NDJSON line: an embedded newline would inject extra lines.
          line = item.chomp
          raise ArgumentError.new("NDJSON String items must not contain newlines") if line.includes?('\n')
          line
        end
        lines.join("\n") + "\n"
      end

      # Validates the argument Hash against common and valid API parameters
      #
      # @param arguments    [Hash]          Hash of arguments to verify and extract, **with symbolized keys**
      # @param valid_params [Array<Symbol>] An array of symbols with valid keys
      #
      # @return [Hash]         Return whitelisted Hash
      # @raise [ArgumentError] If the arguments Hash contains invalid keys
      #
      # @example Extract parameters
      #   __validate_and_extract_params( { :foo => 'qux' }, [:foo, :bar] )
      #   # => { :foo => 'qux' }
      #
      # @example Raise an exception for invalid parameters
      #   __validate_and_extract_params( { :foo => 'qux', :bam => 'mux' }, [:foo, :bar] )
      #   # ArgumentError: "URL parameter 'bam' is not supported"
      #
      # @example Skip validating parameters
      #   __validate_and_extract_params( { :foo => 'q', :bam => 'm' }, [:foo, :bar], { skip_parameter_validation: true } )
      #   # => { :foo => "q", :bam => "m" }
      #
      # @example Skip validating parameters when the module setting is set
      #   Elasticsearch::API.settings[:skip_parameter_validation] = true
      #   __validate_and_extract_params( { :foo => 'q', :bam => 'm' }, [:foo, :bar] )
      #   # => { :foo => "q", :bam => "m" }
      #
      # @api private
      #
      def __validate_and_extract_params(arguments, params = [] of Symbol, exclude = [] of Symbol)
        # if options[:skip_parameter_validation] || Elasticsearch::API.settings[:skip_parameter_validation]
        #  arguments
        # else
        __validate_params(arguments, params)
        __extract_params(arguments, params, exclude)
        # end
      end

      private def __validate_params(arguments, valid_params = [] of Symbol)
        arguments.each do |k, v|
          raise ArgumentError.new("URL parameter '#{k}' is not supported") \
            unless Elasticsearch::API::Common::Constants::COMMON_PARAMS.includes?(k) || Elasticsearch::API::Common::Constants::COMMON_QUERY_PARAMS.includes?(k) || valid_params.includes?(k)
        end
      end

      private def __extract_params(arguments, params = [] of Symbol, exclude = [] of Symbol) # : Hash(Symbol, String | Bool)
        arguments = arguments.dup
        # result = {} of Symbol | Char => Char | String | Bool | Array(String)

        action_params = params - exclude
        params += Elasticsearch::API::Common::Constants::COMMON_QUERY_PARAMS + Elasticsearch::API::Common::Constants::COMMON_PARAMS
        params -= exclude
        # puts "extract_params: args are #{arguments}, checking against #{params}"
        arguments.each do |k, v|
          if !params.includes? k
            # result[k] = v
            arguments.delete(k)
          end

          # if exclude.includes?(k)
          #  arguments.delete(k)
          # end
        end
        # result = arguments.select { |k,v| COMMON_QUERY_PARAMS.includes?(k) || params.includes?(k) }
        # TODO
        # result = Hash[result] unless result.is_a?(Hash) # Normalize Ruby 1.8 and Ruby 1.9 Hash#select behaviour
        # result = result.map { |k,v| v.is_a?(Array) ? Hash.new(k, __listify(v, options)) : Hash.new(k,v)  }] # Listify Arrays
        # result
        # puts "THIS IS WHAT EXTRACT PARAMS LEFT ME #{arguments}, removing #{exclude}"
        # COMMON_PARAMS (path parts, :body, ...) are only validated; they must not be
        # sent as query parameters. :opaque_id stays so that the transport can turn it
        # into the X-Opaque-Id header, and :ignore stays so that the transport can apply
        # it to the response (it is never sent to Elasticsearch).
        arguments.reject do |k, _v|
          k != :opaque_id && k != :ignore && !action_params.includes?(k) &&
            Elasticsearch::API::Common::Constants::COMMON_PARAMS.includes?(k)
        end
        # result
      end

      # Extracts the valid parts of the URL from the arguments
      #
      # @note Mutates the `arguments` argument, to prevent failures in `__validate_and_extract_params`.
      #
      # @param arguments   [Hash]          Hash of arguments to verify and extract, **with symbolized keys**
      # @param valid_parts [Array<Symbol>] An array of symbol with valid keys
      #
      # @return [Array<String>]            Valid parts of the URL as an array of strings
      #
      # @example Extract parts
      #   __extract_parts { :foo => true }, [:foo, :bar]
      #   # => [:foo]
      #
      #
      # @api private
      #
      def __extract_parts(arguments, valid_parts = [] of String)
        parts = Hash[arguments.select { |k, v| valid_parts.includes?(k) }]
        parts = parts.reduce([] of String) { |sum, item| k, v = item; v.is_a?(TrueClass) ? sum << k.to_s : sum << v }

        arguments.delete_if { |k, v| valid_parts.includes? k }
        return parts
      end

      private def __report_unsupported_parameters(arguments, params = [] of String)
        messages = [] of String
        unsupported_params = params.select { |d| d.is_a?(Hash) ? arguments.include?(d.keys.first) : arguments.include?(d) }

        unsupported_params.each do |param|
          name = case param
                 when Symbol
                   param
                 when Hash
                   param.keys.first
                 else
                   raise ArgumentError, "The param must be a Symbol or a Hash"
                 end

          explanation = if param.is_a?(Hash)
                          ". #{param.values.first[:explanation]}."
                        else
                          ". This parameter is not supported in the version you're using: #{Elasticsearch::API::VERSION}, and will be removed in the next release."
                        end

          message = "[!] You are using unsupported parameter [:#{name}]"

          if source = caller && caller.last
            message += " in `#{source}`"
          end

          message += explanation

          messages << message
        end

        unless messages.empty?
          if STDERR.tty?
            STDERR.puts messages.map { |m| "\e[31;1m#{m}\e[0m" }.join("\n")
          else
            STDERR.puts messages.join("\n")
          end
        end
      end

      private def __report_unsupported_method(name)
        message = "[!] You are using unsupported method [#{name}]"
        if source = caller && caller.last
          message += " in `#{source}`"
        end

        message += ". This method is not supported in the version you're using: #{Elasticsearch::API::VERSION}, and will be removed in the next release."

        if STDERR.tty?
          STDERR.puts "\e[31;1m#{message}\e[0m"
        else
          STDERR.puts message
        end
      end

      extend self
    end
  end
end
