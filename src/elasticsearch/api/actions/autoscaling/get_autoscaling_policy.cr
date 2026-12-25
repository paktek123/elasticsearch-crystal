module Elasticsearch
  module API
    module Autoscaling
      module Actions
        # Get an autoscaling policy. Designed for use by Elastic Cloud, ECE and ECK;
        # direct use is not supported.
        #
        # @option arguments [String] :name The name of the autoscaling policy (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/docs/deploy-manage/autoscaling
        #
        def get_autoscaling_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout]

          arguments = arguments.dup
          name = arguments.delete(:name)

          method = "GET"
          path = Utils.__pathify("_autoscaling", "policy", Utils.__path_segment(name.as?(String), "name"))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
