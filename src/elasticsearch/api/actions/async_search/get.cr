module Elasticsearch
  module API
    module AsyncSearch
      module Actions
        # Retrieve the results of an async search
        #
        # @option arguments [String] :id The async search id (*Required*)
        # @option arguments [Time] :keep_alive Extend the stored search's lifetime
        # @option arguments [Boolean] :return_intermediate_results Include partial results while the search is
        #                                                       still running (Elasticsearch 9.4+, not 8.19)
        # @option arguments [Boolean] :typed_keys Prefix aggregation and suggester names with their types
        # @option arguments [Time] :wait_for_completion_timeout Block and wait for the search to complete
        #                                                       up to the timeout. If omitted, returns immediately
        #                                                       with whatever results are available
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/async-search.html
        #
        def get(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :id)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end

          valid_params = [
            :keep_alive,
            :return_intermediate_results,
            :typed_keys,
            :wait_for_completion_timeout,
          ]

          arguments = arguments.clone

          id = arguments.delete(:id)

          method = "GET"
          path = Utils.__pathify "_async_search", Utils.__path_segment(id, "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
