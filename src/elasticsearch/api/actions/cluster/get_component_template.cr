module Elasticsearch
  module API
    module Cluster
      module Actions
        # Get component templates; name is optional and supports wildcards.
        def get_component_template(arguments = {} of Symbol => String)
          valid_params = [:flat_settings, :settings_filter, :include_defaults, :local, :master_timeout]

          method = "GET"
          path = Utils.__pathify "_component_template", Utils.__listify(arguments[:name]?.try { |n| n.is_a?(Array) ? n.map(&.to_s) : n.to_s } || "")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
