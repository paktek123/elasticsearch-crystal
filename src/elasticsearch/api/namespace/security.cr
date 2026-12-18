module Elasticsearch
  module API
    module Security
      module Actions; end

      # Client for the "security" namespace (includes the {Security::Actions} methods)
      #
      class SecurityClient < Common::Client
        include Security::Actions
      end
    end
  end
end
