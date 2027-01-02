module Elasticsearch
  module API
    # Prometheus-compatible query and remote write APIs (Elasticsearch 9.4+, technical preview).
    module Prometheus
      module Actions; end

      FORM_CONTENT_TYPE = "application/x-www-form-urlencoded"

      # `_prometheus/api/v1/{suffix}`, or the index-scoped form when `:index` is given.
      #
      # :nodoc:
      def self.path(arguments, suffix : String) : String
        index = arguments[:index]?
        return "_prometheus/api/v1/#{suffix}" if index.nil?
        "_prometheus/#{Utils.__required_path_list(index, "index")}/api/v1/#{suffix}"
      end

      # Raises unless each of *names* is given as an argument or as a field of a
      # Hash `:body`. A String body is not inspected.
      #
      # :nodoc:
      def self.require_params(arguments, *names : Symbol) : Nil
        body = arguments[:body]?
        return if body.is_a?(String)
        names.each do |name|
          found = present?(arguments[name]?)
          if body.is_a?(Hash) || body.is_a?(NamedTuple)
            body.each { |key, value| found ||= key.to_s == name.to_s && present?(value) }
          end
          raise ArgumentError.new("Required argument '#{name}' missing") unless found
        end
      end

      private def self.present?(value) : Bool
        return false if value.nil?
        value.responds_to?(:empty?) ? !value.empty? : true
      end

      # GET without a `:body`; otherwise a form-encoded POST.
      #
      # :nodoc:
      def self.request_options(arguments)
        case body = arguments[:body]?
        when Nil
          {"GET", nil, nil}
        when String
          {"POST", body, {"Content-Type" => FORM_CONTENT_TYPE}}
        when Hash, NamedTuple
          {"POST", Common::Client.build_query(body), {"Content-Type" => FORM_CONTENT_TYPE}}
        else
          raise ArgumentError.new("Argument 'body' must be a Hash or a form-encoded String")
        end
      end

      # Client for the "prometheus" namespace (includes the {Prometheus::Actions} methods)
      #
      class PrometheusClient < Common::Client
        include Prometheus::Actions
      end
    end
  end
end
