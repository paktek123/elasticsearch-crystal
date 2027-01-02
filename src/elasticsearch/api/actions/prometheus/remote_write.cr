module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Write samples with Prometheus remote write 1.0 (ES 9.4+, technical preview)
        #
        # Samples go to the `metrics-{dataset}.prometheus-{namespace}` data stream. The message is
        # not built here: encode the protobuf `WriteRequest` yourself. Success is a 204 with an
        # empty body, so this returns an empty String.
        #
        # The body is sent byte for byte. It is never gzipped, also with the `:compression` setting,
        # which then sends `Content-Encoding: identity`.
        #
        # @option arguments [Bytes,String] :body The encoded `WriteRequest` (required)
        # @option arguments [Boolean] :snappy The body is already compressed with snappy (block
        #   format); sends `Content-Encoding: snappy`. Nothing is compressed with snappy here.
        # @option arguments [String] :dataset Data stream dataset (server default: `generic`)
        # @option arguments [String] :namespace Data stream namespace (server default: `default`);
        #   needs `:dataset`
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-remote-write
        #
        def remote_write(arguments = {} of Symbol => String | Bytes)
          body = arguments[:body]?
          content = case body
                    when Bytes  then String.new(body)
                    when String then body
                    end
          raise ArgumentError.new("Required argument 'body' must be non-empty Bytes or a String") if content.nil? || content.empty?

          Utils.__check_path_arguments(arguments, :dataset, :namespace)
          dataset = arguments[:dataset]?
          namespace = arguments[:namespace]?
          raise ArgumentError.new("Argument 'namespace' needs 'dataset'") if namespace && !dataset

          path = "_prometheus/api/v1/write"
          if dataset
            target = Utils.__path_segment(dataset, "dataset")
            target = "#{target}/#{Utils.__path_segment(namespace, "namespace")}" if namespace
            path = "_prometheus/metrics/#{target}/api/v1/write"
          end

          headers = {"Content-Type" => "application/x-protobuf", "Accept" => "text/plain"}
          if {true, "true"}.includes?(arguments[:snappy]?)
            headers["Content-Encoding"] = "snappy"
          elsif @settings[:compression]? || @settings[:server_mode]? # serverless compresses by default
            # the transport leaves a body that has a Content-Encoding alone
            headers["Content-Encoding"] = "identity"
          end
          params = Utils.__validate_and_extract_params arguments.reject(:dataset, :namespace, :snappy)

          perform_request("POST", path, params, content, headers).body
        end
      end
    end
  end
end
