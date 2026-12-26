module Elasticsearch
  module API
    module Autoscaling
      module Actions
        # Get the current autoscaling capacity based on the configured policies. Designed for use by Elastic Cloud, ECE and ECK;
        # direct use is not supported.
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/docs/deploy-manage/autoscaling
        #
        def get_autoscaling_capacity(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          method = "GET"
          path = "_autoscaling/capacity"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
