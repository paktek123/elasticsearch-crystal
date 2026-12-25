module Elasticsearch
  module API
    module Autoscaling
      module Actions; end

      # Client for the "autoscaling" namespace (includes the {Autoscaling::Actions} methods).
      # These APIs are designed for use by Elastic Cloud, ECE and ECK; direct use is not supported.
      #
      class AutoscalingClient < Common::Client
        include Autoscaling::Actions
      end
    end
  end
end
