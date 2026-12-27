module Elasticsearch
  module API
    module Indices
      module Actions
        # Retrieve information about one or more indices
        #
        # @option arguments [List] :index A comma-separated list of index names (*Required*)
        # @option arguments [List] :feature A comma-separated list of features
        #                                   (options: _settings, _mappings, _aliases]
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        #                                    (default: false)
        # @option arguments [Boolean] :ignore_unavailable Ignore unavailable indexes (default: false)
        # @option arguments [Boolean] :allow_no_indices Ignore if a wildcard expression resolves to no concrete
        #                                               indices (default: false)
        # @option arguments [List] :expand_wildcards Whether wildcard expressions should get expanded
        #                                            to open or closed indices (default: open)
        # @option arguments [Boolean] :flat_settings Return settings in flat format (default: false)
        # @option arguments [Boolean] :human Whether to return version and creation date values in
        #                                    human-readable format (default: false)
        # @option arguments [Boolean] :include_defaults Whether to return all default setting
        #                                               for each of the indices (default:false)
        # @option arguments [String] :features Comma-separated index features to return (aliases, mappings, settings)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/indices-get-index.html
        #
        def get(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index)
          arguments = arguments.dup

          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :local,
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :flat_settings,
            :human,
            :include_defaults,
            :features,
            :master_timeout,
          ]

          method = "GET"

          feature = arguments.delete(:feature) || ""

          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index], "index", required: true)), Utils.__listify(feature.as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
