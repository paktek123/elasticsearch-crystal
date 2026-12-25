module Elasticsearch
  module API
    module Enrich
      module Actions
        # Delete an enrich policy and its enrich index
        #
        # @option arguments [String] :name Policy name (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-enrich-policy-api.html
        #
        def delete_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [
            :master_timeout,
          ]
          method = "DELETE"
          path = Utils.__pathify "_enrich/policy", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
