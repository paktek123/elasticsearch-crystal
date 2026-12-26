module Elasticsearch
  module API
    module Rollup
      module Actions
        # Return the rollup capabilities of the jobs stored in a rollup index
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String, Array] :index Rollup indices or data streams; wildcards are supported (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-get-rollup-index-caps.html
        #
        def get_rollup_index_caps(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify Utils.__name_list(arguments[:index], "index"), "_rollup/data"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
