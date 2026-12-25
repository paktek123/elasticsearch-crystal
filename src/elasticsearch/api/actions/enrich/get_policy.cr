module Elasticsearch
  module API
    module Enrich
      module Actions
        # Return enrich policies
        #
        # @option arguments [String, Array] :name Comma separated list of policy names; omit to return all policies
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-enrich-policy-api.html
        #
        def get_policy(arguments = {} of Symbol => String)
          name = arguments[:name]?
          name = Utils.__required_path_list(name, "name") unless name.nil?
          valid_params = [
            :master_timeout,
          ]
          method = "GET"
          path = Utils.__pathify "_enrich/policy", name.to_s
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
