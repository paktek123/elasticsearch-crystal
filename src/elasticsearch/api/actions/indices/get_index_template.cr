module Elasticsearch
  module API
    module Indices
      module Actions
        # Get composable index templates; name is optional and supports wildcards.
        # @option arguments [Boolean] :include_managed_fields Include fields managed by Elasticsearch (9.6+ only)
        def get_index_template(arguments = {} of Symbol => String)
          arguments = arguments.dup

          valid_params = [
            :flat_settings,
            :local,
            :master_timeout,
            :include_defaults,
            :include_managed_fields,
          ]

          method = "GET"
          path = Utils.__pathify "_index_template", Utils.__listify(arguments[:name]?.try { |n| n.is_a?(Array) ? n.map(&.to_s) : n.to_s } || "")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
