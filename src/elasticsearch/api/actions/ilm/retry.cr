module Elasticsearch
  module API
    module ILM
      module Actions
        # Retry the failed lifecycle step of one or more indices
        #
        # @option arguments [String,Array] :index The index name(s) (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-retry-policy.html
        #
        def retry(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [] of Symbol

          index = arguments.delete(:index)

          method = "POST"
          path = Utils.__pathify(Utils.__encode_segment_list(index), "_ilm", "retry")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
