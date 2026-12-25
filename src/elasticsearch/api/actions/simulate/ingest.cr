module Elasticsearch
  module API
    module Simulate
      module Actions
        # Run ingest pipelines against sample documents without indexing them,
        # optionally with substitute definitions (Elasticsearch 8.12+)
        #
        # @option arguments [String] :index Index to simulate ingesting into, for documents without `_index`
        # @option arguments [Hash] :body `docs` and, optionally, `pipeline_substitutions`,
        #                                `component_template_substitutions`, `index_template_substitutions`
        #                                and `mapping_addition` (*Required*)
        # @option arguments [String] :pipeline Pipeline to use instead of the default pipeline of the index
        # @option arguments [String] :merge_type How `mapping_addition` is merged: `index` (default) or `template`
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-simulate-ingest
        #
        def ingest(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          index = arguments[:index]?
          valid_params = [
            :pipeline,
            :merge_type,
          ]
          method = "POST"
          path = Utils.__pathify "_ingest", index ? Utils.__path_segment(index, "index") : "", "_simulate"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
