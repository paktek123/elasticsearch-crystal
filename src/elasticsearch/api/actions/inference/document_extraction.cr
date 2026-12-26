module Elasticsearch
  module API
    module Inference
      module Actions
        # Extract the content of documents, such as PDFs or images, as text.
        #
        # Experimental. Requires Elasticsearch 9.6+.
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body: `input` (a `content` object or an
        #   array of them), and optionally `task_settings` (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def document_extraction(arguments = {} of Symbol => String)
          __perform_inference(arguments, "document_extraction", "inference.document_extraction")
        end
      end
    end
  end
end
