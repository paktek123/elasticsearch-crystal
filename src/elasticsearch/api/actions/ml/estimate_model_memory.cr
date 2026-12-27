module Elasticsearch
  module API
    module ML
      module Actions
        # Estimate the model memory an anomaly detection job needs
        #
        # @option arguments [Hash] :body The `analysis_config`, `overall_cardinality` and `max_bucket_cardinality` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def estimate_model_memory(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors/_estimate_model_memory"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
