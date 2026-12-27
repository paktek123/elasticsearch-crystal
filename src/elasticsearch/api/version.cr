module Elasticsearch
  module API
    # Version of this shard; must equal `version:` in `shard.yml`.
    VERSION = "0.16.2"

    # `elastic-api-version` sent with `:server_mode => :serverless`
    SERVERLESS_API_VERSION = "2023-10-31"
  end
end
