module Elasticsearch
  module API
    module Xpack
      module Actions; end

      # Client for the "xpack" namespace (includes the {Xpack::Actions} methods)
      #
      class XpackClient < Common::Client
        include Xpack::Actions
      end
    end
  end
end
