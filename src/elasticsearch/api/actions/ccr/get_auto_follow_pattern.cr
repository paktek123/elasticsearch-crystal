module Elasticsearch
  module API
    module CCR
      module Actions
        # Get one or all auto-follow patterns
        #
        # @option arguments [String] :name The name of the auto-follow pattern (all patterns when omitted)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ccr-get-auto-follow-pattern
        #
        def get_auto_follow_pattern(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          arguments = arguments.dup
          # Only an absent :name means all patterns; a blank one is an error.
          name = arguments.has_key?(:name) ? Utils.__path_segment(arguments.delete(:name), "name") : ""

          method = "GET"
          path = Utils.__pathify("_ccr", "auto_follow", name)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
