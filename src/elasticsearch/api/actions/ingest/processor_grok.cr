module Elasticsearch
  module API
    module Ingest
      module Actions
        # Return the built-in patterns of the grok processor
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/grok-processor.html
        #
        def processor_grok(arguments = {} of Symbol => String)
          method = "GET"
          path = "_ingest/processor/grok"
          params = Utils.__validate_and_extract_params arguments
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
