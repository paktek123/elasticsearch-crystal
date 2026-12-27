module Elasticsearch
  module API
    module ML
      module Actions
        # Send data to an open anomaly detection job for analysis
        #
        # Deprecated: use a datafeed instead. The body is sent as NDJSON.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Array, String] :body The documents, or a pre-serialised NDJSON String (*Required*)
        # @option arguments [String] :reset_end End of the bucket resetting range
        # @option arguments [String] :reset_start Start of the bucket resetting range
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def post_data(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:reset_end, :reset_start, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_data"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          payload = case body
                    when String, Array then Utils.__ndjson(body)
                    else                    raise ArgumentError.new("post_data :body must be an Array of documents or an NDJSON String, got #{body.class}")
                    end

          perform_request(method, path, params, payload, ndjson: true).body
        end
      end
    end
  end
end
