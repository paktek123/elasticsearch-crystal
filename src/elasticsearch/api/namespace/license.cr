module Elasticsearch
  module API
    module License
      module Actions; end

      # Client for the "license" namespace (includes the {License::Actions} methods)
      #
      class LicenseClient < Common::Client
        include License::Actions
      end
    end
  end
end
