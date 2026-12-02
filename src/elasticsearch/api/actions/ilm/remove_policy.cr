module Elasticsearch
  module API
    module ILM
      module Actions
        # Remove the lifecycle policy from one or more indices
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def remove_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:master_timeout, :timeout]

          index = arguments.delete(:index) || ""

          method = "POST"
          path = Utils.__pathify(Utils.__listify(index.as(String)), "_ilm", "remove")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
