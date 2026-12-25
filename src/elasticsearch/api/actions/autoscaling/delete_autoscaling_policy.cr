module Elasticsearch
  module API
    module Autoscaling
      module Actions
        # Delete an autoscaling policy. Designed for use by Elastic Cloud, ECE and ECK;
        # direct use is not supported.
        #
        # @option arguments [String] :name The name of one autoscaling policy; wildcards, lists and
        #   `_all` raise ArgumentError (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/deploy-manage/autoscaling
        #
        def delete_autoscaling_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          name = arguments.delete(:name)

          # __single_name does not reject whitespace-only names.
          if name.to_s.blank?
            raise ArgumentError.new("Invalid value for 'name'")
          end

          method = "DELETE"
          path = Utils.__pathify("_autoscaling", "policy", Utils.__single_name(name, "name"))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
