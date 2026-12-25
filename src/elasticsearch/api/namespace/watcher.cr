module Elasticsearch
  module API
    module Watcher
      module Actions; end

      # Client for the "watcher" namespace (includes the {Watcher::Actions} methods)
      #
      class WatcherClient < Common::Client
        include Watcher::Actions
      end
    end
  end
end
